extends Node3D
## Grauwacht: walkable 3D fortress-village hub (singleplayer and 4-player LAN co-op).
## - HubWorld3D builds the village from Blender models with sun, shadows and day-night
## - Rotatable follow camera (right mouse / R,F), zoom with the mouse wheel
## - Stations: portal, quest board, smithy, merchant, storehouse, tavern, hall of fame,
##   hero monument, gear chest and one waystone per world
## - Training dummy (left click), LAN emotes [1-4]

var _world: HubWorld3D
var _station_ui: HubStationUI
var _local_body: CharacterBody3D
var _local_model: Node3D
var _remote_avatars: Dictionary = {} # peer_id -> Node3D
var _camera: Camera3D
var _stations: Array[Dictionary] = []
var _ready_runes: Array[MeshInstance3D] = []

# Camera rig
var _cam_target := Vector3.ZERO
var _cam_yaw := 0.0
var _cam_pitch := deg_to_rad(52.0)
var _cam_dist := 15.0
var _cam_dragging := false

# Hero animation (parts of the exported hero model)
var _rig: Dictionary = {}
var _rig_rest: Dictionary = {}
var _walk_phase := 0.0
var _facing := 0.0

# Training Dummy
var _dummy: Node3D
var _dummy_pos := Vector3.ZERO
var _dummy_flash: float = 0.0
var _dummy_shake: float = 0.0
var _dummy_attack_cd: float = 0.0
var _dummy_dps_total: int = 0
var _dummy_dps_timer: float = 0.0
var _dummy_lbl: Label3D

# UI
var _active_modal: PanelContainer
var _modal_content: VBoxContainer
var _modal_title: Label
var _gold_lbl: Button
var _lobby_lbl: Label
var _prompt_lbl: Label
var _portal_selected_biome: String = "verdant_forest"
var _forge_selected_weapon: String = "frost_crossbow"
var _sync_timer: float = 0.0
var _hub_atk_timer: float = 0.0
var _dash_timer: float = 0.0
var _dash_dir := Vector3.FORWARD
var _codex_category: String = "Alle"
var _codex_status: String = "Alle"
var _codex_query: String = ""
var _codex_selected_id: String = ""
var _codex_selected_evo: String = ""
var _codex_achievement_list: VBoxContainer
var _codex_achievement_detail: VBoxContainer
var _codex_evolution_list: VBoxContainer
var _codex_evolution_detail: VBoxContainer

const WALK_SPEED := 5.2
const DASH_SPEED := 13.0
const CAM_MIN_DIST := 7.0
const CAM_MAX_DIST := 34.0
const HELP_TEXT := "WASD bewegen  ·  Leertaste ausweichen  ·  E interagieren  ·  Rechte Maustaste / R F drehen  ·  Mausrad zoomen  ·  1–4 Emotes"

const EMOTES := {
	1: "⚔ Bereit!",
	2: "⏳ Warte kurz!",
	3: "🔥 Let's Go!",
	4: "🩸 Trainingspuppe!",
}

func _ready() -> void:
	get_tree().paused = false
	AudioSynth.set_music_mode("hub")
	AudioSynth.set_ambience_mode("hub")
	_build_village()
	_spawn_local_hunter()
	_build_hub_ui()
	_station_ui = HubStationUI.new(_modal_content, _open_station)
	SaveManager.refill_quests()
	NetworkManager.lobby_updated.connect(_on_lobby_updated)
	GameEvents.wallet_updated.connect(_refresh_wallet_button)
	_refresh_wallet_button()
	GameEvents.character_unlocked.connect(func(character_id: String):
		var unlocked_name := str(CharacterData.get_char(character_id).get("name", character_id))
		_prompt_lbl.text = "NEUER JÄGER FREIGESCHALTET  ·  %s  ·  Besuche die Heldenkrypta" % unlocked_name.to_upper()
	)
	_on_lobby_updated()

func _build_village() -> void:
	_world = HubWorld3D.new()
	add_child(_world)
	_world.build()
	_stations = _world.stations
	_world.day_phase_changed.connect(func(phase: String):
		if is_instance_valid(_prompt_lbl) and phase == "Nacht":
			_show_toast("Die Nacht bricht herein. Die Laternen werden entzündet.")
	)
	# 4 co-op ready runes on the ground in front of the gate
	var rune_mesh := CylinderMesh.new()
	rune_mesh.top_radius = 0.45
	rune_mesh.bottom_radius = 0.45
	rune_mesh.height = 0.04
	for i in range(4):
		var rune := MeshInstance3D.new()
		rune.mesh = rune_mesh
		var mat := StandardMaterial3D.new()
		mat.emission_enabled = true
		rune.material_override = mat
		rune.position = _world.rune_center + Vector3(-2.25 + i * 1.5, 0.02, 0)
		_world.add_child(rune)
		_ready_runes.append(rune)
	_dummy = _world.get_training_dummy()
	_dummy_pos = _dummy.position
	_dummy_lbl = Label3D.new()
	_dummy_lbl.text = "TRAININGS-PUPPE\n[Linksklick zum Testen!]"
	_dummy_lbl.position = Vector3(0, 2.7, 0)
	_dummy_lbl.font_size = 30
	_dummy_lbl.pixel_size = 0.006
	_dummy_lbl.modulate = GothicTheme.COL_GOLD
	_dummy_lbl.outline_size = 10
	_dummy_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_dummy.add_child(_dummy_lbl)

func _show_toast(text: String) -> void:
	var toast := Label.new()
	toast.text = text
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.position = Vector2(-360, 70)
	toast.custom_minimum_size = Vector2(720, 30)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size", 16)
	toast.add_theme_color_override("font_color", Color(0.95, 0.88, 0.7))
	toast.add_theme_constant_override("outline_size", 5)
	_prompt_lbl.get_parent().add_child(toast)
	var tw := create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(toast, "modulate:a", 0.0, 1.0)
	tw.tween_callback(toast.queue_free)

# ------------------------------------------------------------- avatars ----

func _make_hero_model(cid: String, sid: String) -> Node3D:
	var model := HubModels.hero()
	_apply_avatar_tint(model, cid, sid)
	return model

