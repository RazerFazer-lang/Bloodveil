extends HBoxContainer
## Grauwacht's hero crypt. Selecting a class also changes the loadout on the stage.

signal loadout_changed(hero_id: String, skin_id: String)
signal inventory_requested

const Preview := preload("res://scenes/heroes3d/HeroPreview.gd")
const ROMAN := ["I", "II", "III", "IV"]

var _preview := Preview.new()
var _classes: Dictionary = {}
var _details := VBoxContainer.new()
var _skin := OptionButton.new()
var _hero_id: String
var _skin_id: String

func setup(initial_hero: String, initial_skin: String) -> void:
	_hero_id = initial_hero
	_skin_id = initial_skin
	custom_minimum_size.y = 526
	add_theme_constant_override("separation", 26)
	_build_roster()
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_preview)
	_build_profile()
	_show_hero()

func _label(parent: Control, copy: String, font_size: int, color: Color, display: bool = false) -> Label:
	var label := Label.new()
	label.text = copy
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if display:
		label.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
	parent.add_child(label)
	return label

func _divider(parent: Control) -> void:
	var rule := ColorRect.new()
	rule.color = GothicTheme.COL_IRON
	rule.custom_minimum_size.y = 1
	parent.add_child(rule)

func _build_roster() -> void:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 244
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	_label(column, "KLASSE", 12, GothicTheme.COL_GOLD)
	var group := ButtonGroup.new()
	for i in range(CharacterData.PLAYABLE.size()):
		var id: String = CharacterData.PLAYABLE[i]
		var hero := CharacterData.get_char(id)
		var accent: Color = hero.color
		var button := Button.new()
		button.custom_minimum_size.y = 76
		button.toggle_mode = true
		button.button_group = group
		button.disabled = not SaveManager.data.unlocked_characters.has(id)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.tooltip_text = str(hero.passive)
		var base := StyleBoxFlat.new()
		base.bg_color = Color("181520")
		base.border_width_left = 3
		base.border_color = accent.darkened(0.52)
		button.add_theme_stylebox_override("normal", base)
		var focus := StyleBoxFlat.new()
		focus.draw_center = false
		focus.set_border_width_all(1)
		focus.border_color = GothicTheme.COL_GOLD
		button.add_theme_stylebox_override("focus", focus)
		var active := base.duplicate() as StyleBoxFlat
		active.bg_color = base.bg_color.lerp(accent, 0.21)
		active.border_color = accent.lightened(0.18)
		for state in ["pressed", "hover", "hover_pressed"]:
			button.add_theme_stylebox_override(state, active)
		var number := _label(button, ROMAN[i], 20, accent.lightened(0.35), true)
		number.position = Vector2(8, 24)
		number.size.x = 42
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label(button, str(hero.name), 18, GothicTheme.COL_TEXT, true).position = Vector2(54, 14)
		_label(button, str(hero.role), 12, GothicTheme.COL_TEXT_MUTED).position = Vector2(55, 43)
		button.pressed.connect(_pick.bind(id))
		_classes[id] = button
		column.add_child(button)
	column.add_spacer(false)
	_label(column, "ERSCHEINUNGSBILD", 12, GothicTheme.COL_GOLD)
	_skin.custom_minimum_size.y = 40
	_skin.fit_to_longest_item = false
	_skin.clip_text = true
	_skin.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	column.add_child(_skin)
	for id in CharacterData.SKINS:
		var index := _skin.item_count
		var skin_name := str(CharacterData.SKINS[id].name)
		_skin.add_item(skin_name)
		_skin.set_item_metadata(index, id)
		_skin.set_item_tooltip(index, skin_name)
		_skin.set_item_disabled(index, not SaveManager.data.unlocked_skins.has(id))
		if id == _skin_id:
			_skin.select(index)
	_skin.item_selected.connect(func(index: int):
		_skin_id = str(_skin.get_item_metadata(index))
		_preview.display(_hero_id, _skin_id)
		loadout_changed.emit(_hero_id, _skin_id)
	)
	var inventory := GothicTheme.make_gothic_button("Ausrüstung öffnen", true, 42)
	inventory.pressed.connect(func(): inventory_requested.emit())
	column.add_child(inventory)

func _build_profile() -> void:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 314
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	_details.add_theme_constant_override("separation", 10)
	column.add_child(_details)
	column.add_spacer(false)
	var hint := _label(column, "Ziehen zum Drehen  ·  Doppelklick zentriert", 12, GothicTheme.COL_TEXT_MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	column.add_child(actions)
	var zoom := GothicTheme.make_gothic_button("Nahansicht", false, 42)
	zoom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zoom.pressed.connect(func():
		zoom.text = "Ganzkörper" if _preview.toggle_zoom() else "Nahansicht"
	)
	actions.add_child(zoom)
	var action := GothicTheme.make_gothic_button("Klassenaktion", false, 42)
	action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action.pressed.connect(_preview.play_action)
	actions.add_child(action)

func _pick(id: String) -> void:
	if id != _hero_id:
		_hero_id = id
		AudioSynth.play_ui_click()
		_show_hero()
		loadout_changed.emit(id, _skin_id)
	else:
		_classes[id].set_pressed_no_signal(true)

func _show_hero() -> void:
	_classes[_hero_id].button_pressed = true
	_preview.display(_hero_id, _skin_id)
	for node in _details.get_children():
		_details.remove_child(node)
		node.queue_free()
	var hero := CharacterData.get_char(_hero_id)
	var weapon: Dictionary = WeaponData.get_all_weapons()[WeaponData.primary(_hero_id, SaveManager.get_equipped_items(_hero_id))]
	_label(_details, "PROFILSTUFE %02d" % SaveManager.get_profile_level(), 12, GothicTheme.COL_GOLD)
	_label(_details, str(hero.name), 31, GothicTheme.COL_TEXT, true)
	_label(_details, str(hero.lore), 15, GothicTheme.COL_TEXT_MUTED).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_divider(_details)
	_label(_details, "GRUNDWERTE", 12, GothicTheme.COL_GOLD)
	for entry in [["Lebenspunkte", "hp"], ["Rüstung", "armor"], ["Tempo", "speed"]]:
		var row := HBoxContainer.new()
		_details.add_child(row)
		_label(row, entry[0], 15, GothicTheme.COL_TEXT_MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(row, str(int(hero[entry[1]])), 16, GothicTheme.COL_TEXT)
	_divider(_details)
	_label(_details, "STARTWAFFE", 12, GothicTheme.COL_GOLD)
	_label(_details, weapon.name, 17, GothicTheme.COL_TEXT).tooltip_text = str(weapon.desc)
	_label(_details, "KLASSENBONUS", 12, GothicTheme.COL_GOLD)
	_label(_details, str(hero.passive), 15, GothicTheme.COL_TEXT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
