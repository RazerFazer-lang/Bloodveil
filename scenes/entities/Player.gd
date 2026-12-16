class_name Player
extends CharacterBody2D
## Bloodveil Player (Singleplayer & 4-Player LAN Co-op):
## - 8 Characters + Skins, Meta-Upgrades, Tarot Cards, 6 Weapons + 6 Passives + Evolutions
## - Dash (i-frames), Sprint (Stamina), Auto-Aim toggle (Q), Team-Heal Aura & Tombstone Revive!

var peer_id: int = 1
signal weapon_fired(weapon_id: String, aim: Vector2)

# The start action is a one-shot, so remember its latest cue across LAN packets.
var primary_weapon := ""
var signature_sequence := 0
var signature_aim := Vector2.ZERO

var is_local: bool = true
var player_name: String = "Vampirjäger"
var char_id: String = CharacterData.DEFAULT_HERO
var skin_id: String = "default"

var max_hp: float = 120.0
var hp: float = 120.0
var armor: float = 2.0
var move_speed: float = 155.0
var sprint_mult: float = 1.48
var max_stamina: float = 100.0
var stamina: float = 100.0
var dash_speed: float = 520.0
var dash_duration: float = 0.17
var dash_cooldown: float = 1.45
var dash_timer: float = 0.0
var dash_cd_timer: float = 0.0
var dash_dir: Vector2 = Vector2.RIGHT
var invuln_timer: float = 0.0

var pickup_radius: float = 95.0
var crit_chance: float = 0.12
var crit_mult: float = 2.1
var blood_damage_mult: float = 1.0
var cooldown_mult: float = 1.0
var area_mult: float = 1.0
var lifesteal: float = 0.02
var luck: float = 0.0
var team_heal_per_sec: float = 0.0
var team_heal_radius: float = 220.0
var revive_speed_mult: float = 1.0
var damage_taken_mult: float = 1.0
var extra_projectiles: int = 0

var auto_aim: bool = true
var facing_dir: Vector2 = Vector2.RIGHT
var is_downed: bool = false
var revive_progress: float = 0.0

var level: int = 1
var xp: int = 0
var xp_to_next: int = 25
var rerolls: int = 3
var bans: int = 2

var weapons: Dictionary = {}
var passives: Dictionary = {}
var _weapon_timers: Dictionary = {}
var _orbit_angle: float = 0.0
var _orbital_sprites: Array[Sprite2D] = []
var _orbital_hit_cd: Dictionary = {}

# Combo & Bloodlust
var combo_count: int = 0
var combo_timer: float = 0.0
var bloodlust_meter: float = 0.0
var bloodlust_active: bool = false
var bloodlust_timer: float = 0.0

# Run stats for MVP Crown!
var stats_damage: int = 0
var stats_blood_damage: int = 0
var stats_kills: int = 0
var stats_revives: int = 0

var sprite: Sprite2D
var _signature_weapon_sprite: Sprite2D
var light: PointLight2D
var _name_lbl: Label
var _hp_mini_bg: ColorRect
var _hp_mini_fill: ColorRect
var _revive_ring: Sprite2D
var _bob_time: float = 0.0
var _atk_anim_timer: float = 0.0
var _flash_timer: float = 0.0
var _sync_timer: float = 0.0
var _heal_tick: float = 0.0
var _main: Node
var _gear_equipment: Dictionary = {}
var _gear_aura_sprites: Array[Sprite2D] = []
var _gear_aura_specs: Array[Dictionary] = []
var _healing_glow: Sprite2D
var _healing_ring: Line2D

