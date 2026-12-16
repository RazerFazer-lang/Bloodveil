extends Node3D
## Shared Blender geometry, posed independently for the field and the reward stage.
const CHESTS := preload("res://assets/models/vfx/treasury.glb")
const KIT := preload("res://assets/models/heroes/blood_knight.glb")
const LIGHT := preload("res://shaders/treasure.gdshader")
const NAMES := ["","Waldtruhe","Sturmtruhe","Schleiertruhe","Sonnenschrein","Blutkrone"]
const HINGE := Vector3(0,.71,-.483)
static var meshes := {}
var lid: Node3D
var lock: MeshInstance3D
var ray: MeshInstance3D
var circle: MeshInstance3D
var loot: Node3D
var glow: OmniLight3D
var rank: int
var coins: MultiMeshInstance3D

static func cache() -> void:
	if not meshes.is_empty():
		return
	for scene: PackedScene in [CHESTS,KIT]:
		var source := scene.instantiate()
		for part: MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
			var key := str(part.name)
			if scene == CHESTS or key.begins_with("gear_"):
				meshes[key] = part.mesh
		source.free()

func _part(key: String,parent: Node3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = meshes[key]
	parent.add_child(part)
	return part

func coffer(tier: int) -> void:
	cache()
	rank = clampi(tier,1,5)
	_part("Coffer"+str(rank),self)
	lid = Node3D.new()
	add_child(lid)
	lid.position = HINGE
	_part("Cover"+str(rank),lid).position = -HINGE
	lock = _part("Lock"+str(rank),self)
	_illuminate(.73,2.9,1.3)

func item(data: Dictionary, width: float) -> void:
	cache()
	rank = int(data.rarity)
	loot = Node3D.new()
	add_child(loot)
	var piece := _part("gear_"+str(data.id),loot)
	var bounds := piece.mesh.get_aabb()
	var factor := width / maxf(.001,bounds.size[bounds.size.max_axis_index()])
	piece.scale = Vector3.ONE*factor
	piece.position = -bounds.get_center()*factor
	if data.slot == "ring":
		piece.rotation.y = PI*.45
		piece.position = -(piece.basis*bounds.get_center())

func _illuminate(y: float, reach: float, energy: float) -> void:
	glow = OmniLight3D.new()
	glow.position = Vector3(.1,y,.48)
	glow.light_color = EquipmentData.get_rarity_color(rank)
	glow.light_energy = energy
	glow.omni_range = reach
	add_child(glow)

func beacon(height: float, spread: float, base: float = .04) -> void:
	if not glow:
		_illuminate(.9,2.1,1.24)
	var strength := float(SaveManager.data.settings.get("effect_opacity",1.0))
	for column in [false,true]:
		var pane := MeshInstance3D.new()
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shader := ShaderMaterial.new()
		shader.shader = LIGHT
		shader.set_shader_parameter("tint",EquipmentData.get_rarity_color(rank))
		shader.set_shader_parameter("rank",float(rank))
		shader.set_shader_parameter("strength",strength)
		shader.set_shader_parameter("column",column)
		pane.material_override = shader
		add_child(pane)
		if column:
			var quad := QuadMesh.new()
			quad.size = Vector2(spread*.69,height)
			pane.mesh = quad
			pane.position = Vector3(0,base+height*.5,-.17)
			ray = pane
		else:
			circle = pane
			var plane := PlaneMesh.new()
			plane.size = Vector2.ONE*spread
			pane.mesh = plane
			pane.position.y = base

func _coins(t: float) -> void:
	if not coins:
		coins = MultiMeshInstance3D.new()
		var coin := CylinderMesh.new()
		coin.top_radius = .053
		coin.bottom_radius = .053
		coin.height = .014
		coin.radial_segments = 12
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("ffcb51")
		material.metallic = .58
		material.emission_enabled = true
		material.emission = Color("ff9116")
		material.emission_energy_multiplier = .53
		coin.material = material
		coins.multimesh = MultiMesh.new()
		coins.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		coins.multimesh.mesh = coin
		coins.multimesh.instance_count = GraphicsSettings.particle_amount(12+rank*5)
		add_child(coins)
	coins.visible = t>.48 and t<1.93
	if not coins.visible:
		return
	for i in coins.multimesh.instance_count:
		var a := i*2.39996
		var u := clampf((t-.48-.21*absf(sin(a*7.)))/1.21,0.,1.)
		var arc := 4.*u*(1.-u)
		var offset := Vector3(cos(a),0,sin(a))*(.19+u*1.35)
		offset.y = .63 + arc*(1.02+.72*absf(sin(a*3.1)))-u*u*.76
		var basis := Basis.from_euler(Vector3(a+u*15.,a,u*7.))
		coins.multimesh.set_instance_transform(i,Transform3D(basis.scaled(Vector3.ONE*maxf(.001,1.-smoothstep(.72,1.,u))),offset))

func pose(t: float) -> void:
	_coins(t)
	var release := smoothstep(.16,.42,t)
	var swing := smoothstep(.34,.91,t)
	var settle := smoothstep(.91,1.21,t)
	var reveal := smoothstep(.64,1.35,t)
	lock.position = Vector3(0,-.47*release,.39*release)
	lock.visible = t < .45
	lock.rotation.x = release*.37
	lid.rotation.x = deg_to_rad(-114.*swing+9.*settle)
	rotation.z = .021*sin(t*53.)*(1.-swing)
	var flare := sin(PI*smoothstep(.35,1.34,t))
	glow.light_energy = 1.15+flare*8.6+reveal*1.1
	ray.visible = t>.38
	circle.visible = t>.38
	ray.scale.x = .55+flare*1.7
	loot.visible = reveal>.001
	loot.scale = Vector3.ONE*maxf(.001,reveal)
	loot.position.y = .56+1.53*reveal+.055*sin(t*3.)
	loot.rotation.y = (1.-reveal)*TAU+.36*sin(t*1.93)
