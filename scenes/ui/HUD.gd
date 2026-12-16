class_name GothicHUD
extends CanvasLayer
## Full Dark Fantasy Gothic HUD: Team-XP, HP/Stamina/Dash, Combo Rank (D->SS), Bloodlust,
## Boss HP Bar + Phase, Achievement Toast, Announcer Callouts, Co-op Portraits, Minimap & MVP End Screen!

var _player: Player
var _main: Node

var _xp_bar: ProgressBar
var _lvl_label: Label
var _timer_label: Label
var _kills_label: Label
var _hp_bar: ProgressBar
var _hp_text: Label
var _stamina_bar: ProgressBar
var _dash_label: Label
var _aim_label: Label
var _weapons_box: HBoxContainer
var _passives_box: HBoxContainer
var _divider: VSeparator
var _cooldowns := {}
var _coop_box: VBoxContainer

var _combo_panel: VBoxContainer
var _combo_rank_label: Label
var _combo_count_label: Label
var _bloodlust_bar: ProgressBar

var _boss_box: VBoxContainer
var _boss_lbl: Label
var _boss_bar: ProgressBar

var _banner_box: VBoxContainer
var _banner_title: Label
var _banner_sub: Label
var _banner_timer: float = 0.0

var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0

var _vignette_rect: ColorRect
var _vignette_mat: ShaderMaterial
var _minimap: MinimapControl
var _coop_compass: CoopCompass
var _coop_refresh_timer: float = 0.0
var _last_weapons_sig: String = ""

var _end_panel: PanelContainer
var _end_title: Label
var _end_stats: Label
var _endless_btn: Button
var _end_loot_label: Label

func setup(player_ref: Player, main_ref: Node) -> void:
	_player = player_ref
	_main = main_ref
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	GameEvents.combo_updated.connect(_on_combo_updated)
	GameEvents.wave_announced.connect(_on_wave_announced)
	GameEvents.announcer_callout.connect(_on_announcer_callout)
	GameEvents.achievement_unlocked.connect(_on_achievement_unlocked)
	GameEvents.boss_spawned.connect(_on_boss_spawned)
	GameEvents.boss_hp_changed.connect(_on_boss_hp_changed)
	GameEvents.boss_defeated.connect(func(_n): _boss_box.visible = false)
	GameEvents.equipment_looted.connect(_on_equipment_looted)
	GameEvents.character_unlocked.connect(_on_character_unlocked)
	GameEvents.run_finished.connect(_show_end_screen)