func _ready() -> void:
	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 13.0
	col.shape = shape
	add_child(col)

	_revive_ring = Sprite2D.new()
	_revive_ring.texture = SpriteFactory.tex_light_radial
	_revive_ring.modulate = Color(0.25, 0.95, 0.55, 0.65)
	_revive_ring.scale = Vector2(0.55, 0.55)
	_revive_ring.z_index = 4
	_revive_ring.visible = false
	add_child(_revive_ring)

	var shad := Sprite2D.new()
	shad.texture = SpriteFactory.tex_shadow_oval
	shad.position = Vector2(0, 26)
	shad.scale = Vector2(1.05, 0.95)
	shad.z_index = 4
	add_child(shad)

	sprite = Sprite2D.new()
	sprite.texture = SpriteFactory.sheet_hero
	sprite.hframes = 6
	sprite.vframes = 2
	sprite.frame = 0
	sprite.scale = Vector2(0.80, 0.80)
	sprite.z_index = 10
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/hit_flash.gdshader")
	mat.set_shader_parameter("flash_amount", 0.0)
	sprite.material = mat
	add_child(sprite)
	_signature_weapon_sprite = Sprite2D.new()
	_signature_weapon_sprite.name = "SignatureWeapon"
	_signature_weapon_sprite.texture = SpriteFactory.tex_moon_bow
	_signature_weapon_sprite.position = Vector2(22, 7)
	_signature_weapon_sprite.scale = Vector2(0.14, 0.14)
	_signature_weapon_sprite.z_index = 9
	_signature_weapon_sprite.visible = false
	add_child(_signature_weapon_sprite)

	light = PointLight2D.new()
	light.texture = SpriteFactory.tex_light_radial
	light.texture_scale = 2.6
	light.color = Color(1.0, 0.72, 0.62)
	light.energy = 1.15
	add_child(light)

	# Co-op Nameplate & Mini-HP bar above head
	_name_lbl = Label.new()
	_name_lbl.position = Vector2(-50, -44)
	_name_lbl.custom_minimum_size = Vector2(100, 18)
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.add_theme_font_size_override("font_size", 11)
	_name_lbl.add_theme_constant_override("outline_size", 3)
	_name_lbl.z_index = 20
	add_child(_name_lbl)

	_hp_mini_bg = ColorRect.new()
	_hp_mini_bg.position = Vector2(-20, -28)
	_hp_mini_bg.size = Vector2(40, 4)
	_hp_mini_bg.color = Color(0.1, 0.02, 0.04, 0.85)
	_hp_mini_bg.z_index = 20
	add_child(_hp_mini_bg)

	_hp_mini_fill = ColorRect.new()
	_hp_mini_fill.size = Vector2(40, 4)
	_hp_mini_fill.color = Color(0.25, 0.95, 0.45)
	_hp_mini_bg.add_child(_hp_mini_fill)

func setup(main_ref: Node, p_peer_id: int = 1, p_is_local: bool = true, p_info: Dictionary = {}) -> void:
	_main = main_ref
	peer_id = p_peer_id
	is_local = p_is_local
	player_name = str(p_info.get("name", SaveManager.data.player_name))
	char_id = str(p_info.get("character", SaveManager.data.selected_character))
	skin_id = str(p_info.get("skin", SaveManager.data.selected_skin))

	var equipment_info: Variant = p_info.get("equipment", null)
	_gear_equipment = equipment_info.duplicate(true) if equipment_info is Dictionary else SaveManager.get_equipped_items(char_id)

	_apply_character_and_meta()
	_apply_gear_aura()
	_apply_healing_aura()
	_name_lbl.text = player_name
	_name_lbl.visible = NetworkManager.is_multiplayer_active
	_hp_mini_bg.visible = NetworkManager.is_multiplayer_active
	_rebuild_orbitals()

	if is_local:
		GameEvents.enemy_killed.connect(_on_enemy_killed)
		GameEvents.damage_dealt.connect(_on_damage_dealt_track)

func _apply_character_and_meta() -> void:
	var cdef := CharacterData.get_char(char_id)
	weapons = WeaponData.get_all_weapons()
	for wid in weapons.keys():
		_weapon_timers[wid] = 0.2
	primary_weapon = WeaponData.primary(char_id, _gear_equipment)
	_signature_weapon_sprite.visible = primary_weapon == "moonbow"
	if weapons.has(primary_weapon):
		weapons[primary_weapon].level = 1

	max_hp = float(cdef.get("hp", 120.0)) + float(SaveManager.get_meta_level("meta_hp")) * 15.0
	move_speed = float(cdef.get("speed", 155.0)) + float(SaveManager.get_meta_level("meta_speed")) * 10.0
	armor = float(cdef.get("armor", 2.0)) + float(SaveManager.get_meta_level("meta_armor"))
	blood_damage_mult = float(cdef.get("blood_mult", 1.0)) + float(SaveManager.get_meta_level("meta_blood")) * 0.08
	crit_chance = float(cdef.get("crit", 0.12)) + float(SaveManager.get_meta_level("meta_crit")) * 0.03
	cooldown_mult = float(cdef.get("cd", 1.0)) * maxf(0.55, 1.0 - float(SaveManager.get_meta_level("meta_haste")) * 0.04)
	area_mult = float(cdef.get("area", 1.0))
	lifesteal = float(cdef.get("lifesteal", 0.02))
	team_heal_per_sec = float(cdef.get("team_heal", 0.0))
	for item in _gear_equipment.values():
		var bonuses: Dictionary = item.get("bonuses", {})
		max_hp += float(bonuses.get("max_hp", 0.0))
		armor += float(bonuses.get("armor", 0.0))
		move_speed *= 1.0 + float(bonuses.get("move_speed_pct", 0.0))
		pickup_radius += float(bonuses.get("pickup_radius", 0.0))
		luck += float(bonuses.get("luck", 0.0))
		cooldown_mult = maxf(0.32, cooldown_mult - float(bonuses.get("cooldown_reduction", 0.0)))
		area_mult += float(bonuses.get("area_mult", 0.0))
		lifesteal += float(bonuses.get("lifesteal", 0.0))
		extra_projectiles += int(bonuses.get("extra_projectiles", 0))
		var item_aura: Variant = item.get("aura_color", null)
		var item_aura_style := str(item.get("aura_style", ""))
		var item_aura_color := Color.TRANSPARENT
		if item_aura is Color:
			item_aura_color = item_aura
		elif item_aura is Array and item_aura.size() >= 3:
			item_aura_color = Color(float(item_aura[0]), float(item_aura[1]), float(item_aura[2]), float(item_aura[3]) if item_aura.size() > 3 else 1.0)
		if not item_aura_style.is_empty() or item_aura_color.a > 0.0:
			_gear_aura_specs.append({"style": item_aura_style, "color": item_aura_color})
	rerolls = 3 + SaveManager.get_meta_level("meta_reroll")
	bans = 2 + SaveManager.get_meta_level("meta_reroll")

	# Tarot card modifier
	var tarot: String = str(NetworkManager.run_config.get("tarot", "none"))
	match tarot:
		"blood_chalice":
			blood_damage_mult += 0.40
			max_hp *= 0.80
		"twin_moons":
			extra_projectiles += 1
		"glass_executioner":
			crit_chance += 0.30
			damage_taken_mult = 1.50

	hp = max_hp
	sprite.modulate = CharacterData.get_skin_tint(skin_id) * Color(cdef.get("color", Color.WHITE)).lerp(Color.WHITE, 0.55)

