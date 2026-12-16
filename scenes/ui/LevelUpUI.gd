class_name LevelUpUI
extends CanvasLayer
## Gothic Level-Up Selection Overlay: 3 Cards, Rarity Glow, Evolution Hints, Reroll, Ban & 15s Co-op Timer!

var _player: Player
var _main: Node
var _panel: PanelContainer
var _cards_box: HBoxContainer
var _reroll_btn: Button
var _title_lbl: Label
var _timer_lbl: Label
var _banned_ids: Array[String] = []
var _pending_levels: int = 0
var _coop_timer: float = 15.0
var _current_choices: Array[Dictionary] = []

func setup(player_ref: Player, main_ref: Node = null) -> void:
	_player = player_ref
	_main = main_ref
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	GameEvents.player_leveled_up.connect(_on_level_up)

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.01, 0.04, 0.72)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.theme = GothicTheme.theme
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.position = Vector2(-460, -260)
	_panel.custom_minimum_size = Vector2(920, 520)
	GothicTheme.illuminate(_panel, GothicTheme.COL_GOLD, 22)
	dim.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	_panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
	_title_lbl.add_theme_font_size_override("font_size", 29)
	_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	vbox.add_child(_title_lbl)

	_timer_lbl = Label.new()
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_lbl.add_theme_font_size_override("font_size", 14)
	_timer_lbl.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	vbox.add_child(_timer_lbl)

	_cards_box = HBoxContainer.new()
	_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_box.add_theme_constant_override("separation", 16)
	_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_cards_box)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(footer)

	_reroll_btn = GothicTheme.make_gothic_button("Neu würfeln", false, 38)
	_reroll_btn.custom_minimum_size = Vector2(220, 38)
	_reroll_btn.pressed.connect(_on_reroll)
	footer.add_child(_reroll_btn)

	visible = false

func _process(delta: float) -> void:
	if not visible or not NetworkManager.is_multiplayer_active:
		return
	_coop_timer -= delta
	_timer_lbl.text = "LAN-Koop Auswahl-Timer: %.1fs" % maxf(0.0, _coop_timer)
	if _coop_timer <= 0.0 and not _current_choices.is_empty():
		_choose(_current_choices[0])

func _on_level_up(new_level: int) -> void:
	_pending_levels += 1
	if not visible:
		_open_selection(new_level)

func _open_selection(lvl: int) -> void:
	get_tree().paused = true
	visible = true
	_coop_timer = 15.0
	_timer_lbl.visible = NetworkManager.is_multiplayer_active
	_title_lbl.text = Localization.tr_key("level_up") % lvl
	_panel.modulate = Color(1.65, 1.35, 1.04, 0.16)
	create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(_panel, "modulate", Color.WHITE, 0.34)
	_populate_cards()

func _populate_cards() -> void:
	for c in _cards_box.get_children():
		c.queue_free()

	_reroll_btn.text = Localization.tr_key("reroll") % _player.rerolls
	_reroll_btn.disabled = _player.rerolls <= 0

	_current_choices = WeaponData.generate_upgrade_choices(_player, _banned_ids, 3, SaveManager.data.get("unlocked_weapons", []))
	if _current_choices.is_empty():
		_pending_levels = 0
		visible = false
		get_tree().paused = false
		return
	for choice in _current_choices:
		var card := _make_card(choice)
		_cards_box.add_child(card)
		card.modulate.a = 0
		var reveal := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		reveal.tween_property(card, "modulate:a", 1.0, .22).set_delay(.055 * _current_choices.find(choice))

func _make_card(choice: Dictionary) -> Control:
	var rarity_col: Color = WeaponData.RARITY_COLORS[choice.rarity]
	var rarity_name: String = WeaponData.RARITY_NAMES[choice.rarity]

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(254, 330)
	GothicTheme.illuminate(card, rarity_col, 14)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)

	var r_lbl := Label.new()
	r_lbl.text = rarity_name.to_upper()
	r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r_lbl.add_theme_font_size_override("font_size", 12)
	r_lbl.add_theme_color_override("font_color", rarity_col)
	v.add_child(r_lbl)

	var icon_center := CenterContainer.new()
	icon_center.custom_minimum_size = Vector2(0, 100)
	icon_center.draw.connect(_medallion.bind(icon_center, rarity_col))
	v.add_child(icon_center)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(76, 76)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = SpriteFactory.get_ability_icon(str(choice.get("weapon_id", choice.get("passive_id", ""))))
	icon_center.add_child(icon)

	var t_lbl := Label.new()
	t_lbl.text = str(choice.title)
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	t_lbl.add_theme_font_size_override("font_size", 18)
	t_lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.96))
	v.add_child(t_lbl)

	var d_lbl := Label.new()
	d_lbl.text = str(choice.desc)
	d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	d_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_lbl.add_theme_font_size_override("font_size", 13)
	d_lbl.add_theme_color_override("font_color", Color(0.82, 0.8, 0.86))
	v.add_child(d_lbl)

	var pick_btn := GothicTheme.make_gothic_button(Localization.tr_key("select"), true, 38)
	pick_btn.pressed.connect(func(): _choose(choice))
	v.add_child(pick_btn)

	if _player.bans > 0:
		var ban_btn := GothicTheme.make_gothic_button(Localization.tr_key("ban") % _player.bans, false, 28)
		ban_btn.add_theme_font_size_override("font_size", 11)
		ban_btn.pressed.connect(func(): _ban(choice))
		v.add_child(ban_btn)

	return card

func _medallion(holder: CenterContainer, col: Color) -> void:
	var mid := holder.size*.5
	for i in range(10):
		holder.draw_circle(mid, 48-i*3, Color(col,.035))
	holder.draw_arc(mid,42,0,TAU,64,Color(col,.62),1,true)
	for j in range(12):
		var angle := j*PI/6
		holder.draw_arc(mid,46,angle+.04,angle+.48,12,Color(col,.4),1,true)
		var d := Vector2.from_angle(angle)
		holder.draw_line(mid+d*42,mid+d*(54 if j%3==0 else 47),col,1,true)

func _choose(choice: Dictionary) -> void:
	_player.apply_upgrade(choice)
	_pending_levels -= 1
	if _pending_levels > 0:
		_open_selection(_player.level)
	else:
		visible = false
		get_tree().paused = false

func _on_reroll() -> void:
	if _player.rerolls <= 0:
		return
	_player.rerolls -= 1
	_populate_cards()

func _ban(choice: Dictionary) -> void:
	if _player.bans <= 0:
		return
	_player.bans -= 1
	_banned_ids.append(str(choice.id))
	_populate_cards()