## Skins and heroes tint the cape (Q44) until the real hero models arrive in phase 4.
func _apply_avatar_tint(model: Node3D, cid: String, sid: String) -> void:
	if model == null:
		return
	var cdef := CharacterData.get_char(cid)
	var tint: Color = (CharacterData.get_skin_tint(sid) * Color(cdef.get("color", Color(0.7, 0.1, 0.12)))).darkened(0.45)
	for node in model.find_children("*Cape*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.85
		mi.material_override = mat

func _spawn_local_hunter() -> void:
	_local_body = CharacterBody3D.new()
	_local_body.position = _world.spawn_point
	_world.add_child(_local_body)
	var cs := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	cs.shape = capsule
	cs.position.y = 0.9
	_local_body.add_child(cs)

	_local_model = _make_hero_model(str(SaveManager.data.selected_character), str(SaveManager.data.selected_skin))
	_local_body.add_child(_local_model)
	for part in ["Hero_Root", "Hero_Torso", "Hero_LegL", "Hero_LegR", "Hero_ArmL", "Hero_ArmR", "Hero_CapePiv"]:
		var node := _local_model.find_child(part, true, false) as Node3D
		if node:
			_rig[part] = node
			_rig_rest[part] = node.rotation

	var lantern := OmniLight3D.new()
	lantern.position = Vector3(0, 2.2, 0)
	lantern.light_color = Color(1.0, 0.78, 0.6)
	lantern.light_energy = 0.6
	lantern.omni_range = 5.0
	_local_body.add_child(lantern)

	var lbl := Label3D.new()
	lbl.text = str(SaveManager.data.player_name)
	lbl.position = Vector3(0, 2.45, 0)
	lbl.font_size = 28
	lbl.pixel_size = 0.006
	lbl.outline_size = 10
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_local_body.add_child(lbl)

	_camera = Camera3D.new()
	_camera.fov = 50.0
	_camera.far = 400.0
	add_child(_camera)
	_cam_target = _local_body.position
	_update_camera(1.0)

func _make_remote_avatar(p_name: String, cid: String, sid: String) -> Node3D:
	var root := Node3D.new()
	var model := _make_hero_model(cid, sid)
	model.name = "Model"
	root.add_child(model)
	var lbl := Label3D.new()
	lbl.text = p_name
	lbl.position = Vector3(0, 2.45, 0)
	lbl.font_size = 28
	lbl.pixel_size = 0.006
	lbl.outline_size = 10
	lbl.modulate = Color(0.55, 0.9, 1.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(lbl)
	return root

func _animate_hero(delta: float, moving: bool) -> void:
	if moving:
		_walk_phase += delta * 9.0
	else:
		_walk_phase = lerpf(_walk_phase, roundf(_walk_phase / PI) * PI, minf(1.0, delta * 8.0))
	var s := sin(_walk_phase)
	var swing := 0.6 if moving else 0.0
	_pose("Hero_LegL", Vector3(s * swing, 0, 0))
	_pose("Hero_LegR", Vector3(-s * swing, 0, 0))
	_pose("Hero_ArmL", Vector3(-s * swing * 0.7, 0, 0))
	var attack := 0.0
	if _hub_atk_timer > 0.0:
		var t := 1.0 - _hub_atk_timer / 0.30
		attack = sin(t * PI) * 1.8
	_pose("Hero_ArmR", Vector3(s * swing * 0.5 - attack, 0, attack * 0.3))
	_pose("Hero_Torso", Vector3(0, 0, -s * swing * 0.12 + attack * 0.25))
	_pose("Hero_CapePiv", Vector3(-absf(s) * swing * 0.4 - (0.35 if moving else 0.0), 0, 0))
	if _rig.has("Hero_Root"):
		(_rig["Hero_Root"] as Node3D).position.y = absf(s) * 0.08 if moving else 0.0

func _pose(part: String, offset: Vector3) -> void:
	if _rig.has(part):
		(_rig[part] as Node3D).rotation = _rig_rest[part] + offset

# --------------------------------------------------------------- camera ----

func _update_camera(delta: float) -> void:
	_cam_target = _cam_target.lerp(_local_body.position + Vector3(0, 1.2, 0), minf(1.0, delta * 7.5))
	var offset := Vector3(sin(_cam_yaw) * cos(_cam_pitch), sin(_cam_pitch), cos(_cam_yaw) * cos(_cam_pitch)) * _cam_dist
	_camera.position = _cam_target + offset
	_camera.look_at(_cam_target)

func _unhandled_input(event: InputEvent) -> void:
	if _active_modal and _active_modal.visible:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_cam_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = clampf(_cam_dist * 0.9, CAM_MIN_DIST, CAM_MAX_DIST)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = clampf(_cam_dist * 1.1, CAM_MIN_DIST, CAM_MAX_DIST)
	elif event is InputEventMouseMotion and _cam_dragging:
		var mm := event as InputEventMouseMotion
		_cam_yaw -= mm.relative.x * 0.008
		_cam_pitch = clampf(_cam_pitch + mm.relative.y * 0.006, deg_to_rad(18.0), deg_to_rad(78.0))

## Mouse position projected onto the ground plane.
func _mouse_ground_point() -> Vector3:
	var mouse := get_viewport().get_mouse_position()
	var origin := _camera.project_ray_origin(mouse)
	var dir := _camera.project_ray_normal(mouse)
	if absf(dir.y) < 0.0001:
		return _local_body.position
	var t := -origin.y / dir.y
	return origin + dir * t

# ------------------------------------------------------------- per frame ----

func _process(delta: float) -> void:
	# Training dummy recovery
	if _dummy_attack_cd > 0.0: _dummy_attack_cd -= delta
	if _dummy_flash > 0.0:
		_dummy_flash = maxf(0.0, _dummy_flash - delta * 6.0)
	if _dummy_shake > 0.0:
		_dummy_shake = maxf(0.0, _dummy_shake - delta * 4.0)
		_dummy.rotation.z = sin(Time.get_ticks_msec() * 0.06) * _dummy_shake * 0.12
	else:
		_dummy.rotation.z = 0.0
	if _dummy_dps_timer > 0.0:
		_dummy_dps_timer -= delta
		if _dummy_dps_timer <= 0.0:
			_dummy_dps_total = 0
			_dummy_lbl.text = "TRAININGS-PUPPE\n[Linksklick zum Testen!]"

	if Input.is_physical_key_pressed(KEY_R):
		_cam_yaw += delta * 1.8
	if Input.is_physical_key_pressed(KEY_F):
		_cam_yaw -= delta * 1.8
	_update_camera(delta)

	if Input.is_action_just_pressed("ui_cancel") and _active_modal.visible:
		_active_modal.visible = false
		return
	if _active_modal.visible:
		_local_body.velocity = Vector3.ZERO
		_animate_hero(delta, false)
		return

	# camera-relative input: "up" walks away from the camera
	var inp := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var move := Vector3(inp.x, 0.0, inp.y).rotated(Vector3.UP, _cam_yaw)
	if Input.is_action_just_pressed("dash") and _dash_timer <= 0.0:
		_dash_timer = 0.16
		_dash_dir = move.normalized() if move.length_squared() > 0.01 else Vector3(sin(_facing), 0, cos(_facing))
		AudioSynth.play_dash()

	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _dummy_attack_cd <= 0.0:
		_dummy_attack_cd = 0.28
		_test_attack_dummy()

	if _hub_atk_timer > 0.0:
		_hub_atk_timer = maxf(0.0, _hub_atk_timer - delta)
	if _dash_timer > 0.0:
		_dash_timer -= delta
		_local_body.velocity = _dash_dir * DASH_SPEED
	else:
		_local_body.velocity = move * WALK_SPEED
	if move.length_squared() > 0.01:
		_facing = lerp_angle(_facing, atan2(move.x, move.z), minf(1.0, delta * 12.0))
	_local_model.rotation.y = _facing
	_local_body.velocity.y = 0.0
	_local_body.move_and_slide()
	_local_body.position.y = 0.0
	_animate_hero(delta, move.length_squared() > 0.01)

	# Check nearby station
	var near: Dictionary = {}
	var here := Vector2(_local_body.position.x, _local_body.position.z)
	for st in _stations:
		var p: Vector3 = st.pos
		if here.distance_to(Vector2(p.x, p.z)) < HubWorld3D.STATION_RANGE:
			near = st
			break
	if not near.is_empty():
		_prompt_lbl.text = "E  ·  " + str(near.title)
		if Input.is_action_just_pressed("interact"):
			_open_station(str(near.id))
	else:
		_prompt_lbl.text = HELP_TEXT

	if NetworkManager.is_multiplayer_active:
		_sync_timer -= delta
		if _sync_timer <= 0.0:
			_sync_timer = 0.05
			_rpc_hub_pos.rpc(NetworkManager.get_local_id(), Vector2(_local_body.position.x, _local_body.position.z), _facing)

func _build_hub_ui() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 10
	add_child(ui)

	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_panel.theme = GothicTheme.theme
	top_panel.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_IRON, Color(0.04, 0.02, 0.06, 0.88), 1, 10))
	ui.add_child(top_panel)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 14)
	top_panel.add_child(top_bar)

	var title := Label.new()
	title.text = Localization.tr_key("hub_title")
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", GothicTheme.COL_CRIMSON_GLOW)
	top_bar.add_child(title)

	_gold_lbl = GothicTheme.make_gothic_button("", false, 36)
	_gold_lbl.custom_minimum_size.x = 220
	_gold_lbl.tooltip_text = "Öffnet dein Konto und deinen Fortschritt"
	_gold_lbl.pressed.connect(func(): _open_station("wallet"))
	top_bar.add_child(_gold_lbl)

	_lobby_lbl = Label.new()
	_lobby_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_lbl.add_theme_font_size_override("font_size", 14)
	_lobby_lbl.add_theme_color_override("font_color", Color(0.55, 0.9, 1.0))
	top_bar.add_child(_lobby_lbl)

	for pair in [["portal", "Welten"], ["smithy", "Schmiede"], ["heroes", "Helden"], ["chest", "Ausrüstung"], ["trophy_hall", "Chronik"]]:
		var sid: String = pair[0]
		var b := GothicTheme.make_gothic_button(pair[1], sid == "portal", 34)
		b.pressed.connect(func(): _open_station(sid))
		top_bar.add_child(b)

	var back_btn := GothicTheme.make_gothic_button("Zurück", false, 34)
	back_btn.pressed.connect(func():
		NetworkManager.disconnect_network()
		SceneLoader.load_scene("res://scenes/ui/MainMenu.tscn", "BLOODVEIL", "Verlasse Grauwacht...")
	)
	top_bar.add_child(back_btn)

	# Bottom Prompt + Emotes Bar
	_prompt_lbl = Label.new()
	_prompt_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_lbl.position = Vector2(-420, -44)
	_prompt_lbl.custom_minimum_size = Vector2(840, 32)
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 15)
	_prompt_lbl.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	_prompt_lbl.add_theme_constant_override("outline_size", 4)
	ui.add_child(_prompt_lbl)

	# Reusable Gothic Modal Panel
	_active_modal = PanelContainer.new()
	_active_modal.theme = GothicTheme.theme
	_active_modal.set_anchors_preset(Control.PRESET_CENTER)
	_active_modal.position = Vector2(-590, -320)
	_active_modal.custom_minimum_size = Vector2(1180, 640)
	_active_modal.visible = false
	_active_modal.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_CRIMSON, Color(0.055, 0.025, 0.075, 0.97), 2, 22))
	ui.add_child(_active_modal)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	_active_modal.add_child(outer)

	var head := HBoxContainer.new()
	outer.add_child(head)
	_modal_title = Label.new()
	_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_title.add_theme_font_size_override("font_size", 22)
	_modal_title.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	head.add_child(_modal_title)

	var close_b := GothicTheme.make_gothic_button("Schließen [ESC]", false, 34)
	close_b.pressed.connect(func(): _active_modal.visible = false)
	head.add_child(close_b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)

	_modal_content = VBoxContainer.new()
	_modal_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_modal_content.add_theme_constant_override("separation", 8)
	scroll.add_child(_modal_content)

func _refresh_wallet_button() -> void:
	if is_instance_valid(_gold_lbl):
		_gold_lbl.text = "✦ %d   ·   ◈ %d" % [int(SaveManager.data.gold), int(SaveManager.data.get("blood_shards", 0))]

func _unhandled_key_input(event: InputEvent) -> void:
	if _active_modal.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var num := -1
		if event.physical_keycode == KEY_1: num = 1
		elif event.physical_keycode == KEY_2: num = 2
		elif event.physical_keycode == KEY_3: num = 3
		elif event.physical_keycode == KEY_4: num = 4
		if num != -1:
			if NetworkManager.is_multiplayer_active:
				_rpc_emote.rpc(NetworkManager.get_local_id(), EMOTES[num])
			else:
				_show_emote_bubble(_local_body, EMOTES[num])