func _apply_gear_aura() -> void:
	for i in range(_gear_aura_specs.size()):
		var aura_spec: Dictionary = _gear_aura_specs[i]
		var color: Color = aura_spec.get("color", Color.WHITE)
		var aura := Sprite2D.new()
		aura.texture = SpriteFactory.get_gear_aura(str(aura_spec.get("style", ""))) if not str(aura_spec.get("style", "")).is_empty() else null
		if not aura.texture:
			aura.texture = SpriteFactory.tex_light_radial
			aura.modulate = Color(color.r, color.g, color.b, 0.26)
			aura.scale = Vector2(0.52, 0.52)
		else:
			aura.modulate = Color(1.0, 1.0, 1.0, 0.68)
			aura.scale = Vector2(0.42 + i * 0.055, 0.42 + i * 0.055)
		aura.z_index = 3 + i
		add_child(aura)
		_gear_aura_sprites.append(aura)

func _apply_healing_aura() -> void:
	if team_heal_per_sec <= 0.0:
		if is_instance_valid(_healing_glow):
			_healing_glow.visible = false
		if is_instance_valid(_healing_ring):
			_healing_ring.visible = false
		return
	if not is_instance_valid(_healing_glow):
		_healing_glow = Sprite2D.new()
		_healing_glow.texture = SpriteFactory.tex_light_radial
		_healing_glow.modulate = Color(0.25, 0.95, 0.62, 0.1)
		_healing_glow.z_index = 1
		add_child(_healing_glow)
	if not is_instance_valid(_healing_ring):
		_healing_ring = Line2D.new()
		_healing_ring.width = 2.0
		_healing_ring.default_color = Color(0.48, 1.0, 0.75, 0.42)
		_healing_ring.z_index = 2
		add_child(_healing_ring)
	var points := PackedVector2Array()
	for i in range(65):
		var angle := TAU * float(i) / 64.0
		points.append(Vector2(cos(angle), sin(angle)) * team_heal_radius)
	_healing_ring.points = points
	_healing_glow.scale = Vector2.ONE * (team_heal_radius / 128.0)
	_healing_glow.visible = true
	_healing_ring.visible = true