func _build_ui() -> void:
	layer = 10

	_vignette_rect = ColorRect.new()
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = load("res://shaders/vignette_bloodlust.gdshader")
	_vignette_rect.material = _vignette_mat
	add_child(_vignette_rect)

	# Top Team-XP Bar
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 4)
	_xp_bar.show_percentage = false
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Color(0.06, 0.04, 0.09, 0.9)
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color(0.22, 0.78, 1.0, 0.95)
	_xp_bar.add_theme_stylebox_override("background", xp_bg)
	_xp_bar.add_theme_stylebox_override("fill", xp_fill)


	# Top Center Timer & Kills
	var top_center := VBoxContainer.new()
	var clock_plate := PanelContainer.new()
	clock_plate.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clock_plate.position = Vector2(-116, 14)
	clock_plate.custom_minimum_size.x = 232
	GothicTheme.illuminate(clock_plate, GothicTheme.COL_GOLD, 10)
	add_child(clock_plate)
	clock_plate.add_child(top_center)
	top_center.add_theme_constant_override("separation", 0)

	_timer_label = Label.new()
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
	_timer_label.add_theme_font_size_override("font_size", 26)
	_timer_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.92))
	_timer_label.add_theme_constant_override("outline_size", 5)
	top_center.add_child(_timer_label)

	_kills_label = Label.new()
	_kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kills_label.add_theme_font_size_override("font_size", 13)
	_kills_label.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	top_center.add_child(_kills_label)

	# Top-Left: Player Status, Weapons & Co-op Teammates
	var left_box := VBoxContainer.new()
	var vitals := PanelContainer.new()
	vitals.position = Vector2(18, 16)
	vitals.custom_minimum_size.x = 294
	GothicTheme.illuminate(vitals)
	add_child(vitals)
	vitals.add_child(left_box)
	left_box.add_theme_constant_override("separation", 6)
	var hero_title := Label.new()
	hero_title.text = str(CharacterData.get_char(_player.char_id).name).to_upper()
	hero_title.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
	hero_title.add_theme_font_size_override("font_size", 19)
	left_box.add_child(hero_title)

	_lvl_label = Label.new()
	_lvl_label.add_theme_font_size_override("font_size", 12)
	_lvl_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	left_box.add_child(_lvl_label)
	left_box.add_child(_xp_bar)

	_hp_bar = _make_bar(Color(0.14, 0.03, 0.05, 0.9), Color(0.82, 0.08, 0.16), 20)
	left_box.add_child(_hp_bar)
	_hp_text = Label.new()
	_hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_text.add_theme_font_size_override("font_size", 12)
	_hp_text.add_theme_constant_override("outline_size", 4)
	_hp_bar.add_child(_hp_text)

	_stamina_bar = _make_bar(Color(0.08, 0.08, 0.12, 0.85), Color(0.92, 0.68, 0.2), 8)
	left_box.add_child(_stamina_bar)

	var hint_row := HBoxContainer.new()
	left_box.add_child(hint_row)
	_dash_label = Label.new()
	_dash_label.add_theme_font_size_override("font_size", 12)
	hint_row.add_child(_dash_label)
	_aim_label = Label.new()
	_aim_label.add_theme_font_size_override("font_size", 12)
	_aim_label.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
	hint_row.add_child(_aim_label)

	_coop_box = VBoxContainer.new()
	left_box.add_child(_coop_box)

	# Bottom skill bar: active weapons and passives remain visible during late-run chaos.
	var skill_panel := PanelContainer.new()
	var dock := CenterContainer.new()
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_top = -115
	dock.offset_bottom = -10
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dock)
	dock.add_child(skill_panel)
	GothicTheme.illuminate(skill_panel, GothicTheme.COL_GOLD, 14)
	var skill_row := HBoxContainer.new()
	skill_row.add_theme_constant_override("separation", 14)
	skill_panel.add_child(skill_row)
	var active_group := VBoxContainer.new()
	active_group.add_theme_constant_override("separation", 3)
	skill_row.add_child(active_group)
	var active_heading := Label.new()
	active_heading.text = str(_player.weapons[_player.primary_weapon].name).to_upper()
	active_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	active_heading.add_theme_font_size_override("font_size", 11)
	active_heading.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	active_group.add_child(active_heading)
	_weapons_box = HBoxContainer.new()
	_weapons_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_weapons_box.custom_minimum_size.x = 128
	_weapons_box.add_theme_constant_override("separation", 5)
	active_group.add_child(_weapons_box)
	_divider = VSeparator.new()
	skill_row.add_child(_divider)
	var passive_group := VBoxContainer.new()
	passive_group.add_theme_constant_override("separation", 3)
	skill_row.add_child(passive_group)
	var passive_heading := Label.new()
	passive_heading.text = "RELIKTE"
	passive_heading.add_theme_font_size_override("font_size", 11)
	passive_heading.add_theme_color_override("font_color", Color(0.67, 0.75, 0.93))
	passive_group.add_child(passive_heading)
	_passives_box = HBoxContainer.new()
	_passives_box.add_theme_constant_override("separation", 5)
	passive_group.add_child(_passives_box)

	# Top-Right: Minimap
	_minimap = MinimapControl.new()
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.position = Vector2(-158, 24)
	_minimap.custom_minimum_size = Vector2(140, 140)
	_minimap.setup(_player, _main)
	add_child(_minimap)

	# Right Side: Combo Rank & Bloodlust
	_combo_panel = VBoxContainer.new()
	_combo_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_combo_panel.position = Vector2(-180, 178)
	_combo_panel.custom_minimum_size = Vector2(162, 100)
	add_child(_combo_panel)

	_combo_rank_label = Label.new()
	_combo_rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_rank_label.add_theme_font_size_override("font_size", 42)
	_combo_rank_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.35))
	_combo_rank_label.add_theme_constant_override("outline_size", 6)
	_combo_panel.add_child(_combo_rank_label)

	_combo_count_label = Label.new()
	_combo_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_count_label.add_theme_font_size_override("font_size", 15)
	_combo_panel.add_child(_combo_count_label)

	_bloodlust_bar = _make_bar(Color(0.12, 0.02, 0.04, 0.9), Color(1.0, 0.12, 0.25), 10)
	_bloodlust_bar.max_value = 100.0
	_combo_panel.add_child(_bloodlust_bar)
	_combo_panel.visible = false

	# Bottom Center: Boss HP Bar
	_boss_box = VBoxContainer.new()
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_boss_box.position = Vector2(-280, -218)
	_boss_box.custom_minimum_size = Vector2(560, 52)
	_boss_box.visible = false
	add_child(_boss_box)
	_boss_lbl = Label.new()
	_boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_lbl.add_theme_font_size_override("font_size", 17)
	_boss_lbl.add_theme_color_override("font_color", Color(1.0, 0.25, 0.32))
	_boss_lbl.add_theme_constant_override("outline_size", 4)
	_boss_box.add_child(_boss_lbl)
	_boss_bar = _make_bar(Color(0.1, 0.02, 0.04, 0.95), Color(0.95, 0.1, 0.2), 18)
	_boss_bar.custom_minimum_size = Vector2(560, 18)
	_boss_box.add_child(_boss_bar)

	# Center Wave / Announcer Banner
	_banner_box = VBoxContainer.new()
	_banner_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_box.position = Vector2(-310, 100)
	_banner_box.custom_minimum_size = Vector2(620, 80)
	_banner_box.visible = false
	add_child(_banner_box)
	_banner_title = Label.new()
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
	_banner_title.add_theme_font_size_override("font_size", 27)
	_banner_title.add_theme_color_override("font_color", Color(1.0, 0.22, 0.32))
	_banner_title.add_theme_constant_override("outline_size", 6)
	_banner_box.add_child(_banner_title)
	_banner_sub = Label.new()
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.add_theme_font_size_override("font_size", 15)
	_banner_box.add_child(_banner_sub)

	# Bottom-Right Achievement Unlock Toast!
	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_toast_panel.position = Vector2(-340, -200)
	_toast_panel.custom_minimum_size = Vector2(320, 70)
	_toast_panel.visible = false
	GothicTheme.illuminate(_toast_panel, GothicTheme.COL_GOLD, 12)
	add_child(_toast_panel)
	_toast_lbl = Label.new()
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_toast_lbl.add_theme_font_size_override("font_size", 13)
	_toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
	_toast_panel.add_child(_toast_lbl)

	_coop_compass = CoopCompass.new()
	_coop_compass.set_anchors_preset(Control.PRESET_FULL_RECT)
	_coop_compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coop_compass.setup(_player, _main)
	add_child(_coop_compass)

	# End-of-Run Victory / Defeat + MVP Stats Panel
	_end_panel = PanelContainer.new()
	_end_panel.theme = GothicTheme.theme
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.position = Vector2(-310, -245)
	_end_panel.custom_minimum_size = Vector2(620, 490)
	_end_panel.visible = false
	GothicTheme.illuminate(_end_panel, GothicTheme.COL_GOLD, 22)
	add_child(_end_panel)

	var ev := VBoxContainer.new()
	ev.alignment = BoxContainer.ALIGNMENT_CENTER
	ev.add_theme_constant_override("separation", 10)
	_end_panel.add_child(ev)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 28)
	ev.add_child(_end_title)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_stats.add_theme_font_size_override("font_size", 15)
	ev.add_child(_end_stats)

	_end_loot_label = Label.new()
	_end_loot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_loot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_end_loot_label.custom_minimum_size.y = 90
	_end_loot_label.add_theme_font_size_override("font_size", 13)
	_end_loot_label.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	ev.add_child(_end_loot_label)

	_endless_btn = GothicTheme.make_gothic_button(Localization.tr_key("endless_continue"), true, 42)
	_endless_btn.pressed.connect(func():
		_end_panel.visible = false
		_main.enable_endless_mode()
	)
	ev.add_child(_endless_btn)

	var hub_btn := GothicTheme.make_gothic_button(Localization.tr_key("return_hub"), false, 42)
	hub_btn.pressed.connect(func(): NetworkManager.return_all_to_hub())
	ev.add_child(hub_btn)

