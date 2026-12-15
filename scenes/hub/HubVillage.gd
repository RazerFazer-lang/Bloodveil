class_name HubVillage
extends Node2D
## Builds the fortress-village hub: procedural ground, walls, Blender-rendered
## buildings and props, collisions, lights, smoke, fire, NPCs, the day-night
## cycle and the interaction points ("stations") the hub UI reacts to.
##
## Positions in ASSET_INFO use Blender metres relative to each asset's ground
## origin (x right, y away from the camera, z up); _to_world() converts them.

const HUB_DIR := "res://assets/blender_renders/hub/"
const SPRITE_SCALE := 0.5
const WORLD_RECT := Rect2(-1800, -1300, 3600, 2600)
const MASK_CELL := 16.0
const DAY_LENGTH_S := 480.0

## colliders: [x0, y0, w, d] rects or ["c", x, y, r] circles (metres).
## door: interaction point. lights: [x, y, z, color, energy, scale].
const ASSET_INFO := {
	"smithy": {"colliders": [[-2.2, -1.0, 5.6, 3.6], [-4.0, -0.5, 2.5, 1.4]], "door": [-1.2, -2.1],
		"lights": [[-2.9, 0.15, 1.1, Color(1.0, 0.5, 0.15), 1.6, 2.4], [-0.6, -1.0, 2.2, Color(1.0, 0.7, 0.35), 0.7, 1.4]]},
	"storehouse": {"colliders": [[-2.6, -2.7, 5.2, 5.4]], "door": [0.0, -3.4],
		"lights": [[2.6, 0.6, 2.4, Color(1.0, 0.75, 0.4), 0.6, 1.3]]},
	"merchant": {"colliders": [[-2.0, -1.0, 4.0, 2.1]], "door": [0.0, -2.2],
		"lights": [[1.6, -1.25, 1.75, Color(1.0, 0.72, 0.38), 0.9, 1.5]]},
	"tavern": {"colliders": [[-3.7, -1.7, 7.4, 4.7]], "door": [0.0, -2.4],
		"lights": [[-3.4, -4.7, 2.3, Color(1.0, 0.72, 0.38), 1.0, 1.8], [3.4, -4.7, 2.3, Color(1.0, 0.72, 0.38), 1.0, 1.8],
			[0.0, -1.7, 1.9, Color(1.0, 0.68, 0.35), 0.9, 2.2]]},
	"trophy_hall": {"colliders": [[-3.5, -1.7, 7.0, 5.0], [-2.8, -2.3, 5.6, 0.8]], "door": [0.0, -3.2],
		"lights": [[-3.6, -2.6, 1.35, Color(1.0, 0.55, 0.2), 1.2, 1.8], [3.6, -2.6, 1.35, Color(1.0, 0.55, 0.2), 1.2, 1.8]]},
	"portal_gate": {"colliders": [[-4.2, -1.3, 8.4, 2.6]], "door": [0.0, -2.6],
		"lights": [[-1.9, -1.9, 2.75, Color(1.0, 0.72, 0.38), 0.9, 1.6], [1.9, -1.9, 2.75, Color(1.0, 0.72, 0.38), 0.9, 1.6],
			[0.0, -1.0, 2.0, Color(0.6, 0.3, 1.0), 1.3, 2.6]]},
	"quest_board": {"colliders": [[-1.25, -0.2, 2.5, 0.4]], "door": [0.0, -1.0],
		"lights": [[1.25, -0.35, 2.2, Color(1.0, 0.72, 0.38), 0.8, 1.3]]},
	"hero_monument": {"colliders": [[-1.3, -1.3, 2.6, 2.6]], "door": [0.0, -2.2],
		"lights": [[-0.95, -1.1, 0.9, Color(1.0, 0.7, 0.35), 0.5, 0.9], [0.95, -1.1, 0.9, Color(1.0, 0.7, 0.35), 0.5, 0.9]]},
	"chest": {"colliders": [[-0.7, -0.45, 1.4, 0.9]], "door": [0.0, -1.1], "lights": []},
	"well": {"colliders": [["c", 0.0, 0.0, 1.05]], "lights": []},
	"campfire": {"colliders": [["c", 0.0, 0.0, 0.85]], "lights": []},
	"wall_segment": {"colliders": [[-2.0, -0.7, 4.0, 1.4]], "lights": []},
	"wall_side": {"colliders": [[-0.7, -2.0, 1.4, 4.0]], "lights": []},
	"wall_tower": {"colliders": [["c", 0.0, 0.0, 1.2]], "lights": [[0.0, -1.21, 3.6, Color(1.0, 0.72, 0.38), 0.6, 1.4]]},
	"prop_barrels": {"colliders": [["c", 0.0, 0.0, 0.7]], "lights": []},
	"prop_crates": {"colliders": [[-0.85, -0.5, 1.7, 1.0]], "lights": []},
	"prop_cart": {"colliders": [[-1.4, -0.7, 2.8, 1.4]], "lights": []},
	"prop_lamppost": {"colliders": [["c", 0.0, 0.0, 0.2]], "lights": [[0.0, -0.45, 2.45, Color(1.0, 0.74, 0.42), 1.0, 1.7]]},
	"prop_banner": {"colliders": [["c", 0.0, 0.0, 0.2]], "lights": []},
	"prop_fence": {"colliders": [[-1.6, -0.12, 3.2, 0.24]], "lights": []},
	"prop_fence_side": {"colliders": [[-0.12, -1.6, 0.24, 3.2]], "lights": []},
	"prop_tree": {"colliders": [["c", 0.0, 0.0, 0.35]], "lights": []},
	"prop_pine": {"colliders": [["c", 0.0, 0.0, 0.3]], "lights": []},
	"prop_haybale": {"colliders": [[-1.1, -0.4, 2.2, 0.8]], "lights": []},
	"prop_weapon_rack": {"colliders": [[-0.9, -0.12, 1.8, 0.24]], "lights": []},
	"npc_smith": {"colliders": [["c", 0.0, 0.0, 0.25]], "lights": []},
	"npc_merchant": {"colliders": [], "lights": []},
	"npc_innkeeper": {"colliders": [["c", 0.0, 0.0, 0.25]], "lights": []},
	"npc_quartermaster": {"colliders": [["c", 0.0, 0.0, 0.25]], "lights": []},
	"npc_curator": {"colliders": [["c", 0.0, 0.0, 0.25]], "lights": []},
}