func _physics_process(delta: float) -> void:
	_signature_weapon_sprite.flip_h = facing_dir.x < 0.0
	for i in range(_gear_aura_sprites.size()):
		var aura: Sprite2D = _gear_aura_sprites[i]
		if is_instance_valid(aura):
			aura.rotation += delta * (0.18 if i % 2 == 0 else -0.13)
	if is_instance_valid(_healing_glow) and _healing_glow.visible:
		var pulse_scale := team_heal_radius / 128.0 * (1.0 + sin(Time.get_ticks_msec() * 0.0016) * 0.025)
		_healing_glow.scale = Vector2.ONE * pulse_scale
		_healing_glow.rotation += delta * 0.035
		_healing_ring.rotation += delta * -0.04
	_update_visual_bars()
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta * 6.0)
		var mat := sprite.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter("flash_amount", _flash_timer)

	if is_downed:
		_revive_ring.visible = true
		_revive_ring.rotation += delta * 1.5
		sprite.modulate.a = 0.35
		_check_revive_by_teammates(delta)
		if is_local:
			_sync_local_state(delta)
		return
	else:
		_revive_ring.visible = false

	if not is_local:
		return

	if Input.is_action_just_pressed("toggle_auto_aim"):
		auto_aim = not auto_aim

	_update_timers(delta)
	_handle_movement(delta)
	_update_weapons(delta)
	_update_orbitals(delta)
	_update_combo(delta)
	_update_team_heal(delta)
	_sync_local_state(delta)

func _sync_local_state(delta: float) -> void:
	if NetworkManager.is_multiplayer_active and _main and _main.has_method("send_player_state"):
		_sync_timer -= delta
		if _sync_timer <= 0.0:
			_sync_timer = 0.05
			_main.send_player_state(peer_id, global_position, hp, max_hp, is_downed, sprite.flip_h, sprite.frame)

func _update_visual_bars() -> void:
	_hp_mini_fill.size.x = 40.0 * clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	_hp_mini_fill.color = Color(0.95, 0.2, 0.25) if is_downed else Color(0.25, 0.95, 0.45)

func _check_revive_by_teammates(delta: float) -> void:
	if not _main or not _main.has_method("get_all_players"):
		return
	var reviver: Player = null
	for p in _main.get_all_players():
		if p != self and not p.is_downed and p.global_position.distance_to(global_position) < 75.0:
			reviver = p
			break
	if reviver:
		var speed_mult := (2.0 if reviver.char_id == "crimson_cleric" else 1.0) * reviver.revive_speed_mult
		revive_progress += delta * 0.4 * speed_mult
		_revive_ring.scale = Vector2.ONE * (0.55 + revive_progress * 0.35)
		if revive_progress >= 1.0:
			is_downed = false
			revive_progress = 0.0
			hp = max_hp * 0.55
			invuln_timer = 2.0
			sprite.modulate.a = 1.0
			reviver.stats_revives += 1
			AudioSynth.play_level_up()
			GameEvents.teammate_revived.emit(peer_id, reviver.peer_id)
	else:
		revive_progress = maxf(0.0, revive_progress - delta * 0.25)

func _update_team_heal(delta: float) -> void:
	if team_heal_per_sec <= 0.0 or not _main or not _main.has_method("get_all_players"):
		return
	_heal_tick -= delta
	if _heal_tick <= 0.0:
		_heal_tick = 1.0
		for p in _main.get_all_players():
			if not p.is_downed and p.global_position.distance_to(global_position) < team_heal_radius:
				p.restore_health(team_heal_per_sec)

