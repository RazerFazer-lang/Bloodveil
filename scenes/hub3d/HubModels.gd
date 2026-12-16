class_name HubModels
extends RefCounted
## Loads the glTF models exported by blender/export_hub_glb.py and gives their
## flat materials surface detail back with a shared world-space triplanar noise
## (glTF cannot carry Blender's procedural noise and brick nodes).

const HUB_DIR := "res://assets/models/hub/"
const HERO_PATH := "res://assets/models/heroes/hero.glb"

static var _scenes: Dictionary = {}
static var _materials: Dictionary = {}
static var _detail_albedo: NoiseTexture2D
static var _detail_normal: NoiseTexture2D

## Detail scale per material (Blender material name); larger = finer grain.
const DETAIL_SCALE := {
	"Fieldstone wall": 0.9, "Pale ashlar": 0.9, "Rough rock": 0.7, "Lime plaster": 0.5,
	"Oak timber": 1.6, "Weathered planks": 1.4, "Clay roof tiles": 1.2, "Slate roof": 1.2,
	"Thatch": 2.5, "Leaves": 0.8, "Pine needles": 1.0, "Bark": 2.0, "Hay": 3.0, "Burlap": 3.0,
}

static func instance(asset: String) -> Node3D:
	var path := HUB_DIR + asset + ".glb"
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var packed := _scenes[path] as PackedScene
	if packed == null:
		push_error("HubModels: Modell fehlt: " + path)
		return Node3D.new()
	var node := packed.instantiate() as Node3D
	node.name = asset
	_apply_detail(node)
	return node

## The rigged heroes by hero id, with fallback to
## the old stand-in model for heroes that have no 3D model yet.
static func hero(hero_id: String = "") -> Node3D:
	var path := "res://assets/models/heroes/%s.glb" % hero_id
	if not hero_id.is_empty() and ResourceLoader.exists(path):
		# A preview and a player use separate skeletons from the same packed scene.
		if not _scenes.has(path):
			_scenes[path] = load(path)
		var rigged := (_scenes[path] as PackedScene).instantiate() as Node3D
		for child in rigged.find_children("*", "MeshInstance3D", true, false):
			(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		return rigged
	var packed := load(HERO_PATH) as PackedScene
	var node := packed.instantiate() as Node3D
	_apply_detail(node)
	# The stand-in hero's scythe blade floats beside the pole in the source
	# model; hide it until the real hero models arrive (phase 4).
	var blade := node.find_child("Hero_ScytheBlade", true, false) as Node3D
	if blade:
		blade.visible = false
	return node

static func _apply_detail(root: Node) -> void:
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat:
				mi.set_surface_override_material(s, _detailed(mat))

static func _detailed(src: StandardMaterial3D) -> StandardMaterial3D:
	var key := src.resource_name
	if _materials.has(key):
		return _materials[key]
	var mat := src.duplicate() as StandardMaterial3D
	var emissive := mat.emission_enabled and mat.emission != Color.BLACK
	if not emissive and mat.metallic < 0.5:
		_ensure_noise()
		var scale := float(DETAIL_SCALE.get(key, 1.2))
		mat.albedo_texture = _detail_albedo
		mat.normal_enabled = true
		mat.normal_texture = _detail_normal
		mat.normal_scale = 0.6
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_triplanar_sharpness = 4.0
		mat.uv1_scale = Vector3.ONE * scale * 0.35
	_materials[key] = mat
	return mat

static func _ensure_noise() -> void:
	if _detail_albedo:
		return
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.55
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.68, 0.68, 0.68))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	_detail_albedo = NoiseTexture2D.new()
	_detail_albedo.width = 512
	_detail_albedo.height = 512
	_detail_albedo.seamless = true
	_detail_albedo.noise = noise
	_detail_albedo.color_ramp = ramp
	_detail_albedo.generate_mipmaps = true
	_detail_normal = NoiseTexture2D.new()
	_detail_normal.width = 512
	_detail_normal.height = 512
	_detail_normal.seamless = true
	_detail_normal.as_normal_map = true
	_detail_normal.bump_strength = 6.0
	_detail_normal.noise = noise
	_detail_normal.generate_mipmaps = true
