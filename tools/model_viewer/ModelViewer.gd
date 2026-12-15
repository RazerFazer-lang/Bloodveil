extends Node3D
## Checks exported models from four sides without playing.
## Run: godot --path . --resolution 1280x720 res://tools/model_viewer/ModelViewer.tscn -- --models=smithy,hero:blood_knight --out=C:/temp/view
##   hub models by name; heroes as hero:<id>, optionally with --anim=walk:0.25 (clip:seconds)
##   --yaws=0,90,180,270  camera angles; --zoom=1.0 (smaller = closer)
## Writes <out>_<model>_<yaw>.png

var _models: PackedStringArray = ["smithy"]
var _out := "user://view"
var _anim := ""
var _anim_time := 0.0
var _yaws: Array = [0, 90, 180, 270]
var _zoom := 1.0

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--models="):
			_models = arg.trim_prefix("--models=").split(",")
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--anim="):
			var parts := arg.trim_prefix("--anim=").split(":")
			_anim = parts[0]
			_anim_time = parts[1].to_float() if parts.size() > 1 else 0.0
		elif arg.begins_with("--yaws="):
			_yaws = Array(arg.trim_prefix("--yaws=").split(",")).map(func(v): return v.to_int())
		elif arg.begins_with("--zoom="):
			_zoom = arg.trim_prefix("--zoom=").to_float()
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
		var node: Node3D
		if model.begins_with("avatar:"):
			# avatar:<hero>:<skin> with every slot legendary, to check skins and gems
			var parts := model.split(":")
			var avatar := HeroAvatar3D.new()
			var equip := {}
			for slot in ["head", "chest", "boots", "charm", "ring", "relic"]:
				equip[slot] = {"rarity": EquipmentData.Rarity.LEGENDARY}
			avatar.setup(parts[1], parts[2] if parts.size() > 2 else "default", equip)
			print("[viewer] bones: ", range(avatar.skeleton.get_bone_count()).map(func(i): return avatar.skeleton.get_bone_name(i)) if avatar.skeleton else "none")
			node = avatar
		elif model.begins_with("hero:"):
			node = HubModels.hero(model.trim_prefix("hero:"))
		else:
			node = HubModels.instance(model)
		add_child(node)
		if not _anim.is_empty():
			var player := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if node is HeroAvatar3D:
				player = null
			if player and player.has_animation(_anim):
				player.play(_anim)
				player.seek(_anim_time, true)
				player.pause()
			elif player:
				print("[viewer] clips: ", player.get_animation_list())
		var aabb := _aabb(node)
		var radius := maxf(aabb.size.length() * 0.62, 1.2) * _zoom
		var center := aabb.get_center()
		for yaw in _yaws:
			var dir := Vector3(sin(deg_to_rad(yaw)), 0.0, cos(deg_to_rad(yaw)))
			cam.position = center + dir * radius * cos(deg_to_rad(25.0)) + Vector3.UP * radius * sin(deg_to_rad(25.0))
			cam.look_at(center)
			for i in range(8):
				await get_tree().process_frame
			var path := "%s_%s_%d.png" % [_out, model.replace(":", "-"), yaw]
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
