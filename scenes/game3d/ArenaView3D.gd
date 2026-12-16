class_name ArenaView3D
extends Node3D
## The arena drawn in 3D. The game itself still runs in 2D pixels (Main, Player,
## Enemy, Projectile and their RPCs stay untouched); this node mirrors it:
##   - heroes: HeroAvatar3D per player, animated from their movement and attacks
##   - enemies: one MultiMesh per enemy model (shaders/enemy_3d.gdshader),
##     only the current world's boss joins the seven common batches
##   - everything flat (blood, pickups, slashes, explosions, warnings) keeps its
##     2D node: a SubViewport renders the 2D world around the player and the
##     ground shader lays it onto the floor
##   - shrines, fountains, teleporters, urns and chests get 3D stand-ins
##   - damage numbers move to the screen, above the 3D position
## Mapping: 2D (x, y) px -> 3D (x / PX, h, y / PX).

const PX := 28.0
const HERO_LIGHT_LAYER := 1 << 8
const OVERLAY_PX := 2048
## 2D canvas layers: the root viewport no longer draws the game world (bit 2),
## the overlay draws it, and entities with a 3D body are on bit 3 (drawn by nobody).
const LAYER_WORLD := 2
const LAYER_HIDDEN := 4

const ENEMY_MODELS := {
	"ghoul": "ghoul", "bat": "bat", "mage": "mage", "charger": "hellhound",
	"exploder": "exploder", "knight": "knight", "miniboss": "commander",
}
const LORDS := {
	"verdant_forest":"eikthyrn", "sakura_ford":"ayame", "honey_vale":"aurel",
	"cursed_graveyard":"morvath", "blood_cathedral":"sanguis",
	"scorched_crypt":"ignis", "castle_battlements":"draculis"
}
const AURAS := {
	"ghoul":"adff49","bat":"ff2c64","hellhound":"ff6015","exploder":"b9ff19",
	"mage":"ca66ff","knight":"ff3932","commander":"ff1940","eikthyrn":"57ff9f",
	"ayame":"ff81cd","aurel":"ffd731","morvath":"36e7ff","sanguis":"ff2044",
	"ignis":"ff6709","draculis":"ff2157"
}
## Model scale in metres per type (the Blender models are ~1.7 m tall).
const ENEMY_SCALE := {
	"ghoul": 0.95, "bat": 0.62, "mage": 0.9, "charger": 0.95, "exploder": 0.95,
	"knight": 1.04, "miniboss": 1.36, "endboss": 1.74,
}
const STRIDE_RATE := 2.6        # walk phase radians per metre walked

var main: Node
var camera: Camera3D
var camera_yaw := 0.0
var _cam_pitch := deg_to_rad(52.0)
var _cam_dist := 17.0
var _cam_target := Vector3.ZERO
var _rotating := false
var _shake := 0.0

var _overlay: SubViewport
var _ground_mat: ShaderMaterial
var _heroes: Dictionary = {}           # Player -> HeroAvatar3D
var _hero_hp: Dictionary = {}          # Player -> float
var _hero_dash: Dictionary = {}        # Player -> bool
var _multimesh: Dictionary = {}        # model name -> MultiMesh
var _mm_buffers: Dictionary = {}       # model name -> PackedFloat32Array
var _enemy_prev := PackedVector2Array()
var _enemy_phase := PackedFloat32Array()
var _enemy_yaw := PackedFloat32Array()
var _cast_timer := PackedFloat32Array()
var _last_phase := PackedInt32Array()
var _lord: String
var _props: Dictionary = {}            # MapInteractable -> Node3D
var _prop_scan := 0.0
var _dmg_layer: CanvasLayer
var _sun: DirectionalLight3D

var treasure := preload("res://scenes/game3d/LootField.gd").new()
var effects := preload("res://scenes/game3d/VeilEffects.gd").new()
var spells := preload("res://scenes/game3d/SpellStage.gd").new()