func _make_bar(bg_col: Color, fill_col: Color, h: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(230, h)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.border_color = Color(0.32, 0.24, 0.35)
	bg.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	return bar

func _process(delta: float) -> void:
	if not _player or not _main:
		return

	_xp_bar.max_value = _player.xp_to_next
	_xp_bar.value = _player.xp
	_lvl_label.text = "STUFE %d    ·    %d GOLD    ·    BLUT ×%.2f" % [_player.level, int(SaveManager.data.gold), _player.blood_damage_mult]

	_hp_bar.max_value = _player.max_hp
	_hp_bar.value = _player.hp
	_hp_text.text = "%d / %d HP" % [int(ceil(_player.hp)), int(_player.max_hp)]

	_stamina_bar.max_value = _player.max_stamina
	_stamina_bar.value = _player.stamina

	_dash_label.text = ("[SPACE]  BEREIT     " if _player.dash_cd_timer <= 0.0 else "DASH  %.1fs     " % _player.dash_cd_timer)
	_aim_label.text = "[Q] " + ("AUTO-AIM" if _player.auto_aim else "MAUS-AIM")

	var mins := int(_main.elapsed_time / 60.0)
	var secs := int(_main.elapsed_time) % 60
	_timer_label.text = "%02d:%02d" % [mins, secs]
	_kills_label.text = "%d BESIEGT     ·     %d FEINDE" % [_main.total_kills, _main.active_enemy_count]
	_kills_label.tooltip_text = "%d FPS" % Engine.get_frames_per_second()

	_refresh_weapon_badges()
	for id in _cooldowns:
		var wait := float(_player._weapon_timers.get(id, 0.0))
		var w: Dictionary = _player.weapons[id]
		var interval := maxf(.12, float(w.cooldown) * _player.cooldown_mult * (.72 if _player.bloodlust_active else 1.0) * (.65 if w.evolved else 1.0))
		_cooldowns[id].size.x = 46.0 * clampf(1.0-wait/interval,0,1)
	_coop_refresh_timer -= delta
	if _coop_refresh_timer <= 0.0:
		_coop_refresh_timer = 0.15
		_refresh_coop_box()
	_coop_compass.queue_redraw()

	var low_hp := clampf(1.0 - (_player.hp / maxf(1.0, _player.max_hp)) * 2.5, 0.0, 1.0)
	_vignette_mat.set_shader_parameter("low_hp_intensity", low_hp)
	_vignette_mat.set_shader_parameter("bloodlust_intensity", 1.0 if _player.bloodlust_active else _player.bloodlust_meter * 0.25)

	if _banner_timer > 0.0:
		_banner_timer -= delta
		_banner_box.modulate.a = clampf(_banner_timer * 1.5, 0.0, 1.0)
		if _banner_timer <= 0.0:
			_banner_box.visible = false

	if _toast_timer > 0.0:
		_toast_timer -= delta
		_toast_panel.modulate.a = clampf(_toast_timer * 1.5, 0.0, 1.0)
		if _toast_timer <= 0.0:
			_toast_panel.visible = false

	_minimap.queue_redraw()

func _refresh_weapon_badges() -> void:
	var sig := ""
	for wid in _player.weapons.keys():
		var w: Dictionary = _player.weapons[wid]
		sig += "%s:%d:%s|" % [wid, int(w.level), str(bool(w.evolved))]
	for pid in _player.passives.keys():
		sig += "p:%s:%d|" % [pid, int(_player.passives[pid])]
	if sig == _last_weapons_sig:
		return
	_last_weapons_sig = sig
	_cooldowns.clear()
	for c in _weapons_box.get_children():
		c.queue_free()
	for c in _passives_box.get_children():
		c.queue_free()
	for wid in _player.weapons.keys():
		var w: Dictionary = _player.weapons[wid]
		if int(w.level) <= 0:
			continue
		var level_text := "EVO" if bool(w.evolved) else "Lv.%d" % int(w.level)
		_weapons_box.add_child(_make_skill_slot(str(wid), level_text, Color(w.color), "%s · %s" % [str(w.name), level_text]))
	var has_passive := false
	for passive_id in WeaponData.PASSIVES.keys():
		var level := int(_player.passives.get(passive_id, 0))
		if level <= 0:
			continue
		has_passive = true
		var passive: Dictionary = WeaponData.PASSIVES[passive_id]
		_passives_box.add_child(_make_skill_slot(str(passive_id), "Lv.%d" % level, Color(0.7, 0.78, 0.96), "%s · %s · Stufe %d" % [str(passive.name), str(passive.desc), level]))

	_passives_box.get_parent().visible = has_passive
	_divider.visible = has_passive

func _make_skill_slot(ability_id: String, badge_text: String, tint: Color, tooltip: String) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(48, 52)
	slot.tooltip_text = tooltip
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(46, 46)
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.045, 0.038, 0.06, 0.98)
	frame_style.border_color = tint.darkened(0.18)
	frame_style.set_border_width_all(1)
	frame_style.set_corner_radius_all(7)
	frame.add_theme_stylebox_override("panel", frame_style)
	slot.add_child(frame)
	var icon := TextureRect.new()
	icon.position = Vector2(4, 4)
	icon.size = Vector2(38, 38)
	icon.texture = SpriteFactory.get_ability_icon(ability_id)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)
	var badge := Label.new()
	badge.position = Vector2(0, 35)
	badge.size = Vector2(47, 15)
	badge.text = badge_text
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	badge.add_theme_font_size_override("font_size", 11)
	badge.add_theme_color_override("font_color", Color(1.0, 0.92, 0.8))
	badge.add_theme_constant_override("outline_size", 3)
	badge.add_theme_color_override("font_outline_color", Color(0.02, 0.015, 0.03, 0.95))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(badge)
	if _player.weapons.has(ability_id) and _player.weapons[ability_id].category != "orbital":
		var charge := ColorRect.new()
		charge.color = tint.lightened(.3)
		charge.position.y = 50
		charge.size.y = 2
		charge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(charge)
		_cooldowns[ability_id] = charge
	return slot