func _test_attack_dummy() -> void:
	_hub_atk_timer = 0.30
	var aim := _mouse_ground_point() - _local_body.position
	aim.y = 0.0
	if aim.length_squared() > 0.01:
		_facing = atan2(aim.x, aim.z)
	AudioSynth.play_weapon("crimson_scythe")
	var dir := Vector3(sin(_facing), 0, cos(_facing))
	var slash := Sprite3D.new()
	slash.texture = SpriteFactory.vfx_scythe_slash
	slash.hframes = 6
	slash.pixel_size = 0.012
	slash.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	slash.shaded = false
	slash.modulate = Color(1.4, 0.9, 0.95, 0.98)
	slash.position = _local_body.position + dir * 1.1 + Vector3(0, 1.1, 0)
	_world.add_child(slash)
	var tw := create_tween()
	tw.tween_method(func(v: float):
		if is_instance_valid(slash):
			slash.frame = clampi(int(v * 6.0), 0, 5)
			if v > 0.7: slash.modulate.a = (1.0 - v) / 0.3
	, 0.0, 0.999, 0.24)
	tw.tween_callback(slash.queue_free)

	if _local_body.position.distance_to(_dummy_pos) < 2.6:
		var cdef := CharacterData.get_char(str(SaveManager.data.selected_character))
		var is_crit := randf() < (float(cdef.get("crit", 0.15)) + float(SaveManager.get_meta_level("meta_crit")) * 0.03)
		var dmg := int(round(28.0 * (float(cdef.get("blood_mult", 1.0)) + float(SaveManager.get_meta_level("meta_blood")) * 0.08) * (2.1 if is_crit else 1.0)))
		_dummy_flash = 1.0
		_dummy_shake = 1.0
		_dummy_dps_total += dmg
		_dummy_dps_timer = 3.0
		_dummy_lbl.text = "TRAININGS-PUPPE\nGesamt: %d Schaden!" % _dummy_dps_total
		AudioSynth.play_hit(is_crit)
		var number := Label3D.new()
		number.text = str(dmg) + ("!" if is_crit else "")
		number.font_size = 64 if is_crit else 44
		number.pixel_size = 0.006
		number.modulate = Color(1.0, 0.85, 0.3) if is_crit else Color(1.0, 0.25, 0.25)
		number.outline_size = 12
		number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		number.no_depth_test = true
		number.position = _dummy_pos + Vector3(randf_range(-0.4, 0.4), 2.2, 0)
		_world.add_child(number)
		var ntw := create_tween()
		ntw.tween_property(number, "position:y", number.position.y + 1.2, 0.9)
		ntw.parallel().tween_property(number, "modulate:a", 0.0, 0.9)
		ntw.tween_callback(number.queue_free)

@rpc("any_peer", "call_local", "reliable")
func _rpc_emote(pid: int, txt: String) -> void:
	var target: Node3D = _local_body if pid == NetworkManager.get_local_id() else _remote_avatars.get(pid, null)
	if target:
		_show_emote_bubble(target, txt)

func _show_emote_bubble(parent: Node3D, txt: String) -> void:
	var l := Label3D.new()
	l.text = txt
	l.position = Vector3(0, 2.9, 0)
	l.font_size = 34
	l.pixel_size = 0.006
	l.modulate = GothicTheme.COL_GOLD
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "position:y", 3.6, 2.0)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 2.0)
	tw.tween_callback(l.queue_free)

## pos = ground position in metres (x, z), yaw = facing angle.
@rpc("any_peer", "unreliable")
func _rpc_hub_pos(pid: int, pos: Vector2, yaw: float) -> void:
	if pid == NetworkManager.get_local_id():
		return
	if _remote_avatars.has(pid):
		var av: Node3D = _remote_avatars[pid]
		av.position = av.position.lerp(Vector3(pos.x, 0.0, pos.y), 0.5)
		var model := av.get_node_or_null("Model") as Node3D
		if model:
			model.rotation.y = lerp_angle(model.rotation.y, yaw, 0.5)

func _on_lobby_updated() -> void:
	var count := maxi(1, NetworkManager.players.size())
	_lobby_lbl.text = "Koop %d/4" % count if NetworkManager.is_multiplayer_active else "Einzelspieler"
	for i in range(_ready_runes.size()):
		var mat := _ready_runes[i].material_override as StandardMaterial3D
		var lit := i < count
		mat.albedo_color = Color(0.9, 0.2, 0.3) if lit else Color(0.2, 0.18, 0.22)
		mat.emission = Color(1.0, 0.2, 0.3) if lit else Color.BLACK
		mat.emission_energy_multiplier = 2.5 if lit else 0.0

	var local_id := NetworkManager.get_local_id()
	for pid in _remote_avatars.keys():
		if not NetworkManager.players.has(pid):
			_remote_avatars[pid].queue_free()
			_remote_avatars.erase(pid)
	for pid in NetworkManager.players.keys():
		if int(pid) == local_id:
			continue
		if not _remote_avatars.has(pid):
			var info: Dictionary = NetworkManager.players[pid]
			var av := _make_remote_avatar(str(info.get("name", "Jäger")), str(info.get("character", CharacterData.DEFAULT_HERO)), str(info.get("skin", "default")))
			av.position = _world.spawn_point + Vector3(randf_range(-1.2, 1.2), 0, 0.6)
			_world.add_child(av)
			_remote_avatars[pid] = av

## Screenshot tool hooks.
func screenshot_time(t: float) -> void:
	_world.set_day_time(t)

func screenshot_yaw(deg: float) -> void:
	_cam_yaw = deg_to_rad(deg)

## Frame the whole village from above.
func screenshot_overview(zoom: float) -> void:
	_cam_dist = CAM_MAX_DIST / maxf(zoom, 0.05) * 0.4
	_cam_pitch = deg_to_rad(58.0)
	_camera.far = 600.0
	_local_body.position = Vector3(0, 0, -6)
	_cam_target = _local_body.position + Vector3(0, 1.2, 0)
	_update_camera(1.0)

func _clear_modal() -> void:
	for c in _modal_content.get_children():
		c.queue_free()

func _open_station(id: String) -> void:
	_clear_modal()
	_active_modal.visible = true
	if id.begins_with("world:"):
		# waystone in front of the gate: preselect that world (Q46)
		var biome_id := id.trim_prefix("world:")
		if SaveManager.data.unlocked_biomes.has(biome_id):
			NetworkManager.run_config.biome = biome_id
		_fill_portal_ui()
		return
	match id:
		"portal": _fill_portal_ui()
		"forge": _fill_forge_ui()
		"crypt", "heroes": _fill_crypt_ui()
		"inventory", "chest": _fill_inventory_ui()
		"codex": _fill_codex_ui()
		"wallet": _fill_wallet_ui()
		"smithy":
			_modal_title.text = "SCHMIEDE  /  AUSRÜSTUNG VERBESSERN"
			_station_ui.fill_smithy(func(): _open_station("forge"))
		"storehouse":
			_modal_title.text = "LAGERHAUS"
			_station_ui.fill_storehouse()
		"merchant":
			_modal_title.text = "HÄNDLERSTAND"
			_station_ui.fill_merchant()
		"tavern":
			_modal_title.text = "TAVERNE „ZUM GRAUEN EBER“  /  STAMMTISCH"
			_station_ui.fill_tavern(_world.get_day_phase())
		"board":
			_modal_title.text = "AUFTRAGSTAFEL"
			_station_ui.fill_board(func(): _open_station("portal"))
		"trophy_hall":
			_modal_title.text = "RUHMESHALLE"
			_station_ui.fill_trophy_hall(func(): _open_station("codex"))

