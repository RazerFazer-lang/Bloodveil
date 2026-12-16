extends Node
## Loads ALL Blender 5.2 3D Animated SpriteSheets (8x 12-frame Characters/Enemies + 13x Multi-Frame Weapons/VFX)
## plus 3D PBR World Props, Pickups, Decals & Dynamic 2D Lights!

var tex_menu_bg: Texture2D
var tex_training_dummy: Texture2D
var biome_key_arts: Dictionary = {}
var biome_particle_textures: Dictionary = {}
var ability_icons: Dictionary = {}

# 8 Blender 5.2 3D Animated Character & Enemy 6x2 SpriteSheets (Row 0 = Walk/Fly, Row 1 = Attack/Cast)!
var sheet_hero: Texture2D
var sheet_ghoul: Texture2D
var sheet_bat: Texture2D
var sheet_mage: Texture2D
var sheet_hellhound: Texture2D
var sheet_exploder: Texture2D
var sheet_knight: Texture2D
var sheet_boss: Texture2D

# Backwards-compatible aliases
var tex_player: Texture2D
var tex_enemy_ghoul: Texture2D
var tex_enemy_bat: Texture2D
var tex_enemy_mage: Texture2D
var tex_enemy_hellhound: Texture2D
var tex_enemy_exploder: Texture2D
var tex_enemy_knight: Texture2D
var tex_enemy_boss: Texture2D

# 13 Blender 5.2 3D Animated Weapon, Projectile & Spell Explosion SpriteSheets (1-row strips)!
var vfx_scythe_slash: Texture2D      # 6 frames (160x160)
var vfx_blood_dagger: Texture2D      # 6 frames (96x96)
var vfx_soul_blade: Texture2D        # 6 frames (96x96)
var vfx_frost_bolt: Texture2D        # 6 frames (96x96)
var vfx_plague_flask: Texture2D      # 6 frames (96x96)
var vfx_bone_skull: Texture2D        # 6 frames (96x96)
var vfx_enemy_bolt: Texture2D        # 6 frames (80x80)
var vfx_hellfire_nova: Texture2D     # 8 frames (192x192)
var vfx_lightning_strike: Texture2D  # 6 frames (192x192)
var vfx_blood_explosion: Texture2D   # 8 frames (192x192)
var vfx_frost_shatter: Texture2D     # 8 frames (192x192)
var vfx_plague_burst: Texture2D      # 8 frames (192x192)
var vfx_boss_aoe_rune: Texture2D     # 6 frames (192x192)

# Static 3D PBR World Props & Pickups
var tex_dagger: Texture2D
var tex_soul_blade: Texture2D
var tex_frost_bolt: Texture2D
var tex_moon_bow: Texture2D
var tex_moon_arrow: Texture2D
var tex_plague_flask: Texture2D
var tex_bone_skull: Texture2D
var tex_slash_arc: Texture2D
var tex_scythe_icon: Texture2D
var tex_boss_chest: Texture2D
var tex_blood_shrine: Texture2D
var tex_healing_fountain: Texture2D
var tex_pillar: Texture2D
var tex_gravestone: Texture2D
var tex_torch: Texture2D
var tex_landmark_graveyard: Texture2D
var tex_landmark_cathedral: Texture2D
var tex_landmark_crypt: Texture2D
var tex_landmark_castle: Texture2D
var tex_landmark_forest: Texture2D
var biome_landmarks: Dictionary = {}
var tex_xp_gem: Texture2D
var tex_blood_crystal: Texture2D
var tex_health_orb: Texture2D
var loot_icons: Dictionary = {}
var gear_aura_arts: Dictionary = {}

var tex_blood_splat: Array[ImageTexture] = []
var tex_light_radial: ImageTexture
var tex_ground_tile: ImageTexture
var tex_forest_tile: ImageTexture
var tex_cathedral_tile: ImageTexture
var tex_particle_dot: ImageTexture
var tex_shadow_oval: ImageTexture