func _refresh_coop_box() -> void:
	if _main.remote_players.is_empty():
		return
	for c in _coop_box.get_children():
		c.queue_free()
	for rp in _main.remote_players.values():
		var l := Label.new()
		var dist := int(_player.global_position.distance_to(rp.global_position))
		l.text = "● %s: %s (%dm)" % [rp.player_name, "GRABSTEIN! [Hinrennen]" if rp.is_downed else "%d/%d HP" % [int(rp.hp), int(rp.max_hp)], dist]
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", Color(1.0, 0.25, 0.35) if rp.is_downed else Color(0.55, 0.95, 0.65))
		_coop_box.add_child(l)

func _on_combo_updated(combo_count: int, rank: String, bloodlust_ratio: float, bloodlust_active: bool) -> void:
	_combo_panel.visible = combo_count > 0 or bloodlust_active
	_combo_rank_label.text = rank
	_combo_count_label.text = "%d KOMBO" % combo_count if not bloodlust_active else "BLOODLUST! (%d)" % combo_count
	_bloodlust_bar.value = bloodlust_ratio * 100.0

func _on_wave_announced(title: String, sub: String) -> void:
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	_banner_sub.text = sub
	_banner_box.visible = true
	_banner_box.modulate.a = 1.0
	_banner_timer = 3.2

