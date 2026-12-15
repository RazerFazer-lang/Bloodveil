class_name HeroAvatar3D
extends Node3D
## A playable hero in 3D: the rigged model from blender/generate_heroes_3d.py with
## animation control, facing, skin tint and visible equipment.
## Used by the hub and the arena; gameplay code only calls the small API below.

const CLIP_BLEND := 0.12
const LOOPING := ["idle", "walk", "run"]
const ATTACK_CLIP := {
	"blood_knight": "attack_melee",
	"shadow_assassin": "attack_melee",
	"woodland_archer": "attack_bow",
	"crimson_cleric": "cast",
}
## Bone that carries the gem for each equipment slot.
const SLOT_BONES := {
	"head": "head", "chest": "chest", "boots": "shin.L", "charm": "hips", "ring": "hand.R", "relic": "spine",
}
## Materials that skins recolour (the hero's cloth accents).
const SKIN_MATERIALS := ["Hero crimson cloth", "Hero forest cloth", "Hero moss cloth", "Hero night violet", "Hero black cloth", "Hero cream wool"]

var hero_id := ""
var model: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var facing := 0.0

var _action_timer := 0.0
var _downed := false
var _gem_nodes: Array[Node3D] = []
var _relic_orb: Node3D
var _time := 0.0

func setup(p_hero_id: String, skin_id: String = "default", equipment: Dictionary = {}) -> void:
	hero_id = p_hero_id
	if model:
		model.queue_free()
	model = HubModels.hero(hero_id)
	add_child(model)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skeleton = model.find_child("*", true, false) as Skeleton3D
	for node in model.find_children("*", "Skeleton3D", true, false):
		skeleton = node
	if anim:
		for clip in LOOPING:
			if anim.has_animation(clip):
				anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		_play("idle")
	_apply_skin(skin_id)
	set_equipment(equipment)

func _play(clip: String, speed: float = 1.0) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	if anim.current_animation != clip:
		anim.play(clip, CLIP_BLEND, speed)
	else:
		anim.speed_scale = speed

## Call every frame with the ground velocity (m/s); turn = face the movement direction.
func update_motion(velocity: Vector3, delta: float, run_speed: float = 6.5, turn: bool = true) -> void:
	_time += delta
	if _action_timer > 0.0:
		_action_timer -= delta
	var speed := Vector2(velocity.x, velocity.z).length()
	if turn and speed > 0.2:
		face_towards(atan2(velocity.x, velocity.z), delta)
	if _downed or _action_timer > 0.0:
		_update_relic(delta)
		return
	if speed > run_speed * 0.75:
		_play("run", clampf(speed / run_speed, 0.8, 1.4))
	elif speed > 0.2:
		_play("walk", clampf(speed / 3.2, 0.7, 1.6))
	else:
		_play("idle")
	_update_relic(delta)

func face_towards(yaw: float, delta: float = 1.0) -> void:
	facing = lerp_angle(facing, yaw, minf(1.0, delta * 14.0))
	if model:
		model.rotation.y = facing

func snap_facing(yaw: float) -> void:
	facing = yaw
	if model:
		model.rotation.y = yaw

## Plays the hero's attack clip; optional aim yaw turns the hero first.
func play_attack(aim_yaw: float = NAN) -> void:
	if not is_nan(aim_yaw):
		snap_facing(aim_yaw)
	var clip: String = ATTACK_CLIP.get(hero_id, "attack_melee")
	_one_shot(clip, 1.5)

func play_dash() -> void:
	_one_shot("dash", 1.6)

func play_hit() -> void:
	if _action_timer <= 0.0:
		_one_shot("hit", 1.4)

func set_downed(downed: bool) -> void:
	if downed == _downed:
		return
	_downed = downed
	if downed:
		_one_shot("die", 1.0)
		_action_timer = 9999.0
	else:
		_action_timer = 0.0
		_play("idle")

func _one_shot(clip: String, speed: float) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	anim.play(clip, 0.05, speed)
	_action_timer = anim.get_animation(clip).length / speed

# ----------------------------------------------------------------- looks ----

func _apply_skin(skin_id: String) -> void:
	if skin_id == "default" or skin_id.is_empty():
		return
	var tint := CharacterData.get_skin_tint(skin_id)
	var tinted_count := 0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s) as StandardMaterial3D
			if mat and SKIN_MATERIALS.has(mat.resource_name):
				var tinted := mat.duplicate() as StandardMaterial3D
				tinted.albedo_color = mat.albedo_color * tint
				if tint.r > 1.2 or tint.g > 1.2 or tint.b > 1.2:
					tinted.emission_enabled = true
					tinted.emission = mat.albedo_color * tint * 0.25
				mi.set_surface_override_material(s, tinted)
				tinted_count += 1
	if tinted_count == 0:
		push_warning("HeroAvatar3D: skin %s found no cloth material on %s" % [skin_id, hero_id])

## Equipment becomes visible: a gem in the rarity colour on the matching body part,
## and the relic as a small orb circling the hero.
func set_equipment(equipment: Dictionary) -> void:
	for node in _gem_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_gem_nodes.clear()
	_relic_orb = null
	if skeleton == null:
		return
	for slot in equipment.keys():
		var item: Dictionary = equipment[slot]
		if item.is_empty():
			continue
		var rarity := int(item.get("rarity", 0))
		var col := EquipmentData.get_rarity_color(rarity)
		if str(slot) == "relic":
			_relic_orb = _gem(col, 0.05, 0.8 + rarity * 0.35)
			_relic_orb.position = Vector3(0.5, 1.3, 0)
			add_child(_relic_orb)
			_gem_nodes.append(_relic_orb)
			continue
		var bone := str(SLOT_BONES.get(str(slot), "chest"))
		if skeleton.find_bone(bone) < 0:
			push_warning("HeroAvatar3D: bone %s missing on %s" % [bone, hero_id])
			continue
		var attach := BoneAttachment3D.new()
		attach.bone_name = bone
		skeleton.add_child(attach)
		var gem := _gem(col, 0.016 + rarity * 0.003, 0.35 + rarity * 0.25)
		gem.position = _gem_offset(str(slot))
		attach.add_child(gem)
		_gem_nodes.append(attach)

func _gem_offset(slot: String) -> Vector3:
	# bone space: Y runs along the bone; the hero faces bone -Z for vertical bones
	match slot:
		"head": return Vector3(0, 0.17, 0.13)
		"chest": return Vector3(0, 0.12, 0.2)
		"boots": return Vector3(0, 0.15, 0.08)
		"charm": return Vector3(0.15, 0.05, 0.14)
		"ring": return Vector3(0, 0.06, 0.04)
	return Vector3.ZERO

func _gem(col: Color, radius: float, glow: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = glow
	mat.metallic = 0.3
	mat.roughness = 0.2
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _update_relic(_delta: float) -> void:
	if _relic_orb and is_instance_valid(_relic_orb):
		_relic_orb.position = Vector3(cos(_time * 1.6) * 0.55, 1.35 + sin(_time * 3.1) * 0.08, sin(_time * 1.6) * 0.55)
