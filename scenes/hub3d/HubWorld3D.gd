class_name HubWorld3D
extends Node3D
## The fortress village in real 3D: models exported from Blender
## (blender/export_hub_glb.py), sun with shadows, lamp lights, fire and smoke,
## a day-night cycle and the interaction points ("stations").
##
## The layout reuses HubVillage's 2D tables. 2D pixels convert to metres with
## x / 64 and y / 41.14, which keeps the proportions of the 2D art. Blender
## local (x, y, z) maps to Godot (x, z, -y); buildings face +Z (south).

const PX_PER_M := 64.0
const DEPTH_PX_PER_M := 41.14
const DAY_LENGTH_S := 480.0
const STATION_RANGE := 2.6

signal day_phase_changed(phase_name: String)

var stations: Array[Dictionary] = []   # {id, title, pos: Vector3}
var spawn_point := Vector3.ZERO
var training_dummy_pos := Vector3.ZERO
var rune_center := Vector3.ZERO
var bounds := AABB()

var _sun: DirectionalLight3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _lights: Array[Dictionary] = []      # {light, energy}
var _flames: Array[OmniLight3D] = []
var _npcs: Array[Node3D] = []
var _day_time := 0.258
var night_weight := 0.0
var _phase := ""
var _signs: Array[Label3D] = []
var _time := 0.0

static func to_world(px: Vector2) -> Vector3:
	return Vector3(px.x / PX_PER_M, 0.0, px.y / DEPTH_PX_PER_M)

static func local_to_world(origin: Vector3, x: float, y: float, z: float) -> Vector3:
	return origin + Vector3(x, z, -y)

func build() -> void:
	var r := HubVillage.WORLD_RECT
	var p0 := to_world(r.position)
	var p1 := to_world(r.end)
	bounds = AABB(p0, p1 - p0 + Vector3(0, 12, 0))
	spawn_point = Vector3(0, 0, 10.4)
	training_dummy_pos = to_world(Vector2(-600, 860))
	_build_environment()
	_build_ground()
	_build_walls()
	add_child(preload("res://assets/models/Grauwacht.glb").instantiate())
	for side in [-1, 1]:
		for z in [6.4, -9.6]:
			_add_fire(Vector3(side * 3.48, 1.44, z), .86)
			_post(Vector3(side * 3.48, 0, z), .49)
		for z in [4.8, -11.8, -25.5]:
			_post(Vector3(side * 4.45, 0, z), .16)
		for tree in [Vector2(8.6,4), Vector2(10,-12), Vector2(13,15), Vector2(16,-3), Vector2(22,-18)]:
			_post(Vector3(side * tree.x, 0, tree.y), .36)
	for entry in HubVillage.BUILDINGS:
		var origin := to_world(entry.pos)
		if entry.asset == "well":
			origin.x = 4.8
		place(str(entry.asset), origin)
		if entry.has("station"):
			var door: Array = HubVillage.ASSET_INFO[entry.asset].get("door", [0.0, -1.0])
			var door_pos := local_to_world(origin, door[0], door[1], 0.0)
			stations.append({"id": str(entry.station), "title": str(entry.title), "pos": door_pos})
			_label(str(entry.title).get_slice("  ·",0), door_pos + Vector3(0, 2.6, 0), 31, GothicTheme.COL_GOLD)
		if str(entry.asset) == "portal_gate":
			_build_portal(origin)
		if str(entry.asset) == "campfire":
			_add_fire(origin + Vector3(0, 0.25, 0), 1.0)
	for npc in HubVillage.NPCS:
		var pos := to_world(npc.pos)
		var model := place(str(npc.asset), pos)
		model.rotation.y = randf_range(-0.4, 0.4)
		_npcs.append(model)
		_label(str(npc.name), pos + Vector3(0, 2.15, 0), 30, Color(0.95, 0.9, 0.78))
	for prop in HubVillage.PROPS:
		var model := place(str(prop[0]), to_world(Vector2(prop[1], prop[2])))
		if str(prop[0]) in ["prop_tree", "prop_pine", "prop_bush", "prop_rocks"]:
			model.rotation.y = fposmod(float(prop[1]) * 0.37 + float(prop[2]) * 0.11, TAU)
	_build_world_entrances()
	_build_training_dummy()
	_build_effects()
	set_day_time(_day_time)

# ------------------------------------------------------------ placement ----

