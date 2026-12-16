extends Node2D
## Bloodveil Main Arena (Full Phases 1-4!)
## - 5 Biomes, 4-Player LAN Co-op (Host-Authoritative + Team-XP + Synced Level-Up + Tombstone Revive)
## - 5 Enemy Archetypes, Mini-Bosses, Multi-Phase End Boss with AoE Warning Zones
## - Slot-Machine Boss Chests, Blood Shrines, Traps, Teleporters, Endless Mode & Run Seeds!

const MAX_ENEMIES := 400
const MAX_PROJECTILES := 180
const MAX_PICKUPS := 260
const MAX_DAMAGE_NUMS := 90

var player: Player
var remote_players: Dictionary = {} # peer_id -> Player
var camera: Camera2D
## The 3D arena view (scenes/game3d/ArenaView3D.gd); null in the classic 2D view.
var view3d: ArenaView3D
var use_3d := true
var blood_layer: BloodLayer
var hud: GothicHUD
var level_up_ui: LevelUpUI
var boss_chest_ui: BossChestUI

var enemy_pool: Array[Enemy] = []
var projectile_pool: Array[Projectile] = []
var pickup_pool: Array[Pickup] = []
var dmg_num_pool: Array[DamageNumber] = []
var _proj_idx := 0
var _pickup_idx := 0
var _dmg_idx := 0

var arena_half_size: float = 1540.0
var biome_def: Dictionary = {}
var diff_def: Dictionary = {}
var mode_id: String = "standard"
var endless_active: bool = false
var endboss_spawned: bool = false

var elapsed_time: float = 0.0
var total_kills: int = 0
var run_gold: int = 0
var max_combo: int = 0
var active_enemy_count: int = 0
var _spawn_timer: float = 0.0
var _elite_timer: float = 38.0
var _miniboss_timer: float = 150.0
var _wave_idx: int = 0

var _shake_strength: float = 0.0
var _shake_timer: float = 0.0
var _torches: Array[PointLight2D] = []
var _explosion_depth: int = 0
var _enemy_sync_timer: float = 0.0
var _weather_flash: ColorRect
var _weather_flash_timer: float = 0.0
var _weather_flash_tween: Tween
var _ending_run_in_progress: bool = false
var _end_run_timer: float = 0.0
var _pending_run_victory: bool = false

func _ready() -> void:
	var cfg := NetworkManager.run_config
	var seed_v := int(cfg.get("seed_val", 0))
	if seed_v != 0:
		seed(seed_v)
	biome_def = BiomeData.get_biome(str(cfg.get("biome", "cursed_graveyard")))
	diff_def = BiomeData.get_difficulty(str(cfg.get("difficulty", "normal")))
	mode_id = str(cfg.get("mode", "standard"))
	SaveManager.begin_run_loot()
	arena_half_size = 760.0 if mode_id == "arena" else 1540.0
	if mode_id == "boss_rush":
		_miniboss_timer = 35.0
	if mode_id == "endless":
		endless_active = true

	use_3d = bool(SaveManager.data.settings.get("arena_3d", true))
	SaveManager.data.stats.total_runs = int(SaveManager.data.stats.total_runs) + 1
	AudioSynth.set_music_biome(str(cfg.get("biome", "cursed_graveyard")))
	AudioSynth.set_ambience_mode(str(cfg.get("biome", "cursed_graveyard")))
	AudioSynth.set_music_mode("wave")

	_setup_environment_and_arena()
	_setup_pools()
	_spawn_players()
	_spawn_map_interactables()
	if use_3d:
		view3d = ArenaView3D.new()
		add_child(view3d)
		view3d.setup(self)

	hud = GothicHUD.new()
	add_child(hud)
	hud.setup(player, self)

	level_up_ui = LevelUpUI.new()
	add_child(level_up_ui)
	level_up_ui.setup(player, self)

	boss_chest_ui = BossChestUI.new()
	add_child(boss_chest_ui)
	boss_chest_ui.setup(player)

	GameEvents.damage_dealt.connect(_on_damage_dealt)
	GameEvents.enemy_killed.connect(_on_enemy_killed)
	GameEvents.blood_explosion_triggered.connect(_on_blood_explosion)
	GameEvents.elemental_reaction_triggered.connect(_on_elemental_reaction)
	GameEvents.screen_shake_requested.connect(_on_screen_shake)
	GameEvents.hit_stop_requested.connect(_on_hit_stop)
	GameEvents.xp_gained.connect(_on_team_xp_gained)
	GameEvents.gold_gained.connect(func(g): run_gold += g)
	GameEvents.boss_defeated.connect(_on_boss_defeated)
	GameEvents.player_died.connect(func(): _begin_run_end(false))
	GameEvents.combo_updated.connect(func(c, _r, _b, _a): max_combo = maxi(max_combo, c))

	GameEvents.wave_announced.emit("WELLE 1 – " + str(biome_def.name).to_upper(), "Seed #%d | %s" % [seed_v, str(diff_def.name)])