func _ready() -> void:
	tex_menu_bg = _load_png("res://assets/art/menu_cinematic.png")
	tex_training_dummy = _load_png("res://assets/sprites/training_dummy.png")
	biome_key_arts = {
		"sakura_ford": _load_png("res://assets/art/biomes/sakura_ford.png"),
		"honey_vale": _load_png("res://assets/art/biomes/honey_vale.png"),
		"verdant_forest": _load_png("res://assets/art/biomes/forest.png"),
		"cursed_graveyard": _load_png("res://assets/art/biomes/graveyard.png"),
		"blood_cathedral": _load_png("res://assets/art/biomes/cathedral.png"),
		"scorched_crypt": _load_png("res://assets/art/biomes/crypt.png"),
		"castle_battlements": _load_png("res://assets/art/biomes/battlements.png"),
	}
	biome_particle_textures = {
		"forest": _load_png("res://assets/blender_renders/vfx_biome_forest.png"),
		"graveyard": _load_png("res://assets/blender_renders/vfx_biome_graveyard.png"),
		"cathedral": _load_png("res://assets/blender_renders/vfx_biome_cathedral.png"),
		"crypt": _load_png("res://assets/blender_renders/vfx_biome_crypt.png"),
		"battlements": _load_png("res://assets/blender_renders/vfx_biome_battlements.png"),
	}

	# 8x 12-frame 3D Blender Character & Enemy SpriteSheets (6 cols x 2 rows)
	sheet_hero = _load_png("res://assets/blender_renders/sheet_hero.png")
	sheet_ghoul = _load_png("res://assets/blender_renders/sheet_ghoul.png")
	sheet_bat = _load_png("res://assets/blender_renders/sheet_bat.png")
	sheet_mage = _load_png("res://assets/blender_renders/sheet_mage.png")
	sheet_hellhound = _load_png("res://assets/blender_renders/sheet_hellhound.png")
	sheet_exploder = _load_png("res://assets/blender_renders/sheet_exploder.png")
	sheet_knight = _load_png("res://assets/blender_renders/sheet_knight.png")
	sheet_boss = _load_png("res://assets/blender_renders/sheet_boss.png")

	tex_player = sheet_hero
	tex_enemy_ghoul = sheet_ghoul
	tex_enemy_bat = sheet_bat
	tex_enemy_mage = sheet_mage
	tex_enemy_hellhound = sheet_hellhound
	tex_enemy_exploder = sheet_exploder
	tex_enemy_knight = sheet_knight
	tex_enemy_boss = sheet_boss

	# 13x Multi-Frame 3D Blender Weapon & VFX SpriteSheets
	vfx_scythe_slash = _load_png("res://assets/blender_renders/vfx_scythe_slash_sheet.png")
	vfx_blood_dagger = _load_png("res://assets/blender_renders/vfx_blood_dagger_sheet.png")
	vfx_soul_blade = _load_png("res://assets/blender_renders/vfx_soul_blade_sheet.png")
	vfx_frost_bolt = _load_png("res://assets/blender_renders/vfx_frost_bolt_sheet.png")
	vfx_plague_flask = _load_png("res://assets/blender_renders/vfx_plague_flask_sheet.png")
	vfx_bone_skull = _load_png("res://assets/blender_renders/vfx_bone_skull_sheet.png")
	vfx_enemy_bolt = _load_png("res://assets/blender_renders/vfx_enemy_bolt_sheet.png")
	vfx_hellfire_nova = _load_png("res://assets/blender_renders/vfx_hellfire_nova_sheet.png")
	vfx_lightning_strike = _load_png("res://assets/blender_renders/vfx_lightning_strike_sheet.png")
	vfx_blood_explosion = _load_png("res://assets/blender_renders/vfx_blood_explosion_sheet.png")
	vfx_frost_shatter = _load_png("res://assets/blender_renders/vfx_frost_shatter_sheet.png")
	vfx_plague_burst = _load_png("res://assets/blender_renders/vfx_plague_burst_sheet.png")
	vfx_boss_aoe_rune = _load_png("res://assets/blender_renders/vfx_boss_aoe_rune_sheet.png")

	# Static 3D PBR Props & Icons
	tex_dagger = _load_png("res://assets/blender_renders/weapon_blood_dagger.png")
	tex_soul_blade = _load_png("res://assets/blender_renders/weapon_soul_blade.png")
	tex_frost_bolt = _load_png("res://assets/blender_renders/weapon_frost_bolt.png")
	tex_moon_bow = _load_png("res://assets/blender_renders/weapon_moon_bow.png")
	tex_moon_arrow = _load_png("res://assets/blender_renders/weapon_moon_arrow.png")
	tex_plague_flask = _load_png("res://assets/blender_renders/weapon_plague_flask.png")
	tex_bone_skull = _load_png("res://assets/blender_renders/weapon_bone_skull.png")
	tex_slash_arc = _load_png("res://assets/blender_renders/weapon_slash_arc.png")
	tex_scythe_icon = _load_png("res://assets/blender_renders/weapon_scythe_icon.png")
	tex_boss_chest = _load_png("res://assets/blender_renders/prop_boss_chest.png")
	tex_blood_shrine = _load_png("res://assets/blender_renders/prop_blood_shrine.png")
	tex_healing_fountain = _load_png("res://assets/blender_renders/prop_healing_fountain.png")
	tex_pillar = _load_png("res://assets/blender_renders/prop_pillar.png")
	tex_gravestone = _load_png("res://assets/blender_renders/prop_gravestone.png")
	tex_torch = _load_png("res://assets/blender_renders/prop_torch_brazier.png")
	tex_landmark_graveyard = _load_png("res://assets/blender_renders/prop_biome_dead_tree.png")
	tex_landmark_cathedral = _load_png("res://assets/blender_renders/prop_biome_reliquary.png")
	tex_landmark_crypt = _load_png("res://assets/blender_renders/prop_biome_ember_vent.png")
	tex_landmark_castle = _load_png("res://assets/blender_renders/prop_biome_gargoyle.png")
	tex_landmark_forest = _load_png("res://assets/blender_renders/prop_biome_sacred_tree.png")
	biome_landmarks = {
		"verdant_forest": [tex_landmark_forest, tex_landmark_graveyard],
		"cursed_graveyard": [tex_landmark_graveyard, tex_gravestone],
		"blood_cathedral": [tex_landmark_cathedral, tex_pillar],
		"scorched_crypt": [tex_landmark_crypt, tex_pillar],
		"castle_battlements": [tex_landmark_castle, tex_pillar],
	}
	tex_xp_gem = _load_png("res://assets/blender_renders/pickup_xp_gem.png")
	tex_blood_crystal = _load_png("res://assets/blender_renders/pickup_blood_crystal.png")
	tex_health_orb = _load_png("res://assets/blender_renders/pickup_health_potion.png")
	loot_icons = {
		"loot_mantle": _load_png("res://assets/blender_renders/loot_mantle.png"),
		"loot_boots": _load_png("res://assets/blender_renders/loot_boots.png"),
		"loot_charm": _load_png("res://assets/blender_renders/loot_charm.png"),
		"loot_moss_heart": _load_png("res://assets/blender_renders/loot_moss_heart.png"),
		"loot_ring": _load_png("res://assets/blender_renders/loot_ring.png"),
		"loot_pendant": _load_png("res://assets/blender_renders/loot_pendant.png"),
		"loot_lantern": _load_png("res://assets/blender_renders/loot_lantern.png"),
		"loot_chalice": _load_png("res://assets/blender_renders/loot_chalice.png"),
		"loot_crown": _load_png("res://assets/blender_renders/loot_crown.png"),
		"loot_worldroot": _load_png("res://assets/blender_renders/loot_worldroot.png"),
	}
	gear_aura_arts = {
		"storm": _load_png("res://assets/blender_renders/aura_storm.png"),
		"phoenix": _load_png("res://assets/blender_renders/aura_phoenix.png"),
		"worldroot": _load_png("res://assets/blender_renders/aura_worldroot.png"),
	}
	ability_icons = {
		"crimson_scythe": tex_scythe_icon,
		"knight_sword": tex_scythe_icon,
		"blood_daggers": tex_dagger,
		"soul_orbitals": tex_soul_blade,
		"frost_crossbow": tex_frost_bolt,
		"moonbow": tex_moon_bow,
		"hellfire_nova": _strip_frame(vfx_hellfire_nova, 8, 2),
		"lightning_storm": _strip_frame(vfx_lightning_strike, 6),
		"plague_flask": tex_plague_flask,
		"bone_minions": tex_bone_skull,
		"seraphic_bell": loot_icons["loot_chalice"],
		"blood_heart": loot_icons["loot_moss_heart"],
		"shadow_boots": loot_icons["loot_boots"],
		"soul_lantern": loot_icons["loot_lantern"],
		"frost_rune": loot_icons["loot_ring"],
		"pyro_tome": loot_icons["loot_chalice"],
		"storm_amulet": loot_icons["loot_pendant"],
		"thorn_quiver": loot_icons["loot_worldroot"],
		"healing_aura": loot_icons["loot_worldroot"],
		"sanctuary": loot_icons["loot_chalice"],
		"soul_conduit": loot_icons["loot_lantern"],
	}

	for i in range(4):
		tex_blood_splat.append(_make_blood_splat_texture(i * 1337 + 42))
	tex_light_radial = _make_radial_light_texture(256)
	tex_ground_tile = _make_gothic_stone_tile(128, false)
	tex_forest_tile = _make_forest_moss_tile(128)
	tex_cathedral_tile = _make_gothic_stone_tile(128, true)
	tex_particle_dot = _make_orb_texture(Color(1, 1, 1), Color(1, 1, 1), 14)
	tex_shadow_oval = _make_shadow_oval(52, 24)

