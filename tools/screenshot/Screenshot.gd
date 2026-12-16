extends Node
## Loads a scene, waits until it has settled and saves a screenshot of the window.
##
## Run:  godot --path . --resolution 2560x1440 res://tools/screenshot/Screenshot.tscn -- --scene=res://scenes/hub/HubCathedral.tscn --out=C:/temp/hub.png
## Args (after "--"): --scene=<res path>  --out=<png>  --wait=<seconds>  --zoom=<camera zoom>
##   --preset=low|medium|high  --uncapped=1 (VSync and FPS limit off, for measuring)
##   --hook=<method>:<value>  calls that method on the scene every frame (e.g. screenshot_time:0.8)

var _scene_path := "res://scenes/hub/HubCathedral.tscn"
var _out_path := "user://screenshots/shot.png"
var _wait := 2.5
var _zoom := 0.0
var _hooks: Array = []   # [[method, value]] called on the scene each frame
var _elapsed := 0.0
var _done := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		var parts := str(arg).trim_prefix("--").split("=", true, 1)
		if parts.size() != 2:
			continue
		match parts[0]:
			"scene": _scene_path = parts[1]
			"hero":
				if CharacterData.is_playable(parts[1]):
					SaveManager.data.selected_character = parts[1]
			"out": _out_path = parts[1]
			"wait": _wait = maxf(0.5, parts[1].to_float())
			"zoom": _zoom = parts[1].to_float()
			"preset": SaveManager.data.settings["graphics_preset"] = parts[1]
			"uncapped":
				SaveManager.data.settings["vsync"] = false
				SaveManager.data.settings["fps_limit"] = 0
			"hook":
				var hv := parts[1].split(":")
				_hooks.append([hv[0], hv[1].to_float() if hv.size() > 1 else 0.0])
	SaveManager.saving_enabled = false
	GraphicsSettings.apply()  # after --preset / --uncapped
	AudioServer.set_bus_mute(0, true)
	add_child((load(_scene_path) as PackedScene).instantiate())

func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta
	if _zoom > 0.0:
		var scene := get_child(0)
		if scene.has_method("screenshot_overview"):
			scene.screenshot_overview(_zoom)  # 3D scenes frame themselves
		else:
			var cam := get_viewport().get_camera_2d()
			if cam:
				cam.zoom = Vector2.ONE * _zoom
				cam.reset_smoothing()
	for hook in _hooks:
		if get_child(0).has_method(hook[0]):
			get_child(0).call(hook[0], hook[1])
	if _elapsed < _wait:
		return
	print("[screenshot] fps=%d" % Engine.get_frames_per_second())
	_done = true
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if _out_path.begins_with("user://"):
		DirAccess.make_dir_recursive_absolute(_out_path.get_base_dir())
	var err := img.save_png(_out_path)
	print("[screenshot] %s -> %s (%d)" % [_scene_path, ProjectSettings.globalize_path(_out_path), err])
	get_tree().quit()