## Buildings with their world origin, station id and label.
const BUILDINGS := [
	{"asset": "portal_gate", "pos": Vector2(0, -1180), "station": "portal", "title": "Portal  ·  Expedition starten"},
	{"asset": "quest_board", "pos": Vector2(360, -900), "station": "board", "title": "Auftragstafel"},
	{"asset": "smithy", "pos": Vector2(-1060, -760), "station": "smithy", "title": "Schmiede"},
	{"asset": "merchant", "pos": Vector2(-560, -260), "station": "merchant", "title": "Händlerin"},
	{"asset": "storehouse", "pos": Vector2(-1190, 330), "station": "storehouse", "title": "Lagerhaus"},
	{"asset": "tavern", "pos": Vector2(1060, -820), "station": "tavern", "title": "Taverne · Stammtisch"},
	{"asset": "trophy_hall", "pos": Vector2(1100, 400), "station": "trophy_hall", "title": "Ruhmeshalle"},
	{"asset": "hero_monument", "pos": Vector2(430, 360), "station": "heroes", "title": "Heldendenkmal  ·  Held wechseln"},
	{"asset": "chest", "pos": Vector2(-220, 470), "station": "chest", "title": "Ausrüstungstruhe"},
	{"asset": "well", "pos": Vector2(0, -230)},
	{"asset": "campfire", "pos": Vector2(560, 90)},
]

const NPCS := [
	{"asset": "npc_smith", "pos": Vector2(-1250, -690), "name": "Hilde"},
	{"asset": "npc_merchant", "pos": Vector2(-560, -262), "name": "Saphira"},
	{"asset": "npc_innkeeper", "pos": Vector2(1160, -700), "name": "Bertram"},
	{"asset": "npc_quartermaster", "pos": Vector2(-1030, 500), "name": "Oswin"},
	{"asset": "npc_curator", "pos": Vector2(960, 545), "name": "Elsbeth"},
]

