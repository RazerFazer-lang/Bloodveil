extends Node3D
## One MultiMesh per atmospheric layer. Coordinates and animation are independent
## of camera rotation and of the combat RNG.
const MODELS := preload("res://assets/models/vfx/weather.glb")
const WEATHER := preload("res://shaders/veil_weather.gdshader")
# Model, movement, population per 60 m square, scale, dark/light tints, light, opacity.
const LAYERS := {
	"grauwacht":[
		["Thistle",4,203,.88,"99845a","fff2bd",1.58,.81],
		["Pollen",1,326,.50,"ff951a","ffec82",3.9,.85],
		["Elm",0,146,.92,"842a09","f9b847",1.17,.82]],
	"verdant_forest":[
		["Shaft",2,34,.91,"72c990","fff9a4",1.75,.076],
		["Elm",0,367,.88,"426722","b0e460",1.3,.94],
		["Pollen",1,526,.69,"59c435","fff993",4.4,.86],
		["Mist",6,77,1.4,"246759","8bffbb",1.1,.10]],
	"sakura_ford":[
		["Petal",0,1070,1.03,"d52167","ffd9ee",1.72,.97],
		["Koi",14,23,1.17,"fc5c10","fff3bd",1.36,.95],
		["Ripple",15,38,.68,"85fff4","ffffff",2.22,.84],
		["Pollen",1,230,.65,"ffd59d","ffffdd",3.1,.71]],
	"honey_vale":[
		["Butterfly",3,122,1.38,"391250","ed9cff",1.5,1.],
		["Butterfly",3,83,1.19,"713510","ffb72a",1.5,1.],
		["Thistle",4,340,1.12,"d09038","fff6bd",2.1,.96],
		["Shaft",2,32,1.24,"f18d23","ffdb8d",1.84,.086],
		["Pollen",1,560,.75,"ffc211","fff68e",3.7,.87]],
	"cursed_graveyard":[
		["Mist",6,108,1.58,"534e99","aeceff",1.0,.164],
		["Wisp",5,71,1.03,"294eec","7bffff",3.1,.84],
		["Raven",7,44,1.19,"0d061b","332548",.65,.96],
		["Pollen",1,215,.6,"1a7199","8feaff",2.5,.67]],
	"blood_cathedral":[
		["Rosette",8,36,2.26,"7f1649","ff5747",1.65,.325],
		["Shaft",2,36,1.06,"831039","ff3a59",1.93,.132],
		["Petal",0,383,1.14,"670921","ee1a33",1.32,.94],
		["Cinder",9,440,.65,"ff2019","ff8159",3.45,.82]],
	"scorched_crypt":[
		["Fissure",10,78,2.17,"971b02","ffab16",3.6,.94],
		["Mist",6,116,1.6,"201315","5e3734",.65,.47],
		["Elm",0,548,.62,"342627","a2968a",1.,.88],
		["Cinder",9,825,.68,"ee2700","ffce56",4.4,.86]],
	"castle_battlements":[
		["Rain",11,3910,1.03,"4a6f99","aedcff",1.23,.43],
		["Splash",12,770,.93,"6099d6","d9faff",1.8,.89],
		["Ripple",13,770,.35,"8aa4d5","97d4ff",1.41,.63],
		["Mist",6,96,1.6,"405491","8baaea",1.,.14]]
}

var _layers: Array[ShaderMaterial] = []
var _time := 0.0
var _opacity := 1.0
var _wind_materials := {}
var _lanterns: Array[OmniLight3D] = []

func add_lantern(light: OmniLight3D) -> void:
	_lanterns.append(light)

func bend_in_wind(obj: MeshInstance3D, trees: bool) -> void:
	for surface in obj.mesh.get_surface_count():
		var original := obj.get_active_material(surface) as StandardMaterial3D
		if not original:
			continue
		var key := str(original.get_instance_id()) + str(trees)
		if not _wind_materials.has(key):
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://shaders/veil_wind.gdshader")
			mat.set_shader_parameter("tint",original.albedo_color)
			mat.set_shader_parameter("tree",trees)
			_wind_materials[key] = mat
		obj.set_surface_override_material(surface,_wind_materials[key])

func setup(world: String, half: float) -> void:
	var source := MODELS.instantiate()
	_opacity = float(SaveManager.data.settings.get("effect_opacity", 1.0))
	var index := 0
	for spec in LAYERS.get(world, []):
		var template := source.find_child(spec[0],true,false) as MeshInstance3D
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(world) + (0 if world == "castle_battlements" and index < 3 else index)
		index += 1
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = template.mesh
		batch.instance_count = GraphicsSettings.particle_amount(spec[2])
		batch.custom_aabb = AABB(Vector3(-half-10,-2,-half-10),Vector3(half*2+20,20,half*2+20))
		for i in range(batch.instance_count):
			var p := Vector3(rng.randf_range(-30,30),0,rng.randf_range(-30,30))
			if world == "blood_cathedral" and index <= 2:
				# Matching pools of coloured glass and shafts on a nave grid.
				var cell := (i * 13 + 19) % 36
				p = Vector3((cell%6)*10-25,0,floori(cell/6.0)*10-26)
			batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
			batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
		var layer := MultiMeshInstance3D.new()
		layer.name = spec[0] + str(index)
		layer.multimesh = batch
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = WEATHER
		mat.set_shader_parameter("motion",spec[1])
		mat.set_shader_parameter("density_scale",spec[3])
		mat.set_shader_parameter("shadow_tint",Color(spec[4]))
		mat.set_shader_parameter("light_tint",Color(spec[5]))
		mat.set_shader_parameter("gain",spec[6])
		mat.set_shader_parameter("coverage",spec[7]*_opacity)
		mat.set_shader_parameter("arena",half)
		layer.material_override = mat
		add_child(layer)
		_layers.append(mat)
	source.free()

func village_light(night: float) -> void:
	_layers[0].set_shader_parameter("coverage",_opacity*.81*(1.0-night))
	_layers[1].set_shader_parameter("coverage",_opacity*.85*night)

func advance(center: Vector3, delta: float) -> void:
	_time += delta
	for mat: ShaderMaterial in _wind_materials.values():
		mat.set_shader_parameter("seconds",_time)
	for light in _lanterns:
		if light.global_position.distance_squared_to(center) < 1600:
			var phase := _time*5.2 + light.global_position.x + light.global_position.z*.17
			light.light_energy = 1.65+.21*sin(phase)+.12*sin(2.6*phase)
	for mat in _layers:
		mat.set_shader_parameter("focus",Vector2(center.x,center.z))
		mat.set_shader_parameter("seconds",_time)