func setup(p_main: Node) -> void:
	main = p_main
	name = "ArenaView3D"
	_hide_2d_world()
	_build_environment()
	_build_ground()
	_build_border_and_scenery()
	_build_enemy_meshes()
	_build_camera()
	_build_weather()
	_dmg_layer = CanvasLayer.new()
	_dmg_layer.layer = 2
	add_child(_dmg_layer)
	add_child(spells)
	add_child(treasure)
	GameEvents.player_leveled_up.connect(func(_level: int):
		spells.spawn("Ascend",to3(main.player.global_position,.06),1.68,1.05))
	GameEvents.equipment_looted.connect(func(item: Dictionary, _hero: String):
		spells.spawn("Benediction",to3(main.player.global_position,.08),1.36,.55,EquipmentData.get_rarity_color(int(item.get("rarity",0)))))
	effects.view = self
	_dmg_layer.add_child(effects)
	DamageNumber.projector = project_px
	for dn in main.dmg_num_pool:
		dn.reparent(_dmg_layer, false)
	var n: int = main.enemy_pool.size()
	_enemy_prev.resize(n)
	_enemy_phase.resize(n)
	_enemy_yaw.resize(n)
	_enemy_prev.fill(Vector2.INF)
	_cast_timer.resize(n)
	_last_phase.resize(n)

func _exit_tree() -> void:
	DamageNumber.projector = Callable()

static func to3(p: Vector2, h: float = 0.0) -> Vector3:
	return Vector3(p.x / PX, h, p.y / PX)

## Screen position of a 2D world point (px) at a height in metres.
func project_px(p: Vector2, h: float = 1.7) -> Vector2:
	if camera == null or camera.is_position_behind(to3(p, h)):
		return Vector2(-9999, -9999)
	return camera.unproject_position(to3(p, h))

## The 2D world point (px) under the mouse, on the ground plane.
func mouse_ground_px() -> Vector2:
	var mp := get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mp)
	var dir := camera.project_ray_normal(mp)
	if absf(dir.y) < 0.0001:
		return main.player.global_position
	var t := -origin.y / dir.y
	var hit := origin + dir * t
	return Vector2(hit.x * PX, hit.z * PX)

## Turns screen-relative input (up = away from the camera) into 2D world space.
func input_to_world(v: Vector2) -> Vector2:
	return v.rotated(-camera_yaw)

func shake(strength: float) -> void:
	_shake = maxf(_shake, strength * 0.02)

# ------------------------------------------------------------- building ----

func _hide_2d_world() -> void:
	var root_vp := get_viewport()
	root_vp.canvas_cull_mask = root_vp.canvas_cull_mask & ~(LAYER_WORLD | LAYER_HIDDEN)
	(main as CanvasItem).visibility_layer = LAYER_WORLD
	for p in main.get_all_players():
		p.visibility_layer = LAYER_HIDDEN
	for e in main.enemy_pool:
		e.visibility_layer = LAYER_HIDDEN
	_overlay = SubViewport.new()
	_overlay.size = Vector2i(OVERLAY_PX, OVERLAY_PX)
	_overlay.transparent_bg = true
	_overlay.world_2d = root_vp.world_2d
	_overlay.canvas_cull_mask = 1 | LAYER_WORLD
	_overlay.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_overlay.disable_3d = true
	add_child(_overlay)

