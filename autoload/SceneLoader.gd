extends CanvasLayer
## Cinematic, world-consistent scene transition.

const TIPS_DE := [
	"Frost und Blitz lösen gemeinsam eine Schockwelle aus.",
	"Fünf Blutungsstapel lassen Gegner in einer Kettenreaktion platzen.",
	"Eine Waffe auf Stufe 5 kann sich mit ihrem passenden Passiv entwickeln.",
	"Gefallene Mitspieler lassen sich im Koop am Grabstein wiederbeleben.",
	"Ein Schrein tauscht einen Teil deiner Lebenskraft gegen mehr Schaden.",
]
const TIPS_EN := [
	"Frost and lightning combine into a shattering shockwave.",
	"Five bleed stacks trigger a chain reaction through nearby enemies.",
	"A level-five weapon can evolve with its matching passive.",
	"Revive fallen teammates at their tombstones in co-op.",
	"A shrine trades some health for more damage during the run.",
]

var _root: Control
var _background: TextureRect
var _fog_overlay: ColorRect
var _title_lbl: Label
var _sub_lbl: Label
var _bar: ProgressBar
var _pct_lbl: Label
var _tip_lbl: Label
var _is_loading: bool = false
var _target_path: String = ""
var _elapsed: float = 0.0
var _min_duration: float = 0.72
var _visual_progress: float = 0.0
var _pan_time: float = 0.0

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = GothicTheme.theme
	add_child(_root)

	_background = TextureRect.new()
	_background.texture = SpriteFactory.tex_menu_bg
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_background.set_anchors_preset(Control.PRESET_FULL_RECT)
	_background.offset_left = -18.0
	_background.offset_top = -10.0
	_background.offset_right = 18.0
	_background.offset_bottom = 10.0
	_root.add_child(_background)

	var shade := ColorRect.new()
	shade.color = Color(0.012, 0.011, 0.02, 0.24)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)

	var left_scrim := TextureRect.new()
	left_scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([
		Color(0.008, 0.01, 0.018, 0.98),
		Color(0.012, 0.012, 0.022, 0.91),
		Color(0.014, 0.013, 0.024, 0.56),
		Color(0.012, 0.01, 0.02, 0.04),
	])
	gradient.offsets = PackedFloat32Array([0.0, 0.36, 0.64, 0.92])
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0, 0.5)
	gradient_texture.fill_to = Vector2(1, 0.5)
	left_scrim.texture = gradient_texture
	left_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_root.add_child(left_scrim)

	_fog_overlay = ColorRect.new()
	_fog_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fog_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fog_material := ShaderMaterial.new()
	fog_material.shader = load("res://shaders/fog_drift.gdshader")
	fog_material.set_shader_parameter("fog_color", Color(0.28, 0.045, 0.12, 0.23))
	fog_material.set_shader_parameter("speed", 0.028)
	_fog_overlay.material = fog_material
	_root.add_child(_fog_overlay)

	var ember_layer := CPUParticles2D.new()
	ember_layer.texture = SpriteFactory.tex_particle_dot
	ember_layer.amount = 28
	ember_layer.lifetime = 7.0
	ember_layer.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	ember_layer.emission_rect_extents = Vector2(620, 12)
	ember_layer.position = Vector2(560, 740)
	ember_layer.direction = Vector2(-0.15, -1.0)
	ember_layer.spread = 18.0
	ember_layer.gravity = Vector2(0, -8)
	ember_layer.initial_velocity_min = 10.0
	ember_layer.initial_velocity_max = 25.0
	ember_layer.scale_amount_min = 0.15
	ember_layer.scale_amount_max = 0.35
	ember_layer.color = Color(1.0, 0.3, 0.16, 0.58)
	_root.add_child(ember_layer)

	var stack := VBoxContainer.new()
	stack.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stack.offset_left = 72.0
	stack.offset_top = -252.0
	stack.offset_right = 592.0
	stack.offset_bottom = -42.0
	stack.add_theme_constant_override("separation", 10)
	_root.add_child(stack)

	var brand := Label.new()
	brand.text = "BLOODVEIL   /   THE HUNT CONTINUES" if Localization.current_lang == "en" else "BLOODVEIL   /   DIE JAGD GEHT WEITER"
	brand.add_theme_font_size_override("font_size", 12)
	brand.add_theme_color_override("font_color", GothicTheme.COL_GOLD)
	stack.add_child(brand)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_override("font", GothicTheme.FONT_DISPLAY)
	_title_lbl.add_theme_font_size_override("font_size", 30)
	_title_lbl.add_theme_color_override("font_color", GothicTheme.COL_TEXT)
	_title_lbl.add_theme_constant_override("outline_size", 3)
	_title_lbl.add_theme_color_override("font_outline_color", Color(0.015, 0.008, 0.018, 0.92))
	stack.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_font_size_override("font_size", 13)
	_sub_lbl.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	stack.add_child(_sub_lbl)

	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 14)
	stack.add_child(progress_row)
	_bar = ProgressBar.new()
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.custom_minimum_size = Vector2(0, 6)
	_bar.max_value = 100.0
	_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.15, 0.12, 0.15, 0.9)
	bar_bg.set_corner_radius_all(3)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = GothicTheme.COL_CRIMSON
	bar_fill.set_corner_radius_all(3)
	_bar.add_theme_stylebox_override("background", bar_bg)
	_bar.add_theme_stylebox_override("fill", bar_fill)
	progress_row.add_child(_bar)
	_pct_lbl = Label.new()
	_pct_lbl.custom_minimum_size = Vector2(42, 18)
	_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pct_lbl.add_theme_font_size_override("font_size", 11)
	_pct_lbl.add_theme_color_override("font_color", GothicTheme.COL_TEXT_MUTED)
	progress_row.add_child(_pct_lbl)

	_tip_lbl = Label.new()
	_tip_lbl.custom_minimum_size.y = 42.0
	_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_lbl.add_theme_font_size_override("font_size", 12)
	_tip_lbl.add_theme_color_override("font_color", Color(0.76, 0.72, 0.76))
	stack.add_child(_tip_lbl)