## [asset, x, y]
const PROPS := [
	["prop_barrels", -1340, -560], ["prop_crates", -760, -640], ["prop_weapon_rack", -780, -560],
	["prop_cart", -880, -170], ["prop_crates", -1420, 520], ["prop_barrels", -900, 330], ["prop_haybale", -1400, 120],
	["prop_barrels", 1420, -560], ["prop_bench", 160, -60], ["prop_bench", -160, -60], ["prop_bench", 690, 240],
	["prop_banner", -230, -1010], ["prop_banner", 230, -1010], ["prop_banner", 820, 520], ["prop_banner", 1380, 520],
	["prop_lamppost", -150, -700], ["prop_lamppost", 150, -460], ["prop_lamppost", -420, -10], ["prop_lamppost", 420, -10],
	["prop_lamppost", -150, 260], ["prop_lamppost", 150, 620], ["prop_lamppost", -800, -400], ["prop_lamppost", 800, -400],
	["prop_lamppost", -900, 160], ["prop_lamppost", 860, 230],
	["prop_rocks", -1500, -300], ["prop_rocks", 1500, 0], ["prop_rocks", 300, 1000], ["prop_bush", -400, 280], ["prop_bush", 700, -330],
	["prop_bush", -1450, 800], ["prop_bush", 1480, 820], ["prop_bush", 620, 760], ["prop_bush", -1550, -880],
	["prop_tree", -1600, -100], ["prop_tree", -1620, 300], ["prop_tree", 1620, -200], ["prop_tree", 1600, 200],
	["prop_tree", -1250, 950], ["prop_tree", 1250, 960], ["prop_tree", 950, 1000], ["prop_tree", 750, 660],
	["prop_pine", -1620, -560], ["prop_pine", 1640, -620], ["prop_pine", -1660, 820], ["prop_pine", 1660, 760],
	["prop_pine", -1450, 1120], ["prop_pine", 1450, 1120], ["prop_pine", -850, 1150], ["prop_pine", 850, 1150],
	["prop_haybale", -900, 1060],
	["prop_fence", -880, 640], ["prop_fence", -680, 640], ["prop_fence", -310, 640], ["prop_fence_side", -1000, 760],
	["prop_fence_side", -1000, 960], ["prop_fence_side", -200, 760], ["prop_fence_side", -200, 960],
	["prop_weapon_rack", -460, 1080],
]

signal day_phase_changed(phase_name: String)

var world: Node2D
var stations: Array[Dictionary] = []
var spawn_point := Vector2(0, 640)
var training_dummy_pos := Vector2(-600, 860)
var portal_vortex_pos := Vector2.ZERO
var px_per_m := 64.0
var depth_per_m := 41.1
var height_per_m := 49.0

var _manifest: Dictionary = {}
var _lights: Array[Dictionary] = []
var _flames: Array[PointLight2D] = []
var _npc_sprites: Array[Sprite2D] = []
var _day_modulate: CanvasModulate
var _day_time := 0.3
var _phase := ""
var _mask: Image
var _time := 0.0

func build() -> void:
	_load_manifest()
	_day_modulate = CanvasModulate.new()
	add_child(_day_modulate)
	_build_ground_mask()
	_build_ground()
	world = Node2D.new()
	world.name = "World"
	world.y_sort_enabled = true
	add_child(world)
	_build_walls()
	for entry in BUILDINGS:
		var sprite := place(str(entry.asset), entry.pos)
		if entry.has("station"):
			var door: Array = ASSET_INFO[entry.asset].get("door", [0.0, -1.0])
			var door_pos := _to_world(entry.pos, door[0], door[1], 0.0)
			stations.append({"id": str(entry.station), "title": str(entry.title), "pos": door_pos, "node": sprite})
			_add_label(str(entry.title), door_pos + Vector2(0, -22))
		if str(entry.asset) == "portal_gate":
			portal_vortex_pos = _to_world(entry.pos, 0.0, -0.2, 2.6)
	for npc in NPCS:
		var npc_sprite := place(str(npc.asset), npc.pos)
		_npc_sprites.append(npc_sprite)
		_add_label(str(npc.name), npc.pos + Vector2(0, -118), 11, Color(0.95, 0.9, 0.78))
	for prop in PROPS:
		place(str(prop[0]), Vector2(prop[1], prop[2]))
	_build_world_entrances()
	_build_effects()
	_apply_progress_decor()
	set_day_time(_day_time)