func _build_environment() -> void:
	var biome: Dictionary = main.biome_def
	var ambient := Color(biome.get("ambient", Color(0.5, 0.45, 0.55)))
	var weather := Color(biome.get("weather_color", Color(0.2, 0.1, 0.15)))
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = ambient.darkened(0.55)
	sky_mat.sky_horizon_color = weather.lerp(ambient, 0.5).darkened(0.2)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = ambient.darkened(0.8)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_light_color = sky_mat.sky_horizon_color
	env.fog_density = 0.012
	env.fog_sky_affect = 0.6
	env.ssao_enabled = bool(GraphicsSettings.quality("glow"))
	env.glow_enabled = bool(GraphicsSettings.quality("glow"))
	env.glow_intensity = 0.7
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-55, 35, 0)
	_sun.light_color = ambient.lerp(Color.WHITE, 0.55)
	_sun.light_energy = 1.05
	if biome.get("garden",false):
		env.ambient_light_energy = 1.02
		env.fog_density = 0.003
		_sun.light_energy = 2.15
		_sun.rotation_degrees = Vector3(-38, -48, 0)
		_cam_pitch = deg_to_rad(43.0)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 60.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(_sun)
	# Keep the heroes readable against dark floors without washing out the biome.
	var fill := DirectionalLight3D.new()
	fill.light_cull_mask = HERO_LIGHT_LAYER
	fill.rotation_degrees = Vector3(-48, -42, 0)
	fill.light_color = Color("ffe6d2")
	fill.light_energy = 1.65
	add_child(fill)

func _build_ground() -> void:
	var biome: Dictionary = main.biome_def
	var half: float = float(main.arena_half_size) / PX
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (half * 2.0 + 60.0)
	plane.subdivide_width = 1
	ground.mesh = plane
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load("res://shaders/arena_ground_3d.gdshader")
	var tint := Color(biome.get("floor_tint", Color(0.6, 0.55, 0.55)))
	var forest := str(biome.get("id", "")) == "verdant_forest"
	var base := Color(0.2, 0.3, 0.13) if forest else Color(0.26, 0.24, 0.24) * tint
	_ground_mat.set_shader_parameter("base_color", base)
	_ground_mat.set_shader_parameter("alt_color", base.lightened(0.18) if not forest else Color(0.3, 0.36, 0.16))
	_ground_mat.set_shader_parameter("tile_amount", 0.15 if forest else 0.65)
	if biome.get("garden", false):
		var ford: bool = biome.id == "sakura_ford"
		_ground_mat.set_shader_parameter("garden", 1 if ford else 2)
		_ground_mat.set_shader_parameter("tile_amount", 0.0)
		_ground_mat.set_shader_parameter("base_color", Color("46835c" if ford else "708333"))
		_ground_mat.set_shader_parameter("alt_color", Color("bad669" if ford else "ded05d"))
	_ground_mat.set_shader_parameter("wet",biome.id == "castle_battlements")
	_ground_mat.set_shader_parameter("canopy",forest)
	_ground_mat.set_shader_parameter("overlay", _overlay.get_texture())
	_ground_mat.set_shader_parameter("overlay_size_m", OVERLAY_PX / PX)
	ground.material_override = _ground_mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)

func _place(asset: String, pos: Vector3, yaw: float, scale_f: float = 1.0) -> Node3D:
	var node := HubModels.instance(asset)
	node.position = pos
	node.rotation.y = yaw
	node.scale = Vector3.ONE * scale_f
	add_child(node)
	return node

var _landmarks: Array[MeshInstance3D] = []
var _sails: Array[MeshInstance3D] = []

