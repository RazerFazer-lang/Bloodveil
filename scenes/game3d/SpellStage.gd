extends Node3D
## Blender meshes share one additive material. Pool limits include flying shots.
const LIBRARY := preload("res://assets/models/vfx/veil_magic.glb")
const COLORS := preload("res://scenes/game3d/VeilEffects.gd").COLORS
const PALETTE := {"Fire":"ff4e0a","Blood":"ff1235","Storm":"70aaff","Benediction":"79ffc4",
	"Venom":"93ff3c","Frost":"40d6ff","Sigil":"ff183f","Ascend":"ffca58","Impact":"ffcc82"}
const ZONES := {"hellfire_nova":"Fire","lightning_strike":"Storm","blood_explosion":"Blood",
	"plague_burst":"Venom","frost_shatter":"Frost","holy":"Benediction"}
var library := {}
var material := ShaderMaterial.new()
var pool: Array[MeshInstance3D] = []
var running: Array[Dictionary] = []
var shots := {}

func _ready() -> void:
	material.shader = preload("res://shaders/veil_magic.gdshader")
	for scene: PackedScene in [LIBRARY,preload("res://assets/models/vfx/boss_bursts.glb")]:
		var source := scene.instantiate()
		for child: MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
			library[str(child.name)] = child.mesh
		source.free()

func _take(id: String, tint: Color) -> MeshInstance3D:
	var mesh: MeshInstance3D
	if pool.is_empty():
		mesh = MeshInstance3D.new()
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_override = material
		add_child(mesh)
	else:
		mesh = pool.pop_back()
	mesh.mesh = library[id]
	mesh.visible = true
	mesh.transform = Transform3D.IDENTITY
	mesh.set_instance_shader_parameter("hue",tint)
	mesh.set_instance_shader_parameter("life",0.0)
	mesh.set_instance_shader_parameter("power",float(SaveManager.data.settings.get("effect_opacity",1.0)))
	mesh.set_instance_shader_parameter("lift",1.0 if id in ["Fire","Venom","Blood","Impact"] else 0.0)
	return mesh

func _release(mesh: MeshInstance3D) -> void:
	mesh.visible = false
	pool.append(mesh)

func spawn(id: String, at: Vector3, radius: float, duration: float, tint := Color.WHITE, yaw := 0.0) -> void:
	if running.size() >= GraphicsSettings.particle_amount(48):
		if id != "Sigil" and not id.begins_with("Burst_"):
			return
		for i in running.size():
			if running[i].name != "Sigil":
				_release(running[i].node)
				running.remove_at(i)
				break
	if tint == Color.WHITE:
		tint = Color(PALETTE.get(id,"ffffff"))
	var mesh := _take(id,tint)
	mesh.position = at
	mesh.rotation.y = yaw
	mesh.scale = Vector3.ONE * (radius if id in ["Sigil","Storm"] else radius*.18)
	if id == "Sigil":
		mesh.set_instance_shader_parameter("power",.9)
	running.append({"node":mesh,"name":id,"age":0.0,"duration":duration,"radius":radius,"yaw":yaw})

func cast(weapon: String, at: Vector3, direction: Vector3) -> void:
	var yaw := atan2(-direction.z,direction.x)
	var tint := Color(COLORS.get(weapon,"e7ba77"))
	match weapon:
		"knight_sword","crimson_scythe","blood_daggers":
			spawn("Crescent",at+Vector3.UP*.74,2.2,.31,tint,yaw)
		"dash":
			spawn("Comet",at+Vector3.UP*.55,2.8,.26,tint,yaw)
		"moonbow","frost_crossbow","plague_flask","bone_minions":
			spawn("Impact",at+Vector3.UP*.96+direction*.48,.86,.27,tint)
		_:
			spawn("Benediction",at+Vector3.UP*.09,1.4,.42,tint)

func track(shot: Projectile) -> void:
	if shots.has(shot):
		_release(shots[shot])
		shots.erase(shot)
	if shot.kind == "slash" or shots.size() >= GraphicsSettings.particle_amount(90):
		return
	var tint := Color("ff4369") if shot.is_enemy_shot else Color(COLORS.get(shot.kind,"ffce89"))
	shots[shot] = _take("Comet",tint)

func _process(delta: float) -> void:
	for shot: Projectile in shots.keys():
		var trail: MeshInstance3D = shots[shot]
		if not is_instance_valid(shot) or not shot.active:
			_release(trail)
			shots.erase(shot)
			continue
		trail.position = ArenaView3D.to3(shot.global_position,.5)
		trail.rotation.y = -shot.direction.angle()
		trail.scale = Vector3(1.22 if shot.is_enemy_shot else 1.65,.85,.85)
	for i in range(running.size()-1,-1,-1):
		var fx := running[i]
		var mesh: MeshInstance3D = fx.node
		fx.age += delta
		var t: float = fx.age/fx.duration
		if t >= 1:
			_release(mesh)
			running.remove_at(i)
			continue
		var extent := 1.0 - pow(1.0-t,3.0)*.81
		var height := extent
		var turn := .3*t
		match fx.name:
			"Sigil":
				extent = 1
				height = 1
				turn = t*t*1.7
				mesh.set_instance_shader_parameter("power",.48+t*.5)
			"Storm":
				extent = .83+.14*sin(26*t)
				height = 1.4
				turn = floor(t*7)*1.3
			"Crescent":
				extent = .84+.23*t
				turn = -.8+1.6*t
			"Comet":
				turn = 0
			"Ascend","Benediction":
				turn = t*2
			"Fire","Frost","Blood","Venom":
				height *= 1.0-.52*t
				turn = 0.0
		if str(fx.name).begins_with("Burst_"):
			extent = .68+.32*(1.-pow(1.-t,4.))
			height = sin(t*PI)*.91
			turn = t*.38 if fx.name in ["Burst_ayame","Burst_morvath","Burst_draculis"] else .0
		mesh.rotation.y = fx.yaw + turn
		mesh.scale = Vector3(extent,height,extent)*float(fx.radius)
		mesh.set_instance_shader_parameter("life",t if fx.name != "Sigil" else 0.0)
