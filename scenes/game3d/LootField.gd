extends Node3D
## Key by pickup slot so attraction, collection and slot reuse share one lifetime.
const Art := preload("res://scenes/game3d/TreasureArt.gd")
var gear := {}
var gems := {}
var batches := {}
var clock := 0.0

func track(pk: Pickup) -> void:
	pk.visible = false
	if gear.has(pk):
		gear[pk].node.queue_free()
		gear.erase(pk)
	gems.erase(pk)
	if pk.kind == "equipment":
		var art := Art.new()
		add_child(art)
		art.item(pk.item_data,1.08 if pk.item_data.slot in ["boots","chest"] else .83)
		art.beacon(2.15+.57*art.rank,1.76+.18*art.rank)
		art.position = ArenaView3D.to3(pk.global_position)
		gear[pk] = {"node":art,"age":0.0}
	else:
		gems[pk] = pk.kind
		if not batches.has(pk.kind):
			_batch(pk.kind)

func _batch(kind: String) -> void:
	var batch := MultiMeshInstance3D.new()
	batch.name = kind
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var stone := SphereMesh.new()
	stone.radial_segments = 6
	stone.rings = 2 if kind == "health" else 1
	stone.height = .39 if kind == "blood_crystal" else .28
	stone.radius = .17 if kind == "health" else .115
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color({"blood_crystal":"ff1b55","health":"57fc87"}.get(kind,"39c4ff"))
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 1.65
	stone.material = mat
	mm.mesh = stone
	mm.instance_count = 64
	mm.visible_instance_count = 0
	batches[kind] = mm
	batch.multimesh = mm
	add_child(batch)

func _process(delta: float) -> void:
	clock += delta
	for pk: Pickup in gear.keys():
		var entry: Dictionary = gear[pk]
		var art: Art = entry.node
		if not is_instance_valid(pk) or not pk.active:
			art.queue_free()
			gear.erase(pk)
			continue
		entry.age += delta
		var t: float = entry.age
		var land := smoothstep(.0,.53,t)
		art.position = ArenaView3D.to3(pk.global_position)
		art.loot.position.y = .52+.92*sin(land*PI)+.042*sin(3.*t)
		art.loot.rotation = Vector3(-.69+.45*(1.-land),TAU*land+.48*sin(t*1.52),-.19)
		art.ray.visible = not pk.magnetized
		art.scale = Vector3.ONE*maxf(.02,smoothstep(0,.15,t))
	var counts := {}
	for kind in batches:
		var mm: MultiMesh = batches[kind]
		if mm.instance_count < gems.size():
			mm.instance_count = gems.size()*2
		counts[kind] = 0
	for pk: Pickup in gems.keys():
		if not is_instance_valid(pk) or not pk.active:
			gems.erase(pk)
			continue
		var kind: String = gems[pk]
		var mm: MultiMesh = batches[kind]
		var angle := clock*2.7 + pk._bob*.14
		var pos := ArenaView3D.to3(pk.global_position,.18+.05*sin(pk._bob))
		mm.set_instance_transform(counts[kind],Transform3D(Basis(Vector3.UP,angle),pos))
		counts[kind] += 1
	for kind in counts:
		batches[kind].visible_instance_count = counts[kind]
