extends Node3D
## Checks exported hub models from four sides without playing.
## Run: godot --path . --resolution 1280x720 res://tools/model_viewer/ModelViewer.tscn -- --models=smithy,hero --out=C:/temp/view
## Writes <out>_<model>_<yaw>.png for yaw 0, 90, 180, 270.

var _models: PackedStringArray = ["smithy"]
var _out := "user://view"

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--models="):
			_models = arg.trim_prefix("--models=").split(",")
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.32, 0.42, 0.2)
	ground.material_override = gm
	add_child(ground)
	var cam := Camera3D.new()
	add_child(cam)
	await get_tree().process_frame
	for model in _models:
		var node: Node3D = HubModels.hero() if model == "hero" else HubModels.instance(model)
		add_child(node)
		var aabb := _aabb(node)
		var radius := maxf(aabb.size.length() * 0.62, 2.0)
		var center := aabb.get_center()
		for yaw in [0, 90, 180, 270]:
			var dir := Vector3(sin(deg_to_rad(yaw)), 0.0, cos(deg_to_rad(yaw)))
			cam.position = center + dir * radius * cos(deg_to_rad(35.0)) + Vector3.UP * radius * sin(deg_to_rad(35.0))
			cam.look_at(center)
			for i in range(8):
				await get_tree().process_frame
			var path := "%s_%s_%d.png" % [_out, model, yaw]
			get_viewport().get_texture().get_image().save_png(path)
			print("[viewer] ", path)
		node.queue_free()
	get_tree().quit()

func _aabb(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		var b := mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box