func _load_manifest() -> void:
	var json := load(HUB_DIR + "hub_manifest.json") as JSON
	if json == null or not json.data is Dictionary:
		push_error("HubVillage: hub_manifest.json fehlt – Blender-Renders neu erzeugen")
		return
	_manifest = json.data
	px_per_m = float(_manifest.get("ppm", 128)) * SPRITE_SCALE
	depth_per_m = px_per_m * float(_manifest.get("ground_depth_factor", 0.6428))
	height_per_m = px_per_m * float(_manifest.get("height_factor", 0.766))

func _to_world(origin: Vector2, x: float, y: float, z: float) -> Vector2:
	return origin + Vector2(x * px_per_m, -y * depth_per_m - z * height_per_m)

## Places a Blender asset with its ground origin at pos, adds its colliders and lights.
func place(asset: String, pos: Vector2, parent: Node = null) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = asset
	var tex := load(HUB_DIR + asset + ".png") as Texture2D
	sprite.texture = tex
	var meta: Dictionary = _manifest.get("assets", {}).get(asset, {})
	if tex and not meta.is_empty():
		var size := Vector2(meta.size[0], meta.size[1])
		var anchor := Vector2(meta.anchor[0], meta.anchor[1])
		sprite.offset = size * 0.5 - anchor
	sprite.scale = Vector2.ONE * SPRITE_SCALE
	sprite.position = pos
	sprite.z_index = 10
	(parent if parent else world).add_child(sprite)
	var info: Dictionary = ASSET_INFO.get(asset, {})
	if not info.get("colliders", []).is_empty():
		var body := StaticBody2D.new()
		body.position = pos
		world.add_child(body)
		for c in info.colliders:
			var shape := CollisionShape2D.new()
			if c[0] is String:
				var circle := CircleShape2D.new()
				# ground circles look squashed on screen; a radius between the
				# horizontal and depth scale feels right in both directions
				circle.radius = float(c[3]) * (px_per_m + depth_per_m) * 0.5
				shape.shape = circle
				shape.position = Vector2(float(c[1]) * px_per_m, -float(c[2]) * depth_per_m)
			else:
				var rect := RectangleShape2D.new()
				rect.size = Vector2(float(c[2]) * px_per_m, float(c[3]) * depth_per_m)
				shape.shape = rect
				shape.position = Vector2((float(c[0]) + float(c[2]) * 0.5) * px_per_m, -(float(c[1]) + float(c[3]) * 0.5) * depth_per_m)
			body.add_child(shape)
	for l in info.get("lights", []):
		_add_light(_to_world(pos, l[0], l[1], l[2]), l[3], float(l[4]), float(l[5]))
	return sprite

func _add_light(pos: Vector2, color: Color, energy: float, light_scale: float) -> PointLight2D:
	if not bool(GraphicsSettings.quality("torch_lights")):
		return null
	var light := PointLight2D.new()
	light.texture = SpriteFactory.tex_light_radial
	light.texture_scale = light_scale
	light.color = color
	light.position = pos
	add_child(light)
	_lights.append({"light": light, "energy": energy})
	return light

func _add_label(text: String, pos: Vector2, size: int = 13, color: Color = GothicTheme.COL_GOLD) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(320, 20)
	label.position = pos - Vector2(160, 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02, 0.95))
	label.add_theme_constant_override("outline_size", 5)
	label.z_index = 30
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

# ---------------------------------------------------------------- ground ----

func _build_ground_mask() -> void:
	var w := int(WORLD_RECT.size.x / MASK_CELL)
	var h := int(WORLD_RECT.size.y / MASK_CELL)
	_mask = Image.create(w, h, false, Image.FORMAT_RGBA8)
	_mask.fill(Color(0, 0, 0, 1))
	# paved plaza and main roads
	_paint_disc(Vector2(0, -230), 430.0, Color.RED)
	_paint_path([Vector2(0, -1080), Vector2(0, -600), Vector2(0, -230), Vector2(0, 700)], 190.0, Color.RED)
	_paint_disc(Vector2(0, -1010), 250.0, Color.RED)
	for target in [Vector2(-1180, -680), Vector2(-560, -140), Vector2(-1190, 470), Vector2(1060, -620),
			Vector2(1100, 280), Vector2(430, 480), Vector2(-220, 540), Vector2(360, -820), Vector2(560, 90)]:
		var bend := Vector2(target.x * 0.5, lerpf(-230.0, target.y, 0.85))
		_paint_path([Vector2(0, -230), bend, target], 120.0, Color.RED)
	# terraces and forecourts
	_paint_rect(Rect2(780, -760, 560, 220), Color.RED)
	_paint_rect(Rect2(840, 240, 520, 120), Color.RED)
	# packed dirt: training yard, smithy yard, around the storehouse
	_paint_rect(Rect2(-1000, 640, 800, 480), Color.GREEN)
	_paint_disc(Vector2(-1320, -600), 200.0, Color.GREEN)
	_paint_disc(Vector2(-1250, 330), 330.0, Color.GREEN)
	_paint_disc(Vector2(560, 90), 170.0, Color.GREEN)