func _load_png(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var res := load(res_path)
		if res is Texture2D:
			return res
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img:
			return ImageTexture.create_from_image(img)
	return _make_orb_texture(Color(0.85, 0.15, 0.28), Color(1, 1, 1), 48)

func get_biome_landmarks(biome_id: String) -> Array:
	return biome_landmarks.get(biome_id, [tex_gravestone, tex_pillar])

func get_biome_key_art(biome_id: String) -> Texture2D:
	return biome_key_arts.get(biome_id, tex_menu_bg)

func get_biome_particle(particle_id: String) -> Texture2D:
	return biome_particle_textures.get(particle_id, tex_particle_dot)

func get_ability_icon(ability_id: String) -> Texture2D:
	return ability_icons.get(ability_id, tex_particle_dot)

func get_loot_icon(icon_id: String) -> Texture2D:
	return loot_icons.get(icon_id, loot_icons.get("loot_charm"))

func get_gear_aura(style_id: String) -> Texture2D:
	return gear_aura_arts.get(style_id, null)

func _strip_frame(texture: Texture2D, frame_count: int, frame_index: int = 0) -> Texture2D:
	if not texture or frame_count <= 0:
		return tex_particle_dot
	var frame := AtlasTexture.new()
	frame.atlas = texture
	var frame_width := texture.get_width() / float(frame_count)
	frame.region = Rect2(frame_width * clampi(frame_index, 0, frame_count - 1), 0, frame_width, texture.get_height())
	return frame

func _create_img(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img

func _draw_circle(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	var x0 := maxi(0, int(floor(cx - r)))
	var x1 := mini(img.get_width() - 1, int(ceil(cx + r)))
	var y0 := maxi(0, int(floor(cy - r)))
	var y1 := mini(img.get_height() - 1, int(ceil(cy + r)))
	var r2 := r * r
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := x - cx
			var dy := y - cy
			if dx * dx + dy * dy <= r2:
				img.set_pixel(x, y, col)

func _make_shadow_oval(w: int, h: int) -> ImageTexture:
	var img := _create_img(w, h)
	var hw := w * 0.5
	var hh := h * 0.5
	for y in range(h):
		for x in range(w):
			var dx := (x - hw + 0.5) / hw
			var dy := (y - hh + 0.5) / hh
			var d := sqrt(dx * dx + dy * dy)
			if d <= 1.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, (1.0 - d * d) * 0.52))
	return ImageTexture.create_from_image(img)

func _make_blood_splat_texture(seed_val: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var img := _create_img(64, 64)
	var base_r := rng.randf_range(9.0, 14.0)
	_draw_circle(img, 32, 32, base_r, Color(0.48, 0.02, 0.06, 0.88))
	_draw_circle(img, 32, 32, base_r * 0.65, Color(0.68, 0.04, 0.09, 0.92))
	for i in range(14):
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(6.0, 26.0)
		var dr := rng.randf_range(1.5, 5.5) * (1.0 - dist / 34.0)
		var col := Color(0.55, 0.02, 0.07, rng.randf_range(0.65, 0.92))
		_draw_circle(img, 32 + cos(ang) * dist, 32 + sin(ang) * dist, maxf(1.2, dr), col)
	return ImageTexture.create_from_image(img)

func _make_orb_texture(outer: Color, inner: Color, size: int = 20) -> ImageTexture:
	var img := _create_img(size, size)
	var half := size * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(x - half + 0.5, y - half + 0.5).length() / (half * 0.9)
			if d <= 1.0:
				var c := inner.lerp(outer, d)
				c.a = clampf(1.0 - pow(d, 2.5), 0.0, 1.0)
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _make_radial_light_texture(size: int) -> ImageTexture:
	var img := _create_img(size, size)
	var half := size * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(x - half, y - half).length() / half
			var v := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, v * v))
	return ImageTexture.create_from_image(img)