func _on_announcer_callout(text: String, col: Color) -> void:
	_banner_title.text = text
	_banner_title.add_theme_color_override("font_color", col)
	_banner_sub.text = ""
	_banner_box.visible = true
	_banner_box.modulate.a = 1.0
	_banner_timer = 2.4

func _on_achievement_unlocked(ach: Dictionary) -> void:
	_toast_lbl.text = "%s\n%s · +%d Gold" % [Localization.tr_key("ach_unlocked"), str(ach.title), int(ach.gold)]
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_timer = 4.2

func _on_equipment_looted(item: Dictionary, hero_id: String) -> void:
	if hero_id != _player.char_id:
		return
	var rarity := int(item.get("rarity", EquipmentData.Rarity.COMMON))
	_toast_lbl.text = "%s  ·  %s\n%s" % [EquipmentData.RARITY_NAMES.get(rarity, "Beute").to_upper(), str(item.get("name", "Relikt")), str(item.get("bonus_text", ""))]
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_timer = 3.8

func _on_character_unlocked(character_id: String) -> void:
	var character: Dictionary = CharacterData.get_char(character_id)
	_toast_lbl.text = "NEUER JÄGER FREIGESCHALTET\n%s  ·  Zur Heldenkrypta im Sanktuarium" % str(character.get("name", character_id)).to_upper()
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_timer = 4.5