func _fill_portal_ui() -> void:
	_modal_title.text = "EXPEDITION  /  WELT WÄHLEN"
	var cfg: Dictionary = NetworkManager.run_config.duplicate(true)
	var current_biome := str(cfg.get("biome", "verdant_forest"))
	if SaveManager.data.unlocked_biomes.has(current_biome):
		_portal_selected_biome = current_biome
	if not BiomeData.BIOMES.has(_portal_selected_biome) or not SaveManager.data.unlocked_biomes.has(_portal_selected_biome):
		_portal_selected_biome = "verdant_forest"

	var subhead := Label.new()
	subhead.text = "WÄHLE DEINEN PFAD DURCH DIE NACHT"
	subhead.add_theme_font_size_override("font_size", 11)
	subhead.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	_modal_content.add_child(subhead)

	var selected_world: Dictionary = {"id": _portal_selected_biome}
	var card_buttons: Dictionary = {}
	var detail_art := TextureRect.new()
	var detail_title := Label.new()
	var detail_desc := Label.new()
	var detail_boss := Label.new()
	var detail_meta := Label.new()
	var worlds := HBoxContainer.new()
	worlds.size_flags_horizontal = Control.SIZE_FILL
	worlds.add_theme_constant_override("separation", 8)
	_modal_content.add_child(worlds)
	for biome_id in BiomeData.BIOMES.keys():
		var bid := str(biome_id)
		var definition: Dictionary = BiomeData.BIOMES[bid]
		var unlocked: bool = SaveManager.data.unlocked_biomes.has(bid)
		var card := _make_biome_card(bid, definition, unlocked, bid == _portal_selected_biome)
		card_buttons[bid] = card
		worlds.add_child(card)
		card.pressed.connect(func():
			if not unlocked:
				return
			selected_world["id"] = bid
			_portal_selected_biome = bid
			_update_portal_world_detail(bid, detail_art, detail_title, detail_desc, detail_boss, detail_meta)
			for card_id in card_buttons.keys():
				_style_biome_card(card_buttons[card_id], str(card_id) == bid)
		)

	var detail := HBoxContainer.new()
	detail.add_theme_constant_override("separation", 18)
	detail.custom_minimum_size.y = 172
	_modal_content.add_child(detail)
	detail_art.custom_minimum_size = Vector2(270, 160)
	detail_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	detail_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(detail_art)
	var detail_stack := VBoxContainer.new()
	detail_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_stack.add_theme_constant_override("separation", 5)
	detail.add_child(detail_stack)
	detail_title.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
	detail_title.add_theme_font_size_override("font_size", 22)
	detail_title.add_theme_color_override("font_color", GothicTheme.COL_TEXT)
	detail_stack.add_child(detail_title)
	detail_meta.add_theme_font_size_override("font_size", 11)
	detail_meta.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	detail_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_meta.custom_minimum_size.y = 28
	detail_stack.add_child(detail_meta)
	detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_desc.add_theme_font_size_override("font_size", 13)
	detail_desc.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	detail_stack.add_child(detail_desc)
	detail_boss.add_theme_font_size_override("font_size", 12)
	detail_boss.add_theme_color_override("font_color", Color(1.0, 0.39, 0.43))
	detail_stack.add_child(detail_boss)
	_update_portal_world_detail(_portal_selected_biome, detail_art, detail_title, detail_desc, detail_boss, detail_meta)

	var setting_head := Label.new()
	setting_head.text = "RUN-REGELN"
	setting_head.add_theme_font_size_override("font_size", 11)
	setting_head.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	_modal_content.add_child(setting_head)
	var setting_row := HBoxContainer.new()
	setting_row.add_theme_constant_override("separation", 12)
	_modal_content.add_child(setting_row)
	var m_opt := _add_option_row("Modus", BiomeData.MODES, str(cfg.get("mode", "standard")))
	var d_opt := _add_option_row("Gefahr", BiomeData.DIFFICULTIES, str(cfg.get("difficulty", "normal")))
	var t_opt := _add_option_row("Tarot", BiomeData.TAROT_CARDS, str(cfg.get("tarot", "none")))
	_modal_content.remove_child(m_opt.get_parent())
	_modal_content.remove_child(d_opt.get_parent())
	_modal_content.remove_child(t_opt.get_parent())
	setting_row.add_child(m_opt.get_parent())
	setting_row.add_child(d_opt.get_parent())
	setting_row.add_child(t_opt.get_parent())
	for option_row in setting_row.get_children():
		(option_row as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var s_row := HBoxContainer.new()
	_modal_content.add_child(s_row)
	var s_lbl := Label.new()
	s_lbl.text = "Seed · 0 = zufällig"
	s_lbl.custom_minimum_size = Vector2(180, 28)
	s_row.add_child(s_lbl)
	var s_edit := LineEdit.new()
	s_edit.text = str(int(cfg.get("seed_val", 0)))
	s_edit.placeholder_text = "Zufälliger Seed"
	s_edit.custom_minimum_size = Vector2(200, 32)
	s_row.add_child(s_edit)
	var roster := Label.new()
	roster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	roster.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	roster.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roster.custom_minimum_size.y = 30
	roster.add_theme_color_override("font_color", Color(0.55, 0.9, 1.0))
	if NetworkManager.is_multiplayer_active:
		var names: PackedStringArray = []
		for info in NetworkManager.players.values():
			names.append("● " + str(info.get("name", "Jäger")))
		roster.text = "KOOP  %d/4   ·   %s" % [NetworkManager.players.size(), "   ".join(names)]
	else:
		roster.text = "SOLO  ·  Freunde können jederzeit über LAN dazukommen"
	s_row.add_child(roster)

	var start_btn := GothicTheme.make_gothic_button("DIE JAGD BEGINNEN" if NetworkManager.is_host() else "Warte auf den Host …", true, 48)
	start_btn.disabled = not NetworkManager.is_host()
	start_btn.pressed.connect(func():
		cfg.biome = str(selected_world["id"])
		cfg.mode = m_opt.get_meta("ids")[m_opt.selected]
		cfg.difficulty = d_opt.get_meta("ids")[d_opt.selected]
		cfg.tarot = t_opt.get_meta("ids")[t_opt.selected]
		cfg.seed_val = int(s_edit.text) if s_edit.text.is_valid_int() else 0
		if cfg.mode == "boss_rush":
			AchievementManager.unlock("mode_bossrush")
		NetworkManager.launch_run(cfg)
	)
	_modal_content.add_child(start_btn)

func _make_biome_card(biome_id: String, definition: Dictionary, unlocked: bool, selected: bool) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(198, 154)
	card.size_flags_horizontal = Control.SIZE_FILL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if unlocked else Control.CURSOR_ARROW
	card.tooltip_text = str(definition.get("long_desc", definition.desc)) if unlocked else "Wird ab Profilstufe %d freigeschaltet" % int(definition.get("unlock_level", 1))
	_style_biome_card(card, selected)
	var art := TextureRect.new()
	art.position = Vector2(5, 5)
	art.size = Vector2(188, 108)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture = SpriteFactory.get_biome_key_art(biome_id)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not unlocked:
		art.modulate = Color(0.34, 0.37, 0.42, 0.92)
	card.add_child(art)
	var veil := ColorRect.new()
	veil.position = Vector2(5, 5)
	veil.size = Vector2(188, 108)
	veil.color = Color(0.015, 0.018, 0.03, 0.43) if unlocked else Color(0.02, 0.02, 0.035, 0.72)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(veil)
	var weather_overlay := ColorRect.new()
	weather_overlay.position = Vector2(5, 5)
	weather_overlay.size = Vector2(188, 108)
	weather_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fog_material := ShaderMaterial.new()
	fog_material.shader = load("res://shaders/biome_fog.gdshader")
	var fog_tint := Color(definition.get("weather_color", Color(0.18, 0.06, 0.14)))
	fog_tint.a = 0.12 if unlocked else 0.05
	fog_material.set_shader_parameter("fog_color", fog_tint)
	fog_material.set_shader_parameter("speed", float(definition.get("weather_speed", 0.02)) * 0.7)
	weather_overlay.material = fog_material
	card.add_child(weather_overlay)
	if unlocked:
		var settings: Dictionary = definition.get("particle_settings", {})
		var weather := CPUParticles2D.new()
		weather.texture = SpriteFactory.get_biome_particle(str(definition.get("particle_texture", "")))
		weather.position = Vector2(99, 57)
		weather.amount = 16
		weather.lifetime = 3.8
		weather.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		weather.emission_rect_extents = Vector2(88, 48)
		weather.direction = Vector2(settings.get("direction", Vector2(0, -0.5)))
		weather.spread = float(settings.get("spread", 36.0))
		weather.gravity = Vector2(settings.get("gravity", Vector2.ZERO)) * 0.24
		weather.initial_velocity_min = float(settings.get("velocity_min", 5.0)) * 0.28
		weather.initial_velocity_max = float(settings.get("velocity_max", 18.0)) * 0.28
		weather.scale_amount_min = float(settings.get("scale_min", 0.08))
		weather.scale_amount_max = float(settings.get("scale_max", 0.18))
		weather.color = Color(definition.get("ash_color", Color.WHITE))
		weather.z_index = 2
		card.add_child(weather)
	var title := Label.new()
	title.position = Vector2(9, 114)
	title.size = Vector2(178, 23)
	title.text = str(definition.name)
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", GothicTheme.COL_TEXT if unlocked else GothicTheme.COL_TEXT_MUTED)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(title)
	var access := Label.new()
	access.position = Vector2(9, 136)
	access.size = Vector2(178, 15)
	access.text = "BEREIT  ·  STUFE %02d" % int(definition.get("recommended_level", 1)) if unlocked else "VERSIEGELT  ·  STUFE %02d" % int(definition.get("unlock_level", 1))
	access.add_theme_font_size_override("font_size", 9)
	access.add_theme_color_override("font_color", GothicTheme.COL_GOLD if unlocked else Color(0.58, 0.58, 0.63))
	access.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(access)
	card.pressed.connect(func(): AudioSynth.play_ui_click())
	card.mouse_entered.connect(func(): if unlocked: AudioSynth.play_ui_hover())
	card.disabled = not unlocked
	return card

func _style_biome_card(card: Button, selected: bool) -> void:
	var border := GothicTheme.COL_GOLD if selected else GothicTheme.COL_IRON
	var normal := GothicTheme.make_panel_style(border, Color(0.028, 0.026, 0.04, 0.98), 2 if selected else 1, 4)
	var hover := GothicTheme.make_panel_style(GothicTheme.COL_CRIMSON_GLOW, Color(0.075, 0.035, 0.055, 0.99), 2, 4)
	card.add_theme_stylebox_override("normal", normal)
	card.add_theme_stylebox_override("hover", hover)
	card.add_theme_stylebox_override("pressed", hover)
	card.add_theme_stylebox_override("disabled", normal)
	card.add_theme_color_override("font_color", GothicTheme.COL_TEXT)
	card.add_theme_color_override("font_disabled_color", GothicTheme.COL_TEXT_MUTED)
	card.add_theme_color_override("font_hover_color", GothicTheme.COL_GOLD)
	card.add_theme_color_override("font_pressed_color", GothicTheme.COL_GOLD)

func _update_portal_world_detail(biome_id: String, art: TextureRect, title: Label, desc: Label, boss: Label, meta: Label) -> void:
	var definition: Dictionary = BiomeData.get_biome(biome_id)
	art.texture = SpriteFactory.get_biome_key_art(biome_id)
	title.text = str(definition.get("name", "Unbekanntes Land"))
	desc.text = str(definition.get("long_desc", definition.get("desc", "")))
	boss.text = "LETZTE BEDROHUNG   ·   " + str(definition.get("boss_name", "Unbekannt"))
	meta.text = "%s  ·  %s  ·  EMPFOHLEN STUFE %d  ·  FREI AB STUFE %d" % [str(definition.get("world_tone", "")), str(definition.get("weather_name", "")), int(definition.get("recommended_level", 1)), int(definition.get("unlock_level", 1))]

func _add_option_row(label_txt: String, dict: Dictionary, current_key: String) -> OptionButton:
	var row := HBoxContainer.new()
	_modal_content.add_child(row)
	var l := Label.new()
	l.text = label_txt
	l.custom_minimum_size = Vector2(92, 28)
	row.add_child(l)
	var opt := OptionButton.new()
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ids: Array[String] = []
	for k in dict.keys():
		ids.append(k)
		var entry: Dictionary = dict[k]
		var txt := str(entry.name)
		opt.add_item(txt)
	opt.selected = maxi(0, ids.find(current_key))
	opt.set_meta("ids", ids)
	row.add_child(opt)
	opt.custom_minimum_size.x = 110
	return opt

func _fill_forge_ui() -> void:
	_modal_title.text = "OBSIDIAN-SCHMIEDE  /  ARSENAL"
	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(0, 460)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_content.add_child(tabs)

	var weapons_page := HBoxContainer.new()
	weapons_page.name = "Waffen"
	weapons_page.add_theme_constant_override("separation", 14)
	tabs.add_child(weapons_page)
	var weapon_list := VBoxContainer.new()
	weapon_list.custom_minimum_size.x = 340
	weapon_list.add_theme_constant_override("separation", 5)
	weapons_page.add_child(weapon_list)
	var list_heading := Label.new()
	list_heading.text = "WAFFENKAMMER   /   INVENTAR & ENTDECKUNGEN"
	list_heading.add_theme_font_size_override("font_size", 10)
	list_heading.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	weapon_list.add_child(list_heading)
	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_IRON, Color(0.035, 0.03, 0.05, 0.92), 1, 20))
	weapons_page.add_child(detail_panel)
	var detail_box := VBoxContainer.new()
	detail_box.add_theme_constant_override("separation", 10)
	detail_panel.add_child(detail_box)
	var selected_weapon_title := Label.new()
	selected_weapon_title.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
	selected_weapon_title.add_theme_font_size_override("font_size", 26)
	selected_weapon_title.add_theme_color_override("font_color", GothicTheme.COL_TEXT)
	detail_box.add_child(selected_weapon_title)
	var selected_weapon_stats := Label.new()
	selected_weapon_stats.add_theme_font_size_override("font_size", 13)
	selected_weapon_stats.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	detail_box.add_child(selected_weapon_stats)
	var selected_weapon_desc := Label.new()
	selected_weapon_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	selected_weapon_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selected_weapon_desc.add_theme_font_size_override("font_size", 15)
	selected_weapon_desc.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	detail_box.add_child(selected_weapon_desc)
	var selected_weapon_status := Label.new()
	selected_weapon_status.add_theme_font_size_override("font_size", 12)
	detail_box.add_child(selected_weapon_status)
	var selected_weapon_buy := GothicTheme.make_gothic_button("", true, 44)
	detail_box.add_child(selected_weapon_buy)
	var weapons: Dictionary = WeaponData.get_all_weapons()
	for weapon_id in weapons.keys():
		var wid := str(weapon_id)
		var weapon: Dictionary = weapons[wid]
		var owned := SaveManager.is_weapon_unlocked(wid)
		var unlock: Dictionary = WeaponData.FORGE.get(wid, {})
		var row_btn := GothicTheme.make_gothic_button(("✓  " if owned else "◈  ") + str(weapon.name), owned and wid == _forge_selected_weapon, 40)
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.tooltip_text = str(weapon.get("desc", ""))
		if not owned:
			row_btn.text += "   ·   %d" % int(unlock.get("shards", 0))
		weapon_list.add_child(row_btn)
		row_btn.pressed.connect(func():
			_forge_selected_weapon = wid
			_update_forge_weapon_detail(wid, weapon, selected_weapon_title, selected_weapon_stats, selected_weapon_desc, selected_weapon_status, selected_weapon_buy)
		)
		row_btn.set_meta("forge_unlocked", owned)
		row_btn.set_meta("forge_id", wid)
	selected_weapon_buy.pressed.connect(func():
		if SaveManager.unlock_weapon(_forge_selected_weapon):
			AudioSynth.play_level_up()
			_open_station("forge")
	)
	_update_forge_weapon_detail(_forge_selected_weapon, weapons.get(_forge_selected_weapon, {}), selected_weapon_title, selected_weapon_stats, selected_weapon_desc, selected_weapon_status, selected_weapon_buy)

	var runes_page := VBoxContainer.new()
	runes_page.name = "Runen"
	runes_page.add_theme_constant_override("separation", 8)
	tabs.add_child(runes_page)
	var runes_intro := Label.new()
	runes_intro.text = "Dauerhafte Runen für jede Jagd · bezahlt mit Gold"
	runes_intro.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	runes_page.add_child(runes_intro)
	for id in SaveManager.META_UPGRADES.keys():
		var def: Dictionary = SaveManager.META_UPGRADES[id]
		var lvl := SaveManager.get_meta_level(id)
		var row := HBoxContainer.new()
		runes_page.add_child(row)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s (Lv.%d/%d) – %s" % [str(def.name), lvl, int(def.max), str(def.desc)]
		row.add_child(lbl)
		var maxed := lvl >= int(def.max)
		var cost := SaveManager.get_meta_cost(id)
		var btn := GothicTheme.make_gothic_button("MAX" if maxed else "Kaufen (%d Gold)" % cost, not maxed and int(SaveManager.data.gold) >= cost, 34)
		btn.disabled = maxed or int(SaveManager.data.gold) < cost
		var uid: String = id
		btn.pressed.connect(func():
			if SaveManager.buy_meta_upgrade(uid):
				AudioSynth.play_level_up()
				_open_station("forge")
		)
		row.add_child(btn)

	var ref_btn := GothicTheme.make_gothic_button("↺ Alle Upgrades kostenlos zurücksetzen (100% Gold zurück)", false, 38)
	ref_btn.pressed.connect(func():
		SaveManager.refund_all_meta()
		_open_station("forge")
	)
	runes_page.add_child(ref_btn)