func _make_gothic_stone_tile(size: int, cathedral_checker: bool) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001 if not cathedral_checker else 4444
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var n := rng.randf_range(-0.018, 0.018)
			var base: Color
			if cathedral_checker:
				var checker := ((int(x / 32) + int(y / 32)) % 2) == 0
				base = Color(0.11 + n, 0.085 + n, 0.125 + n) if checker else Color(0.075 + n, 0.058 + n, 0.092 + n)
				if x % 32 == 0 or y % 32 == 0:
					base = Color(0.035, 0.024, 0.045)
			else:
				base = Color(0.092 + n, 0.082 + n, 0.112 + n)
				var row := int(y / 32)
				var offset := 32 if (row % 2 == 1) else 0
				var lx := (x + offset) % 64
				var ly := y % 32
				if lx == 0 or ly == 0: base = Color(0.04, 0.032, 0.055)
				elif lx == 1 or ly == 1: base = Color(0.125, 0.112, 0.148)
			img.set_pixel(x, y, base)
	return ImageTexture.create_from_image(img)

func _make_forest_moss_tile(size: int) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = 198407
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var broad := sin(float(x) * 0.075 + sin(float(y) * 0.05) * 2.4) * cos(float(y) * 0.064)
			var grain := rng.randf_range(-0.027, 0.027)
			var moss := clampf((broad + 0.35) * 0.5, 0.0, 0.72)
			var color := Color(0.034, 0.074, 0.047).lerp(Color(0.066, 0.13, 0.071), moss)
			color.r += grain * 0.7
			color.g += grain
			color.b += grain * 0.55
			if rng.randf() < 0.018:
				color = color.lerp(Color(0.16, 0.24, 0.105), 0.34)
			img.set_pixel(x, y, color)
	# Fine blades break up the repeating ground without looking like noisy grass carpet.
	for i in range(260):
		var x := rng.randi_range(0, size - 1)
		var y := rng.randi_range(0, size - 1)
		var length := rng.randi_range(2, 6)
		var shade := Color(0.09, 0.19, 0.09) if i % 3 else Color(0.14, 0.22, 0.11)
		for step in range(length):
			var px := posmod(x + int(round(sin(float(step) * 0.45))), size)
			var py := posmod(y - step, size)
			img.set_pixel(px, py, img.get_pixel(px, py).lerp(shade, 0.38))
	# Small leaf litter patches give the tile a natural, repeatable silhouette.
	for i in range(28):
		var x := rng.randi_range(2, size - 3)
		var y := rng.randi_range(2, size - 3)
		var leaf := Color(0.20, 0.24, 0.075, 0.9) if i % 2 == 0 else Color(0.11, 0.19, 0.08, 0.9)
		img.set_pixel(x, y, leaf)
		img.set_pixel(posmod(x + 1, size), posmod(y - 1, size), leaf.darkened(0.12))
	return ImageTexture.create_from_image(img)