func _setup_environment_and_arena() -> void:
	if use_3d:
		# ArenaView3D builds sky, ground, lights and scenery; the 2D world only
		# keeps what lies flat on the floor (blood, pickups, effects).
		blood_layer = BloodLayer.new()
		blood_layer.gore_scale = float(SaveManager.data.settings.get("gore_scale", 1.0))
		add_child(blood_layer)
		_add_biome_weather()
		return
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = bool(GraphicsSettings.quality("glow"))
	env.glow_intensity = 0.65
	env.glow_strength = 0.95
	env.glow_bloom = 0.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var cm := CanvasModulate.new()
	cm.color = Color(biome_def.ambient)
	add_child(cm)
	_add_biome_weather()

	var sz := int(arena_half_size * 2.0) + 200
	var floor_sprite := Sprite2D.new()
	var is_forest := str(biome_def.get("id", "")) == "verdant_forest"
	floor_sprite.texture = SpriteFactory.tex_forest_tile if is_forest else SpriteFactory.tex_ground_tile
	floor_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	floor_sprite.region_enabled = true
	floor_sprite.region_rect = Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
	floor_sprite.modulate = Color(biome_def.floor_tint) if not is_forest else Color(0.92, 1.05, 0.88)
	floor_sprite.z_index = 0
	add_child(floor_sprite)

	blood_layer = BloodLayer.new()
	blood_layer.gore_scale = float(SaveManager.data.settings.get("gore_scale", 1.0))
	add_child(blood_layer)

	var torch_lights := bool(GraphicsSettings.quality("torch_lights"))
	var step := 480
	var lim := int(arena_half_size) - 240
	for gx in range(-lim, lim + 1, step):
		for gy in range(-lim, lim + 1, step):
			if gx == 0 and gy == 0:
				continue
			var t := Sprite2D.new()
			t.texture = SpriteFactory.tex_torch
			t.scale = Vector2(0.52, 0.52)
			t.global_position = Vector2(gx, gy)
			t.z_index = 7
			add_child(t)
			if not torch_lights:
				continue
			var pl := PointLight2D.new()
			pl.texture = SpriteFactory.tex_light_radial
			pl.texture_scale = 2.2
			pl.color = Color(biome_def.torch_color)
			pl.energy = 1.25
			t.add_child(pl)
			_torches.append(pl)

func _add_biome_weather() -> void:
	var weather_layer := CanvasLayer.new()
	weather_layer.layer = 3
	add_child(weather_layer)
	if use_3d:
		_add_lightning_flash(weather_layer)
		return
	var fog := ColorRect.new()
	fog.set_anchors_preset(Control.PRESET_FULL_RECT)
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fog_material := ShaderMaterial.new()
	fog_material.shader = load("res://shaders/biome_fog.gdshader")
	var fog_color := Color(biome_def.get("weather_color", Color(0.18, 0.06, 0.14)))
	fog_color.a = float(biome_def.get("weather_alpha", 0.14))
	fog_material.set_shader_parameter("fog_color", fog_color)
	fog_material.set_shader_parameter("speed", float(biome_def.get("weather_speed", 0.03)))
	fog.material = fog_material
	weather_layer.add_child(fog)
	_add_lightning_flash(weather_layer)

func _add_lightning_flash(weather_layer: CanvasLayer) -> void:
	var particle_settings: Dictionary = biome_def.get("particle_settings", {})
	if bool(particle_settings.get("lightning", false)):
		_weather_flash = ColorRect.new()
		_weather_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		_weather_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_weather_flash.color = Color(0.73, 0.82, 1.0, 1.0)
		_weather_flash.modulate.a = 0.0
		weather_layer.add_child(_weather_flash)
		_weather_flash_timer = randf_range(7.0, 14.0)

func _make_rain_streak_texture() -> Texture2D:
	var image := Image.create(3, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		var vertical_fade := smoothstep(0.0, 5.0, float(y)) * (1.0 - smoothstep(24.0, 31.0, float(y)))
		for x in range(3):
			var side_fade := 1.0 - float(absi(x - 1)) * 0.42
			image.set_pixel(x, y, Color(0.8, 0.9, 1.0, vertical_fade * side_fade))
	return ImageTexture.create_from_image(image)

func _spawn_players() -> void:
	var local_id := NetworkManager.get_local_id()
	if NetworkManager.players.is_empty():
		NetworkManager.start_solo()

	var idx := 0
	for pid in NetworkManager.players.keys():
		var p_id := int(pid)
		var info: Dictionary = NetworkManager.players[pid]
		var p := Player.new()
		p.global_position = Vector2((idx - 1) * 45.0, 0.0) if NetworkManager.players.size() > 1 else Vector2.ZERO
		add_child(p)
		p.setup(self, p_id, p_id == local_id, info)
		if p_id == local_id:
			player = p
		else:
			remote_players[p_id] = p
		idx += 1

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	player.add_child(camera)

	if use_3d:
		return   # ArenaView3D has its own 3D weather
	var weather_settings: Dictionary = biome_def.get("particle_settings", {})
	var is_rain: bool = bool(weather_settings.get("rain", false))
	var weather_particles := CPUParticles2D.new()
	var biome_particle_texture: Texture2D = SpriteFactory.get_biome_particle(str(biome_def.get("particle_texture", "")))
	weather_particles.texture = _make_rain_streak_texture() if is_rain and biome_particle_texture == SpriteFactory.tex_particle_dot else biome_particle_texture
	weather_particles.amount = GraphicsSettings.particle_amount(int(weather_settings.get("amount", 65)))
	weather_particles.lifetime = float(weather_settings.get("lifetime", 5.5))
	weather_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	weather_particles.emission_rect_extents = Vector2(720, 420)
	weather_particles.direction = weather_settings.get("direction", Vector2(-0.35, 1.0))
	weather_particles.spread = float(weather_settings.get("spread", 20.0))
	weather_particles.gravity = weather_settings.get("gravity", Vector2(-12, 18))
	weather_particles.initial_velocity_min = float(weather_settings.get("velocity_min", 18.0))
	weather_particles.initial_velocity_max = float(weather_settings.get("velocity_max", 42.0))
	weather_particles.scale_amount_min = float(weather_settings.get("scale_min", 0.15))
	weather_particles.scale_amount_max = float(weather_settings.get("scale_max", 0.42))
	weather_particles.lifetime_randomness = 0.32
	weather_particles.angle_min = -180.0
	weather_particles.angle_max = 180.0
	weather_particles.angular_velocity_min = -22.0 if not is_rain else -8.0
	weather_particles.angular_velocity_max = 22.0 if not is_rain else 8.0
	weather_particles.damping_min = 1.0 if is_rain else 3.0
	weather_particles.damping_max = 4.0 if is_rain else 9.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.72, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.65), Color(1, 1, 1, 0)])
	weather_particles.color_ramp = fade
	weather_particles.particle_flag_align_y = is_rain
	weather_particles.color = Color(biome_def.ash_color)
	weather_particles.z_index = 25
	camera.add_child(weather_particles)

