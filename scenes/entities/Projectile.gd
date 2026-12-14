class_name Projectile
extends Node2D
## Pooled 3D Animated Multi-Element Projectile, Scythe Sweep, Homing Bone Skull & Occult Enemy Bolt!
## Plays real 6-frame Blender 3D weapon/VFX SpriteSheets!

var active: bool = false
var kind: String = "blood_daggers"
var element: String = "blood"
var is_enemy_shot: bool = false
var attacker_id: int = 1
var direction: Vector2 = Vector2.RIGHT
var speed: float = 560.0
var damage: float = 15.0
var pierce: int = 1
var bleed_stacks: int = 1
var crit_chance: float = 0.15
var lifetime: float = 1.2
var max_lifetime: float = 1.2
var radius: float = 16.0
var _anim_time: float = 0.0
var _anim_fps: float = 18.0
var _hit_ids: Dictionary = {}
var _sprite: Sprite2D
var _trail: Line2D
var _trail_points := PackedVector2Array()
var _trail_timer: float = 0.0
var _main: Node

func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.hframes = 6
	_sprite.vframes = 1
	_sprite.z_index = 11
	add_child(_sprite)
	_trail = Line2D.new()
	_trail.name = "WeaponTrail"
	_trail.top_level = true
	_trail.z_index = 10
	_trail.width = 7.0
	_trail.antialiased = true
	_trail.visible = false
	var trail_material := CanvasItemMaterial.new()
	trail_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_trail.material = trail_material
	add_child(_trail)
	visible = false

func setup_shot(main_ref: Node, p_kind: String, pos: Vector2, dir: Vector2, dmg: float, area: float, p_pierce: int, bleed: int, crit: float, elem: String, aid: int) -> void:
	_main = main_ref
	kind = p_kind
	element = elem
	is_enemy_shot = false
	attacker_id = aid
	global_position = pos
	direction = dir.normalized()
	rotation = direction.angle()
	damage = dmg
	pierce = p_pierce
	bleed_stacks = bleed
	crit_chance = crit
	_anim_time = 0.0
	_sprite.hframes = 6
	_sprite.vframes = 1
	_sprite.frame = 0
	_hit_ids.clear()

	match kind:
		"slash":
			speed = 52.0
			lifetime = 0.25
			max_lifetime = 0.25
			radius = 66.0 * area
			_sprite.texture = SpriteFactory.vfx_scythe_slash
			_sprite.scale = Vector2(area * 0.92, area * 0.92)
			_sprite.modulate = Color(1.4, 0.92, 0.95, 0.98)
		"frost_crossbow":
			speed = 650.0
			lifetime = 1.25
			max_lifetime = 1.25
			radius = 18.0 * area
			_anim_fps = 18.0
			_sprite.texture = SpriteFactory.vfx_frost_bolt
			_sprite.scale = Vector2(0.56 * area, 0.56 * area)
			_sprite.modulate = Color(1.25, 1.35, 1.5, 1.0)
		"moonbow":
			speed = 760.0
			lifetime = 1.25
			max_lifetime = 1.25
			radius = 15.0 * area
			_anim_fps = 0.0
			_sprite.hframes = 1
			_sprite.texture = SpriteFactory.tex_moon_arrow
			_sprite.scale = Vector2(0.19 * area, 0.19 * area)
			_sprite.modulate = Color(1.18, 1.42, 1.16, 1.0)
		"plague_flask":
			speed = 430.0
			lifetime = 1.35
			max_lifetime = 1.35
			radius = 24.0 * area
			_anim_fps = 16.0
			_sprite.texture = SpriteFactory.vfx_plague_flask
			_sprite.scale = Vector2(0.55 * area, 0.55 * area)
			_sprite.modulate = Color(1.25, 1.4, 1.25, 1.0)
		"bone_minions":
			speed = 360.0
			lifetime = 2.4
			max_lifetime = 2.4
			radius = 20.0 * area
			_anim_fps = 15.0
			_sprite.texture = SpriteFactory.vfx_bone_skull
			_sprite.scale = Vector2(0.50 * area, 0.50 * area)
			_sprite.modulate = Color(1.25, 1.1, 1.4, 1.0)
		_:
			speed = 620.0
			lifetime = 1.15
			max_lifetime = 1.15
			radius = 16.0 * area
			_anim_fps = 20.0
			_sprite.texture = SpriteFactory.vfx_blood_dagger
			_sprite.scale = Vector2(0.54 * area, 0.54 * area)
			_sprite.modulate = Color(1.3, 1.15, 1.2, 1.0)
	_configure_trail()
	active = true
	visible = true