func _update_forge_weapon_detail(weapon_id: String, weapon: Dictionary, title: Label, stats: Label, desc: Label, status: Label, buy: Button) -> void:
	if weapon.is_empty():
		return
	title.text = str(weapon.get("name", weapon_id))
	stats.text = "SCHADEN  %d     ·     TAKT  %.2fs     ·     PROJEKTILE  %d" % [int(round(float(weapon.get("damage", 0.0)))), float(weapon.get("cooldown", 0.0)), int(weapon.get("count", 1))]
	desc.text = str(weapon.get("desc", "")) + "\n\n" + str(weapon.get("evo_hint", ""))
	var owned := SaveManager.is_weapon_unlocked(weapon_id)
	if owned:
		status.text = "IN DEINER WAFFENKAMMER · erscheint ab dem nächsten Run in der Auswahl."
		status.add_theme_color_override("font_color", Color(0.44, 0.86, 0.61))
		buy.text = "BEREITS FREIGESCHALTET"
		buy.disabled = true
		return
	var forge: Dictionary = WeaponData.FORGE.get(weapon_id, {})
	var required_level := int(forge.get("level", 1))
	var cost := int(forge.get("shards", 0))
	var enough_level := SaveManager.get_profile_level() >= required_level
	var enough_shards := int(SaveManager.data.get("blood_shards", 0)) >= cost
	status.text = "PROFILSTUFE %d/%d   ·   BLUTKRISTALLE %d/%d" % [SaveManager.get_profile_level(), required_level, int(SaveManager.data.get("blood_shards", 0)), cost]
	status.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	buy.text = "WAFFE SCHMIEDEN   ·   ◈ %d" % cost if enough_level else "VERSIEGELT   ·   STUFE %d ERFORDERLICH" % required_level
	buy.disabled = not (enough_level and enough_shards and WeaponData.FORGE.has(weapon_id))

func _fill_wallet_ui() -> void:
	_modal_title.text = "JÄGERKONTO  /  FORTSCHRITT"
	var level := SaveManager.get_profile_level()
	var xp_to_next := SaveManager.get_profile_xp_to_next()
	var xp_in_level := SaveManager.get_profile_xp_in_level()
	var profile := Label.new()
	profile.text = "PROFILSTUFE  %02d    ·    %d / %d ERFAHRUNG" % [level, xp_in_level, xp_to_next]
	profile.add_theme_font_size_override("font_size", 14)
	profile.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	_modal_content.add_child(profile)
	var progress := ProgressBar.new()
	progress.custom_minimum_size.y = 12
	progress.max_value = xp_to_next
	progress.value = xp_in_level
	progress.show_percentage = false
	_modal_content.add_child(progress)
	var balances := HBoxContainer.new()
	balances.add_theme_constant_override("separation", 16)
	_modal_content.add_child(balances)
	for entry in [["✦", "GOLD", str(int(SaveManager.data.gold)), "Für dauerhafte Runen und Verbesserungen"], ["◈", "BLUTKRISTALLE", str(int(SaveManager.data.get("blood_shards", 0))), "Von Elite-Gegnern und Weltbossen · für neue Waffen"], ["⚔", "JAGDEN", str(int(SaveManager.data.stats.total_runs)), "%d Siege · %d Kills" % [int(SaveManager.data.stats.total_wins), int(SaveManager.data.stats.total_kills)]]]:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size.y = 126
		panel.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_IRON, Color(0.035, 0.03, 0.05, 0.9), 1, 16))
		balances.add_child(panel)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 4)
		panel.add_child(stack)
		var icon := Label.new()
		icon.text = str(entry[0]) + "   " + str(entry[1])
		icon.add_theme_font_size_override("font_size", 11)
		icon.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
		stack.add_child(icon)
		var value := Label.new()
		value.text = str(entry[2])
		value.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
		value.add_theme_font_size_override("font_size", 30)
		value.add_theme_color_override("font_color", GothicTheme.COL_TEXT)
		stack.add_child(value)
		var note := Label.new()
		note.text = str(entry[3])
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_font_size_override("font_size", 11)
		note.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		stack.add_child(note)
	var hint := Label.new()
	hint.text = "Weltfreigaben folgen deinem Profilrang: Friedhof Stufe 3 · Kathedrale Stufe 5 · Krypta Stufe 8 · Zinnen Stufe 12."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	_modal_content.add_child(hint)

	var ledger_heading := Label.new()
	ledger_heading.text = "KONTOBUCH  /  LETZTE BEWEGUNGEN"
	ledger_heading.add_theme_font_size_override("font_size", 12)
	ledger_heading.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	_modal_content.add_child(ledger_heading)
	var ledger_filter := OptionButton.new()
	ledger_filter.add_item("Alle Bewegungen", 0)
	ledger_filter.add_item("Gold", 1)
	ledger_filter.add_item("Blutkristalle", 2)
	ledger_filter.custom_minimum_size = Vector2(220, 34)
	_modal_content.add_child(ledger_filter)
	var ledger_rows := VBoxContainer.new()
	ledger_rows.add_theme_constant_override("separation", 4)
	_modal_content.add_child(ledger_rows)
	ledger_filter.item_selected.connect(func(index: int):
		_refresh_wallet_ledger(ledger_rows, index)
	)
	_refresh_wallet_ledger(ledger_rows, 0)