func _on_boss_spawned(bname: String, mhp: float) -> void:
	_boss_lbl.text = "%s – PHASE 1" % bname
	_boss_bar.max_value = mhp
	_boss_bar.value = mhp
	_boss_box.visible = true

func _on_boss_hp_changed(chp: float, mhp: float, phase: int) -> void:
	_boss_bar.max_value = mhp
	_boss_bar.value = chp
	var base := _boss_lbl.text.split(" – ")[0]
	_boss_lbl.text = "%s – PHASE %d" % [base, phase]

func _show_end_screen(victory: bool) -> void:
	get_tree().paused = true
	SaveManager.save_current()
	_end_title.text = Localization.tr_key("victory") if victory else Localization.tr_key("defeat")
	_end_title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25) if victory else Color(1.0, 0.18, 0.28))
	_endless_btn.visible = victory

	var mins := int(_main.elapsed_time / 60.0)
	var secs := int(_main.elapsed_time) % 60
	var dps := int(float(_player.stats_damage) / maxf(1.0, _main.elapsed_time))
	var mvp_txt := "👑 MVP: %s (%d Schaden!)" % [_player.player_name, _player.stats_damage]
	_end_stats.text = "%s\nZeit: %02d:%02d  |  Level: %d\nKills: %d  |  Max Kombo: %d\nGesamtschaden: %d (%d DPS)\nBlutschaden: %d  |  Revives: %d\nVerdientes Gold: +%d" % [
		mvp_txt, mins, secs, _player.level, _main.total_kills, _main.max_combo,
		_player.stats_damage, dps, _player.stats_blood_damage, _player.stats_revives, _main.run_gold
	]
	var run_loot: Array = SaveManager.data.get("last_run_loot", [])
	var loot_lines: PackedStringArray = []
	for i in range(mini(5, run_loot.size())):
		var item: Dictionary = run_loot[i]
		var rarity := int(item.get("rarity", EquipmentData.Rarity.COMMON))
		loot_lines.append("%s  ·  %s" % [EquipmentData.RARITY_NAMES.get(rarity, "Beute"), str(item.get("name", "Relikt"))])
	if run_loot.size() > 5:
		loot_lines.append("und %d weitere Gegenstände" % (run_loot.size() - 5))
	_end_loot_label.text = "GEFUNDENE AUSRÜSTUNG\n" + ("\n".join(loot_lines) if not loot_lines.is_empty() else "Keine Ausrüstung gefunden")
	_end_panel.visible = true

class MinimapControl extends Control:
	var _p: Player
	var _m: Node
	func setup(p: Player, m: Node) -> void:
		_p = p
		_m = m
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("101119df"), true)
		draw_rect(Rect2(Vector2.ZERO, size), GothicTheme.COL_IRON, false, 2.0)
		for r in [23,46,66]:
			draw_arc(size*.5,r,0,TAU,64,Color("d4b48148"),1,true)
		draw_line(Vector2(70,0),Vector2(70,140),Color("d4b48144"))
		draw_line(Vector2(0,70),Vector2(140,70),Color("d4b48144"))
		draw_string(GothicTheme.FONT_DISPLAY,Vector2(65,14),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12,GothicTheme.COL_GOLD)
		if not _p or not _m:
			return
		var half := size * 0.5
		var scale_f := size.x / (float(_m.arena_half_size) * 2.0)
		for e in _m.enemy_pool:
			if not e.active:
				continue
			var ep: Vector2 = half + e.global_position * scale_f
			if e.is_boss:
				draw_circle(ep, 5.0, Color(1.0, 0.12, 0.22))
			elif e.is_elite:
				draw_circle(ep, 3.5, Color(1.0, 0.78, 0.15))
			else:
				draw_rect(Rect2(ep - Vector2.ONE, Vector2(2, 2)), Color(0.9, 0.15, 0.22, 0.65))
		for rp in _m.remote_players.values():
			var rpp: Vector2 = half + rp.global_position * scale_f
			draw_circle(rpp, 3.5, Color(0.35, 1.0, 0.45))
		var pp: Vector2 = half + _p.global_position * scale_f
		draw_circle(pp, 4.0, Color(0.3, 0.95, 1.0))