func restore_health(amount: float) -> void:
	if amount <= 0.0 or is_downed or hp >= max_hp:
		return
	var old_hp := hp
	hp = minf(max_hp, hp + amount)
	if hp <= old_hp:
		return
	var shimmer := Sprite2D.new()
	shimmer.texture = SpriteFactory.tex_light_radial
	shimmer.position = Vector2(0, -8)
	shimmer.scale = Vector2(0.28, 0.28)
	shimmer.modulate = Color(0.3, 1.0, 0.66, 0.34)
	shimmer.z_index = 13
	add_child(shimmer)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(shimmer, "scale", Vector2(0.72, 0.72), 0.3)
	tw.tween_property(shimmer, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(shimmer.queue_free)

func _update_timers(delta: float) -> void:
	if dash_cd_timer > 0.0:
		dash_cd_timer = maxf(0.0, dash_cd_timer - delta)
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
		sprite.modulate.a = 0.55 if int(invuln_timer * 24.0) % 2 == 0 else 1.0
	else:
		sprite.modulate.a = 1.0

func _handle_movement(delta: float) -> void:
	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var view = _main.get("view3d") if _main else null
	if view:
		input_vec = view.input_to_world(input_vec)
	if input_vec.length_squared() > 0.01:
		facing_dir = input_vec.normalized()
		if absf(facing_dir.x) > 0.1:
			sprite.flip_h = facing_dir.x < 0.0

	if Input.is_action_just_pressed("dash") and dash_cd_timer <= 0.0 and dash_timer <= 0.0:
		dash_timer = dash_duration
		dash_cd_timer = maxf(0.50, dash_cooldown * cooldown_mult)
		invuln_timer = maxf(invuln_timer, dash_duration + 0.08)
		dash_dir = facing_dir if input_vec.length_squared() > 0.01 else (_mouse_world() - global_position).normalized()
		AudioSynth.play_dash()
		GameEvents.screen_shake_requested.emit(3.5, 0.08)

	if dash_timer > 0.0:
		dash_timer -= delta
		velocity = dash_dir * dash_speed
		sprite.scale = Vector2(0.92, 0.68)
		sprite.frame = 8
		if int(dash_timer * 60.0) % 2 == 0 and get_parent():
			var ghost := Sprite2D.new()
			ghost.texture = SpriteFactory.sheet_hero
			ghost.hframes = 6
			ghost.vframes = 2
			ghost.frame = sprite.frame
			ghost.global_position = global_position
			ghost.scale = Vector2(0.80, 0.80)
			ghost.flip_h = sprite.flip_h
			ghost.modulate = Color(1.0, 0.15, 0.28, 0.5)
			ghost.z_index = 9
			get_parent().add_child(ghost)
			var tw := ghost.create_tween()
			tw.tween_property(ghost, "modulate:a", 0.0, 0.22)
			tw.tween_callback(ghost.queue_free)
	else:
		var sprinting := Input.is_action_pressed("sprint") and input_vec.length_squared() > 0.01 and stamina > 4.0
		var speed := move_speed * (1.28 if bloodlust_active else 1.0)
		if sprinting:
			speed *= sprint_mult
			stamina = maxf(0.0, stamina - 34.0 * delta)
		else:
			stamina = minf(max_stamina, stamina + 22.0 * delta)
		velocity = input_vec * speed

		sprite.scale = sprite.scale.lerp(Vector2(0.80, 0.80), delta * 14.0)
		sprite.rotation = 0.0
		if _atk_anim_timer > 0.0:
			_atk_anim_timer = maxf(0.0, _atk_anim_timer - delta)
			var t_atk := clampf(1.0 - (_atk_anim_timer / 0.34), 0.0, 0.999)
			sprite.frame = 6 + clampi(int(t_atk * 6.0), 0, 5)
		elif input_vec.length_squared() > 0.01:
			_bob_time += delta * (15.0 if sprinting else 11.0)
			sprite.frame = int(_bob_time) % 6
		else:
			sprite.frame = 0

	move_and_slide()
	var bound: float = float(_main.arena_half_size) if (_main and "arena_half_size" in _main) else 1540.0
	global_position.x = clampf(global_position.x, -bound, bound)
	global_position.y = clampf(global_position.y, -bound, bound)

## The mouse on the ground, in 2D world pixels (through the 3D camera in the 3D arena).
func _mouse_world() -> Vector2:
	var view = _main.get("view3d") if _main else null
	if view:
		return view.mouse_ground_px()
	return get_global_mouse_position()

func _get_aim_direction() -> Vector2:
	if not auto_aim:
		var m := _mouse_world() - global_position
		return m.normalized() if m.length_squared() > 1.0 else facing_dir
	if _main and _main.has_method("get_nearest_enemy"):
		var target: Node2D = _main.get_nearest_enemy(global_position, 640.0)
		if target:
			return (target.global_position - global_position).normalized()
	return facing_dir

func _update_weapons(delta: float) -> void:
	var haste := cooldown_mult * (0.72 if bloodlust_active else 1.0)
	var combo_dmg := get_combo_damage_mult()
	for wid in weapons.keys():
		var w: Dictionary = weapons[wid]
		if int(w.level) <= 0 or str(w.category) == "orbital":
			continue
		_weapon_timers[wid] = float(_weapon_timers.get(wid, 0.1)) - delta
		if float(_weapon_timers[wid]) <= 0.0:
			var cd := maxf(0.12, float(w.cooldown) * haste * (0.65 if bool(w.evolved) else 1.0))
			_weapon_timers[wid] = cd
			_fire_weapon(w, combo_dmg)

func _fire_weapon(w: Dictionary, combo_dmg: float) -> void:
	if not _main:
		return
	var aim := _get_aim_direction()
	var total_dmg := float(w.damage) * combo_dmg * (1.35 if bloodlust_active else 1.0) * (1.65 if bool(w.evolved) else 1.0)
	var total_area := float(w.area) * area_mult * (1.35 if bool(w.evolved) else 1.0)
	var cnt := int(w.count) + extra_projectiles + (2 if bool(w.evolved) else 0)
	var elem: String = str(w.element)
	var bleed: int = int(w.bleed_stacks) + (2 if bool(w.evolved) and elem == "blood" else 0)
	var c_chance: float = crit_chance + float(w.crit_bonus)
	AudioSynth.play_weapon(str(w.id))
	if w.id == primary_weapon:
		signature_sequence += 1
		signature_aim = aim
	weapon_fired.emit(str(w.id), aim)

	match str(w.id):
		"crimson_scythe", "knight_sword":
			_atk_anim_timer = 0.34
			for i in range(cnt):
				var ang_off := (TAU / float(maxi(1, cnt))) * i if bool(w.evolved) else (PI * float(i % 2))
				var dir := aim.rotated(ang_off)
				_main.spawn_projectile("slash", global_position + dir * (48.0 * total_area), dir, total_dmg, total_area, 999, bleed, c_chance, elem, peer_id)
		"blood_daggers", "frost_crossbow", "moonbow", "plague_flask", "bone_minions":
			var spread := 0.15
			var start_ang := -spread * float(cnt - 1) * 0.5
			var pierce := int(w.get("pierce", 1)) + (3 if bool(w.evolved) else 0)
			for i in range(cnt):
				var dir := aim.rotated(start_ang + spread * i)
				_main.spawn_projectile(str(w.id), global_position, dir, total_dmg, total_area, pierce, bleed, c_chance, elem, peer_id)
		"hellfire_nova":
			_main.trigger_zone_attack(global_position, 145.0 * total_area, total_dmg, "fire", c_chance, peer_id, Color(1.0, 0.42, 0.12))
			if bool(w.evolved):
				_main.trigger_zone_attack(global_position, 210.0 * total_area, total_dmg * 0.7, "fire", c_chance, peer_id, Color(1.0, 0.2, 0.1))
		"lightning_storm":
			var targets: Array = _main.get_enemies_in_radius(global_position, 520.0)
			targets.shuffle()
			for i in range(mini(cnt, targets.size())):
				var t: Node2D = targets[i]
				_main.trigger_zone_attack(t.global_position, 72.0 * total_area, total_dmg, "lightning", c_chance, peer_id, Color(1.0, 0.92, 0.35))
		"seraphic_bell":
			var radius := 185.0 * total_area * (1.45 if bool(w.evolved) else 1.0)
			var healing := float(w.get("heal", 12.0)) * (1.0 + 0.12 * float(maxi(0, cnt - 1))) * (1.55 if bool(w.evolved) else 1.0)
			_main.trigger_healing_pulse(global_position, radius, healing, total_dmg, peer_id)

func _rebuild_orbitals() -> void:
	for s in _orbital_sprites:
		if is_instance_valid(s):
			s.queue_free()
	_orbital_sprites.clear()
	if not weapons.has("soul_orbitals"):
		return
	var w: Dictionary = weapons["soul_orbitals"]
	if int(w.level) <= 0:
		return
	var total := int(w.count) + (4 if bool(w.evolved) else 0)
	for i in range(total):
		var s := Sprite2D.new()
		s.texture = SpriteFactory.vfx_soul_blade
		s.hframes = 6
		s.vframes = 1
		s.scale = Vector2(0.50, 0.50)
		s.z_index = 12
		s.modulate = Color(1.6, 0.35, 1.8) if bool(w.evolved) else Color(1.3, 1.1, 1.5)
		add_child(s)
		_orbital_sprites.append(s)

func _update_orbitals(delta: float) -> void:
	if not weapons.has("soul_orbitals"):
		return
	var w: Dictionary = weapons["soul_orbitals"]
	if int(w.level) <= 0 or _orbital_sprites.is_empty():
		return
	var spd := float(w.orbit_speed) * (1.65 if bool(w.evolved) else 1.0) * (1.45 if bloodlust_active else 1.0)
	_orbit_angle += delta * spd
	var rad: float = float(w.orbit_radius) * area_mult * (1.2 if bool(w.evolved) else 1.0)
	var dmg: float = float(w.damage) * get_combo_damage_mult() * (1.3 if bloodlust_active else 1.0) * (1.6 if bool(w.evolved) else 1.0)

	for k in _orbital_hit_cd.keys():
		_orbital_hit_cd[k] = float(_orbital_hit_cd[k]) - delta
		if float(_orbital_hit_cd[k]) <= 0.0:
			_orbital_hit_cd.erase(k)

	for i in range(_orbital_sprites.size()):
		var ang := _orbit_angle + (TAU / float(_orbital_sprites.size())) * i
		var local_pos := Vector2(cos(ang), sin(ang)) * rad
		_orbital_sprites[i].position = local_pos
		_orbital_sprites[i].rotation = ang + PI * 0.5
		_orbital_sprites[i].frame = int(absf(_orbit_angle) * 4.5 + i) % 6
		if _main:
			var world_pos := global_position + local_pos
			for e in _main.get_enemies_in_radius(world_pos, 26.0 * area_mult):
				var eid: int = e.get_instance_id()
				if not _orbital_hit_cd.has(eid):
					_orbital_hit_cd[eid] = 0.24
					AudioSynth.play_weapon("soul_orbitals")
					if _main.get("view3d"):
						_main.view3d.effects.burst(world_pos, "soul_orbitals")
						_main.view3d.spells.spawn("Impact",ArenaView3D.to3(world_pos,.55),.84,.23,Color("c187ff"))
					var is_crit: bool = randf() < (crit_chance + float(w.crit_bonus))
					var final_dmg: float = dmg * (crit_mult if is_crit else 1.0)
					e.take_damage(final_dmg, (e.global_position - global_position).normalized(), "curse", is_crit, int(w.bleed_stacks), blood_damage_mult, peer_id)
					heal_from_lifesteal(final_dmg)

func _update_combo(delta: float) -> void:
	if combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_count = 0
			_emit_combo()
	if bloodlust_active:
		bloodlust_timer -= delta
		bloodlust_meter = clampf(bloodlust_timer / 8.0, 0.0, 1.0)
		if bloodlust_timer <= 0.0:
			bloodlust_active = false
			bloodlust_meter = 0.0
			AudioSynth.set_music_mode("wave")
		_emit_combo()

func _on_enemy_killed(_pos: Vector2, is_elite: bool, _is_boss: bool, _overkill: float, _xp_val: int, attacker_id: int) -> void:
	if attacker_id == peer_id:
		stats_kills += 1
	combo_count += 1
	combo_timer = 4.4
	if not bloodlust_active:
		bloodlust_meter = minf(1.0, bloodlust_meter + (0.14 if is_elite else 0.024))
		if bloodlust_meter >= 1.0:
			bloodlust_active = true
			bloodlust_timer = 8.0
			AudioSynth.play_blood_explosion()
			AudioSynth.play_announcer_stinger()
			AudioSynth.set_music_mode("bloodlust")
			GameEvents.screen_shake_requested.emit(10.0, 0.25)
			GameEvents.announcer_callout.emit("BLOODLUST OVERDRIVE!", Color(1.0, 0.15, 0.28))
	if combo_count == 75:
		AudioSynth.play_announcer_stinger()
		GameEvents.announcer_callout.emit("S-RANK!", Color(1.0, 0.82, 0.2))
	elif combo_count == 150:
		AudioSynth.play_announcer_stinger()
		GameEvents.announcer_callout.emit("SS-RANK UNSTOPPABLE!", Color(1.0, 0.25, 0.95))
	if combo_count > 0 and combo_count % 100 == 0 and _main:
		GameEvents.blood_explosion_triggered.emit(global_position, 260.0 * area_mult, 85.0 * blood_damage_mult, peer_id)
		GameEvents.wave_announced.emit("%d KILLS – BLUTWELLE!" % combo_count, "Kombo-Finisher ausgelöst!")
	_emit_combo()

func _on_damage_dealt_track(_pos: Vector2, amount: int, dtype: String, _crit: bool, _ok: bool, attacker_id: int) -> void:
	if attacker_id == peer_id:
		stats_damage += amount
		if dtype == "blood" or dtype == "bleed":
			stats_blood_damage += amount

func get_combo_rank() -> String:
	if combo_count >= 120: return "SS"
	if combo_count >= 75: return "S"
	if combo_count >= 45: return "A"
	if combo_count >= 25: return "B"
	if combo_count >= 10: return "C"
	if combo_count >= 3: return "D"
	return "-"

func get_combo_damage_mult() -> float:
	return 1.0 + minf(float(combo_count) * 0.006, 0.75)

func _emit_combo() -> void:
	GameEvents.combo_updated.emit(combo_count, get_combo_rank(), bloodlust_meter, bloodlust_active)

func take_damage(amount: float) -> void:
	if not is_local or invuln_timer > 0.0 or is_downed:
		return
	var sanctuary_reduction := 0.0
	if _main and _main.has_method("get_all_players"):
		for healer in _main.get_all_players():
			var sanctuary_level := int(healer.passives.get("sanctuary", 0))
			if healer.char_id == "crimson_cleric" and sanctuary_level > 0 and global_position.distance_to(healer.global_position) <= healer.team_heal_radius:
				sanctuary_reduction = maxf(sanctuary_reduction, minf(0.32, 0.055 * sanctuary_level))
	var reduced := maxf(1.0, amount * damage_taken_mult * (1.0 - sanctuary_reduction) - armor)
	hp = maxf(0.0, hp - reduced)
	invuln_timer = 0.45
	_flash_timer = 1.0
	var mat := sprite.material as ShaderMaterial
	if mat:
		mat.set_shader_parameter("flash_color", Color(1.0, 0.1, 0.15))
		mat.set_shader_parameter("flash_amount", 1.0)
	GameEvents.screen_shake_requested.emit(7.0, 0.15)
	AudioSynth.play_hit(false)
	if hp <= 0.0:
		if NetworkManager.is_multiplayer_active and NetworkManager.players.size() > 1:
			is_downed = true
			GameEvents.teammate_downed.emit(peer_id, player_name)
			if _main and _main.has_method("check_team_wipe"):
				_main.check_team_wipe()
		else:
			if _main and "elapsed_time" in _main and float(_main.elapsed_time) < 30.0:
				AchievementManager.unlock("secret_fast_death")
			GameEvents.player_died.emit()

func heal_from_lifesteal(damage_dealt: float) -> void:
	if lifesteal > 0.0 and hp < max_hp and not is_downed:
		hp = minf(max_hp, hp + damage_dealt * lifesteal)

func evolve_weapon(wid: String) -> String:
	if not weapons.has(wid) or not WeaponData.EVOLUTIONS.has(wid):
		return ""
	var evo: Dictionary = WeaponData.EVOLUTIONS[wid]
	weapons[wid].evolved = true
	weapons[wid].name = str(evo.evo_name)
	weapons[wid].level = 8
	if str(weapons[wid].category) == "orbital":
		_rebuild_orbitals()
	if not (wid in SaveManager.data.discovered_evolutions):
		SaveManager.data.discovered_evolutions.append(wid)
		SaveManager.save_current()
	AchievementManager.unlock("evo_1")
	if SaveManager.data.discovered_evolutions.size() >= 3:
		AchievementManager.unlock("evo_3")
	if SaveManager.data.discovered_evolutions.size() >= 6:
		AchievementManager.unlock("evo_6")
	return str(evo.evo_name)

func apply_upgrade(choice: Dictionary) -> void:
	if str(choice.type) == "weapon":
		var w: Dictionary = weapons[choice.weapon_id]
		var mult: float = float(choice.mult)
		if int(w.level) == 0:
			w.level = 1
		else:
			w.level = int(w.level) + 1
			w.damage = float(w.damage) * (1.0 + 0.22 * mult)
			if float(w.cooldown) > 0.0:
				w.cooldown = float(w.cooldown) * maxf(0.75, 1.0 - 0.07 * mult)
			w.area = float(w.area) + 0.08 * mult
			if w.has("heal"):
				w.heal = float(w.heal) * (1.0 + 0.18 * mult)
			if int(w.level) % 2 == 0:
				w.count = int(w.count) + 1
			if w.has("pierce") and int(w.level) % 3 == 0:
				w.pierce = int(w.pierce) + 1
		if str(w.category) == "orbital":
			_rebuild_orbitals()
	elif str(choice.type) == "passive":
		var pid: String = str(choice.passive_id)
		var mult: float = float(choice.mult)
		passives[pid] = int(passives.get(pid, 0)) + 1
		match pid:
			"blood_heart":
				blood_damage_mult += 0.20 * mult
				lifesteal += 0.025 * mult
			"shadow_boots":
				move_speed += 22.0 * mult
				dash_cooldown = maxf(0.55, dash_cooldown - 0.1)
			"soul_lantern":
				area_mult += 0.18 * mult
				pickup_radius += 28.0 * mult
				_rebuild_orbitals()
			"frost_rune":
				cooldown_mult = maxf(0.32, cooldown_mult - 0.09 * mult)
			"pyro_tome":
				crit_chance = minf(0.95, crit_chance + 0.10 * mult)
				crit_mult += 0.18 * mult
			"storm_amulet":
				max_hp += 25.0 * mult
				hp = minf(max_hp, hp + 30.0 * mult)
				luck += 0.12 * mult
			"thorn_quiver":
				if weapons.has("moonbow"):
					weapons.moonbow.damage = float(weapons.moonbow.damage) * (1.0 + 0.15 * mult)
					weapons.moonbow.pierce = int(weapons.moonbow.pierce) + 1
			"healing_aura":
				team_heal_per_sec += 0.8 * mult
				team_heal_radius += 28.0 * mult
				if weapons.has("seraphic_bell"):
					weapons.seraphic_bell.heal = float(weapons.seraphic_bell.get("heal", 12.0)) * (1.0 + 0.12 * mult)
				_apply_healing_aura()
			"sanctuary":
				team_heal_radius += 22.0 * mult
				damage_taken_mult = maxf(0.58, damage_taken_mult - 0.055 * mult)
				_apply_healing_aura()
			"soul_conduit":
				revive_speed_mult += 0.25 * mult
				team_heal_per_sec += 0.35 * mult
				_apply_healing_aura()