func _refresh_wallet_ledger(rows: VBoxContainer, filter_id: int) -> void:
	for child in rows.get_children():
		child.queue_free()
	var visible_count := 0
	for entry in SaveManager.get_wallet_history(16):
		var currency := str(entry.get("currency", "gold"))
		if filter_id == 1 and currency != "gold":
			continue
		if filter_id == 2 and currency != "blood_shards":
			continue
		visible_count += 1
		var row := PanelContainer.new()
		row.custom_minimum_size.y = 36
		row.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_IRON, Color(0.025, 0.024, 0.038, 0.94), 1, 6))
		rows.add_child(row)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		row.add_child(line)
		var currency_label := Label.new()
		currency_label.text = "✦ GOLD" if currency == "gold" else "◈ BLUT"
		currency_label.custom_minimum_size.x = 100
		currency_label.add_theme_font_size_override("font_size", 10)
		currency_label.add_theme_color_override("font_color", GothicTheme.COL_GOLD if currency == "gold" else Color(0.72, 0.45, 0.95))
		line.add_child(currency_label)
		var reason := Label.new()
		reason.text = str(entry.get("reason", "Bewegung"))
		reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reason.add_theme_font_size_override("font_size", 11)
		reason.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		line.add_child(reason)
		var timestamp := str(entry.get("time", ""))
		var time_label := Label.new()
		time_label.text = timestamp.substr(0, 16).replace("T", "  ") if timestamp.length() >= 16 else timestamp
		time_label.custom_minimum_size.x = 125
		time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		time_label.add_theme_font_size_override("font_size", 9)
		time_label.add_theme_color_override("font_color", Color(0.58, 0.56, 0.62))
		line.add_child(time_label)
		var delta := int(entry.get("delta", 0))
		var amount := Label.new()
		amount.text = ("+" if delta > 0 else "") + str(delta)
		amount.custom_minimum_size.x = 78
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		amount.add_theme_font_size_override("font_size", 13)
		amount.add_theme_color_override("font_color", Color(0.46, 0.84, 0.59) if delta >= 0 else Color(0.98, 0.43, 0.46))
		line.add_child(amount)
	if visible_count == 0:
		var empty := Label.new()
		empty.text = "Noch keine Kontobewegungen. Belohnungen und Ausgaben erscheinen hier."
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		rows.add_child(empty)

func _fill_crypt_ui() -> void:
	_modal_title.text = "HELDENKRYPTA  /  JÄGER WÄHLEN"
	var selected_id := str(SaveManager.data.selected_character)
	var selected_hero: Dictionary = CharacterData.get_char(selected_id)
	var selected_color: Color = selected_hero.get("color", GothicTheme.COL_GOLD)
	var preview := PanelContainer.new()
	preview.custom_minimum_size = Vector2(0, 142)
	preview.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(selected_color, Color(0.035, 0.028, 0.048, 0.98), 1, 12))
	_modal_content.add_child(preview)
	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 14)
	preview.add_child(preview_row)
	var emblem := PanelContainer.new()
	emblem.custom_minimum_size = Vector2(96, 96)
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emblem.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(selected_color, Color(selected_color.r * 0.18, selected_color.g * 0.18, selected_color.b * 0.18, 0.5), 1, 5))
	preview_row.add_child(emblem)
	var emblem_icon := TextureRect.new()
	emblem_icon.texture = SpriteFactory.get_ability_icon(str(selected_hero.get("start_weapon", "crimson_scythe")))
	emblem_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem_icon.custom_minimum_size = Vector2(74, 74)
	emblem_icon.modulate = selected_color.lightened(0.12)
	emblem_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.add_child(emblem_icon)
	var preview_text := VBoxContainer.new()
	preview_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preview_text.add_theme_constant_override("separation", 3)
	preview_row.add_child(preview_text)
	var hero_name := Label.new()
	hero_name.text = str(selected_hero.get("name", selected_id)).to_upper()
	hero_name.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
	hero_name.add_theme_font_size_override("font_size", 20)
	hero_name.add_theme_color_override("font_color", GothicTheme.COL_TEXT)
	preview_text.add_child(hero_name)
	var hero_role := Label.new()
	hero_role.text = "%s  ·  PROFILSTUFE %d" % [str(selected_hero.get("role", "Jäger")).to_upper(), SaveManager.get_profile_level()]
	hero_role.add_theme_font_size_override("font_size", 11)
	hero_role.add_theme_color_override("font_color", selected_color)
	preview_text.add_child(hero_role)
	var hero_lore := Label.new()
	hero_lore.text = str(selected_hero.get("lore", ""))
	hero_lore.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_lore.add_theme_font_size_override("font_size", 12)
	hero_lore.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	preview_text.add_child(hero_lore)
	var hero_stats := Label.new()
	hero_stats.text = "HP %d   ·   TEMPO %d   ·   RÜSTUNG %d" % [int(selected_hero.get("hp", 100.0)), int(selected_hero.get("speed", 150.0)), int(selected_hero.get("armor", 0))]
	hero_stats.add_theme_font_size_override("font_size", 11)
	hero_stats.add_theme_color_override("font_color", Color(0.72, 0.69, 0.76))
	preview_row.add_child(hero_stats)
	var inventory_button := GothicTheme.make_gothic_button("Rucksack & Ausrüstung öffnen", false, 40)
	inventory_button.pressed.connect(func(): _open_station("inventory"))
	_modal_content.add_child(inventory_button)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_modal_content.add_child(grid)
	for cid in CharacterData.PLAYABLE:
		var char_key := str(cid)
		var definition: Dictionary = CharacterData.CHARACTERS[char_key]
		var unlocked: bool = SaveManager.data.unlocked_characters.has(char_key)
		var selected: bool = selected_id == char_key
		var card := Button.new()
		card.custom_minimum_size = Vector2(264, 176)
		card.size_flags_horizontal = Control.SIZE_FILL
		card.disabled = not unlocked or selected
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if unlocked and not selected else Control.CURSOR_ARROW
		var border := GothicTheme.COL_GOLD if selected else GothicTheme.COL_IRON
		card.add_theme_stylebox_override("normal", GothicTheme.make_panel_style(border, Color(0.035, 0.03, 0.05, 0.96), 2 if selected else 1, 6))
		card.add_theme_stylebox_override("hover", GothicTheme.make_panel_style(GothicTheme.COL_CRIMSON_GLOW, Color(0.08, 0.035, 0.06, 0.98), 2, 6))
		card.add_theme_stylebox_override("disabled", GothicTheme.make_panel_style(border, Color(0.035, 0.03, 0.05, 0.96), 2 if selected else 1, 6))
		var card_color: Color = definition.get("color", GothicTheme.COL_TEXT_MUTED)
		var emblem_bg := Panel.new()
		emblem_bg.position = Vector2(12, 12)
		emblem_bg.size = Vector2(76, 98)
		var emblem_style := StyleBoxFlat.new()
		emblem_style.bg_color = Color(card_color.r * 0.16, card_color.g * 0.16, card_color.b * 0.16, 0.75) if unlocked else Color(0.035, 0.03, 0.04, 0.8)
		emblem_style.border_color = card_color.darkened(0.35) if unlocked else GothicTheme.COL_IRON
		emblem_style.set_border_width_all(1)
		emblem_style.set_corner_radius_all(7)
		emblem_bg.add_theme_stylebox_override("panel", emblem_style)
		card.add_child(emblem_bg)
		var image := TextureRect.new()
		image.position = Vector2(18, 23)
		image.size = Vector2(64, 64)
		image.texture = SpriteFactory.get_ability_icon(str(definition.get("start_weapon", "crimson_scythe")))
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.modulate = card_color.lightened(0.12) if unlocked else Color(0.25, 0.24, 0.28, 0.75)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(image)
		var name_label := Label.new()
		name_label.position = Vector2(100, 14)
		name_label.size = Vector2(148, 30)
		name_label.text = str(definition.name)
		name_label.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
		name_label.add_theme_font_size_override("font_size", 16)
		name_label.add_theme_color_override("font_color", GothicTheme.COL_TEXT if unlocked else GothicTheme.COL_TEXT_MUTED)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(name_label)
		var role := Label.new()
		role.position = Vector2(100, 48)
		role.size = Vector2(148, 46)
		role.text = str(definition.role)
		role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		role.add_theme_font_size_override("font_size", 11)
		role.add_theme_color_override("font_color", Color(definition.get("color", GothicTheme.COL_TEXT_MUTED)) if unlocked else GothicTheme.COL_TEXT_MUTED)
		role.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(role)
		var passive := Label.new()
		passive.position = Vector2(12, 112)
		passive.size = Vector2(238, 42)
		passive.text = str(definition.passive)
		passive.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		passive.add_theme_font_size_override("font_size", 11)
		passive.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		passive.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(passive)
		var state := Label.new()
		state.position = Vector2(12, 152)
		state.size = Vector2(238, 18)
		var unlock_level := CharacterData.get_unlock_level(char_key)
		state.text = "✓  AKTIV" if selected else ("WÄHLEN" if unlocked else "FREI AB PROFILSTUFE %02d" % unlock_level)
		state.add_theme_font_size_override("font_size", 10)
		state.add_theme_color_override("font_color", GothicTheme.COL_GOLD if selected else Color(0.46, 0.82, 0.62) if unlocked else GothicTheme.COL_TEXT_MUTED)
		state.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(state)
		card.pressed.connect(func():
			SaveManager.data.selected_character = char_key
			SaveManager.save_current()
			NetworkManager.update_local_profile()
			_apply_avatar_tint(_local_model, char_key, str(SaveManager.data.selected_skin))
			_open_station("crypt")
		)
		grid.add_child(card)

	var skin_h := Label.new()
	skin_h.text = "JÄGERSKINS"
	skin_h.add_theme_font_size_override("font_size", 11)
	skin_h.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	_modal_content.add_child(skin_h)
	var skin_scroll := ScrollContainer.new()
	skin_scroll.custom_minimum_size.y = 42
	skin_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	skin_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_modal_content.add_child(skin_scroll)
	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 8)
	skin_scroll.add_child(s_row)
	for sid in CharacterData.SKINS.keys():
		var skin_id := str(sid)
		var unlocked_skin: bool = SaveManager.data.unlocked_skins.has(skin_id)
		var skin_button := GothicTheme.make_gothic_button(str(CharacterData.SKINS[skin_id].name), str(SaveManager.data.selected_skin) == skin_id, 34)
		skin_button.custom_minimum_size.x = 170
		skin_button.disabled = not unlocked_skin
		skin_button.pressed.connect(func():
			SaveManager.data.selected_skin = skin_id
			SaveManager.save_current()
			NetworkManager.update_local_profile()
			_apply_avatar_tint(_local_model, str(SaveManager.data.selected_character), skin_id)
			_open_station("crypt")
		)
		s_row.add_child(skin_button)