func _paint_disc(center: Vector2, radius: float, channel: Color) -> void:
	var c := (center - WORLD_RECT.position) / MASK_CELL
	var r := radius / MASK_CELL
	for y in range(maxi(0, int(c.y - r)), mini(_mask.get_height(), int(c.y + r) + 1)):
		for x in range(maxi(0, int(c.x - r)), mini(_mask.get_width(), int(c.x + r) + 1)):
			if Vector2(x, y).distance_to(c) <= r:
				_set_mask(x, y, channel)

func _paint_rect(rect: Rect2, channel: Color) -> void:
	var r := Rect2((rect.position - WORLD_RECT.position) / MASK_CELL, rect.size / MASK_CELL)
	for y in range(maxi(0, int(r.position.y)), mini(_mask.get_height(), int(r.end.y))):
		for x in range(maxi(0, int(r.position.x)), mini(_mask.get_width(), int(r.end.x))):
			_set_mask(x, y, channel)

func _paint_path(points: Array, width: float, channel: Color) -> void:
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var steps := int(a.distance_to(b) / (MASK_CELL * 0.5)) + 1
		for s in range(steps + 1):
			_paint_disc(a.lerp(b, float(s) / steps), width * 0.5, channel)

func _set_mask(x: int, y: int, channel: Color) -> void:
	var current := _mask.get_pixel(x, y)
	_mask.set_pixel(x, y, Color(maxf(current.r, channel.r), maxf(current.g, channel.g), 0.0, 1.0))

func _build_ground() -> void:
	var ground := ColorRect.new()
	ground.position = WORLD_RECT.position
	ground.size = WORLD_RECT.size
	ground.z_index = -10
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/hub_ground.gdshader")
	mat.set_shader_parameter("layout_mask", ImageTexture.create_from_image(_mask))
	mat.set_shader_parameter("world_origin", WORLD_RECT.position)
	mat.set_shader_parameter("world_size", WORLD_RECT.size)
	ground.material = mat
	add_child(ground)

# ----------------------------------------------------------------- walls ----

func _build_walls() -> void:
	var north := -1180.0
	var seg := 4.0 * px_per_m
	var x := WORLD_RECT.position.x + seg * 0.5
	while x < WORLD_RECT.end.x:
		if absf(x) > 300.0 + seg * 0.5 - 20.0:
			place("wall_segment", Vector2(x, north))
		x += seg
	for tx in [-1720.0, -900.0, 900.0, 1720.0]:
		place("wall_tower", Vector2(tx, north + 2.0))
	var side_step := 4.0 * depth_per_m
	var y := north + side_step * 0.5
	while y < WORLD_RECT.end.y - 40.0:
		place("wall_side", Vector2(WORLD_RECT.position.x + 30.0, y))
		place("wall_side", Vector2(WORLD_RECT.end.x - 30.0, y))
		y += side_step
	# low fence along the south edge keeps the view open
	var fx := WORLD_RECT.position.x + 200.0
	while fx < WORLD_RECT.end.x - 150.0:
		place("prop_fence", Vector2(fx, WORLD_RECT.end.y - 60.0))
		fx += 3.2 * px_per_m

