class_name BloodLayer
extends Node2D
## Persistent Blood Decals on the Gothic floor (capped pool for locked 60+ FPS!)

const MAX_DECALS := 320
var _decals: Array[Sprite2D] = []
var _next_idx: int = 0
var gore_scale: float = 1.0

func _ready() -> void:
	z_index = 2
	for i in range(MAX_DECALS):
		var s := Sprite2D.new()
		s.visible = false
		add_child(s)
		_decals.append(s)
	GameEvents.blood_splatter_requested.connect(_on_blood_splatter)

func _on_blood_splatter(pos: Vector2, direction: Vector2, intensity: float) -> void:
	if gore_scale <= 0.01 or SpriteFactory.tex_blood_splat.is_empty():
		return
	var s := _decals[_next_idx]
	_next_idx = (_next_idx + 1) % MAX_DECALS
	s.texture = SpriteFactory.tex_blood_splat[randi() % SpriteFactory.tex_blood_splat.size()]
	var offset := direction.normalized() * randf_range(4.0, 18.0) if direction.length_squared() > 0.01 else Vector2(randf_range(-8, 8), randf_range(-8, 8))
	s.global_position = pos + offset
	s.rotation = randf() * TAU
	var sc := randf_range(0.55, 1.15) * intensity * gore_scale
	s.scale = Vector2(sc, sc)
	s.modulate = Color(randf_range(0.85, 1.1), 1.0, 1.0, randf_range(0.72, 0.94))
	s.visible = true
