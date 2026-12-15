extends Control
## Bloodveil AAA-Indie Dark Fantasy Main Menu
## - Hand-painted Bloodmoon Cathedral Key Art with subtle parallax pan
## - Live drifting crimson mist shader + rising glowing embers
## - Asymmetric left-aligned Gothic layout with forged-iron & crimson-gold buttons
## - Smooth SceneLoader transitions, Live UDP LAN Browser, 3 Save Slots & Settings

var _bg_tex: TextureRect
var _status_lbl: Label
var _lan_panel: PanelContainer
var _lan_list: VBoxContainer
var _ip_edit: LineEdit
var _settings_panel: PanelContainer
var _name_edit: LineEdit
var _gold_lbl: Label
var _pan_time: float = 0.0

func _ready() -> void:
	get_tree().paused = false
	GothicTheme.apply_to(self)
	AudioSynth.set_music_mode("hub")
	AudioSynth.set_ambience_mode("hub")
	_build_background()
	_build_foreground_ui()
	NetworkManager.lan_servers_updated.connect(_on_lan_servers_updated)
	NetworkManager.connection_failed_msg.connect(func(m): _status_lbl.text = "⚠ " + m)

func _build_background() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	clip_contents = true

	# Blender-rendered cathedral key art with a safe area for the menu.
	_bg_tex = TextureRect.new()
	_bg_tex.texture = SpriteFactory.tex_menu_bg
	_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_tex.offset_left = -28
	_bg_tex.offset_top = -18
	_bg_tex.offset_right = 28
	_bg_tex.offset_bottom = 18
	add_child(_bg_tex)

	# Keep controls readable without washing the entire cinematic red.
	var scrim := TextureRect.new()
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.012, 0.014, 0.022, 0.96), Color(0.02, 0.018, 0.028, 0.88), Color(0.02, 0.016, 0.026, 0.1)])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 0.85])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0, 0.5)
	gtex.fill_to = Vector2(1, 0.5)
	scrim.texture = gtex
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(scrim)

	# Animated drifting crimson mist shader
	var fog := ColorRect.new()
	fog.set_anchors_preset(Control.PRESET_FULL_RECT)
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fmat := ShaderMaterial.new()
	fmat.shader = load("res://shaders/fog_drift.gdshader")
	fmat.set_shader_parameter("fog_color", Color(0.30, 0.045, 0.11, 0.24))
	fmat.set_shader_parameter("speed", 0.026)
	fog.material = fmat
	add_child(fog)

	# Rising glowing embers across the Cathedral
	var embers := CPUParticles2D.new()
	embers.texture = SpriteFactory.tex_particle_dot
	embers.position = Vector2(720, 740)
	embers.amount = 55
	embers.lifetime = 6.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(680, 20)
	embers.direction = Vector2(-0.25, -1.0)
	embers.spread = 28.0
	embers.gravity = Vector2(6, -14)
	embers.initial_velocity_min = 25.0
	embers.initial_velocity_max = 70.0
	embers.scale_amount_min = 0.2
	embers.scale_amount_max = 0.55
	embers.color = Color(1.0, 0.35, 0.18, 0.8)
	add_child(embers)

