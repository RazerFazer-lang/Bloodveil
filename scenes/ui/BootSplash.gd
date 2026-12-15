extends Control
## Branded startup transition with async menu loading and an offscreen shader warmup pass.

const MENU_SCENE := "res://scenes/ui/MainMenu.tscn"
const MIN_BOOT_SECONDS := 1.2

var _progress: ProgressBar
var _progress_label: Label
var _status: Label
var _background: TextureRect
var _elapsed := 0.0
var _pan := 0.0
var _transitioning := false
var _warmup_viewport: SubViewport

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = GothicTheme.theme
	_build_screen()
	_build_shader_warmup()
	var request_error := ResourceLoader.load_threaded_request(MENU_SCENE)
	if request_error != OK:
		_status.text = "Der Startbildschirm konnte nicht geladen werden."

func _build_screen() -> void:
	_background = TextureRect.new()
	_background.texture = SpriteFactory.tex_menu_bg
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_background.offset_left = -16.0
	_background.offset_right = 16.0
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_background)

	var shade := ColorRect.new()
	shade.color = Color(0.012, 0.014, 0.024, 0.58)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var stack := VBoxContainer.new()
	stack.set_anchors_preset(Control.PRESET_CENTER)
	stack.position = Vector2(-270, -74)
	stack.custom_minimum_size = Vector2(540, 148)
	stack.add_theme_constant_override("separation", 12)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(stack)

	var eyebrow := Label.new()
	eyebrow.text = "A CO-OP SURVIVOR EXPERIENCE"
	eyebrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyebrow.add_theme_font_size_override("font_size", 11)
	eyebrow.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	stack.add_child(eyebrow)

	var title := Label.new()
	title.text = "BLOODVEIL"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", GothicTheme.COL_TEXT)
	title.add_theme_constant_override("outline_size", 4)
	title.add_theme_color_override("font_outline_color", Color(0.008, 0.006, 0.016, 0.85))
	stack.add_child(title)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(190, 2)
	line.color = GothicTheme.COL_CRIMSON
	line.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(line)

	_status = Label.new()
	_status.text = "Bereite die Jagd vor …"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	stack.add_child(_status)

	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 10)
	stack.add_child(progress_row)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(450, 8)
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.max_value = 100.0
	_progress.show_percentage = false
	progress_row.add_child(_progress)
	_progress_label = Label.new()
	_progress_label.text = "0%"
	_progress_label.custom_minimum_size.x = 40
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress_label.add_theme_font_size_override("font_size", 11)
	_progress_label.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	progress_row.add_child(_progress_label)

func _build_shader_warmup() -> void:
	_warmup_viewport = SubViewport.new()
	_warmup_viewport.name = "ShaderWarmupViewport"
	_warmup_viewport.size = Vector2i(320, 180)
	_warmup_viewport.transparent_bg = true
	_warmup_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_warmup_viewport)
	var stage := Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warmup_viewport.add_child(stage)

	var fog := ColorRect.new()
	fog.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fog_material := ShaderMaterial.new()
	fog_material.shader = load("res://shaders/fog_drift.gdshader")
	fog_material.set_shader_parameter("fog_color", Color(0.2, 0.05, 0.12, 0.28))
	fog.material = fog_material
	stage.add_child(fog)

	var biome_fog := ColorRect.new()
	biome_fog.position = Vector2(18, 12)
	biome_fog.size = Vector2(284, 156)
	var biome_fog_material := ShaderMaterial.new()
	biome_fog_material.shader = load("res://shaders/biome_fog.gdshader")
	biome_fog_material.set_shader_parameter("fog_color", Color(0.34, 0.12, 0.2, 0.32))
	biome_fog.material = biome_fog_material
	stage.add_child(biome_fog)

	var portal := ColorRect.new()
	portal.position = Vector2(64, 18)
	portal.size = Vector2(148, 148)
	var portal_material := ShaderMaterial.new()
	portal_material.shader = load("res://shaders/blood_portal.gdshader")
	portal.material = portal_material
	stage.add_child(portal)

	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	var vignette_material := ShaderMaterial.new()
	vignette_material.shader = load("res://shaders/vignette_bloodlust.gdshader")
	vignette.material = vignette_material
	stage.add_child(vignette)

	var sprite := TextureRect.new()
	sprite.position = Vector2(246, 94)
	sprite.size = Vector2(36, 58)
	sprite.texture = SpriteFactory.sheet_hero
	sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sprite.material = ShaderMaterial.new()
	(sprite.material as ShaderMaterial).shader = load("res://shaders/hit_flash.gdshader")
	stage.add_child(sprite)

func _process(delta: float) -> void:
	_elapsed += delta
	_pan += delta
	_background.position = Vector2(sin(_pan * 0.11) * 7.0 - 7.0, cos(_pan * 0.13) * 4.0 - 4.0)
	var threaded_progress: Array = []
	var load_status := ResourceLoader.load_threaded_get_status(MENU_SCENE, threaded_progress)
	if load_status == ResourceLoader.THREAD_LOAD_FAILED:
		_status.text = "Laden fehlgeschlagen. Bitte starte das Spiel erneut."
		return
	var resource_progress := float(threaded_progress[0]) if not threaded_progress.is_empty() else 0.0
	var warmup_progress := clampf(_elapsed / MIN_BOOT_SECONDS, 0.0, 1.0)
	var progress := minf(resource_progress, warmup_progress)
	if load_status == ResourceLoader.THREAD_LOAD_LOADED and _elapsed >= MIN_BOOT_SECONDS:
		progress = 1.0
	_progress.value = progress * 100.0
	_progress_label.text = "%d%%" % int(round(progress * 100.0))
	if _elapsed < 0.28:
		_status.text = "Kompiliere Nachtnebel und Portale …"
	elif _elapsed < 0.62:
		_status.text = "Wärme Kampfeffekte vor …"
	else:
		_status.text = "Lade Zuflucht und Jägerprofil …"
	if load_status == ResourceLoader.THREAD_LOAD_LOADED and _elapsed >= MIN_BOOT_SECONDS and not _transitioning:
		_transitioning = true
		var menu := ResourceLoader.load_threaded_get(MENU_SCENE) as PackedScene
		if menu:
			var fade := create_tween()
			fade.tween_property(self, "modulate:a", 0.0, 0.28)
			fade.tween_callback(func(): get_tree().change_scene_to_packed(menu))
		else:
			_transitioning = false
			_status.text = "Der Startbildschirm konnte nicht geöffnet werden."