func _spawn_map_interactables() -> void:
	var r := arena_half_size * 0.65
	# 3 Blood Shrines, 2 Healing Fountains, 2 Teleporters, 6 Spike Traps, 10 Destructible Urns
	for i in range(3):
		_add_interactable("shrine", Vector2(randf_range(-r, r), randf_range(-r, r)))
	for i in range(2):
		_add_interactable("fountain", Vector2(randf_range(-r, r), randf_range(-r, r)))
	var tp_a := Vector2(-r * 0.8, -r * 0.6)
	var tp_b := Vector2(r * 0.8, r * 0.6)
	_add_interactable("teleporter", tp_a, tp_b)
	_add_interactable("teleporter", tp_b, tp_a)
	for i in range(6):
		_add_interactable("trap", Vector2(randf_range(-r, r), randf_range(-r, r)))
	for i in range(10):
		_add_interactable("urn", Vector2(randf_range(-r, r), randf_range(-r, r)))

	if use_3d:
		return   # ArenaView3D places 3D scenery
	# Biome-specific Blender landmarks replace the same scenery in every world.
	var scenery_options: Array = SpriteFactory.get_biome_landmarks(str(biome_def.id))
	for i in range(24):
		var gpos := Vector2(randf_range(-arena_half_size + 120, arena_half_size - 120), randf_range(-arena_half_size + 120, arena_half_size - 120))
		if gpos.length() < 180.0:
			continue
		var signature_landmark := (i % 2 == 0)
		var tex: Texture2D = scenery_options[0] if signature_landmark else scenery_options[1]
		var prop_scale := randf_range(0.23, 0.3) if signature_landmark else randf_range(0.42, 0.52)
		var shadow := Sprite2D.new()
		shadow.texture = SpriteFactory.tex_shadow_oval
		shadow.scale = Vector2(1.65, 0.7) if signature_landmark else Vector2(1.0, 0.48)
		shadow.modulate = Color(0.015, 0.008, 0.025, 0.42)
		shadow.global_position = gpos + Vector2(0, 15)
		shadow.z_index = 4
		add_child(shadow)
		var prop := Sprite2D.new()
		prop.texture = tex
		prop.scale = Vector2.ONE * prop_scale
		prop.rotation = randf_range(-0.08, 0.08)
		prop.global_position = gpos
		prop.modulate = Color(1.0, 1.0, 1.0, randf_range(0.88, 1.0))
		prop.z_index = 5
		add_child(prop)

func _add_interactable(kind: String, pos: Vector2, tp: Vector2 = Vector2.ZERO) -> void:
	var obj := MapInteractable.new()
	add_child(obj)
	obj.setup(self, kind, pos, tp)

func _setup_pools() -> void:
	for i in range(MAX_ENEMIES):
		var e := Enemy.new()
		add_child(e)
		enemy_pool.append(e)
	for i in range(MAX_PROJECTILES):
		var p := Projectile.new()
		add_child(p)
		projectile_pool.append(p)
	for i in range(MAX_PICKUPS):
		var pk := Pickup.new()
		add_child(pk)
		pickup_pool.append(pk)
	for i in range(MAX_DAMAGE_NUMS):
		var dn := DamageNumber.new()
		add_child(dn)
		dmg_num_pool.append(dn)

func get_all_players() -> Array[Player]:
	var arr: Array[Player] = [player]
	for p in remote_players.values():
		arr.append(p)
	return arr

func send_player_state(pid: int, pos: Vector2, cur_hp: float, m_hp: float, downed: bool, flip_h: bool, anim_frame: int = 0) -> void:
	if not NetworkManager.is_multiplayer_active:
		return
	# Only send the extra animation cues to peers that advertise support.
	for peer_id in remote_players:
		if not NetworkManager.players.has(peer_id):
			continue
		if NetworkManager.players[peer_id].get("hero_motion", false):
			_rpc_sync_player.rpc_id(peer_id, pid, pos, cur_hp, m_hp, downed, flip_h, anim_frame,
				player.velocity, player.facing_dir, player.dash_timer, player.signature_sequence, player.signature_aim)
		else:
			_rpc_sync_player.rpc_id(peer_id, pid, pos, cur_hp, m_hp, downed, flip_h, anim_frame)