func _build_border_and_scenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(main.biome_def.get("id", "")))
	var half: float = float(main.arena_half_size) / PX
	var forest := str(main.biome_def.get("id", "")) == "verdant_forest"
	var trees := ["prop_pine", "prop_tree"] if forest else ["prop_pine"]
	# a ring of rocks and trees marks where the arena ends
	var step := 3.2
	var x := -half
	while x <= half:
		for side in [Vector3(x, 0, -half - 1.5), Vector3(x, 0, half + 1.5), Vector3(-half - 1.5, 0, x), Vector3(half + 1.5, 0, x)]:
			_place("prop_rocks", side + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)), rng.randf() * TAU, rng.randf_range(0.9, 1.4))
			if rng.randf() < 0.75:
				var out: Vector3 = side + side.normalized() * rng.randf_range(2.5, 7.0)
				_place(trees[rng.randi() % trees.size()], out, rng.randf() * TAU, rng.randf_range(1.0, 1.6))
		x += step
	if main.biome_def.get("garden",false):
		var scene := load("res://assets/models/worlds/%s.glb" % main.biome_def.id) as PackedScene
		var field := scene.instantiate() as Node3D
		add_child(field)
		for obj: MeshInstance3D in field.find_children("*","MeshInstance3D",true,false):
			if str(obj.name).begins_with("Canopy"):
				weather_field.bend_in_wind(obj,true)
			if str(obj.name).begins_with("Wildflowers"):
				weather_field.bend_in_wind(obj,false)
			if str(obj.name).begins_with("Wildflowers") or str(obj.name).begins_with("Ford"):
				obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				continue
			_landmarks.append(obj)
			if str(obj.name).begins_with("Sails"):
				_sails.append(obj)
		return
	# scattered scenery inside, kept away from the centre
	for i in range(34):
		var p := Vector3(rng.randf_range(-half + 4, half - 4), 0, rng.randf_range(-half + 4, half - 4))
		if p.length() < 9.0:
			continue
		var pick := rng.randf()
		if pick < 0.35:
			_place(trees[rng.randi() % trees.size()], p, rng.randf() * TAU, rng.randf_range(0.9, 1.4))
		elif pick < 0.7:
			_place("prop_rocks", p, rng.randf() * TAU, rng.randf_range(0.8, 1.6))
		else:
			_place("prop_bush", p, rng.randf() * TAU, rng.randf_range(0.8, 1.3))
	# torches on the same grid as the 2D arena
	var torch_lights := bool(GraphicsSettings.quality("torch_lights"))
	var torch_col := Color(main.biome_def.get("torch_color", Color(1.0, 0.5, 0.25)))
	var lim := int(main.arena_half_size) - 240
	for gx in range(-lim, lim + 1, 480):
		for gy in range(-lim, lim + 1, 480):
			if gx == 0 and gy == 0:
				continue
			var lamp := _place("prop_lamppost", to3(Vector2(gx, gy)), rng.randf() * TAU)
			if torch_lights:
				var light := OmniLight3D.new()
				light.position = Vector3(0, 2.6, 0)
				light.light_color = torch_col
				light.light_energy = 1.6
				light.omni_range = 7.0
				lamp.add_child(light)
				weather_field.add_lantern(light)

func _build_enemy_meshes() -> void:
	var shader := load("res://shaders/enemy_3d.gdshader") as Shader
	var half: float = float(main.arena_half_size) / PX
	_lord = LORDS.get(main.biome_def.id,"draculis")
	for model in ENEMY_MODELS.values() + [_lord]:
		if _multimesh.has(model):
			continue
		var scene := load("res://assets/models/bestiary/%s.glb" % model) as PackedScene
		var source := scene.instantiate()
		var mi := source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mi.mesh
		source.free()
		mm.instance_count = main.enemy_pool.size()
		mm.visible_instance_count = 0
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("aura",Color(AURAS[model]))
		mat.set_shader_parameter("swells",model=="exploder")
		mat.set_shader_parameter("power",float(SaveManager.data.settings.get("effect_opacity",1.0)))
		if model == "draculis":
			mat.set_shader_parameter("wing_deg", 19.0)
		if model == "hellhound":
			mat.set_shader_parameter("stride_deg", 40.0)
		mmi.material_override = mat
		mmi.custom_aabb = AABB(Vector3(-half - 10, -2, -half - 10), Vector3(half * 2 + 20, 12, half * 2 + 20))
		add_child(mmi)
		_multimesh[model] = mm
		_mm_buffers[model] = PackedFloat32Array()

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 48.0
	camera.far = 300.0
	add_child(camera)
	camera.make_current()
	_cam_target = to3(main.player.global_position, 1.0)
	_update_camera(1.0)

var weather_field := preload("res://scenes/game3d/WorldWeather.gd").new()

func _build_weather() -> void:
	add_child(weather_field)
	weather_field.setup(main.biome_def.id,float(main.arena_half_size)/PX)

# ------------------------------------------------------------- per frame ----