func _build_foreground_ui() -> void:
	# Left Asymmetric Menu Column
	var left_col := VBoxContainer.new()
	left_col.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	left_col.offset_left = 68
	left_col.offset_right = 470
	left_col.offset_top = 80
	left_col.offset_bottom = -60
	left_col.add_theme_constant_override("separation", 12)
	add_child(left_col)

	# Ornate Title Crest
	var crest_sub := Label.new()
	crest_sub.text = Localization.tr_key("menu_eyebrow")
	crest_sub.add_theme_font_size_override("font_size", 12)
	crest_sub.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	left_col.add_child(crest_sub)

	var title := Label.new()
	title.text = "BLOODVEIL"
	title.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
	title.add_theme_font_size_override("font_size", 58)
	title.add_theme_color_override("font_color", GothicTheme.COL_TEXT)
	title.add_theme_constant_override("outline_size", 5)
	title.add_theme_color_override("font_outline_color", Color(0.008, 0.008, 0.014, 0.82))
	left_col.add_child(title)

	var tagline := Label.new()
	tagline.text = Localization.tr_key("menu_tagline")
	tagline.add_theme_font_size_override("font_size", 14)
	tagline.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	left_col.add_child(tagline)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(360, 2)
	divider.color = GothicTheme.COL_CRIMSON
	left_col.add_child(divider)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 14)
	left_col.add_child(spacer)

	# Primary & Secondary Gothic Action Buttons
	var btn_solo := GothicTheme.make_gothic_button(Localization.tr_key("play_solo"), true, 52)
	btn_solo.pressed.connect(func():
		NetworkManager.start_solo()
		SceneLoader.load_scene("res://scenes/hub/HubCathedral.tscn", Localization.tr_key("hub_title").to_upper(), Localization.tr_key("loading_sanctuary"))
	)
	left_col.add_child(btn_solo)

	var btn_host := GothicTheme.make_gothic_button(Localization.tr_key("lan_host"), false, 48)
	btn_host.pressed.connect(func():
		if NetworkManager.host_lan() == OK:
			SceneLoader.load_scene("res://scenes/hub/HubCathedral.tscn", Localization.tr_key("lan_sanctuary"), Localization.tr_key("loading_host"))
	)
	left_col.add_child(btn_host)

	var btn_join := GothicTheme.make_gothic_button(Localization.tr_key("lan_join"), false, 48)
	btn_join.pressed.connect(func():
		_lan_panel.visible = true
		NetworkManager.start_lan_discovery()
		_refresh_lan_list()
	)
	left_col.add_child(btn_join)

	var btn_set := GothicTheme.make_gothic_button(Localization.tr_key("settings"), false, 44)
	btn_set.pressed.connect(func(): _settings_panel.visible = true)
	left_col.add_child(btn_set)

	var btn_lang := GothicTheme.make_gothic_button(Localization.tr_key("lang_btn"), false, 40)
	btn_lang.pressed.connect(func():
		var next_l := "en" if Localization.current_lang == "de" else "de"
		SaveManager.data.settings.language = next_l
		SaveManager.save_current()
		Localization.set_language(next_l)
		get_tree().reload_current_scene()
	)
	left_col.add_child(btn_lang)

	var btn_quit := GothicTheme.make_gothic_button(Localization.tr_key("quit"), false, 40)
	btn_quit.pressed.connect(func(): get_tree().quit())
	left_col.add_child(btn_quit)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	left_col.add_child(_status_lbl)

	# Top-Right Compact Hunter Profile & Save-Slot Card
	var prof_card := PanelContainer.new()
	prof_card.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	prof_card.position = Vector2(-360, 24)
	prof_card.custom_minimum_size = Vector2(336, 118)
	prof_card.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_IRON, Color(0.025, 0.026, 0.04, 0.88), 1, 14))
	add_child(prof_card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	prof_card.add_child(pv)

	var p_row := HBoxContainer.new()
	pv.add_child(p_row)
	var nl := Label.new()
	nl.text = "Name"
	nl.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	p_row.add_child(nl)
	_name_edit = LineEdit.new()
	_name_edit.text = str(SaveManager.data.player_name)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_changed.connect(func(t): SaveManager.data.player_name = t; SaveManager.save_current())
	p_row.add_child(_name_edit)

	_gold_lbl = Label.new()
	_gold_lbl.text = "Slot %d  ·  Gold: %d  ·  Erfolge: %d/%d" % [SaveManager.current_slot, int(SaveManager.data.gold), AchievementManager.get_unlocked_count(), AchievementManager.catalog.size()]
	_gold_lbl.add_theme_font_size_override("font_size", 12)
	_gold_lbl.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	pv.add_child(_gold_lbl)

	var s_row := HBoxContainer.new()
	pv.add_child(s_row)
	for i in range(1, 4):
		var sb := GothicTheme.make_gothic_button("Slot %d" % i, SaveManager.current_slot == i, 28)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sidx: int = i
		sb.pressed.connect(func():
			SaveManager.load_slot(sidx)
			get_tree().reload_current_scene()
		)
		s_row.add_child(sb)
	var bkp := GothicTheme.make_gothic_button("Backup", false, 28)
	bkp.pressed.connect(func(): _status_lbl.text = "✓ Backup: " + SaveManager.export_backup())
	s_row.add_child(bkp)

	# Bottom-Right Version Stamp
	var ver := Label.new()
	ver.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.position = Vector2(-340, -34)
	ver.custom_minimum_size = Vector2(320, 24)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.text = "BLOODVEIL  ·  4-Spieler-Koop"
	ver.add_theme_font_size_override("font_size", 12)
	ver.add_theme_color_override("font_color", Color(0.68, 0.58, 0.65, 0.78))
	add_child(ver)

	_build_lan_modal()
	_build_settings_modal()

func _process(delta: float) -> void:
	_pan_time += delta
	# Gentle breathing cinematic camera drift on the painted Bloodmoon Cathedral
	_bg_tex.position = Vector2(sin(_pan_time * 0.25) * 14.0 - 14.0, cos(_pan_time * 0.18) * 8.0 - 8.0)

func _build_lan_modal() -> void:
	_lan_panel = PanelContainer.new()
	_lan_panel.set_anchors_preset(Control.PRESET_CENTER)
	_lan_panel.position = Vector2(-290, -210)
	_lan_panel.custom_minimum_size = Vector2(580, 420)
	_lan_panel.visible = false
	_lan_panel.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_IRON, GothicTheme.COL_BG_DARK, 1, 20))
	add_child(_lan_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_lan_panel.add_child(v)

	var h := Label.new()
	h.text = "Verfügbare LAN-Spiele"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 20)
	h.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	v.add_child(h)

	_lan_list = VBoxContainer.new()
	_lan_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lan_list.add_theme_constant_override("separation", 8)
	v.add_child(_lan_list)

	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 8)
	v.add_child(ip_row)
	_ip_edit = LineEdit.new()
	_ip_edit.text = "127.0.0.1"
	_ip_edit.placeholder_text = "Host IP (z. B. 127.0.0.1 oder 192.168.1.x)"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_row.add_child(_ip_edit)
	var jbtn := GothicTheme.make_gothic_button("Per IP verbinden", true, 38)
	jbtn.pressed.connect(func():
		_status_lbl.text = "Verbinde zu " + _ip_edit.text + "..."
		NetworkManager.join_lan(_ip_edit.text)
	)
	ip_row.add_child(jbtn)

	var close_b := GothicTheme.make_gothic_button("Schließen", false, 38)
	close_b.pressed.connect(func():
		NetworkManager.stop_lan_discovery()
		_lan_panel.visible = false
	)
	v.add_child(close_b)