func _fill_inventory_ui() -> void:
	var hero_id := str(SaveManager.data.get("selected_character", CharacterData.DEFAULT_HERO))
	var hero: Dictionary = CharacterData.get_char(hero_id)
	_modal_title.text = "JÄGERAUSRÜSTUNG  /  " + str(hero.get("name", hero_id)).to_upper()
	var intro := Label.new()
	intro.text = "BEUTE WIRD DEM JÄGER ZUGEORDNET, DER SIE AUFGESAMMELT HAT. KLICK AUF EINEN GEGENSTAND, UM IHN AUSZURÜSTEN."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.add_theme_font_size_override("font_size", 12)
	intro.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	_modal_content.add_child(intro)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_content.add_child(columns)

	var gear_column := VBoxContainer.new()
	gear_column.custom_minimum_size.x = 390
	gear_column.add_theme_constant_override("separation", 8)
	columns.add_child(gear_column)
	var gear_heading := Label.new()
	gear_heading.text = "AUSGERÜSTET"
	gear_heading.add_theme_font_size_override("font_size", 13)
	gear_heading.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	gear_column.add_child(gear_heading)
	var inventory := SaveManager.get_hero_inventory(hero_id)
	var equipped: Dictionary = inventory.equipped
	for slot in EquipmentData.SLOT_NAMES.keys():
		var card := PanelContainer.new()
		card.custom_minimum_size.y = 68
		card.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_IRON, Color(0.035, 0.03, 0.05, 0.92), 1, 10))
		gear_column.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var slot_item: Dictionary = equipped.get(slot, {})
		if not slot_item.is_empty():
			var slot_icon := TextureRect.new()
			slot_icon.custom_minimum_size = Vector2(48, 48)
			slot_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			slot_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			slot_icon.texture = SpriteFactory.get_loot_icon(str(slot_item.get("icon", "loot_charm")))
			row.add_child(slot_icon)
		var copy := VBoxContainer.new()
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(copy)
		var slot_label := Label.new()
		slot_label.text = str(EquipmentData.SLOT_NAMES[slot]).to_upper()
		slot_label.add_theme_font_size_override("font_size", 9)
		slot_label.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		copy.add_child(slot_label)
		var item_label := Label.new()
		if slot_item.is_empty():
			item_label.text = "Leer"
			item_label.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		else:
			item_label.text = "%s  ·  %s" % [str(slot_item.get("name", "Relikt")), str(slot_item.get("bonus_text", ""))]
			item_label.add_theme_color_override("font_color", EquipmentData.get_rarity_color(int(slot_item.get("rarity", 0))))
		item_label.add_theme_font_size_override("font_size", 11)
		copy.add_child(item_label)
		if not slot_item.is_empty():
			var slot_id := str(slot)
			var unequip_button := GothicTheme.make_gothic_button("Ablegen", false, 32)
			unequip_button.pressed.connect(func():
				SaveManager.unequip_inventory_slot(hero_id, slot_id)
				NetworkManager.update_local_profile()
				_open_station("inventory")
			)
			row.add_child(unequip_button)

	var item_column := VBoxContainer.new()
	item_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_column.add_theme_constant_override("separation", 8)
	columns.add_child(item_column)
	var item_heading := Label.new()
	item_heading.text = "RUCKSACK  ·  %d GEGENSTÄNDE" % inventory.items.size()
	item_heading.add_theme_font_size_override("font_size", 13)
	item_heading.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	item_column.add_child(item_heading)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	item_column.add_child(list)
	if inventory.items.is_empty():
		var empty := Label.new()
		empty.text = "Noch keine Ausrüstung gefunden.\nElite-Gegner und Weltbosse lassen Relikte fallen."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size.y = 60
		empty.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		list.add_child(empty)
	else:
		for i in range(inventory.items.size()):
			var item: Dictionary = inventory.items[i]
			var rarity := int(item.get("rarity", EquipmentData.Rarity.COMMON))
			var slot_name := str(EquipmentData.SLOT_NAMES.get(str(item.get("slot", "")), "Relikt"))
			var item_row := HBoxContainer.new()
			item_row.add_theme_constant_override("separation", 8)
			list.add_child(item_row)
			var icon := TextureRect.new()
			icon.custom_minimum_size = Vector2(60, 60)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture = SpriteFactory.get_loot_icon(str(item.get("icon", "loot_charm")))
			item_row.add_child(icon)
			var equip_button := GothicTheme.make_gothic_button("%s  ·  %s\n%s  |  %s" % [EquipmentData.RARITY_NAMES.get(rarity, "Beute").to_upper(), str(item.get("name", "Relikt")), slot_name.to_upper(), str(item.get("bonus_text", ""))], false, 56)
			equip_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			equip_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			equip_button.add_theme_color_override("font_color", EquipmentData.get_rarity_color(rarity))
			equip_button.tooltip_text = str(item.get("desc", ""))
			var item_index := i
			equip_button.pressed.connect(func():
				SaveManager.equip_inventory_item(hero_id, item_index)
				NetworkManager.update_local_profile()
				_open_station("inventory")
			)
			item_row.add_child(equip_button)

	var back_button := GothicTheme.make_gothic_button("Zur Heldenkrypta", false, 36)
	back_button.pressed.connect(func(): _open_station("crypt"))
	_modal_content.add_child(back_button)

func _fill_codex_ui() -> void:
	_modal_title.text = "Blutarchiv  ·  Chronik"
	_codex_category = "Alle"
	_codex_status = "Alle"
	_codex_query = ""
	_codex_selected_id = ""
	_codex_selected_evo = ""

	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(0, 420)
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modal_content.add_child(tabs)

	var achievement_page := VBoxContainer.new()
	achievement_page.name = "Erfolge"
	achievement_page.add_theme_constant_override("separation", 10)
	tabs.add_child(achievement_page)
	_build_achievement_tab(achievement_page)

	var evolution_page := HBoxContainer.new()
	evolution_page.name = "Waffen"
	evolution_page.add_theme_constant_override("separation", 14)
	tabs.add_child(evolution_page)
	_build_evolution_tab(evolution_page)

	_refresh_codex_achievements()
	_refresh_codex_evolutions()

func _build_achievement_tab(parent: VBoxContainer) -> void:
	var unlocked := AchievementManager.get_unlocked_count()
	var total := AchievementManager.catalog.size()
	var progress_row := HBoxContainer.new()
	var progress_title := Label.new()
	progress_title.text = "Freigeschaltet  %d / %d" % [unlocked, total]
	progress_title.custom_minimum_size = Vector2(190, 24)
	progress_title.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	progress_row.add_child(progress_title)
	var progress_bar := ProgressBar.new()
	progress_bar.show_percentage = false
	progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_bar.value = float(unlocked) / maxf(float(total), 1.0) * 100.0
	progress_row.add_child(progress_bar)
	parent.add_child(progress_row)

	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 8)
	parent.add_child(filters)
	var search := LineEdit.new()
	search.placeholder_text = "Chronik durchsuchen"
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(value: String):
		_codex_query = value.strip_edges().to_lower()
		_refresh_codex_achievements()
	)
	filters.add_child(search)

	var category_filter := OptionButton.new()
	category_filter.custom_minimum_size = Vector2(140, 0)
	var categories: Array[String] = ["Alle"]
	for entry in AchievementManager.catalog:
		var category := str(entry.category)
		if not categories.has(category):
			categories.append(category)
	for category in categories:
		category_filter.add_item(category)
	category_filter.select(0)
	category_filter.item_selected.connect(func(index: int):
		_codex_category = category_filter.get_item_text(index)
		_refresh_codex_achievements()
	)
	filters.add_child(category_filter)

	var status_filter := OptionButton.new()
	status_filter.custom_minimum_size = Vector2(125, 0)
	for status in ["Alle", "Offen", "Erledigt"]:
		status_filter.add_item(status)
	status_filter.select(0)
	status_filter.item_selected.connect(func(index: int):
		_codex_status = status_filter.get_item_text(index)
		_refresh_codex_achievements()
	)
	filters.add_child(status_filter)

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	parent.add_child(columns)
	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(300, 0)
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(list_scroll)
	_codex_achievement_list = VBoxContainer.new()
	_codex_achievement_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_achievement_list.add_theme_constant_override("separation", 5)
	list_scroll.add_child(_codex_achievement_list)

	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_IRON, Color(0.035, 0.02, 0.05, 0.88), 1, 16))
	columns.add_child(detail_panel)
	_codex_achievement_detail = VBoxContainer.new()
	_codex_achievement_detail.add_theme_constant_override("separation", 10)
	detail_panel.add_child(_codex_achievement_detail)

