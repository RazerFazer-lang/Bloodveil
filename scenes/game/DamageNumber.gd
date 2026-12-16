class_name DamageNumber
extends Node2D
## Pooled Pop-up Damage Numbers (White normal, Gold Crit, Crimson Blood, OVERKILL!)

## Set by the 3D arena: maps a 2D world point (px) to the screen. When set, the
## numbers live on a screen CanvasLayer and rise in screen space.
static var projector: Callable

var active: bool = false
var _world_pos: Vector2
var _screen_offset: Vector2
var _vel: Vector2 = Vector2.ZERO
var _life: float = 0.0
var _max_life: float = 0.65
var _label: Label

func _ready() -> void:
	z_index = 30
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_constant_override("outline_size", 4)
	_label.add_theme_color_override("font_outline_color", Color(0.05, 0.01, 0.03, 0.95))
	add_child(_label)
	visible = false

func spawn(pos: Vector2, amount: int, damage_type: String, is_crit: bool, is_overkill: bool) -> void:
	global_position = pos + Vector2(randf_range(-10, 10), randf_range(-6, 6))
	_world_pos = global_position
	_screen_offset = Vector2.ZERO
	if projector.is_valid():
		global_position = projector.call(_world_pos, 1.9)
	_vel = Vector2(randf_range(-28, 28), randf_range(-85, -55))
	_max_life = 0.85 if (is_crit or is_overkill) else 0.55
	_life = _max_life

	var txt := str(amount)
	if is_overkill:
		txt += " OVERKILL!"
		_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.32))
		_label.add_theme_font_size_override("font_size", 22)
	elif is_crit:
		txt += "!"
		_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.22))
		_label.add_theme_font_size_override("font_size", 20)
	elif damage_type == "bleed":
		_label.add_theme_color_override("font_color", Color(0.95, 0.15, 0.28))
		_label.add_theme_font_size_override("font_size", 14)
	else:
		_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.98))
		_label.add_theme_font_size_override("font_size", 15)

	_label.text = txt
	_label.position = Vector2(-40, -12)
	scale = Vector2(1.35, 1.35) if (is_crit or is_overkill) else Vector2.ONE
	modulate.a = 1.0
	active = true
	visible = true

func _process(delta: float) -> void:
	if not active:
		return
	_life -= delta
	if _life <= 0.0:
		active = false
		visible = false
		return
	if projector.is_valid():
		_screen_offset += _vel * delta
		global_position = projector.call(_world_pos, 1.9) + _screen_offset
	else:
		global_position += _vel * delta
	_vel.y += 140.0 * delta
	scale = scale.lerp(Vector2.ONE, delta * 10.0)
	modulate.a = clampf(_life / (_max_life * 0.45), 0.0, 1.0)