func _process(delta: float) -> void:
	if main == null or main.player == null:
		return
	for sail in _sails:
		sail.rotate_z(delta * 0.38)
	for obj in _landmarks:
		var offset := obj.global_position - _cam_target
		var depth := offset.dot(camera.global_basis.z)
		var behind := absf(offset.dot(camera.global_basis.x)) < 3.2 and depth > -0.5 and depth < 6.5
		obj.transparency = move_toward(obj.transparency, 0.84 if behind else 0.0, delta*4)
	weather_field.advance(to3(main.player.global_position),delta)
	_update_overlay()
	_update_heroes(delta)
	_update_enemies(delta)
	_prop_scan -= delta
	if _prop_scan <= 0.0:
		_prop_scan = 0.5
		_scan_interactables()
	_update_props(delta)
	_handle_camera_keys(delta)
	_update_camera(delta)

func _update_overlay() -> void:
	var center: Vector2 = main.player.global_position.round()
	_overlay.canvas_transform = Transform2D(0.0, Vector2(OVERLAY_PX, OVERLAY_PX) * 0.5 - center)
	_ground_mat.set_shader_parameter("overlay_center", center / PX)

func _update_heroes(delta: float) -> void:
	for p in main.get_all_players():
		if not is_instance_valid(p):
			continue
		var avatar: HeroAvatar3D = _heroes.get(p, null)
		if avatar == null:
			avatar = HeroAvatar3D.new()
			var cid := str(p.char_id)
			avatar.setup(cid if CharacterData.is_playable(cid) else CharacterData.DEFAULT_HERO, str(p.skin_id), p._gear_equipment)
			add_child(avatar)
			for mesh: MeshInstance3D in avatar.model.find_children("*", "MeshInstance3D", true, false):
				mesh.layers |= HERO_LIGHT_LAYER
			avatar.position = to3(p.global_position)
			_heroes[p] = avatar
			_hero_hp[p] = p.hp
			if p.has_signal("weapon_fired"):
				p.weapon_fired.connect(_on_weapon_fired.bind(p))
		# Render frames and network packets don't run at the physics tick rate.
		# Drive the gait with the simulated velocity to avoid alternating run/idle.
		var vel := to3(p.velocity)
		var pos := to3(p.global_position)
		avatar.position = pos if p.is_local else avatar.position.lerp(pos, 1.0 - exp(-24.0 * delta))
		var facing: Vector2 = p.facing_dir
		if facing.length_squared() > 0.01:
			avatar.face_towards(atan2(facing.x, facing.y), delta)
		var dashing: bool = p.dash_timer > 0.0
		if dashing and not _hero_dash.get(p, false):
			avatar.snap_facing(atan2(vel.x, vel.z))
			avatar.play_dash()
			spells.cast("dash",pos,vel.normalized())
		_hero_dash[p] = dashing
		if p.hp < float(_hero_hp[p]) - 0.5:
			avatar.play_hit()
		_hero_hp[p] = p.hp
		var downed: bool = p.is_downed or p.hp <= 0.0
		avatar.set_downed(downed)
		# The invulnerability timer stops while downed. Keep the hero visible for revival.
		avatar.visible = downed or dashing or p.invuln_timer <= 0.0 or int(p.invuln_timer * 24.0) % 2 != 0
		avatar.update_motion(vel, delta, false)

func _on_weapon_fired(weapon_id: String, aim: Vector2, p: Node) -> void:
	var avatar: HeroAvatar3D = _heroes.get(p, null)
	if avatar == null:
		return
	spells.cast(weapon_id,to3(p.global_position),to3(aim).normalized())
	# only the hero's own weapon plays the attack clip; auto weapons would loop it
	if weapon_id == p.primary_weapon:
		avatar.play_attack(atan2(aim.x, aim.y))