func _on_lan_servers_updated(_servers: Dictionary) -> void:
	_refresh_lan_list()

func _refresh_lan_list() -> void:
	for c in _lan_list.get_children():
		c.queue_free()
	if NetworkManager.discovered_servers.is_empty():
		var l := Label.new()
		l.text = "Suche nach offenen Bloodveil LAN-Lobbys (Port 4242)...\nTipp: Für lokalen Multi-Fenster-Test einfach '127.0.0.1' nutzen!"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
		_lan_list.add_child(l)
		return
	for ip in NetworkManager.discovered_servers.keys():
		var info: Dictionary = NetworkManager.discovered_servers[ip]
		var b := GothicTheme.make_gothic_button("%s  ·  %s  ·  %d/%d" % [str(info.host_name), str(ip), int(info.players), int(info.max_players)], true, 42)
		var target_ip: String = str(ip)
		b.pressed.connect(func(): NetworkManager.join_lan(target_ip))
		_lan_list.add_child(b)

func _build_settings_modal() -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	_settings_panel.position = Vector2(-270, -290)
	_settings_panel.custom_minimum_size = Vector2(540, 580)
	_settings_panel.visible = false
	_settings_panel.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_IRON, GothicTheme.COL_BG_DARK, 1, 20))
	add_child(_settings_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_settings_panel.add_child(v)

	var h := Label.new()
	h.text = "Optionen"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 20)
	h.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	v.add_child(h)

	_add_slider(v, "Blut- & Gore-Stärke", "gore_scale", 0.0, 2.0)
	_add_slider(v, "Effekt-Transparenz (Late-Game)", "effect_opacity", 0.2, 1.0)
	_add_slider(v, "Screen-Shake-Stärke", "screen_shake", 0.0, 1.5)
	_add_slider(v, "Musik-Lautstärke", "music_volume", 0.0, 1.0)
	_add_slider(v, "Welt-Atmosphäre", "ambience_volume", 0.0, 1.0)
	_add_slider(v, "SFX-Lautstärke", "sfx_volume", 0.0, 1.0)

	var ann_cb := CheckBox.new()
	ann_cb.text = "Düsterer Announcer aktiviert (BLOODLUST / S-RANK)"
	ann_cb.button_pressed = bool(SaveManager.data.settings.get("announcer_enabled", true))
	ann_cb.toggled.connect(func(on): SaveManager.data.settings.announcer_enabled = on; SaveManager.save_current())
	v.add_child(ann_cb)

	_build_graphics_options(v)

	var close_b := GothicTheme.make_gothic_button("Speichern & Schließen", true, 42)
	close_b.pressed.connect(func(): SaveManager.save_current(); _settings_panel.visible = false)
	v.add_child(close_b)

