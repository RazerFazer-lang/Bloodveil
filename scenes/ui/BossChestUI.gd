class_name BossChestUI
extends CanvasLayer
## Independent 3D stage keeps the coffer visible even when the arena is paused.
const Art := preload("res://scenes/game3d/TreasureArt.gd")
var _player: Player
var _panel: PanelContainer
var _title: Label
var _subtitle: Label
var _loot_list: VBoxContainer
var _claim_btn: Button
var _stage: SubViewport
var _presentation: SubViewportContainer
var _chest: Art
var _camera: Camera3D
var _sequence: Tween
var _skip: Button
var _elapsed := 0.0

func setup(player_ref: Player) -> void:
	_player = player_ref
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	GameEvents.boss_chest_opened.connect(_on_chest_opened)

func _build_ui() -> void:
	visible = false
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color("070812ee")
	add_child(dim)
	var frame := HBoxContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.position = Vector2(-609,-310)
	frame.size = Vector2(1218,620)
	frame.add_theme_constant_override("separation",0)
	dim.add_child(frame)
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(614,620)
	frame.add_child(slot)
	_presentation = SubViewportContainer.new()
	_presentation.stretch = true
	_presentation.size = slot.custom_minimum_size
	_presentation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(_presentation)
	_stage = SubViewport.new()
	_stage.own_world_3d = true
	_stage.transparent_bg = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_presentation.add_child(_stage)
	_camera = Camera3D.new()
	_camera.fov = 35
	_stage.add_child(_camera)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e6e5ff")
	env.ambient_light_energy = .83
	env.glow_enabled = bool(GraphicsSettings.quality("glow"))
	env.glow_intensity = .66
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_camera.environment = env
	for side in [-1,1]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-38,side*46,0)
		sun.light_energy = 1.65 if side < 0 else .86
		sun.light_color = Color("ffedcc") if side < 0 else Color("cddcff")
		_stage.add_child(sun)
	var center := CenterContainer.new()
	center.custom_minimum_size.x = 604
	frame.add_child(center)
	_panel = PanelContainer.new()
	_panel.theme = GothicTheme.theme
	_panel.custom_minimum_size = Vector2(590,410)
	center.add_child(_panel)
	GothicTheme.illuminate(_panel,GothicTheme.COL_GOLD,26)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",12)
	_panel.add_child(v)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_override("font",GothicTheme.FONT_DISPLAY)
	_title.add_theme_font_size_override("font_size",28)
	v.add_child(_title)
	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size",14)
	v.add_child(_subtitle)
	v.add_child(HSeparator.new())
	_loot_list = VBoxContainer.new()
	_loot_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_loot_list.add_theme_constant_override("separation",8)
	v.add_child(_loot_list)
	_claim_btn = GothicTheme.make_gothic_button("Weiter",true,46)
	_claim_btn.pressed.connect(_close)
	v.add_child(_claim_btn)
	_skip = GothicTheme.make_gothic_button("Überspringen",false,36)
	_skip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_skip.position = Vector2(-90,-65)
	_skip.custom_minimum_size.x = 180
	_skip.pressed.connect(_finish)
	dim.add_child(_skip)

func _process(delta: float) -> void:
	if visible and is_instance_valid(_chest):
		_elapsed += delta
		_chest.pose(_elapsed)
		var slide := smoothstep(.1,1.35,_elapsed)
		_presentation.position.x = 302.*(1.-smoothstep(.73,1.39,_elapsed))
		_camera.position = Vector3(1.43-slide*.55,1.86+slide*.36,3.8+slide*1.03)
		_camera.look_at(Vector3(0,.71+slide*.61,0))

func _finish() -> void:
	if _sequence and _sequence.is_running():
		_sequence.kill()
	_elapsed = maxf(_elapsed,1.4)
	_process(0.0)
	_panel.modulate.a = 1.0
	_skip.visible = false
	_claim_btn.disabled = false
	_claim_btn.grab_focus()

func _on_chest_opened(tier: int,equipment: Dictionary) -> void:
	if visible or not _player or equipment.is_empty():
		return
	get_tree().paused = true
	visible = true
	_elapsed = 0.0
	_chest = Art.new()
	_stage.add_child(_chest)
	_chest.coffer(tier)
	_chest.item(equipment,1.01)
	_chest.beacon(2.26,1.38,.675)
	_process(0.0)
	AudioSynth.play_chest_jingle()
	_panel.modulate.a = 0.0
	_claim_btn.disabled = true
	_skip.visible = true
	_skip.grab_focus()
	_sequence = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_sequence.tween_interval(1.06)
	_sequence.tween_property(_panel,"modulate:a",1.,.47)
	_sequence.tween_callback(_finish)
	for c in _loot_list.get_children():
		c.queue_free()
	var rolls := 5 if randf() < .12 else (3 if randf() < .38 else 1)
	var tint := EquipmentData.get_rarity_color(tier)
	_title.text = Art.NAMES[tier]
	_title.add_theme_color_override("font_color",tint)
	_subtitle.text = EquipmentData.RARITY_NAMES[tier].to_upper()+"   ·   "+("JACKPOT   ×%d" % rolls if rolls>1 else "BEUTE")
	var gold_reward := 45 * rolls
	SaveManager.add_gold(gold_reward,"Boss-Truhe")
	GameEvents.gold_gained.emit(gold_reward)
	SaveManager.add_equipment(equipment,_player.char_id)
	_add_loot_row(str(equipment.name),tint)
	_add_loot_row(str(equipment.bonus_text),Color("eadbc8"))
	_add_loot_row("+%d Gold" % gold_reward,Color("ffc75e"))

	# Check Weapon Evolution first!
	var evo_id := WeaponData.get_available_evolution(_player)
	if evo_id != "":
		var evo_name := _player.evolve_weapon(evo_id)
		_add_loot_row("Evolution  ·  %s" % evo_name, Color(1.0, 0.25, 0.35))
		rolls = maxi(0, rolls - 1)

	for i in range(rolls):
		var choices := WeaponData.generate_upgrade_choices(_player, [], 1, SaveManager.data.get("unlocked_weapons", []))
		if not choices.is_empty():
			var ch: Dictionary = choices[0]
			_player.apply_upgrade(ch)
			var rcol: Color = WeaponData.RARITY_COLORS[ch.rarity]
			_add_loot_row(str(ch.title), rcol)

func _add_loot_row(txt: String, col: Color) -> void:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",17)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color",col)
	_loot_list.add_child(l)

func _close() -> void:
	if not visible or _claim_btn.disabled:
		return
	visible = false
	_chest.queue_free()
	get_tree().paused = false