func _update_enemies(delta: float) -> void:
	for model in _mm_buffers.keys():
		_mm_buffers[model].clear()
	var pool: Array = main.enemy_pool
	for i in range(pool.size()):
		var e: Enemy = pool[i]
		if not e.active:
			_enemy_prev[i] = Vector2.INF
			continue
		var pos2: Vector2 = e.global_position
		var prev := _enemy_prev[i]
		if prev == Vector2.INF:
			prev = pos2
			var toward: Vector2 = main.player.global_position - pos2
			_enemy_yaw[i] = atan2(toward.x,toward.y)
			_enemy_phase[i] = fposmod(i*2.4,TAU)
			_cast_timer[i] = 0.0
			_last_phase[i] = 0
		var step := (pos2 - prev) / PX
		_enemy_prev[i] = pos2
		var dist := step.length()
		if dist > 0.0005:
			_enemy_yaw[i] = lerp_angle(_enemy_yaw[i], atan2(step.x, step.y), minf(1.0, delta * 10.0))
		var model: String = _lord if e.enemy_type == "endboss" else ENEMY_MODELS.get(e.enemy_type,"ghoul")
		if e.is_boss and e.boss_phase != _last_phase[i]:
			boss_burst(pos2,2.1 + .26*e.boss_phase,e.enemy_type=="miniboss")
			_last_phase[i] = e.boss_phase
		if e._atk_anim_timer > _cast_timer[i]:
			_attack_trail(model,pos2,_enemy_yaw[i])
		_cast_timer[i] = e._atk_anim_timer
		var bat := model == "bat"
		_enemy_phase[i] = fmod(_enemy_phase[i] + (delta * 9.0 if bat else dist * STRIDE_RATE * 2.2), TAU * 64.0)
		var phase := _enemy_phase[i]
		var s: float = ENEMY_SCALE.get(e.enemy_type, 0.95) * (1.28 if e.is_elite and not e.is_boss else 1.0)
		var attack := clampf(e._atk_anim_timer / maxf(0.01, e._atk_anim_dur), 0.0, 1.0)
		attack = sin(attack * PI)
		var height := 0.0
		if bat:
			height = 0.9 + sin(phase) * 0.15
		else:
			height = absf(sin(phase)) * 0.06 * s
		var basis := Basis(Vector3.UP, _enemy_yaw[i]) * Basis(Vector3.RIGHT, attack * 0.25) * Basis.from_scale(Vector3.ONE * s)
		var origin := to3(pos2, height)
		var look := 0.0
		if e.enemy_type == "endboss":
			look = 3.0 + e.boss_phase
		elif e.enemy_type == "miniboss":
			look = 3.0
		elif e.frost_timer > 0.0:
			look = 2.0
		elif e.is_elite:
			look = 1.0
		var buf: PackedFloat32Array = _mm_buffers[model]
		buf.append_array([
			basis.x.x, basis.y.x, basis.z.x, origin.x,
			basis.x.y, basis.y.y, basis.z.y, origin.y,
			basis.x.z, basis.y.z, basis.z.z, origin.z,
			phase, clampf(e._flash_timer * 3.0, 0.0, 1.0), attack, look,
		])
		_mm_buffers[model] = buf
	for model in _multimesh.keys():
		var mm: MultiMesh = _multimesh[model]
		var buf: PackedFloat32Array = _mm_buffers[model]
		var count := buf.size() / 16
		if count > 0:
			var full := buf.duplicate()
			full.resize(mm.instance_count * 16)
			mm.buffer = full
		mm.visible_instance_count = count

func _attack_trail(model: String, pos: Vector2, yaw: float) -> void:
	var tint := Color(AURAS[model])
	var at := to3(pos,.68)
	match model:
		"ghoul","knight":
			spells.spawn("Crescent",at,1.04,.21,tint,yaw-PI/2)
		"bat":
			spells.spawn("Impact",at+Vector3.UP*.54,.64,.19,tint)
		"mage":
			spells.spawn("Benediction",at,1.06,.36,tint)
		"hellhound":
			spells.spawn("Comet",at,1.85,.29,tint,yaw-PI/2)
		"exploder":
			spells.spawn("Venom",to3(pos,.09),.78,.41,tint)
		_:
			spells.spawn("Ascend",at,1.41,.4,tint)