func _build_graphics_options(parent: Control) -> void:
	var head := Label.new()
	head.text = "Grafik"
	head.add_theme_font_size_override("font_size", 16)
	head.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	parent.add_child(head)

	var preset_opt := OptionButton.new()
	for preset_id in GraphicsSettings.PRESET_ORDER:
		preset_opt.add_item(GraphicsSettings.PRESET_NAMES[preset_id])
	preset_opt.selected = GraphicsSettings.PRESET_ORDER.find(GraphicsSettings.get_preset_id())
	preset_opt.item_selected.connect(func(idx): GraphicsSettings.set_setting("graphics_preset", GraphicsSettings.PRESET_ORDER[idx]))
	_add_option_row(parent, "Grafikstufe (wirkt ab dem nächsten Lauf)", preset_opt)

	var limit_opt := OptionButton.new()
	for fps in GraphicsSettings.FPS_LIMITS:
		limit_opt.add_item("Unbegrenzt" if fps == 0 else "%d FPS" % fps)
	limit_opt.selected = maxi(0, GraphicsSettings.FPS_LIMITS.find(int(GraphicsSettings.get_setting("fps_limit"))))
	limit_opt.item_selected.connect(func(idx): GraphicsSettings.set_setting("fps_limit", GraphicsSettings.FPS_LIMITS[idx]))
	_add_option_row(parent, "Bildraten-Limit", limit_opt)

	var vsync_cb := CheckBox.new()
	vsync_cb.text = "VSync"
	vsync_cb.button_pressed = bool(GraphicsSettings.get_setting("vsync"))
	vsync_cb.toggled.connect(func(on): GraphicsSettings.set_setting("vsync", on))
	parent.add_child(vsync_cb)

	var fps_cb := CheckBox.new()
	fps_cb.text = "FPS-Anzeige (F3)"
	fps_cb.button_pressed = bool(GraphicsSettings.get_setting("show_fps"))
	fps_cb.toggled.connect(func(on): GraphicsSettings.set_setting("show_fps", on))
	GraphicsSettings.settings_changed.connect(func():
		if is_instance_valid(fps_cb):
			fps_cb.set_pressed_no_signal(bool(GraphicsSettings.get_setting("show_fps"))))
	parent.add_child(fps_cb)

func _add_option_row(parent: Control, label_txt: String, control: Control) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = label_txt
	l.custom_minimum_size = Vector2(250, 24)
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)

func _add_slider(parent: Control, label_txt: String, key: String, min_v: float, max_v: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = label_txt
	l.custom_minimum_size = Vector2(250, 24)
	row.add_child(l)
	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = 0.05
	sl.value = float(SaveManager.data.settings.get(key, 1.0))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(val): SaveManager.data.settings[key] = val; AudioSynth.update_volumes())
	row.add_child(sl)