@rpc("any_peer", "unreliable")
func _rpc_sync_player(pid: int, pos: Vector2, cur_hp: float, m_hp: float, downed: bool,
		flip_h: bool, anim_frame: int = 0, motion: Vector2 = Vector2.ZERO,
		facing: Vector2 = Vector2.ZERO, dash_time: float = 0.0, action_id: int = 0,
		action_aim: Vector2 = Vector2.ZERO) -> void:
	if pid == multiplayer.get_remote_sender_id() and remote_players.has(pid):
		var rp: Player = remote_players[pid]
		var previous := rp.global_position
		rp.global_position = rp.global_position.lerp(pos, 0.55)
		rp.hp = cur_hp
		rp.max_hp = m_hp
		rp.is_downed = downed
		rp.sprite.flip_h = flip_h
		rp.sprite.frame = clampi(anim_frame, 0, 11)
		if facing.is_zero_approx():
			# Older clients only transmit position and their 2D sprite at 20 Hz.
			rp.velocity = (rp.global_position - previous) * 20.0
			if rp.velocity.length_squared() > 25.0:
				rp.facing_dir = rp.velocity.normalized()
		else:
			rp.velocity = motion
			rp.facing_dir = facing
		rp.dash_timer = dash_time
		if action_id > rp.signature_sequence:
			rp.signature_sequence = action_id
			rp.weapon_fired.emit(rp.primary_weapon, action_aim)

func check_team_wipe() -> void:
	for p in get_all_players():
		if not p.is_downed:
			return
	GameEvents.player_died.emit()

func _process(delta: float) -> void:
	if _ending_run_in_progress:
		for pk in pickup_pool:
			if pk.active:
				pk.step_pickup(delta, player)
		_end_run_timer -= delta
		if _end_run_timer <= 0.0:
			get_tree().paused = true
			GameEvents.run_finished.emit(_pending_run_victory)
			if _pending_run_victory:
				GameEvents.run_victory.emit()
		return
	elapsed_time += delta
	_update_waves(delta)
	_step_entities(delta)
	_update_camera_shake(delta)
	_flicker_torches()
	_update_weather(delta)

func _update_weather(delta: float) -> void:
	if not is_instance_valid(_weather_flash):
		return
	_weather_flash_timer -= delta
	if _weather_flash_timer > 0.0:
		return
	_weather_flash_timer = randf_range(8.0, 17.0)
	if _weather_flash_tween and _weather_flash_tween.is_running():
		_weather_flash_tween.kill()
	if view3d:
		var side := view3d.camera.global_basis.x
		var where := ArenaView3D.to3(player.global_position) + side * (8.3 if cos(elapsed_time) > 0 else -8.3)
		view3d.spells.spawn("Storm",where,3.8,.29,Color("bdd9ff"))
	_weather_flash_tween = create_tween()
	_weather_flash_tween.tween_property(_weather_flash, "modulate:a", randf_range(0.24, 0.38), 0.045)
	_weather_flash_tween.tween_property(_weather_flash, "modulate:a", 0.0, 0.25)
	if randf() < 0.28:
		_weather_flash_tween.tween_interval(0.07)
		_weather_flash_tween.tween_property(_weather_flash, "modulate:a", 0.2, 0.035)
		_weather_flash_tween.tween_property(_weather_flash, "modulate:a", 0.0, 0.22)

func _flicker_torches() -> void:
	var t := elapsed_time * 9.0
	for i in range(_torches.size()):
		_torches[i].energy = 1.15 + sin(t + i * 1.7) * 0.16

func _update_waves(delta: float) -> void:
	var mins := elapsed_time / 60.0
	var new_wave := int(mins)
	if new_wave > _wave_idx:
		_wave_idx = new_wave
		match _wave_idx:
			1: GameEvents.wave_announced.emit("WELLE 2 – FLEDERMÄUSE & MAGIER", "Fernkämpfer & schnelle Schwärme!")
			2: GameEvents.wave_announced.emit("WELLE 3 – SPRINTER & EXPLODIERER", "Achtung vor grünen Seuchen-Explodierern!")
			3: GameEvents.wave_announced.emit("WELLE 4 – KNOCHENRITTER", "Schwere gepanzerte Tanks greifen an!")
			_: GameEvents.wave_announced.emit("WELLE %d – BLUTMOND ESKALIERT" % (_wave_idx + 1), "Gegner werden schneller & tödlicher!")

	# Spawn rate scales with difficulty, player count & Tarot!
	var coop_mult := 1.0 + float(maxi(0, NetworkManager.players.size() - 1)) * 0.45
	var tarot_mult := 1.35 if str(NetworkManager.run_config.get("tarot", "")) == "greedy_pact" else 1.0
	var spawn_scale: float = float(diff_def.spawn_mult) * coop_mult * tarot_mult
	var target_interval := maxf(0.08, (0.62 - mins * 0.10) / spawn_scale)

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = target_interval
		var batch := 1 + int(mins * 0.9 * coop_mult)
		for i in range(batch):
			_spawn_enemy("auto", false)

	# Elites
	_elite_timer -= delta
	if _elite_timer <= 0.0:
		_elite_timer = maxf(20.0, 38.0 - mins * 2.5)
		_spawn_enemy("auto", true)
		GameEvents.wave_announced.emit("ELITE-GEGNER ERSCHIENEN!", "Lässt eine goldene Boss-Truhe fallen!")

	# Mini-Bosses
	_miniboss_timer -= delta
	if _miniboss_timer <= 0.0:
		_miniboss_timer = 45.0 if mode_id == "boss_rush" else 150.0
		_spawn_enemy("miniboss", true, "BLUT-KOMMANDANT")
		AudioSynth.set_music_mode("boss")
		AudioSynth.play_announcer_stinger()
		GameEvents.announcer_callout.emit("BOSS APPROACHING!", Color(1.0, 0.22, 0.28))

	# End Boss check
	var mode_def: Dictionary = BiomeData.MODES.get(mode_id, BiomeData.MODES["standard"])
	if not endboss_spawned and not endless_active and elapsed_time >= float(mode_def.boss_time):
		endboss_spawned = true
		_spawn_enemy("endboss", true, str(biome_def.boss_name))
		AudioSynth.set_music_mode("boss")
		AudioSynth.play_announcer_stinger()
		GameEvents.announcer_callout.emit(str(biome_def.boss_name), Color(1.0, 0.15, 0.25))