## One small waystone per world in front of the gate (Q46): walk up and press E.
func _build_world_entrances() -> void:
	var ids: Array = BiomeData.BIOMES.keys()
	for i in range(ids.size()):
		var biome_id := str(ids[i])
		var t := 0.5 if ids.size() == 1 else float(i) / float(ids.size() - 1)
		var pos := Vector2(lerpf(-560.0, 560.0, t), -880.0 + absf(t - 0.5) * 80.0)
		if absf(pos.x - 360.0) < 90.0:
			pos.y += 110.0
		var stone := Sprite2D.new()
		var landmarks: Array = SpriteFactory.get_biome_landmarks(biome_id)
		stone.texture = landmarks[0] if not landmarks.is_empty() else SpriteFactory.tex_blood_shrine
		stone.scale = Vector2.ONE * 0.17
		stone.position = pos
		stone.offset = Vector2(0, -stone.texture.get_height() * 0.42) if stone.texture else Vector2.ZERO
		stone.z_index = 10
		var unlocked: bool = SaveManager.data.unlocked_biomes.has(biome_id)
		stone.modulate = Color.WHITE if unlocked else Color(0.35, 0.35, 0.4, 0.8)
		world.add_child(stone)
		var name_text := str(BiomeData.BIOMES[biome_id].get("name", biome_id))
		stations.append({"id": "world:" + biome_id, "title": "Weg nach " + name_text + ("" if unlocked else "  (gesperrt)"), "pos": pos + Vector2(0, 26), "node": stone})
		_add_light(pos + Vector2(0, -30), Color(BiomeData.BIOMES[biome_id].get("torch_color", Color(0.7, 0.5, 1.0))), 0.7, 1.0)

# --------------------------------------------------------------- effects ----

func _build_effects() -> void:
	# campfire: flames, sparks and a flickering light
	var fire_pos: Vector2 = BUILDINGS[10].pos
	_add_fire(fire_pos + Vector2(0, -12), 1.0)
	# forge glow and braziers
	_add_fire(_to_world(BUILDINGS[2].pos, -2.9, 0.15, 1.05), 0.45)
	for bx in [-3.6, 3.6]:
		_add_fire(_to_world(BUILDINGS[6].pos, bx, -2.6, 1.3), 0.4)
	# chimney smoke
	_add_smoke(_to_world(BUILDINGS[2].pos, -1.4, 1.5, 6.0))
	_add_smoke(_to_world(BUILDINGS[5].pos, -2.6, 1.6, 7.5))
	# drifting pollen / dust over the whole village
	var dust := CPUParticles2D.new()
	dust.texture = SpriteFactory.tex_particle_dot
	dust.amount = GraphicsSettings.particle_amount(70)
	dust.lifetime = 9.0
	dust.preprocess = 9.0
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = WORLD_RECT.size * 0.5
	dust.position = WORLD_RECT.get_center()
	dust.direction = Vector2(1.0, -0.2)
	dust.spread = 30.0
	dust.gravity = Vector2(6, -2)
	dust.initial_velocity_min = 6.0
	dust.initial_velocity_max = 16.0
	dust.scale_amount_min = 0.08
	dust.scale_amount_max = 0.18
	dust.color = Color(1.0, 0.95, 0.75, 0.45)
	dust.z_index = 40
	add_child(dust)

func _add_fire(pos: Vector2, size: float) -> void:
	var flames := CPUParticles2D.new()
	flames.texture = SpriteFactory.tex_particle_dot
	flames.amount = GraphicsSettings.particle_amount(int(40 * size) + 6)
	flames.lifetime = 0.8
	flames.position = pos
	flames.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	flames.emission_sphere_radius = 10.0 * size
	flames.direction = Vector2.UP
	flames.spread = 14.0
	flames.gravity = Vector2(0, -60)
	flames.initial_velocity_min = 25.0 * size
	flames.initial_velocity_max = 60.0 * size
	flames.scale_amount_min = 0.35 * size
	flames.scale_amount_max = 0.8 * size
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	ramp.colors = PackedColorArray([Color(1.0, 0.92, 0.55, 1.0), Color(1.0, 0.45, 0.08, 0.9), Color(0.6, 0.1, 0.02, 0.0)])
	flames.color_ramp = ramp
	flames.z_index = 12
	add_child(flames)
	var sparks := CPUParticles2D.new()
	sparks.texture = SpriteFactory.tex_particle_dot
	sparks.amount = GraphicsSettings.particle_amount(int(12 * size) + 2)
	sparks.lifetime = 1.8
	sparks.position = pos
	sparks.direction = Vector2.UP
	sparks.spread = 30.0
	sparks.gravity = Vector2(8, -30)
	sparks.initial_velocity_min = 30.0
	sparks.initial_velocity_max = 80.0
	sparks.scale_amount_min = 0.06
	sparks.scale_amount_max = 0.12
	sparks.color = Color(1.0, 0.7, 0.3, 0.9)
	sparks.z_index = 12
	add_child(sparks)
	var light := _add_light(pos, Color(1.0, 0.55, 0.2), 1.4 * size + 0.4, 1.6 + size * 1.8)
	if light:
		_flames.append(light)

