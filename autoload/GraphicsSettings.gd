extends Node
## Graphics presets (Niedrig / Mittel / Hoch), VSync and frame limit.
## Scenes read quality values from here instead of hard-coding them, so one preset
## switch scales glow, particles and dynamic 2D lights everywhere.

signal settings_changed

const PRESET_ORDER := ["low", "medium", "high"]
const PRESET_NAMES := {"low": "Niedrig", "medium": "Mittel", "high": "Hoch"}
const PRESETS := {
	"low": {"glow": false, "particle_mult": 0.4, "torch_lights": false},
	"medium": {"glow": true, "particle_mult": 0.7, "torch_lights": true},
	"high": {"glow": true, "particle_mult": 1.0, "torch_lights": true},
}
const FPS_LIMITS := [0, 30, 60, 120, 144]
const DEFAULTS := {
	"graphics_preset": "high",
	"vsync": false,
	"fps_limit": 0,
	"show_fps": false,
}

func _ready() -> void:
	apply()

func get_setting(key: String) -> Variant:
	if SaveManager.data.is_empty():
		return DEFAULTS.get(key)
	return SaveManager.data.settings.get(key, DEFAULTS.get(key))

func set_setting(key: String, value: Variant) -> void:
	SaveManager.data.settings[key] = value
	apply()

func get_preset_id() -> String:
	var preset := str(get_setting("graphics_preset"))
	return preset if PRESETS.has(preset) else "high"

func quality(key: String) -> Variant:
	return PRESETS[get_preset_id()][key]

## Scales a particle count by the preset; never below 1 so effects stay visible.
func particle_amount(base_amount: int) -> int:
	return maxi(1, int(round(float(base_amount) * float(quality("particle_mult")))))

func apply() -> void:
	var vsync_on := bool(get_setting("vsync"))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_on else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = maxi(0, int(get_setting("fps_limit")))
	settings_changed.emit()