## Screenshot/benchmark hook: fills the arena with count enemies once, spread
## around the player (tools/screenshot/Screenshot.gd --hook=screenshot_bench:400).
var _bench_done := false
func screenshot_bench(count: float) -> void:
	if _bench_done or player == null:
		return
	_bench_done = true
	_spawn_timer = 9999.0
	var types := ["ghoul", "bat", "mage", "charger", "exploder", "knight"]
	for i in range(mini(int(count), enemy_pool.size())):
		var pos := player.global_position + Vector2.from_angle(randf() * TAU) * randf_range(140.0, 900.0)
		enemy_pool[i].spawn(self, pos, types[i % types.size()], 1000.0, i % 23 == 0)

## Screenshot hook: keeps the player alive so benchmarks can run for long.
func screenshot_godmode(_v: float) -> void:
	if player:
		player.hp = player.max_hp
		player.invuln_timer = 0.5

func _spawn_enemy(force_type: String, elite: bool, b_name: String = "") -> void:
	var free_enemy: Enemy = null
	for e in enemy_pool:
		if not e.active:
			free_enemy = e
			break
	if free_enemy == null:
		return

	var ang := randf() * TAU
	var dist := randf_range(500.0, 660.0)
	var pos := player.global_position + Vector2(cos(ang), sin(ang)) * dist
	pos.x = clampf(pos.x, -arena_half_size, arena_half_size)
	pos.y = clampf(pos.y, -arena_half_size, arena_half_size)

	var mins := elapsed_time / 60.0
	var coop_hp := 1.0 + float(maxi(0, NetworkManager.players.size() - 1)) * 0.55
	var wave_scale := (1.0 + mins * 0.36) * float(diff_def.hp_mult) * coop_hp

	var etype := force_type
	if etype == "auto":
		var r := randf()
		if mins >= 3.0 and r < 0.16: etype = "knight"
		elif mins >= 2.0 and r < 0.30: etype = "exploder"
		elif mins >= 1.5 and r < 0.44: etype = "charger"
		elif mins >= 1.0 and r < 0.58: etype = "mage"
		elif mins >= 0.6 and r < 0.76: etype = "bat"
		else: etype = "ghoul"

	free_enemy.spawn(self, pos, etype, wave_scale, elite, b_name)

func _step_entities(delta: float) -> void:
	var count := 0
	var ppos := player.global_position
	for e in enemy_pool:
		if e.active:
			count += 1
			e.step_enemy(delta, ppos, player)
	active_enemy_count = count

	for pk in pickup_pool:
		if pk.active:
			pk.step_pickup(delta, player)

