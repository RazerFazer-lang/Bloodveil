extends CanvasLayer
## Small performance readout in the top-left corner: FPS, frame time, draw calls,
## node count and (during a run) active enemies. Toggle with F3 or in the options.

const REFRESH_S := 0.5

var _label: Label
var _accum := 0.0
var _frames := 0
var _worst_ms := 0.0

func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(8, 6)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color(0.85, 1.0, 0.85))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)
	GraphicsSettings.settings_changed.connect(_sync_visibility)
	_sync_visibility()

func _sync_visibility() -> void:
	visible = bool(GraphicsSettings.get_setting("show_fps"))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		GraphicsSettings.set_setting("show_fps", not visible)
		SaveManager.save_current()

func _process(delta: float) -> void:
	if not visible:
		return
	_accum += delta
	_frames += 1
	_worst_ms = maxf(_worst_ms, delta * 1000.0)
	if _accum < REFRESH_S:
		return
	var avg_ms := _accum * 1000.0 / float(_frames)
	var lines := PackedStringArray([
		"%d FPS   %.1f ms   (max %.1f ms)" % [roundi(1000.0 / avg_ms), avg_ms, _worst_ms],
		"Draw Calls %d   Nodes %d" % [
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		],
		"Grafik: %s" % GraphicsSettings.PRESET_NAMES[GraphicsSettings.get_preset_id()],
	])
	var scene := get_tree().current_scene
	if scene and "active_enemy_count" in scene:
		lines.append("Gegner aktiv: %d" % int(scene.active_enemy_count))
	_label.text = "\n".join(lines)
	_accum = 0.0
	_frames = 0
	_worst_ms = 0.0
