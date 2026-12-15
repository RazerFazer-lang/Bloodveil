class_name BossChestUI
extends CanvasLayer
## Slot-Machine Fireworks Boss Chest UI (1, 3, or 5 Items + Weapon Evolutions!)

var _player: Player
var _panel: PanelContainer
var _title: Label
var _loot_list: VBoxContainer
var _claim_btn: Button

func setup(player_ref: Player) -> void:
	_player = player_ref
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	GameEvents.boss_chest_opened.connect(_on_chest_opened)

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.01, 0.05, 0.78)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.theme = GothicTheme.theme
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.position = Vector2(-280, -200)
	_panel.custom_minimum_size = Vector2(560, 400)
	_panel.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_GOLD, Color(0.065, 0.025, 0.085, 0.98), 3, 24))
	dim.add_child(_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	_panel.add_child(v)

	_title = Label.new()
	_title.text = "GOLDENE BOSS-TRUHE!"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 28)
	_title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
	v.add_child(_title)

	_loot_list = VBoxContainer.new()
	_loot_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_loot_list.add_theme_constant_override("separation", 10)
	v.add_child(_loot_list)

	_claim_btn = GothicTheme.make_gothic_button("Beute einsammeln und weiter", true, 46)
	_claim_btn.pressed.connect(_close)
	v.add_child(_claim_btn)

	visible = false

func _on_chest_opened(tier: int) -> void:
	if not _player:
		return
	get_tree().paused = true
	visible = true
	AudioSynth.play_chest_jingle()
	for c in _loot_list.get_children():
		c.queue_free()

	# Roll 1, 3, or 5 items!
	var rolls := 5 if (tier >= 2 or randf() < 0.12) else (3 if randf() < 0.38 else 1)
	_title.text = "★ BOSS-TRUHE (%dx JACKPOT!) ★" % rolls if rolls >= 3 else "★ BOSS-TRUHE GEÖFFNET! ★"

	var gold_reward := 45 * rolls
	SaveManager.add_gold(gold_reward, "Boss-Truhe")
	GameEvents.gold_gained.emit(gold_reward)
	_add_loot_row("+%d Gold & Blutkristalle!" % gold_reward, Color(1.0, 0.84, 0.25))
	var equipment := EquipmentData.roll_item(_player.luck, true)
	if not equipment.is_empty():
		SaveManager.add_equipment(equipment, _player.char_id)
		var rarity := int(equipment.get("rarity", EquipmentData.Rarity.COMMON))
		_add_loot_row("%s  ·  %s  ·  %s" % [EquipmentData.RARITY_NAMES[rarity].to_upper(), str(equipment.get("name", "Relikt")), str(equipment.get("bonus_text", ""))], EquipmentData.get_rarity_color(rarity))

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
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", col)
	_loot_list.add_child(l)

func _close() -> void:
	visible = false
	get_tree().paused = false