func get_nearest_enemy(pos: Vector2, max_range: float) -> Enemy:
	var best: Enemy = null
	var best_d2 := max_range * max_range
	for e in enemy_pool:
		if not e.active:
			continue
		var d2 := pos.distance_squared_to(e.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = e
	return best

func get_enemies_in_radius(pos: Vector2, radius: float) -> Array[Enemy]:
	var res: Array[Enemy] = []
	var r2 := radius * radius
	for e in enemy_pool:
		if e.active and pos.distance_squared_to(e.global_position) <= r2 + e.hit_radius * e.hit_radius:
			res.append(e)
	return res

func spawn_projectile(kind: String, pos: Vector2, dir: Vector2, dmg: float, area: float, pierce: int, bleed: int, crit: float, elem: String, aid: int) -> void:
	var p := projectile_pool[_proj_idx]
	_proj_idx = (_proj_idx + 1) % MAX_PROJECTILES
	p.setup_shot(self, kind, pos, dir, dmg, area, pierce, bleed, crit, elem, aid)
	if view3d:
		view3d.spells.track(p)

func spawn_enemy_bolt(pos: Vector2, dir: Vector2, dmg: float) -> void:
	var p := projectile_pool[_proj_idx]
	_proj_idx = (_proj_idx + 1) % MAX_PROJECTILES
	p.setup_enemy_bolt(self, pos, dir, dmg)
	if view3d:
		view3d.spells.track(p)

func spawn_boss_aoe_warning(pos: Vector2, radius: float, damage: float, commander := false) -> void:
	# Telegraphed 3D Rotating Blood-Hexagram Rune Circle -> Explodes into 3D Blood Nova after 1.05s!
	if view3d:
		view3d.spells.spawn("Sigil",ArenaView3D.to3(pos,.055),radius/ArenaView3D.PX,1.05)
	var warn := Sprite2D.new()
	warn.texture = SpriteFactory.vfx_boss_aoe_rune
	warn.hframes = 6
	warn.vframes = 1
	warn.global_position = pos
	warn.modulate = Color(1.3, 0.25, 0.35, 0.55)
	var sc := radius / 78.0
	warn.scale = Vector2(sc, sc)
	warn.z_index = 5
	add_child(warn)
	var tw := create_tween()
	tw.tween_method(func(v: float):
		if is_instance_valid(warn):
			warn.frame = int(v * 18.0) % 6
			warn.modulate.a = lerpf(0.45, 0.96, v)
	, 0.0, 1.0, 1.05)
	tw.tween_callback(func():
		if is_instance_valid(warn):
			warn.queue_free()
		AudioSynth.play_blood_explosion()
		GameEvents.screen_shake_requested.emit(7.0, 0.15)
		if view3d:
			view3d.boss_burst(pos,radius/ArenaView3D.PX,commander)
		else:
			spawn_3d_vfx("blood_explosion", pos, radius, Color(1.45, 0.85, 0.90), 0.40)
		if player and not player.is_downed and player.global_position.distance_to(pos) <= radius:
			player.take_damage(damage)
	)

func trigger_zone_attack(pos: Vector2, radius: float, dmg: float, elem: String, crit: float, aid: int, col: Color) -> void:
	if elem == "fire":
		spawn_3d_vfx("hellfire_nova", pos, radius, Color(1.35, 1.05, 0.95), 0.42)
	elif elem == "lightning":
		spawn_3d_vfx("lightning_strike", pos if view3d else pos + Vector2(0, -36), radius * 1.45, Color(1.45, 1.22, 0.42), 0.30)
	elif elem == "holy":
		if view3d:
			view3d.spells.spawn("Benediction",ArenaView3D.to3(pos,.09),radius/ArenaView3D.PX,.68)
		var pulse := Sprite2D.new()
		pulse.texture = SpriteFactory.tex_light_radial
		pulse.global_position = pos
		pulse.modulate = Color(0.42, 1.0, 0.7, 0.52)
		pulse.scale = Vector2(0.25, 0.25)
		pulse.z_index = 14
		add_child(pulse)
		var pulse_tween := create_tween().set_parallel(true)
		pulse_tween.tween_property(pulse, "scale", Vector2.ONE * (radius * 2.0 / 256.0), 0.48)
		pulse_tween.tween_property(pulse, "modulate:a", 0.0, 0.48)
		pulse_tween.chain().tween_callback(pulse.queue_free)
	else:
		spawn_3d_vfx("blood_explosion", pos, radius, col * 1.3, 0.38)
	for e in get_enemies_in_radius(pos, radius):
		var is_c: bool = randf() < crit
		var fd: float = dmg * (player.crit_mult if is_c else 1.0)
		e.take_damage(fd, (e.global_position - pos).normalized(), elem, is_c, 0, player.blood_damage_mult, aid)
		player.heal_from_lifesteal(fd)

func trigger_healing_pulse(pos: Vector2, radius: float, heal_amount: float, dmg: float, aid: int) -> void:
	for ally in get_all_players():
		if not ally.is_downed and ally.global_position.distance_to(pos) <= radius:
			ally.restore_health(heal_amount)
	trigger_zone_attack(pos, radius, dmg, "holy", 0.04, aid, Color(0.42, 1.0, 0.7))
	AudioSynth.play_pickup("health")

func spawn_pickup(pos: Vector2, kind: String, val: int) -> void:
	var pk := _acquire_pickup_slot()
	pk.spawn(pos, kind, val)
	if view3d:
		view3d.effects.loot(pk)

func spawn_equipment_pickup(pos: Vector2, item: Dictionary) -> void:
	if item.is_empty():
		return
	var pk := _acquire_pickup_slot()
	pk.spawn_equipment(pos, item)
	if _ending_run_in_progress:
		pk.pull_to_player()
	AudioSynth.play_drop(int(item.get("rarity", 0)))
	if view3d:
		view3d.spells.spawn("Ascend",ArenaView3D.to3(pos,.06),.96,.84,EquipmentData.get_rarity_color(int(item.get("rarity",0))))
		view3d.effects.loot(pk)

func _acquire_pickup_slot() -> Pickup:
	var count := pickup_pool.size()
	for offset in range(count):
		var index := (_pickup_idx + offset) % count
		var candidate: Pickup = pickup_pool[index]
		if not candidate.active:
			_pickup_idx = (index + 1) % count
			return candidate
	# Never recycle an active drop: doing so could silently destroy rare equipment.
	var extra := Pickup.new()
	add_child(extra)
	pickup_pool.append(extra)
	_pickup_idx = 0
	return extra

func _begin_run_end(victory: bool) -> void:
	if _ending_run_in_progress:
		return
	_ending_run_in_progress = true
	_pending_run_victory = victory
	_end_run_timer = 1.5
	if player:
		player.set_process(false)
		player.set_physics_process(false)
	for pk in pickup_pool:
		if pk.active:
			pk.pull_to_player()

func end_run_with_victory() -> void:
	_begin_run_end(true)

func _on_team_xp_gained(amount: int) -> void:
	var greedy := 2.0 if str(NetworkManager.run_config.get("tarot", "")) == "greedy_pact" else 1.0
	var bonus := (1.0 + minf(float(player.combo_count) * 0.005, 0.5)) * greedy
	player.xp += int(ceil(float(amount) * bonus))
	while player.xp >= player.xp_to_next:
		player.xp -= player.xp_to_next
		player.level += 1
		player.xp_to_next = int(25 + player.level * 14 + pow(player.level, 1.45) * 4)
		if player.level >= 10: AchievementManager.unlock("lvl_10")
		if player.level >= 25: AchievementManager.unlock("lvl_25")
		AudioSynth.play_level_up()
		GameEvents.player_leveled_up.emit(player.level)

func _on_damage_dealt(pos: Vector2, amount: int, damage_type: String, is_crit: bool, is_overkill: bool, _aid: int) -> void:
	if view3d and (is_crit or is_overkill):
		view3d.spells.spawn("Impact",ArenaView3D.to3(pos,.7),1.12,.24)
	var dn := dmg_num_pool[_dmg_idx]
	_dmg_idx = (_dmg_idx + 1) % MAX_DAMAGE_NUMS
	dn.spawn(pos, amount, damage_type, is_crit, is_overkill)

func _on_enemy_killed(pos: Vector2, is_elite: bool, is_boss: bool, _overkill: float, xp_val: int, _aid: int) -> void:
	total_kills += 1
	SaveManager.add_profile_xp(8 + (12 if is_elite else 0) + (100 if is_boss else 0))
	if view3d:
		view3d.spells.spawn("Impact",ArenaView3D.to3(pos,.23),2.6 if is_elite or is_boss else .68,.35,Color("ffb342" if is_elite or is_boss else "eb4a6b"))
	if is_elite:
		SaveManager.add_blood_shards(1, "Elite-Gegner")
	spawn_pickup(pos, "blood_crystal" if is_elite else "xp", xp_val)
	if is_boss or (is_elite and randf() < 0.32):
		spawn_equipment_pickup(pos + Vector2(randf_range(-36.0, -23.0), -12.0), EquipmentData.roll_item(player.luck, is_boss))
	elif randf() < 0.006:
		# A normal enemy can still drop a hidden relic; its rarity is not announced.
		spawn_equipment_pickup(pos + Vector2(randf_range(-14.0, 14.0), -10.0), EquipmentData.roll_item(player.luck, false))
	if is_elite or is_boss:
		_add_interactable("chest", pos + Vector2(25, 8))
		if view3d:
			view3d._scan_interactables()
	elif randf() < 0.025:
		spawn_pickup(pos + Vector2(14, -8), "health", 18)

func _on_boss_defeated(b_name: String) -> void:
	AudioSynth.set_music_mode("wave")
	if b_name == str(biome_def.boss_name):
		SaveManager.data.stats.total_wins = int(SaveManager.data.stats.total_wins) + 1
		AchievementManager.unlock(str(biome_def.win_ach))
		var diff_id := str(NetworkManager.run_config.get("difficulty", "normal"))
		if diff_id == "nightmare" or diff_id == "bloodmoon":
			AchievementManager.unlock("win_nightmare")
		SaveManager.add_gold(int(200 * float(diff_def.gold_mult)), "Weltboss: " + str(b_name))
		SaveManager.add_blood_shards(8, "Weltboss: " + str(b_name))
		SaveManager.add_profile_xp(180)
		SaveManager.save_current()
		end_run_with_victory()

func enable_endless_mode() -> void:
	_ending_run_in_progress = false
	_pending_run_victory = false
	_end_run_timer = 0.0
	if is_instance_valid(player):
		player.set_process(true)
		player.set_physics_process(true)
	endless_active = true
	AchievementManager.unlock("mode_endless")
	get_tree().paused = false
	GameEvents.wave_announced.emit("ENDLOS-MODUS AKTIVIERT!", "Überlebe so lange du kannst!")

func _on_blood_explosion(pos: Vector2, radius: float, damage: float, aid: int) -> void:
	if _explosion_depth >= 3:
		return
	_explosion_depth += 1
	AudioSynth.play_blood_explosion()
	GameEvents.screen_shake_requested.emit(8.5, 0.18)
	GameEvents.blood_splatter_requested.emit(pos, Vector2.ZERO, 2.1)
	spawn_3d_vfx("blood_explosion", pos, radius, Color(1.4, 0.9, 0.95), 0.40)
	for e in get_enemies_in_radius(pos, radius):
		e.take_damage(damage, (e.global_position - pos).normalized(), "blood", false, 1, player.blood_damage_mult, aid)
	_explosion_depth -= 1

func _on_elemental_reaction(pos: Vector2, rname: String, col: Color, radius: float, damage: float, is_coop: bool) -> void:
	if rname == "ZERSCHMETTERN":
		AudioSynth.play_shatter_combo()
		spawn_3d_vfx("frost_shatter", pos, radius, Color(1.25, 1.38, 1.55), 0.42)
	elif rname == "SEUCHENBRAND":
		AudioSynth.play_blood_explosion()
		spawn_3d_vfx("plague_burst", pos, radius, Color(1.25, 1.45, 1.15), 0.42)
	else:
		AudioSynth.play_blood_explosion()
		spawn_3d_vfx("blood_explosion", pos, radius, Color(1.55, 0.85, 0.72), 0.42)
	GameEvents.screen_shake_requested.emit(7.5, 0.15)
	if is_coop:
		GameEvents.announcer_callout.emit("KOOP-KOMBO: " + rname + "!", col)
	for e in get_enemies_in_radius(pos, radius):
		e.take_damage(damage, (e.global_position - pos).normalized(), "blood", true, 0, player.blood_damage_mult, player.peer_id)

func spawn_3d_vfx(vfx_kind: String, pos: Vector2, radius: float, tint: Color = Color.WHITE, duration: float = 0.40) -> void:
	var op: float = float(SaveManager.data.settings.get("effect_opacity", 1.0))
	if view3d and view3d.spells.ZONES.has(vfx_kind):
		view3d.spells.spawn(view3d.spells.ZONES[vfx_kind],ArenaView3D.to3(pos,.07),radius/ArenaView3D.PX,duration*1.35)
		return
	_spawn_vfx_sparks(vfx_kind, pos, radius, tint, op)
	var sp := Sprite2D.new()
	var nframes: int = 8
	match vfx_kind:
		"hellfire_nova":
			sp.texture = SpriteFactory.vfx_hellfire_nova
			nframes = 8
		"lightning_strike":
			sp.texture = SpriteFactory.vfx_lightning_strike
			nframes = 6
		"frost_shatter":
			sp.texture = SpriteFactory.vfx_frost_shatter
			nframes = 8
		"plague_burst":
			sp.texture = SpriteFactory.vfx_plague_burst
			nframes = 8
		_:
			sp.texture = SpriteFactory.vfx_blood_explosion
			nframes = 8
	sp.hframes = nframes
	sp.vframes = 1
	sp.frame = 0
	sp.global_position = pos
	var sc := maxf(0.45, radius / 84.0)
	sp.scale = Vector2(sc, sc)
	sp.modulate = Color(tint.r, tint.g, tint.b, 0.96 * op)
	sp.z_index = 18
	add_child(sp)
	var tw := create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(sp):
			sp.frame = clampi(int(t * float(nframes)), 0, nframes - 1)
			if t > 0.75:
				sp.modulate.a = 0.96 * op * ((1.0 - t) / 0.25)
	, 0.0, 0.999, duration)
	tw.tween_callback(sp.queue_free)

