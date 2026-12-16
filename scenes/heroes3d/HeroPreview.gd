extends TextureRect
## An isolated portrait stage. The preview uses the same rig and loadout as the player.

const FULL_BODY := 2.32
const PORTRAIT := 1.08

var _stage := SubViewport.new()
var _avatar := HeroAvatar3D.new()
var _camera := Camera3D.new()
var _yaw := -0.22
var _turn_time := 0.0
var _manual_turn := false
var _zoomed := false
var full_height := FULL_BODY

func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	tooltip_text = "Zum Drehen ziehen. Doppelklick für die Vorderansicht."
	_stage.world_3d = World3D.new()
	_stage.gui_disable_input = true
	_stage.msaa_3d = Viewport.MSAA_4X
	_stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_stage)
	texture = _stage.get_texture()
	resized.connect(_resize_stage)
	_resize_stage()
	_setup_light()
	_stage.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = full_height
	_camera.position = Vector3(0, 1.47, 4)
	_camera.look_at(Vector3(0, 1, 0))
	_stage.add_child(_avatar)
	visibility_changed.connect(_update_visibility)

func _resize_stage() -> void:
	# Supersample the model independently from the surrounding canvas.
	_stage.size = Vector2i((size * 2.0).max(Vector2(2, 2)))

func _update_visibility() -> void:
	# The hub hides (and reuses) its modal after the player closes it.
	set_process(is_visible_in_tree())
	_stage.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED

func _setup_light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1b1b25")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("dee4f7")
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	# Broad bright and dark areas give polished metals readable reflections.
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("8792a6")
	sky_mat.sky_horizon_color = Color("e4dece")
	sky_mat.ground_horizon_color = Color("a89e91")
	sky_mat.ground_bottom_color = Color("2c2a34")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_stage.world_3d.environment = env
	_light(Vector3(-38, -35, 0), Color("ffeddb"), 2.3, true)
	_light(Vector3(-15, 55, 0), Color("c2d9ff"), 0.68, false)
	_light(Vector3(-27, 149, 0), Color("fff3dc"), 2.45, false)
	var plinth := MeshInstance3D.new()
	var stone := CylinderMesh.new()
	stone.top_radius = 0.89
	stone.bottom_radius = 0.92
	stone.radial_segments = 96
	stone.height = 0.064
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("484654")
	mat.roughness = 0.76
	stone.material = mat
	plinth.mesh = stone
	plinth.position.y = -0.034
	_stage.add_child(plinth)

func _light(angles: Vector3, color: Color, power: float, shadows: bool) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = angles
	lamp.light_color = color
	lamp.light_energy = power
	lamp.shadow_enabled = shadows
	lamp.directional_shadow_max_distance = 8.0
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_stage.add_child(lamp)

func display(id: String, skin: String) -> void:
	_avatar.setup(id, skin, SaveManager.get_equipped_items(id))
	_avatar.snap_facing(_yaw)

func show_weapon(id: String) -> void:
	var outfit := SaveManager.get_equipped_items(_avatar.hero_id)
	outfit["weapon"] = {"id": id}
	_avatar.set_equipment(outfit)

func toggle_zoom() -> bool:
	_zoomed = not _zoomed
	return _zoomed

func play_action() -> void:
	_avatar.play_attack()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
		_manual_turn = true
		_yaw = 0.0
		accept_event()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_manual_turn = true
		_yaw += event.relative.x * TAU / maxf(size.x, 1.0)
		accept_event()

func _process(delta: float) -> void:
	if not _manual_turn:
		_turn_time += delta
		_yaw = 0.44 * sin(_turn_time * 0.46 - 0.52)
	_avatar.snap_facing(_yaw)
	_avatar.update_motion(Vector3.ZERO, delta, false)
	var blend := 1.0 - exp(-10.0 * delta)
	_camera.size = lerpf(_camera.size, PORTRAIT if _zoomed else full_height, blend)
	_camera.position.y = lerpf(_camera.position.y, 1.99 if _zoomed else 1.47, blend)