func _refresh_codex_achievements() -> void:
	if not is_instance_valid(_codex_achievement_list):
		return
	for child in _codex_achievement_list.get_children():
		child.queue_free()
	var selected: Dictionary = {}
	var first_match: Dictionary = {}
	var match_count := 0
	for entry in AchievementManager.catalog:
		var done := AchievementManager.is_unlocked(str(entry.id))
		if _codex_category != "Alle" and str(entry.category) != _codex_category:
			continue
		if _codex_status == "Offen" and done:
			continue
		if _codex_status == "Erledigt" and not done:
			continue
		var is_hidden := bool(entry.secret) and not done
		var title := "Versiegelter Eintrag" if is_hidden else str(entry.title)
		if not _codex_query.is_empty() and not (title.to_lower().contains(_codex_query) or str(entry.category).to_lower().contains(_codex_query)):
			continue
		match_count += 1
		if first_match.is_empty():
			first_match = entry
		if str(entry.id) == _codex_selected_id:
			selected = entry
		var row := GothicTheme.make_gothic_button(("✓  " if done else "○  ") + title, str(entry.id) == _codex_selected_id, 42)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if done:
			row.add_theme_color_override("font_color", Color(0.62, 0.9, 0.68))
		elif is_hidden:
			row.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		var achievement_id := str(entry.id)
		row.pressed.connect(func():
			_codex_selected_id = achievement_id
			_refresh_codex_achievements()
		)
		_codex_achievement_list.add_child(row)

	if match_count == 0:
		var empty := Label.new()
		empty.text = "Keine passenden Einträge."
		empty.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		_codex_achievement_list.add_child(empty)
		_clear_codex_detail(_codex_achievement_detail, "Keine Einträge gefunden.")
		return
	if selected.is_empty():
		selected = first_match
	_codex_selected_id = str(selected.id)
	_show_achievement_detail(selected)

func _show_achievement_detail(entry: Dictionary) -> void:
	_clear_codex_detail(_codex_achievement_detail)
	var done := AchievementManager.is_unlocked(str(entry.id))
	var secret_locked := bool(entry.secret) and not done
	var heading := Label.new()
	heading.text = "Versiegelter Eintrag" if secret_locked else str(entry.title)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", 22)
	heading.add_theme_color_override("font_color", GothicTheme.COL_GOLD if done else GothicTheme.COL_TEXT)
	_codex_achievement_detail.add_child(heading)
	var category := Label.new()
	category.text = "%s  ·  %s" % ["Abgeschlossen" if done else "Noch offen", str(entry.category)]
	category.add_theme_color_override("font_color", Color(0.62, 0.9, 0.68) if done else GothicTheme.COL_TEXT_MUTED)
	_codex_achievement_detail.add_child(category)
	_codex_achievement_detail.add_child(HSeparator.new())
	var description := Label.new()
	description.text = "Dieser Eintrag bleibt verborgen." if secret_locked else str(entry.desc)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.y = 54
	_codex_achievement_detail.add_child(description)
	var tracked := _achievement_progress(entry) if not secret_locked else {}
	if not tracked.is_empty():
		var current := int(tracked.current)
		var target := int(tracked.target)
		var progress_text := Label.new()
		progress_text.text = "%s  ·  %s / %s" % [str(tracked.label), _format_codex_number(current), _format_codex_number(target)]
		progress_text.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		_codex_achievement_detail.add_child(progress_text)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.value = 100.0 if done else clampf(float(current) / maxf(float(target), 1.0) * 100.0, 0.0, 100.0)
		_codex_achievement_detail.add_child(bar)
	_codex_achievement_detail.add_child(HSeparator.new())
	if not secret_locked:
		var reward := Label.new()
		reward.text = "Belohnung  ·  %d Gold" % int(entry.gold)
		reward.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
		_codex_achievement_detail.add_child(reward)
		var unlock_text := _codex_unlock_text(str(entry.unlock))
		if not unlock_text.is_empty():
			var unlock_label := Label.new()
			unlock_label.text = "Freischaltung  ·  " + unlock_text
			unlock_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_codex_achievement_detail.add_child(unlock_label)

func _achievement_progress(entry: Dictionary) -> Dictionary:
	var achievement_id := str(entry.id)
	var current := 0
	var target := 0
	var label := ""
	if achievement_id.begins_with("kills_"):
		current = int(SaveManager.data.stats.total_kills)
		target = int(achievement_id.get_slice("_", 1))
		label = "Gegner besiegt"
	elif achievement_id.begins_with("tier_kill_"):
		current = int(SaveManager.data.stats.total_kills)
		target = int(achievement_id.get_slice("_", 2)) * 250
		label = "Gegner besiegt"
	elif achievement_id.begins_with("blood_"):
		current = int(SaveManager.data.stats.total_blood_damage)
		target = 5000 if achievement_id.ends_with("5k") else (50000 if achievement_id.ends_with("50k") else 250000)
		label = "Blutschaden"
	elif achievement_id.begins_with("combo_"):
		current = int(SaveManager.data.stats.best_combo)
		target = int(achievement_id.get_slice("_", 1))
		label = "Beste Kombo"
	elif achievement_id.begins_with("coop_combo_"):
		current = int(SaveManager.data.stats.total_coop_combos)
		target = int(achievement_id.get_slice("_", 2))
		label = "Koop-Kombos"
	elif achievement_id.begins_with("coop_revive_"):
		current = int(SaveManager.data.stats.total_revives)
		target = int(achievement_id.get_slice("_", 2))
		label = "Mitspieler wiederbelebt"
	elif achievement_id.begins_with("evo_"):
		current = SaveManager.data.discovered_evolutions.size()
		target = int(achievement_id.get_slice("_", 1))
		label = "Entdeckte Evolutionen"
	if target <= 0:
		return {}
	return {"current": current, "target": target, "label": label}

func _format_codex_number(value: int) -> String:
	var raw := str(value)
	var formatted := ""
	for i in range(raw.length()):
		if i > 0 and (raw.length() - i) % 3 == 0:
			formatted += "."
		formatted += raw.substr(i, 1)
	return formatted

func _codex_unlock_text(unlock_id: String) -> String:
	if unlock_id.begins_with("char:"):
		var character_id := unlock_id.trim_prefix("char:")
		if CharacterData.CHARACTERS.has(character_id):
			return str(CharacterData.CHARACTERS[character_id].name)
		return character_id.replace("_", " ")
	if unlock_id.begins_with("skin:"):
		var skin_id := unlock_id.trim_prefix("skin:")
		if CharacterData.SKINS.has(skin_id):
			return str(CharacterData.SKINS[skin_id].name)
		return skin_id.replace("_", " ")
	return ""

func _clear_codex_detail(detail: VBoxContainer, message: String = "") -> void:
	for child in detail.get_children():
		child.queue_free()
	if not message.is_empty():
		var label := Label.new()
		label.text = message
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		detail.add_child(label)

func _build_evolution_tab(parent: HBoxContainer) -> void:
	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(300, 0)
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(list_scroll)
	_codex_evolution_list = VBoxContainer.new()
	_codex_evolution_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_codex_evolution_list.add_theme_constant_override("separation", 5)
	list_scroll.add_child(_codex_evolution_list)
	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_IRON, Color(0.035, 0.02, 0.05, 0.88), 1, 16))
	parent.add_child(detail_panel)
	_codex_evolution_detail = VBoxContainer.new()
	_codex_evolution_detail.add_theme_constant_override("separation", 10)
	detail_panel.add_child(_codex_evolution_detail)

func _refresh_codex_evolutions() -> void:
	if not is_instance_valid(_codex_evolution_list):
		return
	for child in _codex_evolution_list.get_children():
		child.queue_free()
	var first_id := ""
	for weapon_id in WeaponData.EVOLUTIONS.keys():
		var evolution: Dictionary = WeaponData.EVOLUTIONS[weapon_id]
		var discovered: bool = weapon_id in SaveManager.data.discovered_evolutions
		if first_id.is_empty():
			first_id = str(weapon_id)
		var title := str(evolution.evo_name) if discovered else "Versiegelte Evolution"
		var row := GothicTheme.make_gothic_button(("✓  " if discovered else "○  ") + title, str(weapon_id) == _codex_selected_evo, 48)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if discovered:
			row.add_theme_color_override("font_color", Color(0.62, 0.9, 0.68))
		var selected_id := str(weapon_id)
		row.pressed.connect(func():
			_codex_selected_evo = selected_id
			_refresh_codex_evolutions()
		)
		_codex_evolution_list.add_child(row)
	if _codex_selected_evo.is_empty() or not WeaponData.EVOLUTIONS.has(_codex_selected_evo):
		_codex_selected_evo = first_id
	_show_evolution_detail(_codex_selected_evo)

func _show_evolution_detail(weapon_id: String) -> void:
	_clear_codex_detail(_codex_evolution_detail)
	if not WeaponData.EVOLUTIONS.has(weapon_id):
		return
	var discovered_count := 0
	for evolution_id in WeaponData.EVOLUTIONS.keys():
		if evolution_id in SaveManager.data.discovered_evolutions:
			discovered_count += 1
	var summary := Label.new()
	summary.text = "Entdeckt  %d / %d" % [discovered_count, WeaponData.EVOLUTIONS.size()]
	summary.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	_codex_evolution_detail.add_child(summary)
	_codex_evolution_detail.add_child(HSeparator.new())
	var evolution: Dictionary = WeaponData.EVOLUTIONS[weapon_id]
	var discovered: bool = weapon_id in SaveManager.data.discovered_evolutions
	var heading := Label.new()
	heading.text = str(evolution.evo_name) if discovered else "Versiegelte Evolution"
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", 22)
	heading.add_theme_color_override("font_color", GothicTheme.COL_GOLD if discovered else GothicTheme.COL_TEXT)
	_codex_evolution_detail.add_child(heading)
	_codex_evolution_detail.add_child(HSeparator.new())
	var details := Label.new()
	if discovered:
		details.text = str(evolution.desc)
	else:
		details.text = "Noch nicht entdeckt.\n\nBenötigt eine Waffe auf Stufe 5 und ihr passendes Passiv. Die Evolution erscheint in einer Boss-Truhe."
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_codex_evolution_detail.add_child(details)
	var recipe := Label.new()
	recipe.text = "Waffe  ·  %s\nPassiv  ·  %s" % [str(weapon_id).replace("_", " ").capitalize(), str(evolution.passive).replace("_", " ").capitalize()]
	recipe.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	recipe.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	_codex_evolution_detail.add_child(recipe)
