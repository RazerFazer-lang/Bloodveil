extends Node
## Reproducible frame-rate benchmark for the run arena.
##
## Loads Main.tscn with a fixed seed, keeps the hero alive, holds the number of
## active enemies at each stage and records every frame time. Results go to a JSON
## file and stdout. The player's save is never written (SaveManager.saving_enabled).
##
## Run:  godot --path . --resolution 1920x1080 res://tools/benchmark/Benchmark.tscn -- --preset=high --out=C:/temp/bench.json
## Args (after "--"): --preset=low|medium|high  --biome=<id>  --out=<file>  --stage-seconds=<s>

const STAGES := [0, 50, 100, 200, 400]
const SETTLE_S := 3.0
const ENEMY_TYPES := ["ghoul", "bat", "mage", "charger", "exploder", "knight"]
const MAX_SPAWNS_PER_FRAME := 25

var _preset := "high"
var _biome := "cursed_graveyard"
var _out_path := "user://benchmark/latest.json"
var _stage_seconds := 8.0

var _main: Node
var _stage_idx := -1
var _stage_time := 0.0
var _type_idx := 0
var _frame_ms := PackedFloat32Array()
var _enemy_counts := PackedInt32Array()
var _draw_calls := PackedInt32Array()
var _max_nodes := 0
var _results: Array[Dictionary] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	SaveManager.saving_enabled = false
	SaveManager.data.settings.graphics_preset = _preset
	SaveManager.data.settings.vsync = false
	SaveManager.data.settings.fps_limit = 0
	GraphicsSettings.apply()
	AudioServer.set_bus_mute(0, true)

	NetworkManager.run_config = {
		"biome": _biome,
		"mode": "standard",
		"difficulty": "normal",
		"tarot": "none",
		"curses": [],
		"seed_val": 1234,
	}
	NetworkManager.start_solo()
	seed(1234)
	_main = (load("res://scenes/game/Main.tscn") as PackedScene).instantiate()
	add_child(_main)
	print("[benchmark] preset=%s biome=%s adapter=%s" % [_preset, _biome, RenderingServer.get_video_adapter_name()])
	_next_stage()

func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := str(arg).trim_prefix("--").split("=", true, 1)
		if parts.size() != 2:
			continue
		match parts[0]:
			"preset":
				if GraphicsSettings.PRESETS.has(parts[1]):
					_preset = parts[1]
			"biome":
				_biome = parts[1]
			"out":
				_out_path = parts[1]
			"stage-seconds":
				_stage_seconds = maxf(2.0, parts[1].to_float())

func _process(delta: float) -> void:
	if _stage_idx < 0 or _stage_idx >= STAGES.size():
		return
	_hold_run_state()
	_stage_time += delta
	if _stage_time <= SETTLE_S:
		return
	_frame_ms.append(delta * 1000.0)
	_enemy_counts.append(int(_main.active_enemy_count))
	_draw_calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	_max_nodes = maxi(_max_nodes, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	if _stage_time >= SETTLE_S + _stage_seconds:
		_finish_stage()
		_next_stage()

## Freezes the regular wave director and keeps the hero alive, then tops the
## enemy count up to the current stage's target.
func _hold_run_state() -> void:
	_main._spawn_timer = 1.0e9
	_main._elite_timer = 1.0e9
	_main._miniboss_timer = 1.0e9
	_main.endboss_spawned = true
	var hero: Node = _main.player
	if is_instance_valid(hero):
		hero.hp = hero.max_hp
		hero.is_downed = false
	var level_ui: Node = _main.level_up_ui
	if level_ui.visible and not level_ui._current_choices.is_empty():
		level_ui._choose(level_ui._current_choices[0])
	var missing: int = int(STAGES[_stage_idx]) - int(_main.active_enemy_count)
	for i in range(mini(missing, MAX_SPAWNS_PER_FRAME)):
		_main._spawn_enemy(ENEMY_TYPES[_type_idx % ENEMY_TYPES.size()], false)
		_type_idx += 1

func _next_stage() -> void:
	_stage_idx += 1
	_stage_time = 0.0
	_frame_ms = PackedFloat32Array()
	_enemy_counts = PackedInt32Array()
	_draw_calls = PackedInt32Array()
	_max_nodes = 0
	if _stage_idx >= STAGES.size():
		_write_results()
		get_tree().quit()

func _finish_stage() -> void:
	var sorted := _frame_ms.duplicate()
	sorted.sort()
	var total_ms := 0.0
	for ms in _frame_ms:
		total_ms += ms
	var frames := _frame_ms.size()
	var avg_ms := total_ms / maxf(1.0, float(frames))
	var result := {
		"target_enemies": int(STAGES[_stage_idx]),
		"avg_active_enemies": _avg_int(_enemy_counts),
		"frames": frames,
		"avg_fps": snappedf(1000.0 / maxf(avg_ms, 0.001), 0.1),
		"low_1pct_fps": snappedf(1000.0 / maxf(_percentile(sorted, 0.99), 0.001), 0.1),
		"avg_frame_ms": snappedf(avg_ms, 0.01),
		"p95_frame_ms": snappedf(_percentile(sorted, 0.95), 0.01),
		"max_frame_ms": snappedf(sorted[frames - 1] if frames > 0 else 0.0, 0.01),
		"avg_draw_calls": _avg_int(_draw_calls),
		"max_nodes": _max_nodes,
	}
	_results.append(result)
	print("[benchmark] %3d Gegner: %6.1f FPS  (1%%-Low %6.1f, %5.2f ms, Draw Calls %d, Nodes %d)" % [
		result.target_enemies, result.avg_fps, result.low_1pct_fps, result.avg_frame_ms, result.avg_draw_calls, result.max_nodes])

func _write_results() -> void:
	var report := {
		"date": Time.get_datetime_string_from_system(),
		"godot": Engine.get_version_info().string,
		"adapter": RenderingServer.get_video_adapter_name(),
		"adapter_vendor": RenderingServer.get_video_adapter_vendor(),
		"renderer": str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")),
		"window": "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"preset": _preset,
		"biome": _biome,
		"stage_seconds": _stage_seconds,
		"stages": _results,
	}
	if _out_path.begins_with("user://"):
		DirAccess.make_dir_recursive_absolute(_out_path.get_base_dir())
	var f := FileAccess.open(_out_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(report, "\t"))
		print("[benchmark] Ergebnis: %s" % ProjectSettings.globalize_path(_out_path))
	else:
		push_error("[benchmark] Konnte %s nicht schreiben (Fehler %d)" % [_out_path, FileAccess.get_open_error()])

static func _percentile(sorted: PackedFloat32Array, q: float) -> float:
	if sorted.is_empty():
		return 0.0
	return sorted[clampi(int(ceil(q * float(sorted.size()))) - 1, 0, sorted.size() - 1)]

static func _avg_float(values: PackedFloat32Array) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for v in values:
		total += v
	return total / float(values.size())

static func _avg_int(values: PackedInt32Array) -> int:
	if values.is_empty():
		return 0
	var total := 0
	for v in values:
		total += v
	return roundi(float(total) / float(values.size()))
