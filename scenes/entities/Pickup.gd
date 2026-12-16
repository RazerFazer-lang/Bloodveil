class_name Pickup
extends Node2D
## Pooled XP Gems, Blood Crystals & Health Orbs with magnetic vacuum pull!

var active: bool = false
var kind: String = "xp" # "xp", "blood_crystal", "health", "equipment"
var value: int = 5
var magnetized: bool = false
var _speed: float = 0.0
var _bob: float = 0.0
var _landing := 0.0
var _sprite: Sprite2D
var _aura: Sprite2D
var item_data: Dictionary = {}

func _ready() -> void:
	_aura = Sprite2D.new()
	_aura.texture = SpriteFactory.tex_light_radial
	_aura.z_index = 5
	_aura.scale = Vector2(0.9, 0.9)
	_aura.visible = false
	add_child(_aura)
	_sprite = Sprite2D.new()
	_sprite.z_index = 6
	add_child(_sprite)
	visible = false

func spawn(pos: Vector2, p_kind: String, val: int) -> void:
	global_position = pos
	kind = p_kind
	value = val
	item_data = {}
	magnetized = false
	_speed = 180.0
	_landing = .64 if kind == "equipment" else 0.0
	_bob = randf() * TAU
	_aura.visible = kind == "equipment"
	match kind:
		"health":
			_sprite.texture = SpriteFactory.tex_health_orb
			_sprite.scale = Vector2(0.46, 0.46)
			_sprite.modulate = Color(1.3, 1.05, 1.1)
		"blood_crystal":
			_sprite.texture = SpriteFactory.tex_blood_crystal
			_sprite.scale = Vector2(0.48, 0.48)
			_sprite.modulate = Color(1.35, 1.05, 1.1)
		"equipment":
			_sprite.texture = SpriteFactory.tex_blood_crystal
			_sprite.scale = Vector2(0.34, 0.34)
			var rarity := int(item_data.get("rarity", EquipmentData.Rarity.COMMON))
			var rarity_color := EquipmentData.get_rarity_color(rarity)
			_sprite.modulate = rarity_color * 1.25
			_aura.modulate = Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.38)
			_aura.scale = Vector2(0.4, 0.4)
			_aura.visible = true
		_:
			_sprite.texture = SpriteFactory.tex_xp_gem
			_sprite.scale = Vector2(0.42, 0.42)
			_sprite.modulate = Color(1.15, 1.3, 1.45) if val < 15 else Color(1.5, 1.05, 0.45)
	active = true
	visible = true

func spawn_equipment(pos: Vector2, item: Dictionary) -> void:
	spawn(pos, "equipment", 0)
	item_data = item.duplicate(true)
	var rarity_color := EquipmentData.get_rarity_color(int(item_data.get("rarity", EquipmentData.Rarity.COMMON)))
	_sprite.texture = SpriteFactory.get_loot_icon(str(item_data.get("icon", "loot_charm")))
	_sprite.scale = Vector2(0.20, 0.20)
	_sprite.modulate = rarity_color * 1.25
	_aura.modulate = Color(rarity_color.r, rarity_color.g, rarity_color.b, 0.38)

func deactivate() -> void:
	active = false
	visible = false
	_aura.visible = false
	item_data = {}

func pull_to_player() -> void:
	if kind == "equipment":
		magnetized = true
		_landing = 0.0
		_speed = 2800.0

func step_pickup(delta: float, player: Player) -> void:
	if not active:
		return
	_bob += delta * 5.0
	_sprite.position.y = sin(_bob) * 2.5
	if kind == "equipment":
		var pulse := 1.0 + sin(_bob * 1.4) * 0.08
		_aura.scale = Vector2(0.4, 0.4) * pulse

	var to_p := player.global_position - global_position
	var dist_sq := to_p.length_squared()

	_landing = maxf(0.0,_landing-delta)
	if not magnetized and _landing <= 0.0 and dist_sq <= player.pickup_radius * player.pickup_radius:
		magnetized = true

	if magnetized:
		_speed = minf(2800.0 if kind == "equipment" and _speed >= 2000.0 else 680.0, _speed + 950.0 * delta)
		global_position = global_position.move_toward(player.global_position,_speed*delta)
		if global_position.distance_squared_to(player.global_position) < 22.0 * 22.0:
			if kind == "equipment":
				SaveManager.add_equipment(item_data, player.char_id)
			elif kind == "health":
				player.hp = minf(player.max_hp, player.hp + float(value))
			else:
				GameEvents.xp_gained.emit(value)
			AudioSynth.play_pickup(kind)

			deactivate()