func _post(pos: Vector3, radius: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = 2.0
	shape.shape = cylinder
	body.position = pos + Vector3.UP
	body.add_child(shape)
	add_child(body)

func place(asset: String, origin: Vector3) -> Node3D:
	var model: Node3D
	if asset == "chest":
		var vault := preload("res://scenes/game3d/TreasureArt.gd").new()
		vault.coffer(EquipmentData.Rarity.LEGENDARY)
		vault.scale = Vector3.ONE*.84
		model = vault
	elif asset == "hero_monument":
		model = _memorial()
	else:
		model = HubModels.instance(asset)
	model.position = origin
	add_child(model)
	var info: Dictionary = HubVillage.ASSET_INFO.get(asset, {})
	var colliders: Array = info.get("colliders", [])
	if not colliders.is_empty():
		var body := StaticBody3D.new()
		body.position = origin
		add_child(body)
		var tall := asset.begins_with("prop_") == false and not asset.begins_with("npc_")
		var height := 5.0 if tall else 2.0
		for c in colliders:
			var shape := CollisionShape3D.new()
			if c[0] is String:
				var cyl := CylinderShape3D.new()
				cyl.radius = float(c[3])
				cyl.height = height
				shape.shape = cyl
				shape.position = Vector3(float(c[1]), height * 0.5, -float(c[2]))
			else:
				var box := BoxShape3D.new()
				box.size = Vector3(float(c[2]), height, float(c[3]))
				shape.shape = box
				shape.position = Vector3(float(c[0]) + float(c[2]) * 0.5, height * 0.5, -(float(c[1]) + float(c[3]) * 0.5))
			body.add_child(shape)
	for l in info.get("lights", []):
		_add_light(local_to_world(origin, l[0], l[1], l[2]), l[3], float(l[4]), float(l[5]) * 3.2)
	return model

func _memorial() -> Node3D:
	var base := Node3D.new()
	var statue := HeroAvatar3D.new()
	statue.setup("blood_knight")
	statue.snap_facing(-.78)
	statue.position.y = 1.4
	statue.scale = Vector3.ONE * 1.36
	base.add_child(statue)
	if statue.anim:
		statue.anim.advance(0)
		statue.anim.pause()
	var bronze := StandardMaterial3D.new()
	bronze.albedo_color = Color("c4945e")
	bronze.metallic = .64
	bronze.roughness = .39
	for part in statue.find_children("*","MeshInstance3D",true,false):
		part.material_override = bronze
	return base

func _add_light(pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	if not bool(GraphicsSettings.quality("torch_lights")):
		return null
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.omni_range = light_range
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	add_child(light)
	_lights.append({"light": light, "energy": energy * 1.6})
	return light

func _label(text: String, pos: Vector3, size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = size
	label.pixel_size = 0.005
	_signs.append(label)
	label.modulate = color
	label.outline_size = 10
	label.outline_modulate = Color(0.05, 0.03, 0.02, 0.95)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = false
	label.fixed_size = false
	add_child(label)
	return label

# ---------------------------------------------------------- environment ----

func _build_environment() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_curve = 0.12
	_sky_mat.ground_bottom_color = Color(0.18, 0.2, 0.14)
	_sky_mat.ground_horizon_color = Color(0.55, 0.6, 0.62)
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.85
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.05
	var high := bool(GraphicsSettings.quality("glow"))
	_env.ssao_enabled = high
	_env.ssao_radius = 1.2
	_env.ssao_intensity = 1.6
	_env.glow_enabled = high
	_env.glow_intensity = 0.55
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.1
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.62, 0.68, 0.78)
	_env.fog_density = 0.005
	_env.fog_sun_scatter = .34
	_env.fog_sky_affect = 0.25
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 1.16
	_env.adjustment_contrast = 1.14
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.shadow_blur = 1.5
	_sun.directional_shadow_max_distance = 70.0
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	add_child(_sun)

func _build_ground() -> void:
	var village := HubVillage.new()
	village._build_ground_mask()
	var mask := village._mask
	village.free()
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(bounds.size.x + 80.0, bounds.size.z + 80.0)
	ground.mesh = plane
	ground.position = Vector3(bounds.get_center().x, 0.0, bounds.get_center().z)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/hub_ground_3d.gdshader")
	mat.set_shader_parameter("layout_mask", ImageTexture.create_from_image(mask))
	mat.set_shader_parameter("mask_origin", HubVillage.WORLD_RECT.position)
	mat.set_shader_parameter("mask_size", HubVillage.WORLD_RECT.size)
	ground.material_override = mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	# invisible fence around the village so nobody walks off the map
	for side in [[Vector3(bounds.get_center().x, 2, bounds.end.z + 0.5), Vector3(bounds.size.x, 4, 1)],
			[Vector3(bounds.position.x - 0.5, 2, bounds.get_center().z), Vector3(1, 4, bounds.size.z)],
			[Vector3(bounds.end.x + 0.5, 2, bounds.get_center().z), Vector3(1, 4, bounds.size.z)]]:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = side[1]
		shape.shape = box
		body.position = side[0]
		body.add_child(shape)
		add_child(body)

func _build_walls() -> void:
	var north := to_world(Vector2(0, -1180)).z
	var x := bounds.position.x + 2.0
	while x < bounds.end.x:
		if absf(x) > 6.0:
			place("wall_segment", Vector3(x, 0, north))
		x += 4.0
	for tx in [-1720.0, -900.0, 900.0, 1720.0]:
		place("wall_tower", Vector3(tx / PX_PER_M, 0, north - 0.05))
	var z := north + 2.0
	while z < bounds.end.z - 1.0:
		place("wall_side", Vector3(bounds.position.x + 0.5, 0, z))
		place("wall_side", Vector3(bounds.end.x - 0.5, 0, z))
		z += 4.0
	var fx := bounds.position.x + 3.0
	while fx < bounds.end.x - 2.0:
		place("prop_fence", Vector3(fx, 0, bounds.end.z - 1.0))
		fx += 3.2

func _build_portal(gate: Vector3) -> void:
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(3.1, 4.15)
	quad.mesh = mesh
	quad.position = gate + Vector3(0, 2.075, 0.25)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/portal_vortex_3d.gdshader")
	quad.material_override = mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(quad)
	rune_center = gate + Vector3(0, 0.02, 2.4)

## One waystone per world in front of the gate (Q46): walk up and press E.
func _build_world_entrances() -> void:
	var ids: Array = BiomeData.BIOMES.keys()
	for i in range(ids.size()):
		var biome_id := str(ids[i])
		var t := 0.5 if ids.size() == 1 else float(i) / float(ids.size() - 1)
		var pos := to_world(Vector2(lerpf(-560.0, 560.0, t), -880.0 + absf(t - 0.5) * 80.0))
		if absf(pos.x - 360.0 / PX_PER_M) < 1.4:
			pos.z += 2.6
		var unlocked: bool = SaveManager.data.unlocked_biomes.has(biome_id)
		var biome: Dictionary = BiomeData.BIOMES[biome_id]
		var glow_col := Color(biome.get("torch_color", Color(0.7, 0.5, 1.0)))
		var stone := MeshInstance3D.new()
		var pillar := CylinderMesh.new()
		pillar.top_radius = 0.22
		pillar.bottom_radius = 0.38
		pillar.height = 1.7
		pillar.radial_segments = 5
		stone.mesh = pillar
		stone.position = pos + Vector3(0, 0.85, 0)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(0.42, 0.41, 0.4) if unlocked else Color(0.25, 0.25, 0.27)
		sm.roughness = 0.9
		stone.material_override = sm
		add_child(stone)
		var crystal := MeshInstance3D.new()
		var gem := PrismMesh.new()
		gem.size = Vector3(0.32, 0.5, 0.32)
		crystal.mesh = gem
		crystal.position = pos + Vector3(0, 1.98, 0)
		var cm := StandardMaterial3D.new()
		cm.albedo_color = glow_col
		cm.emission_enabled = unlocked
		cm.emission = glow_col
		cm.emission_energy_multiplier = 3.0
		crystal.material_override = cm
		add_child(crystal)
		var name_text := str(biome.get("name", biome_id))
		stations.append({"id": "world:" + biome_id, "title": "Weg nach " + name_text + ("" if unlocked else "  (gesperrt)"), "pos": pos + Vector3(0, 0, 0.6)})
		_label(name_text, pos + Vector3(0, 2.6, 0), 26, glow_col.lerp(Color.WHITE, 0.4) if unlocked else Color(0.6, 0.6, 0.6))
		if unlocked:
			_add_light(pos + Vector3(0, 2.1, 0), glow_col, 0.8, 4.0)

func _build_training_dummy() -> void:
	var root := Node3D.new()
	root.name = "TrainingDummy"
	root.position = training_dummy_pos
	add_child(root)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.24, 0.13)
	var straw := StandardMaterial3D.new()
	straw.albedo_color = Color(0.74, 0.6, 0.3)
	var target := StandardMaterial3D.new()
	target.albedo_color = Color(0.7, 0.1, 0.08)
	var parts := [
		[CylinderMesh.new(), wood, Vector3(0, 0.8, 0), Vector3(0.09, 1.6, 0.09), Vector3.ZERO],
		[CapsuleMesh.new(), straw, Vector3(0, 1.35, 0), Vector3(0.32, 0.9, 0.32), Vector3.ZERO],
		[CylinderMesh.new(), wood, Vector3(0, 1.55, 0), Vector3(0.06, 1.4, 0.06), Vector3(0, 0, PI / 2)],
		[SphereMesh.new(), straw, Vector3(0, 2.0, 0), Vector3(0.22, 0.44, 0.22), Vector3.ZERO],
		[CylinderMesh.new(), target, Vector3(0, 1.4, 0.3), Vector3(0.22, 0.04, 0.22), Vector3(PI / 2, 0, 0)],
	]
	for part in parts:
		var mi := MeshInstance3D.new()
		var m: PrimitiveMesh = part[0]
		if m is CylinderMesh:
			m.top_radius = part[3].x
			m.bottom_radius = part[3].x
			m.height = part[3].y
		elif m is CapsuleMesh:
			m.radius = part[3].x
			m.height = part[3].y
		elif m is SphereMesh:
			m.radius = part[3].x
			m.height = part[3].y
		mi.mesh = m
		mi.material_override = part[1]
		mi.position = part[2]
		mi.rotation = part[4]
		root.add_child(mi)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.4
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	body.add_child(shape)
	root.add_child(body)

func get_training_dummy() -> Node3D:
	return get_node("TrainingDummy")

# -------------------------------------------------------------- effects ----

func _build_effects() -> void:
	var smithy: Vector3 = to_world(HubVillage.BUILDINGS[2].pos)
	var tavern: Vector3 = to_world(HubVillage.BUILDINGS[5].pos)
	var hall: Vector3 = to_world(HubVillage.BUILDINGS[6].pos)
	_add_fire(local_to_world(smithy, -2.9, 0.15, 1.05), 0.45)
	for bx in [-3.6, 3.6]:
		_add_fire(local_to_world(hall, bx, -2.6, 1.3), 0.4)
	_add_smoke(local_to_world(smithy, -1.4, 1.5, 6.0))
	_add_smoke(local_to_world(tavern, -2.6, 1.6, 7.5))

func _particle_material(color: Color, additive: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = SpriteFactory.tex_light_radial
	mat.albedo_color = color
	return mat

func _add_fire(pos: Vector3, size: float) -> void:
	var flames := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.5 * size
	quad.material = _particle_material(Color(1, 1, 1), true)
	flames.mesh = quad
	flames.amount = GraphicsSettings.particle_amount(int(36 * size) + 8)
	flames.lifetime = 0.75
	flames.position = pos
	flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = 0.22 * size
	flames.direction = Vector3.UP
	flames.spread = 12.0
	flames.gravity = Vector3(0, 1.5, 0)
	flames.initial_velocity_min = 0.6 * size + 0.3
	flames.initial_velocity_max = 1.4 * size + 0.4
	flames.scale_amount_min = 0.6
	flames.scale_amount_max = 1.2
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	ramp.colors = PackedColorArray([Color(1.0, 0.9, 0.5, 1.0), Color(1.0, 0.42, 0.06, 0.85), Color(0.5, 0.08, 0.02, 0.0)])
	flames.color_ramp = ramp
	add_child(flames)
	var sparks := CPUParticles3D.new()
	var spark_quad := QuadMesh.new()
	spark_quad.size = Vector2.ONE * 0.06
	spark_quad.material = _particle_material(Color(1.0, 0.7, 0.3), true)
	sparks.mesh = spark_quad
	sparks.amount = GraphicsSettings.particle_amount(int(10 * size) + 2)
	sparks.lifetime = 1.8
	sparks.position = pos
	sparks.direction = Vector3.UP
	sparks.spread = 25.0
	sparks.gravity = Vector3(0.2, 0.8, 0)
	sparks.initial_velocity_min = 1.0
	sparks.initial_velocity_max = 2.4
	add_child(sparks)
	var light := _add_light(pos + Vector3(0, 0.4, 0), Color(1.0, 0.55, 0.2), 1.6 * size + 0.6, 5.0 + size * 6.0)
	if light:
		light.shadow_enabled = size >= 1.0 and bool(GraphicsSettings.quality("glow"))
		_flames.append(light)

func _add_smoke(pos: Vector3) -> void:
	var smoke := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.8
	quad.material = _particle_material(Color(0.8, 0.78, 0.76), false)
	smoke.mesh = quad
	smoke.amount = GraphicsSettings.particle_amount(16)
	smoke.lifetime = 6.0
	smoke.preprocess = 6.0
	smoke.position = pos
	smoke.direction = Vector3(0.2, 1.0, 0)
	smoke.spread = 10.0
	smoke.gravity = Vector3(0.25, 0.15, 0)
	smoke.initial_velocity_min = 0.6
	smoke.initial_velocity_max = 0.9
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 2.2))
	smoke.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.7, 0.68, 0.66, 0.4), Color(0.85, 0.85, 0.85, 0.0)])
	smoke.color_ramp = ramp
	add_child(smoke)