func boss_burst(pos: Vector2, radius: float, commander: bool) -> void:
	var model := "commander" if commander else _lord
	spells.spawn("Burst_"+model,to3(pos,.08),radius,.68,Color(AURAS[model]))

# --------------------------------------------------- interactables (3D) ----

const PROP_MODELS := {
	"shrine": ["hero_monument", 0.55], "fountain": ["well", 0.75], "teleporter": ["portal_gate", 0.42],
	"urn": ["prop_barrels", 0.6], "chest": ["", 1.1],
}

func _scan_interactables() -> void:
	for child in main.get_children():
		if child is MapInteractable and not _props.has(child):
			var it := child as MapInteractable
			if not PROP_MODELS.has(it.kind):
				_props[it] = null   # traps stay flat spikes in the ground layer
				continue
			it.visibility_layer = LAYER_HIDDEN
			var entry: Array = PROP_MODELS[it.kind]
			var root := Node3D.new()
			root.position = to3(it.global_position)
			add_child(root)
			if it.kind == "chest":
				var chest := preload("res://scenes/game3d/TreasureArt.gd").new()
				root.add_child(chest)
				chest.coffer(it.tier)
				chest.beacon(.9+.42*it.tier,2.7,.04)
				chest.scale = Vector3.ONE*(.93+.055*it.tier)
			else:
				var model := HubModels.instance(str(entry[0]))
				model.scale = Vector3.ONE * float(entry[1])
				root.add_child(model)
			var light := OmniLight3D.new()
			light.position = Vector3(0, 1.6, 0)
			light.light_color = it._light.color if it._light else Color.WHITE
			light.light_energy = 1.4
			light.omni_range = 4.5
			root.add_child(light)
			var label := Label3D.new()
			label.name = "Prompt"
			label.position = Vector3(0, 2.6, 0)
			label.font_size = 30
			label.pixel_size = 0.008
			label.outline_size = 10
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.no_depth_test = true
			root.add_child(label)
			_props[it] = root

func _update_props(_delta: float) -> void:
	for it in _props.keys():
		var root: Node3D = _props[it]
		if not is_instance_valid(it):
			if root:
				root.queue_free()
			_props.erase(it)
			continue
		if root == null:
			continue
		root.visible = not it.used if it.kind == "chest" else it.visible
		var label := root.get_node("Prompt") as Label3D
		var lbl: Label = it._lbl
		label.visible = lbl != null and lbl.visible and lbl.text != ""
		if label.visible:
			label.text = lbl.text
			label.modulate = lbl.get_theme_color("font_color") if lbl.has_theme_color_override("font_color") else Color(1, 0.92, 0.8)
		root.position = to3(it.global_position)

# ---------------------------------------------------------------- camera ----

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rotating = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = maxf(8.0, _cam_dist - 1.2)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = minf(30.0, _cam_dist + 1.2)
	elif event is InputEventMouseMotion and _rotating:
		camera_yaw -= (event as InputEventMouseMotion).relative.x * 0.006

func _handle_camera_keys(delta: float) -> void:
	if Input.is_physical_key_pressed(KEY_R):
		camera_yaw += delta * 1.8
	if Input.is_physical_key_pressed(KEY_F):
		camera_yaw -= delta * 1.8

func _update_camera(delta: float) -> void:
	_cam_target = _cam_target.lerp(to3(main.player.global_position, 1.0), minf(1.0, delta * 8.0))
	var offset := Vector3(sin(camera_yaw) * cos(_cam_pitch), sin(_cam_pitch), cos(camera_yaw) * cos(_cam_pitch)) * _cam_dist
	camera.position = _cam_target + offset
	camera.look_at(_cam_target)
	if _shake > 0.0:
		camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake
		_shake = maxf(0.0, _shake - delta * 1.5)
	_sun.position = _cam_target