func _add_smoke(pos: Vector2) -> void:
	var smoke := CPUParticles2D.new()
	smoke.texture = SpriteFactory.tex_light_radial
	smoke.amount = GraphicsSettings.particle_amount(14)
	smoke.lifetime = 5.0
	smoke.preprocess = 5.0
	smoke.position = pos
	smoke.direction = Vector2(0.3, -1.0)
	smoke.spread = 12.0
	smoke.gravity = Vector2(10, -8)
	smoke.initial_velocity_min = 18.0
	smoke.initial_velocity_max = 30.0
	smoke.scale_amount_min = 0.06
	smoke.scale_amount_max = 0.1
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 1.6))
	smoke.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color(0.75, 0.73, 0.7, 0.45), Color(0.8, 0.8, 0.8, 0.0)])
	smoke.color_ramp = ramp
	smoke.z_index = 35
	add_child(smoke)

## Visible village progress (Q40): banners and golden lanterns from the hall level.
func _apply_progress_decor() -> void:
	var hall := HubData.building_level("trophy_hall")
	if hall >= 2:
		for pos in [Vector2(-300, -560), Vector2(300, -560), Vector2(-470, -230), Vector2(470, -230)]:
			place("prop_banner", pos)
	if hall >= 3:
		for pos in [Vector2(-300, 120), Vector2(300, 120), Vector2(-620, -520), Vector2(620, -520)]:
			place("prop_lamppost", pos).modulate = Color(1.15, 1.0, 0.7)
	for building_id in HubData.BUILDINGS:
		var level := HubData.building_level(building_id)
		if level < 2:
			continue
		for st in stations:
			if st.id == building_id:
				_add_label("★".repeat(level), st.pos + Vector2(0, -40), 14, Color(1.0, 0.82, 0.35))

# ------------------------------------------------------------- day/night ----

func set_day_time(t: float) -> void:
	_day_time = fposmod(t, 1.0)
	# 0 = midnight, 0.25 = dawn, 0.5 = noon, 0.75 = dusk
	var sun := clampf(sin((_day_time - 0.25) * TAU) * 1.4 + 0.15, -1.0, 1.0)
	var day_col := Color(1.0, 0.99, 0.96)
	var dusk_col := Color(1.0, 0.74, 0.6)
	var night_col := Color(0.34, 0.4, 0.62)
	var col: Color
	if sun >= 0.35:
		col = day_col
	elif sun >= 0.0:
		col = dusk_col.lerp(day_col, sun / 0.35)
	else:
		col = dusk_col.lerp(night_col, clampf(-sun * 2.5, 0.0, 1.0))
	_day_modulate.color = col
	var night := clampf(1.0 - (sun + 0.2) / 0.6, 0.0, 1.0)
	for entry in _lights:
		var light: PointLight2D = entry.light
		if is_instance_valid(light):
			light.energy = float(entry.energy) * (0.25 + 0.95 * night)
	var phase := "Nacht" if sun < -0.1 else ("Dämmerung" if sun < 0.35 else "Tag")
	if phase != _phase:
		_phase = phase
		day_phase_changed.emit(phase)

func get_day_phase() -> String:
	return _phase

func _process(delta: float) -> void:
	_time += delta
	set_day_time(_day_time + delta / DAY_LENGTH_S)
	for i in range(_flames.size()):
		var light := _flames[i]
		if is_instance_valid(light):
			light.energy *= 0.86 + 0.14 * (0.9 + sin(_time * 11.0 + i * 2.3) * 0.08 + sin(_time * 23.0 + i) * 0.05)
	# idle breathing for the villagers
	for i in range(_npc_sprites.size()):
		var npc := _npc_sprites[i]
		npc.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE * (1.0 + sin(_time * 2.2 + i * 1.3) * 0.012))