# ------------------------------------------------------------ day/night ----

func set_day_time(t: float) -> void:
	_day_time = fposmod(t, 1.0)
	# 0 = midnight, 0.25 = dawn, 0.5 = noon, 0.75 = dusk
	var sun_h := sin((_day_time - 0.25) * TAU)          # -1..1
	var night := clampf(-sun_h * 2.5 + 0.25, 0.0, 1.0)
	night_weight = night
	var dusk := clampf(1.0 - absf(sun_h) * 3.0, 0.0, 1.0)
	# sun travels east to west; at night the same light becomes a cold moon
	var elevation := maxf(absf(sun_h), 0.18) * 62.0 + 8.0
	_sun.rotation_degrees = Vector3(-elevation, -35.0 + (_day_time - 0.5) * 140.0, 0.0)
	var day_col := Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.62, 0.4), dusk)
	_sun.light_color = day_col.lerp(Color(0.55, 0.62, 0.9), night)
	_sun.light_energy = lerpf(1.35, 0.22, night)
	_sky_mat.sky_top_color = Color(0.32, 0.5, 0.78).lerp(Color(0.55, 0.42, 0.55), dusk * 0.6).lerp(Color(0.02, 0.03, 0.08), night)
	_sky_mat.sky_horizon_color = Color(0.68, 0.74, 0.82).lerp(Color(0.95, 0.6, 0.42), dusk).lerp(Color(0.06, 0.08, 0.16), night)
	_sky_mat.ground_horizon_color = _sky_mat.sky_horizon_color
	_env.ambient_light_energy = lerpf(0.85, 0.35, night)
	_env.fog_light_color = Color("9faccc").lerp(Color("ffb77a"), dusk * .72).lerp(Color("354577"),night)
	for entry in _lights:
		var light: OmniLight3D = entry.light
		if is_instance_valid(light):
			light.light_energy = float(entry.energy) * (0.3 + 1.0 * night + 0.3 * dusk)
	var phase := "Nacht" if night > 0.6 else ("Dämmerung" if dusk > 0.5 or night > 0.2 else "Tag")
	if phase != _phase:
		_phase = phase
		day_phase_changed.emit(phase)

func update_signs(hero: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for sign in _signs:
		var distance := Vector2(sign.position.x - hero.x, sign.position.z - hero.z).length()
		if distance >= 8.5 or camera.is_position_behind(sign.global_position):
			sign.visible = false
			continue
		var screen_x := camera.unproject_position(sign.global_position).x / get_viewport().get_visible_rect().size.x
		sign.visible = screen_x > .15 and screen_x < .85
		if sign.visible:
			sign.modulate.a = 1.0 - smoothstep(5.5, 8.5, distance)

func get_day_phase() -> String:
	return _phase

func _process(delta: float) -> void:
	_time += delta
	set_day_time(_day_time + delta / DAY_LENGTH_S)
	for i in range(_flames.size()):
		var light := _flames[i]
		if is_instance_valid(light):
			light.light_energy *= 0.9 + sin(_time * 11.0 + i * 2.3) * 0.07 + sin(_time * 23.0 + i) * 0.05
	for i in range(_npcs.size()):
		_npcs[i].scale = Vector3(1.0, 1.0 + sin(_time * 2.2 + i * 1.3) * 0.012, 1.0)
