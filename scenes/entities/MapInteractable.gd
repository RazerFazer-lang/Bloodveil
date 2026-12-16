class_name MapInteractable
extends Node2D
## Interactive Dark Fantasy Map Objects:
## - Boss Chests, Blood Shrines (HP Sacrifice -> Epic Buff), Healing Fountains, Teleporters, Spike Traps & Destructible Urns!

var kind: String = "shrine" # "chest", "shrine", "fountain", "teleporter", "trap", "urn"
var used: bool = false
var reward := {}
var tier := 1
var final_reward := false
var _cd: float = 0.0
var _sprite: Sprite2D
var _light: PointLight2D
var _lbl: Label
var _main: Node
var teleport_target: Vector2 = Vector2.ZERO

func setup(main_ref: Node, p_kind: String, pos: Vector2, tp_target: Vector2 = Vector2.ZERO) -> void:
	_main = main_ref
	kind = p_kind
	global_position = pos
	teleport_target = tp_target
	z_index = 6

	_sprite = Sprite2D.new()
	add_child(_sprite)

	_light = PointLight2D.new()
	_light.texture = SpriteFactory.tex_light_radial
	_light.texture_scale = 1.1
	add_child(_light)

	_lbl = Label.new()
	_lbl.position = Vector2(-65, -40)
	_lbl.custom_minimum_size = Vector2(130, 20)
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.add_theme_font_size_override("font_size", 11)
	_lbl.add_theme_constant_override("outline_size", 3)
	add_child(_lbl)

	match kind:
		"chest":
			_sprite.texture = SpriteFactory.tex_boss_chest
			_sprite.scale = Vector2(0.62, 0.62)
			_sprite.modulate = Color(1.25, 1.18, 1.08)
			reward = EquipmentData.roll_item(_main.player.luck,true)
			tier = int(reward.rarity)
			final_reward = _main._ending_run_in_progress and _main._pending_run_victory
			_light.color = EquipmentData.get_rarity_color(tier)
			_lbl.text = preload("res://scenes/game3d/TreasureArt.gd").NAMES[tier]
			_lbl.add_theme_color_override("font_color",_light.color)
		"shrine":
			_sprite.texture = SpriteFactory.tex_blood_shrine
			_sprite.scale = Vector2(0.75, 0.75)
			_sprite.modulate = Color(1.2, 1.05, 1.05)
			_light.color = Color(1.0, 0.12, 0.25)
			_lbl.text = "[E] Blut-Schrein (-20% HP)"
		"fountain":
			_sprite.texture = SpriteFactory.tex_healing_fountain
			_sprite.scale = Vector2(0.72, 0.72)
			_sprite.modulate = Color(1.15, 1.25, 1.15)
			_light.color = Color(0.25, 1.0, 0.55)
			_lbl.text = "Heilbrunnen"
		"teleporter":
			_sprite.texture = SpriteFactory.tex_soul_blade
			_sprite.scale = Vector2(0.72, 0.72)
			_sprite.modulate = Color(0.75, 1.15, 1.55)
			_light.color = Color(0.35, 0.72, 1.0)
			_lbl.text = "[E] Portal"
		"trap":
			_sprite.texture = SpriteFactory.tex_dagger
			_sprite.scale = Vector2(0.55, 0.55)
			_sprite.modulate = Color(1.15, 0.55, 0.45)
			_light.visible = false
			_lbl.text = ""
		"urn":
			_sprite.texture = SpriteFactory.tex_torch
			_sprite.scale = Vector2(0.45, 0.45)
			_sprite.modulate = Color(1.1, 1.0, 0.95)
			_light.color = Color(1.0, 0.65, 0.25)
			_light.texture_scale = 0.85
			_lbl.text = ""

func _process(delta: float) -> void:
	if used or not _main or not _main.player:
		return
	if _cd > 0.0:
		_cd -= delta
		return

	var p: Player = _main.player
	var dist := global_position.distance_to(p.global_position)

	match kind:
		"chest":
			_sprite.position.y = sin(Time.get_ticks_msec() * 0.006) * 4.0
			if (dist < 44.0 or final_reward) and not get_tree().paused and not _main.boss_chest_ui.visible:
				used = true
				visible = false
				GameEvents.boss_chest_opened.emit(tier,reward)
				queue_free()
		"shrine":
			_lbl.visible = dist < 130.0
			if dist < 56.0 and Input.is_action_just_pressed("interact"):
				used = true
				p.hp = maxf(10.0, p.hp - p.max_hp * 0.20)
				p.blood_damage_mult += 0.30
				p.crit_chance = minf(0.95, p.crit_chance + 0.08)
				AudioSynth.play_blood_explosion()
				GameEvents.wave_announced.emit("BLUTPAKT BESIEGELT!", "+30% Blutschaden & +8% Crit-Chance!")
				AchievementManager.unlock("secret_shrine")
				_sprite.modulate = Color(0.35, 0.3, 0.35)
				_light.enabled = false
				_lbl.text = "Benutzt"
		"fountain":
			if dist < 48.0 and p.hp < p.max_hp:
				p.hp = minf(p.max_hp, p.hp + p.max_hp * 0.45)
				AudioSynth.play_level_up()
				_cd = 25.0
				_lbl.text = "Lädt auf..."
		"teleporter":
			_sprite.rotation += delta * 2.0
			_lbl.visible = dist < 130.0
			if dist < 52.0 and Input.is_action_just_pressed("interact"):
				p.global_position = teleport_target
				AudioSynth.play_dash()
				_cd = 3.0
		"trap":
			# Hits BOTH enemies and player!
			var hit_any := false
			for e in _main.get_enemies_in_radius(global_position, 32.0):
				e.take_damage(45.0, Vector2.ZERO, "blood", false, 2, 1.0, 1)
				hit_any = true
			if dist < 26.0:
				p.take_damage(14.0)
				hit_any = true
			if hit_any:
				_cd = 2.2
				GameEvents.blood_splatter_requested.emit(global_position, Vector2.ZERO, 1.0)
		"urn":
			if dist < 42.0:
				used = true
				SaveManager.data.stats.torches_broken = int(SaveManager.data.stats.torches_broken) + 1
				if int(SaveManager.data.stats.torches_broken) >= 20:
					AchievementManager.unlock("secret_torch_20")
				AudioSynth.play_hit(false)
				if randf() < 0.45:
					_main.spawn_pickup(global_position, "health", 22)
				elif randf() < 0.08:
					# Hidden cache: the first roll in a broken urn may contain equipment.
					_main.spawn_equipment_pickup(global_position, EquipmentData.roll_item(_main.player.luck, false))
				else:
					SaveManager.add_gold(15, "Geheimes Urnenversteck")
					GameEvents.gold_gained.emit(15)
				queue_free()