func _spawn_vfx_sparks(vfx_kind: String, pos: Vector2, radius: float, tint: Color, opacity: float) -> void:
	var burst := CPUParticles2D.new()
	burst.name = "ImpactEmbers"
	burst.global_position = pos
	burst.z_index = 17
	burst.texture = SpriteFactory.tex_particle_dot
	burst.amount = GraphicsSettings.particle_amount(56 if vfx_kind == "hellfire_nova" or vfx_kind == "lightning_strike" else 40)
	burst.lifetime = 0.48
	burst.one_shot = true
	burst.explosiveness = 0.88
	burst.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	burst.emission_sphere_radius = clampf(radius * 0.18, 8.0, 34.0)
	burst.direction = Vector2.UP
	burst.spread = 180.0
	burst.gravity = Vector2(0.0, 42.0)
	burst.initial_velocity_min = maxf(90.0, radius * 0.8)
	burst.initial_velocity_max = maxf(180.0, radius * 2.0)
	burst.angular_velocity_min = -360.0
	burst.angular_velocity_max = 360.0
	burst.damping_min = 6.0
	burst.damping_max = 20.0
	burst.scale_amount_min = 0.16
	burst.scale_amount_max = 0.62
	burst.color = Color.WHITE
	burst.modulate.a = opacity
	var spark_color := tint
	match vfx_kind:
		"hellfire_nova": spark_color = Color(1.0, 0.37, 0.08, 0.96)
		"lightning_strike": spark_color = Color(1.0, 0.86, 0.34, 0.96)
		"frost_shatter": spark_color = Color(0.47, 0.84, 1.0, 0.96)
		"plague_burst": spark_color = Color(0.45, 1.0, 0.32, 0.96)
		_: spark_color = Color(1.0, 0.12, 0.24, 0.96)
	var fade := Gradient.new()
	fade.colors = PackedColorArray([spark_color, Color(spark_color.r, spark_color.g, spark_color.b, 0.0)])
	burst.color_ramp = fade
	add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)

func _on_screen_shake(strength: float, duration: float) -> void:
	var mult: float = float(SaveManager.data.settings.get("screen_shake", 1.0))
	_shake_strength = maxf(_shake_strength, strength * mult)
	if view3d:
		view3d.shake(strength * mult)
	_shake_timer = maxf(_shake_timer, duration)

func _update_camera_shake(delta: float) -> void:
	if _shake_timer > 0.0:
		_shake_timer -= delta
		camera.offset = Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
		if _shake_timer <= 0.0:
			_shake_strength = 0.0
			camera.offset = Vector2.ZERO

func _on_hit_stop(duration: float) -> void:
	Engine.time_scale = 0.12
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