func setup_enemy_bolt(main_ref: Node, pos: Vector2, dir: Vector2, dmg: float) -> void:
	_main = main_ref
	kind = "enemy_bolt"
	is_enemy_shot = true
	global_position = pos
	direction = dir.normalized()
	rotation = 0.0
	speed = 245.0
	damage = dmg
	lifetime = 3.2
	max_lifetime = 3.2
	radius = 13.0
	_anim_time = 0.0
	_anim_fps = 16.0
	_sprite.hframes = 6
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.texture = SpriteFactory.vfx_enemy_bolt
	_sprite.scale = Vector2(0.48, 0.48)
	_sprite.modulate = Color(1.4, 1.1, 1.45, 1.0)
	_configure_trail()
	active = true
	visible = true

func _configure_trail() -> void:
	_trail_points.clear()
	_trail_timer = 0.0
	_trail.clear_points()
	_trail.visible = kind != "slash"
	var trail_color := Color(1.0, 0.2, 0.32, 0.74)
	match kind:
		"frost_crossbow": trail_color = Color(0.38, 0.82, 1.0, 0.8)
		"moonbow": trail_color = Color(0.42, 1.0, 0.62, 0.82)
		"plague_flask": trail_color = Color(0.32, 0.95, 0.38, 0.74)
		"bone_minions": trail_color = Color(0.7, 0.35, 1.0, 0.72)
		"enemy_bolt": trail_color = Color(1.0, 0.16, 0.36, 0.78)
	_trail.gradient = Gradient.new()
	_trail.gradient.set_color(0, trail_color)
	_trail.gradient.set_color(1, Color(trail_color.r, trail_color.g, trail_color.b, 0.0))
	_trail.width = 8.0 if kind == "bone_minions" else 6.0
	_trail.add_point(global_position)

func deactivate() -> void:
	active = false
	visible = false
	if is_instance_valid(_trail):
		_trail.visible = false
		_trail.clear_points()
	_trail_points.clear()

func _process(delta: float) -> void:
	if not active:
		return
	lifetime -= delta
	if lifetime <= 0.0:
		deactivate()
		return

	# Advance 3D Blender Weapon Animation Frames!
	_anim_time += delta
	_trail_timer += delta
	if _trail.visible and _trail_timer >= 0.025:
		_trail_timer = 0.0
		if _trail_points.is_empty() or _trail_points[0].distance_to(global_position) >= 5.0:
			_trail_points.insert(0, global_position)
			while _trail_points.size() > 8:
				_trail_points.remove_at(_trail_points.size() - 1)
			_trail.points = _trail_points
	if kind == "slash":
		var t := clampf(1.0 - (lifetime / maxf(0.01, max_lifetime)), 0.0, 0.999)
		_sprite.frame = clampi(int(t * 6.0), 0, 5)
		_sprite.modulate.a = clampf(lifetime / 0.08, 0.0, 1.0)
	elif _sprite.hframes > 1:
		_sprite.frame = int(_anim_time * _anim_fps) % 6

	# Homing for Bone Summons!
	if kind == "bone_minions" and _main and _main.has_method("get_nearest_enemy"):
		var target: Node2D = _main.get_nearest_enemy(global_position, 320.0)
		if target:
			var desired := (target.global_position - global_position).normalized()
			direction = direction.lerp(desired, minf(1.0, delta * 6.5)).normalized()
			_sprite.flip_h = direction.x < 0.0
			rotation = 0.0

	global_position += direction * speed * delta

	if not _main:
		return

	if is_enemy_shot:
		if _main.player and not _main.player.is_downed:
			if global_position.distance_squared_to(_main.player.global_position) < (radius + 13.0) * (radius + 13.0):
				_main.player.take_damage(damage)
				deactivate()
		return

	var hits: Array = _main.get_enemies_in_radius(global_position, radius)
	for e in hits:
		var eid: int = e.get_instance_id()
		if _hit_ids.has(eid):
			continue
		_hit_ids[eid] = true
		var is_crit: bool = randf() < crit_chance
		var final_dmg: float = damage * (float(_main.player.crit_mult) if is_crit else 1.0)
		e.take_damage(final_dmg, direction, element, is_crit, bleed_stacks, _main.player.blood_damage_mult, attacker_id)
		_main.player.heal_from_lifesteal(final_dmg)
		if kind != "slash":
			if kind == "plague_flask" and _main.has_method("spawn_3d_vfx"):
				_main.spawn_3d_vfx("plague_burst", e.global_position, 52.0)
			pierce -= 1
			if pierce <= 0:
				deactivate()
				return