func load_scene(scene_path: String, title_text: String = "Blutkathedrale", subtitle_text: String = "Die Jagd geht weiter") -> void:
	if _is_loading:
		return
	_is_loading = true
	_target_path = scene_path
	_elapsed = 0.0
	_visual_progress = 0.0
	_title_lbl.text = title_text
	_sub_lbl.text = subtitle_text
	var tips: Array = TIPS_EN if Localization.current_lang == "en" else TIPS_DE
	_tip_lbl.text = str(tips[randi() % tips.size()])
	_background.texture = SpriteFactory.tex_menu_bg
	if scene_path.ends_with("/game/Main.tscn"):
		var biome_id := str(NetworkManager.run_config.get("biome", "verdant_forest"))
		var biome: Dictionary = BiomeData.get_biome(biome_id)
		_background.texture = SpriteFactory.get_biome_key_art(biome_id)
		var weather := Color(biome.get("weather_color", Color(0.18, 0.06, 0.14)))
		weather.a = clampf(float(biome.get("weather_alpha", 0.14)) * 1.35, 0.12, 0.32)
		(_fog_overlay.material as ShaderMaterial).set_shader_parameter("fog_color", weather)
		(_fog_overlay.material as ShaderMaterial).set_shader_parameter("speed", float(biome.get("weather_speed", 0.03)))
		_tip_lbl.text = "%s  ·  %s" % [str(biome.get("boss_name", "")), str(biome.get("long_desc", ""))]
	else:
		(_fog_overlay.material as ShaderMaterial).set_shader_parameter("fog_color", Color(0.28, 0.045, 0.12, 0.23))
		(_fog_overlay.material as ShaderMaterial).set_shader_parameter("speed", 0.028)
	_bar.value = 0.0
	_pct_lbl.text = "0%"
	visible = true
	_root.modulate.a = 0.0
	var fade := create_tween()
	fade.tween_property(_root, "modulate:a", 1.0, 0.26)
	var request_error := ResourceLoader.load_threaded_request(_target_path)
	if request_error != OK:
		_is_loading = false
		_sub_lbl.text = "Szene konnte nicht geladen werden."
		return

func _process(delta: float) -> void:
	_pan_time += delta
	if is_instance_valid(_background):
		_background.position = Vector2(sin(_pan_time * 0.12) * 7.0 - 7.0, cos(_pan_time * 0.16) * 4.0 - 4.0)
	if not _is_loading:
		return
	_elapsed += delta
	var threaded_progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(_target_path, threaded_progress)
	if status == ResourceLoader.THREAD_LOAD_FAILED:
		_is_loading = false
		_sub_lbl.text = "Szene konnte nicht geladen werden."
		return
	var actual_progress := float(threaded_progress[0]) if not threaded_progress.is_empty() else 0.0
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		actual_progress = 1.0
	var time_progress := clampf(_elapsed / _min_duration, 0.0, 1.0)
	_visual_progress = lerpf(_visual_progress, minf(actual_progress, time_progress), minf(1.0, delta * 8.0))
	if status == ResourceLoader.THREAD_LOAD_LOADED and _elapsed >= _min_duration:
		_visual_progress = 1.0
	_bar.value = _visual_progress * 100.0
	_pct_lbl.text = "%d%%" % int(round(_visual_progress * 100.0))
	if status == ResourceLoader.THREAD_LOAD_LOADED and _elapsed >= _min_duration:
		_is_loading = false
		var packed := ResourceLoader.load_threaded_get(_target_path) as PackedScene
		get_tree().paused = false
		if packed:
			get_tree().change_scene_to_packed(packed)
		else:
			get_tree().change_scene_to_file(_target_path)
		var fade := create_tween()
		fade.tween_property(_root, "modulate:a", 0.0, 0.34)
		fade.tween_callback(func(): visible = false)
