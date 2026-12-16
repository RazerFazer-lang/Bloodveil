class_name HeroAvatar3D
extends Node3D
## A playable hero in 3D: the rigged model in assets/models/heroes with
## animation control, facing, skin tint and visible equipment.
## Used by the hub and the arena; gameplay code only calls the small API below.

const CLIP_BLEND := 0.12
const WALK_CYCLE_SPEED := 2.0
const RUN_CYCLE_SPEED := 5.4
const LOOPING := ["idle", "walk", "run"]
const ATTACK_CLIP := {
	"knight_sword": "attack_melee", "crimson_scythe": "attack_melee",
	"blood_daggers": "attack_melee", "moonbow": "attack_bow",
}
## Legacy fallback for models without socket_<slot> bones.
const SLOT_BONES := {
	"head": "head", "chest": "chest", "boots": "shin.L", "charm": "hips", "ring": "hand.R", "relic": "spine",
}
## Materials that skins recolour (the hero's cloth accents).
const SKIN_MATERIALS := ["Hero crimson cloth", "Hero forest cloth", "Hero moss cloth", "Hero night violet", "Hero black cloth", "Hero cream wool"]

var primary_weapon := ""
var hero_id := ""
var model: Node3D
var anim: AnimationPlayer
var skeleton: Skeleton3D
var facing := 0.0

var _action_timer := 0.0
var _downed := false
var _running := false
var _gem_nodes: Array[Node3D] = []
var _relic_orb: Node3D
var _relic_joint := -1
var _time := 0.0

func setup(p_hero_id: String, skin_id: String = "default", equipment: Dictionary = {}) -> void:
	hero_id = p_hero_id
	_action_timer = 0.0
	_downed = false
	_running = false
	if model:
		model.queue_free()
	model = HubModels.hero(hero_id)
	add_child(model)
	snap_facing(facing)
	anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skeleton = null
	for node in model.find_children("*", "Skeleton3D", true, false):
		skeleton = node
		break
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
	# AnimationPlayer multiplies speed_scale by play()'s custom_speed.
	# Keep the latter at 1 for loops so switching clips never compounds speed.
	anim.speed_scale = speed
	if anim.current_animation != clip:
		anim.play(clip, CLIP_BLEND)

## Call every frame with the ground velocity (m/s); turn = face the movement direction.
func update_motion(velocity: Vector3, delta: float, turn: bool = true) -> void:
	_time += delta
	if _action_timer > 0.0:
		_action_timer -= delta
	var speed := Vector2(velocity.x, velocity.z).length()
	if turn and speed > 0.2:
		face_towards(atan2(velocity.x, velocity.z), delta)
	if _downed or _action_timer > 0.0:
		_update_relic(delta)
		return
	_running = speed > (3.1 if _running else 3.3)
	if _running:
		_play("run", clampf(speed / RUN_CYCLE_SPEED, 0.64, 1.65))
	elif speed > 0.2:
		_play("walk", clampf(speed / WALK_CYCLE_SPEED, 0.6, 1.6))
	else:
		_play("idle")
	_update_relic(delta)

func face_towards(yaw: float, delta: float = 1.0) -> void:
	if _action_timer > 0.0 or _downed:
		return
	facing = lerp_angle(facing, yaw, minf(1.0, delta * 14.0))
	if model:
		model.rotation.y = facing

func snap_facing(yaw: float) -> void:
	facing = yaw
	if model:
		model.rotation.y = yaw

## Plays the hero's attack clip; optional aim yaw turns the hero first.
func play_attack(aim_yaw: float = NAN) -> void:
	if _downed:
		return
	if not is_nan(aim_yaw):
		snap_facing(aim_yaw)
	var clip: String = ATTACK_CLIP.get(primary_weapon, "cast")
	_one_shot(clip, 1.5)

func play_dash() -> void:
	if not _downed:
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
	anim.speed_scale = 1.0
	if anim.current_animation == clip:
		anim.seek(0.0)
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

## All variants share the animated skeleton. Keep the underlying clothes and shoes.
func set_equipment(equipment: Dictionary) -> void:
	primary_weapon = WeaponData.primary(hero_id, equipment)
	var equipped := {}
	for slot in EquipmentData.SLOT_NAMES:
		equipped[str(equipment.get(slot, {}).get("id", ""))] = slot
	var replaced := {}
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var key := str(node.name)
		if key.begins_with("kit_"):
			node.visible = key.trim_prefix("kit_").get_slice("__", 0) == primary_weapon
		elif key.begins_with("13 ") or key.begins_with("14 "):
			node.visible = primary_weapon == CharacterData.get_char(hero_id).start_weapon
		elif key.begins_with("gear_"):
			var id := key.trim_prefix("gear_")
			node.visible = equipped.has(id)
			if node.visible:
				replaced[equipped[id]] = true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var key := str(node.name)
		if key == "02 Cuirass" or key.begins_with("09 Mantle"):
			node.visible = not replaced.has("chest")
		elif key == "05 Greaves":
			node.visible = not replaced.has("boots")
	for node in _gem_nodes:
		if is_instance_valid(node):
			node.queue_free()
	_gem_nodes.clear()
	_relic_orb = null
	_relic_joint = skeleton.find_bone("relic") if skeleton and replaced.has("relic") else -1
	if skeleton == null:
		return
	for slot in equipment.keys():
		if slot == "weapon" or replaced.has(slot):
			continue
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
		var socket := "socket_" + str(slot)
		var has_socket := skeleton.find_bone(socket) >= 0
		var bone := socket if has_socket else str(SLOT_BONES.get(str(slot), "chest"))
		if skeleton.find_bone(bone) < 0:
			push_warning("HeroAvatar3D: bone %s missing on %s" % [bone, hero_id])
			continue
		var attach := BoneAttachment3D.new()
		attach.bone_name = bone
		skeleton.add_child(attach)
		var gem := _gem(col, 0.016 + rarity * 0.003, 0.35 + rarity * 0.25)
		if not has_socket:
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
	if _relic_joint >= 0:
		var rest := skeleton.get_bone_rest(_relic_joint).origin
		skeleton.set_bone_pose_position(_relic_joint, rest + Vector3(0.036 * sin(_time * 1.4), 0.06 * sin(_time * 2.5), 0.04 * cos(_time * 1.4)))
		skeleton.set_bone_pose_rotation(_relic_joint, skeleton.get_bone_rest(_relic_joint).basis.get_rotation_quaternion() * Quaternion(Vector3.UP, _time * 0.86))
	if _relic_orb and is_instance_valid(_relic_orb):
		_relic_orb.position = Vector3(cos(_time * 1.6) * 0.55, 1.35 + sin(_time * 3.1) * 0.08, sin(_time * 1.6) * 0.55)