class CoopCompass extends Control:
	var _p: Player
	var _m: Node

	func setup(player_ref: Player, main_ref: Node) -> void:
		_p = player_ref
		_m = main_ref

	func _draw() -> void:
		if not is_instance_valid(_p) or not is_instance_valid(_m) or _m.remote_players.is_empty():
			return
		var view_size := get_viewport_rect().size
		var center := view_size * 0.5
		var safe_rect := Rect2(Vector2(50, 86), view_size - Vector2(100, 146))
		safe_rect.size.x = maxf(120.0, safe_rect.size.x)
		safe_rect.size.y = maxf(120.0, safe_rect.size.y)
		var player_ids: Array = _m.remote_players.keys()
		player_ids.sort()
		for i in range(player_ids.size()):
			var teammate: Player = _m.remote_players[player_ids[i]]
			if not is_instance_valid(teammate):
				continue
			var teammate_screen: Vector2 = get_viewport().get_canvas_transform() * teammate.global_position
			var inside_view := Rect2(Vector2.ZERO, view_size).has_point(teammate_screen)
			if inside_view and not teammate.is_downed:
				continue

			var to_teammate := teammate_screen - center
			if to_teammate.length_squared() < 1.0:
				to_teammate = Vector2.UP
			var direction := to_teammate.normalized()
			var marker_pos: Vector2
			if teammate.is_downed and inside_view:
				var downed_pos := teammate_screen + Vector2(0.0, -46.0)
				marker_pos = Vector2(
					clampf(downed_pos.x, safe_rect.position.x, safe_rect.end.x),
					clampf(downed_pos.y, safe_rect.position.y, safe_rect.end.y)
				)
			else:
				var half := safe_rect.size * 0.5
				var edge_scale := minf(half.x / maxf(0.001, absf(direction.x)), half.y / maxf(0.001, absf(direction.y)))
				marker_pos = center + direction * edge_scale

			var accent := Color(1.0, 0.28, 0.36) if teammate.is_downed else Color(0.38, 0.86, 1.0)
			var distance := int(_p.global_position.distance_to(teammate.global_position))
			var title := "REVIVE" if teammate.is_downed else "%dm" % distance
			var tag_size := Vector2(132, 38)
			var tag_pos := marker_pos + Vector2(14, -19)
			if marker_pos.x > center.x:
				tag_pos.x = marker_pos.x - tag_size.x - 14
			tag_pos.x = clampf(tag_pos.x, 6.0, view_size.x - tag_size.x - 6.0)
			tag_pos.y = clampf(tag_pos.y, 6.0, view_size.y - tag_size.y - 6.0)
			var tag_rect := Rect2(tag_pos, tag_size)
			draw_rect(tag_rect, Color(0.025, 0.018, 0.032, 0.9), true)
			draw_rect(tag_rect, Color(accent.r, accent.g, accent.b, 0.82), false, 1.5)
			var arrow_base := marker_pos + direction * 7.0
			var arrow_tip := marker_pos + direction * 16.0
			var arrow_side := Vector2(-direction.y, direction.x) * 5.0
			draw_colored_polygon(PackedVector2Array([arrow_tip, arrow_base + arrow_side, arrow_base - arrow_side]), accent)
			draw_circle(marker_pos, 10.0, Color(0.025, 0.018, 0.032, 0.96))
			draw_circle(marker_pos, 8.0, accent)
			var font := ThemeDB.fallback_font
			var player_name := teammate.player_name.left(14)
			draw_string(font, tag_pos + Vector2(8, 15), player_name, HORIZONTAL_ALIGNMENT_LEFT, tag_size.x - 16, 12, Color(0.94, 0.91, 0.92))
			draw_string(font, tag_pos + Vector2(8, 31), title, HORIZONTAL_ALIGNMENT_LEFT, tag_size.x - 16, 11, accent)
