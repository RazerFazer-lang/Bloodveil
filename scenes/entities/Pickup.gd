class_name Pickup
extends Node2D
## Pooled XP Gems, Blood Crystals & Health Orbs with magnetic vacuum pull!

var active: bool = false
var kind: String = "xp" # "xp", "blood_crystal", "health"
var value: int = 5
var magnetized: bool = false
var _speed: float = 0.0
var _bob: float = 0.0
var _sprite: Sprite2D

func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.z_index = 6
	add_child(_sprite)
	visible = false

func spawn(pos: Vector2, p_kind: String, val: int) -> void:
	global_position = pos
	kind = p_kind
	value = val
	magnetized = false
	_speed = 180.0
	_bob = randf() * TAU
	match kind:
		"health":
			_sprite.texture = SpriteFactory.tex_health_orb
			_sprite.scale = Vector2(0.46, 0.46)
			_sprite.modulate = Color(1.3, 1.05, 1.1)
		"blood_crystal":
			_sprite.texture = SpriteFactory.tex_blood_crystal
			_sprite.scale = Vector2(0.48, 0.48)
			_sprite.modulate = Color(1.35, 1.05, 1.1)
		_:
			_sprite.texture = SpriteFactory.tex_xp_gem
			_sprite.scale = Vector2(0.42, 0.42)
			_sprite.modulate = Color(1.15, 1.3, 1.45) if val < 15 else Color(1.5, 1.05, 0.45)
	active = true
	visible = true

func deactivate() -> void:
	active = false
	visible = false

func step_pickup(delta: float, player: Player) -> void:
	if not active:
		return
	_bob += delta * 5.0
	_sprite.position.y = sin(_bob) * 2.5

	var to_p := player.global_position - global_position
	var dist_sq := to_p.length_squared()

	if not magnetized and dist_sq <= player.pickup_radius * player.pickup_radius:
		magnetized = true

	if magnetized:
		_speed = minf(680.0, _speed + 950.0 * delta)
		global_position += to_p.normalized() * _speed * delta
		if dist_sq < 22.0 * 22.0:
			if kind == "health":
				player.hp = minf(player.max_hp, player.hp + float(value))
			else:
				GameEvents.xp_gained.emit(value)
			AudioSynth.play_pickup(kind)
			deactivate()
