class_name Enemy
extends Node2D
## Pooled Dark Fantasy Enemy (5 Archetypes + Mini-Boss + Multi-Phase End Boss)
## Supports 6 Elements (Bleed, Fire, Poison, Frost, Lightning, Curse) + Elemental & Co-op Combos!

var active: bool = false
var enemy_type: String = "ghoul" # ghoul, bat, mage, charger, exploder, knight, miniboss, endboss
var is_elite: bool = false
var is_boss: bool = false
var boss_name: String = ""
var boss_phase: int = 1
var max_hp: float = 35.0
var hp: float = 35.0
var move_speed: float = 78.0
var touch_damage: float = 10.0
var xp_value: int = 5
var hit_radius: float = 16.0

var knockback_vel: Vector2 = Vector2.ZERO

# 6 Elemental Status Effects + Last Element Owner (for Co-op Combo detection!)
var bleed_stacks: int = 0
var bleed_timer: float = 0.0
var bleed_tick_timer: float = 0.0
var bleed_power: float = 1.0
var bleed_owner: int = 1

var burn_timer: float = 0.0
var burn_owner: int = 1
var poison_timer: float = 0.0
var poison_owner: int = 1
var frost_timer: float = 0.0
var frost_owner: int = 1
var curse_timer: float = 0.0
var _dot_tick: float = 0.0

var _flash_timer: float = 0.0
var _attack_cd: float = 0.0
var _special_cd: float = 2.5
var _anim_time: float = 0.0
var _anim_fps: float = 10.0
var _atk_anim_timer: float = 0.0
var _atk_anim_dur: float = 0.42
var _main: Node

var _sprite: Sprite2D
var _shadow: Sprite2D
var _aura_ring: Sprite2D
var _hp_bg: ColorRect
var _hp_fill: ColorRect
var _base_scale: Vector2 = Vector2.ONE
var _mat: ShaderMaterial

func _ready() -> void:
	_shadow = Sprite2D.new()
	_shadow.texture = SpriteFactory.tex_shadow_oval
	_shadow.position = Vector2(0, 22)
	_shadow.z_index = 3
	add_child(_shadow)

	_aura_ring = Sprite2D.new()
	_aura_ring.texture = SpriteFactory.tex_light_radial
	_aura_ring.modulate = Color(1.0, 0.15, 0.25, 0.55)
	_aura_ring.scale = Vector2(0.42, 0.42)
	_aura_ring.z_index = 4
	_aura_ring.visible = false
	add_child(_aura_ring)

	_sprite = Sprite2D.new()
	_sprite.hframes = 6
	_sprite.vframes = 2
	_sprite.z_index = 8
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/hit_flash.gdshader")
	_mat.set_shader_parameter("flash_amount", 0.0)
	_mat.set_shader_parameter("bleed_tint", 0.0)
	_sprite.material = _mat
	add_child(_sprite)

	_hp_bg = ColorRect.new()
	_hp_bg.position = Vector2(-22, -42)
	_hp_bg.size = Vector2(44, 4)
	_hp_bg.color = Color(0.08, 0.02, 0.04, 0.85)
	_hp_bg.z_index = 14
	_hp_bg.visible = false
	add_child(_hp_bg)
	_hp_fill = ColorRect.new()
	_hp_fill.size = Vector2(44, 4)
	_hp_fill.color = Color(0.95, 0.14, 0.22)
	_hp_bg.add_child(_hp_fill)

	visible = false

func spawn(main_ref: Node, pos: Vector2, etype: String, wave_scale: float, elite: bool = false, b_name: String = "") -> void:
	_main = main_ref
	global_position = pos
	enemy_type = etype
	is_elite = elite
	is_boss = (etype == "miniboss" or etype == "endboss")
	boss_name = b_name
	boss_phase = 1
	bleed_stacks = 0
	bleed_timer = 0.0
	burn_timer = 0.0
	poison_timer = 0.0
	frost_timer = 0.0
	curse_timer = 0.0
	knockback_vel = Vector2.ZERO
	_flash_timer = 0.0
	_attack_cd = 0.0
	_special_cd = randf_range(2.0, 3.8)
	_anim_time = randf() * 6.0
	_atk_anim_timer = 0.0
	_sprite.modulate = Color.WHITE
	_sprite.hframes = 6
	_sprite.vframes = 2
	_sprite.rotation = 0.0
	_sprite.position = Vector2.ZERO

	match etype:
		"bat":
			_sprite.texture = SpriteFactory.sheet_bat
			max_hp = 22.0 * wave_scale
			move_speed = 135.0 + wave_scale * 5.0
			touch_damage = 8.0 * wave_scale
			xp_value = 4
			hit_radius = 16.0
			_anim_fps = 14.0
			_base_scale = Vector2(0.68, 0.68)
		"mage":
			_sprite.texture = SpriteFactory.sheet_mage
			max_hp = 38.0 * wave_scale
			move_speed = 62.0 + wave_scale * 2.5
			touch_damage = 10.0 * wave_scale
			xp_value = 8
			hit_radius = 18.0
			_anim_fps = 9.5
			_base_scale = Vector2(0.72, 0.72)
		"charger":
			_sprite.texture = SpriteFactory.sheet_hellhound
			max_hp = 46.0 * wave_scale
			move_speed = 112.0 + wave_scale * 4.0
			touch_damage = 14.0 * wave_scale
			xp_value = 9
			hit_radius = 19.0
			_anim_fps = 14.0
			_base_scale = Vector2(0.74, 0.74)
		"exploder":
			_sprite.texture = SpriteFactory.sheet_exploder
			max_hp = 30.0 * wave_scale
			move_speed = 98.0 + wave_scale * 3.0
			touch_damage = 22.0 * wave_scale
			xp_value = 8
			hit_radius = 19.0
			_anim_fps = 10.5
			_base_scale = Vector2(0.74, 0.74)
		"knight":
			_sprite.texture = SpriteFactory.sheet_knight
			max_hp = 120.0 * wave_scale
			move_speed = 58.0 + wave_scale * 2.0
			touch_damage = 18.0 * wave_scale
			xp_value = 12
			hit_radius = 24.0
			_anim_fps = 8.5
			_base_scale = Vector2(0.78, 0.78)
		"miniboss":
			_sprite.texture = SpriteFactory.sheet_knight
			_sprite.modulate = Color(1.25, 0.72, 0.78)
			max_hp = 950.0 * wave_scale
			move_speed = 76.0
			touch_damage = 24.0 * wave_scale
			xp_value = 80
			hit_radius = 36.0
			_anim_fps = 9.0
			_base_scale = Vector2(1.15, 1.15)
		"endboss":
			_sprite.texture = SpriteFactory.sheet_boss
			max_hp = 3200.0 * wave_scale
			move_speed = 86.0
			touch_damage = 30.0 * wave_scale
			xp_value = 300
			hit_radius = 48.0
			_anim_fps = 9.5
			_base_scale = Vector2(1.08, 1.08)
		_:
			_sprite.texture = SpriteFactory.sheet_ghoul
			max_hp = 36.0 * wave_scale
			move_speed = 82.0 + wave_scale * 3.5
			touch_damage = 10.0 * wave_scale
			xp_value = 5
			hit_radius = 17.0
			_anim_fps = 10.5
			_base_scale = Vector2(0.72, 0.72)

	if is_elite and not is_boss:
		max_hp *= 4.2
		touch_damage *= 1.4
		xp_value *= 6
		hit_radius *= 1.25
		_base_scale *= 1.28

	_sprite.scale = _base_scale
	_shadow.scale = _base_scale * 1.15
	_hp_bg.visible = false

	_aura_ring.visible = is_elite or is_boss
	if is_boss:
		_aura_ring.scale = Vector2(0.95, 0.95)
		_aura_ring.modulate = Color(1.0, 0.12, 0.22, 0.7)
		GameEvents.boss_spawned.emit(boss_name if boss_name != "" else "BLUT-KOMMANDANT", max_hp)
	else:
		_aura_ring.scale = Vector2(0.42, 0.42)

	hp = max_hp
	_mat.set_shader_parameter("flash_amount", 0.0)
	_mat.set_shader_parameter("bleed_tint", 0.0)
	active = true
	visible = true

func deactivate() -> void:
	active = false
	visible = false

func step_enemy(delta: float, player_pos: Vector2, player_ref: Player) -> void:
	if not active:
		return

	var to_player := player_pos - global_position
	var dist_sq := to_player.length_squared()
	var dir := to_player.normalized() if dist_sq > 1.0 else Vector2.ZERO
	var slow_mult := 0.42 if frost_timer > 0.0 else 1.0
	var phase_mult := 1.0 + float(boss_phase - 1) * 0.25 if is_boss else 1.0

	# Archetype AI
	if enemy_type == "mage" and dist_sq < 240.0 * 240.0:
		global_position += (-dir * move_speed * 0.4 + knockback_vel) * delta
	else:
		global_position += (dir * move_speed * slow_mult * phase_mult + knockback_vel) * delta
	knockback_vel = knockback_vel.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))

	if absf(dir.x) > 0.05:
		_sprite.flip_h = dir.x < 0.0

	# Play 12-frame 3D Blender SpriteSheet (Row 0 = Walk/Fly/Gallop, Row 1 = Attack/Cast/Lunge/Swell!)
	if enemy_type == "exploder" and dist_sq < 120.0 * 120.0 and _atk_anim_timer <= 0.0:
		_atk_anim_timer = 0.45
	if _atk_anim_timer > 0.0:
		_atk_anim_timer = maxf(0.0, _atk_anim_timer - delta)
		var t_atk := clampf(1.0 - (_atk_anim_timer / _atk_anim_dur), 0.0, 0.999)
		_sprite.frame = 6 + clampi(int(t_atk * 6.0), 0, 5)
	else:
		_anim_time += delta * _anim_fps * slow_mult * phase_mult
		_sprite.frame = int(_anim_time) % 6

	if (is_elite or enemy_type == "knight") and not is_boss and hp < max_hp:
		_hp_bg.visible = true
		_hp_fill.size.x = 44.0 * clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)

	# Special Attacks (Mage bolts, Charger lunge, Boss AoE warning zones & bullet rings!)
	if enemy_type in ["mage", "charger", "miniboss", "endboss"]:
		_special_cd -= delta
		if _special_cd <= 0.0 and _main:
			if enemy_type == "mage":
				_special_cd = 2.6
				if dist_sq < 460.0 * 460.0:
					_atk_anim_timer = _atk_anim_dur
					_main.spawn_enemy_bolt(global_position, dir, touch_damage * 0.85)
			elif enemy_type == "charger":
				_special_cd = 3.0
				_atk_anim_timer = _atk_anim_dur
				knockback_vel = dir * 360.0
			elif is_boss:
				_special_cd = maxf(1.3, 3.2 - float(boss_phase) * 0.6)
				_atk_anim_timer = _atk_anim_dur
				# Ground AoE Warning Zone on player!
				_main.spawn_boss_aoe_warning(player_pos, 95.0 + float(boss_phase) * 18.0, touch_damage * 1.25, enemy_type == "miniboss")
				# Phase 2+ radial dark bolts!
				if boss_phase >= 2 or enemy_type == "miniboss":
					var bolts := 6 + boss_phase * 3
					for i in range(bolts):
						var ang := (TAU / float(bolts)) * i + _anim_time * 0.25
						_main.spawn_enemy_bolt(global_position, Vector2(cos(ang), sin(ang)), touch_damage * 0.8)

	# Hit flash fade
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta * 7.0)
		_mat.set_shader_parameter("flash_amount", _flash_timer)

	# Status Timers & DoTs
	if frost_timer > 0.0: frost_timer = maxf(0.0, frost_timer - delta)
	if curse_timer > 0.0: curse_timer = maxf(0.0, curse_timer - delta)
	if burn_timer > 0.0: burn_timer = maxf(0.0, burn_timer - delta)
	if poison_timer > 0.0: poison_timer = maxf(0.0, poison_timer - delta)

	_dot_tick -= delta
	if _dot_tick <= 0.0:
		_dot_tick = 0.5
		if burn_timer > 0.0:
			take_damage(9.0 * bleed_power, Vector2.ZERO, "fire", false, 0, bleed_power, burn_owner)
			if not active: return
		if poison_timer > 0.0:
			take_damage(8.0 * bleed_power, Vector2.ZERO, "poison", false, 0, bleed_power, poison_owner)
			if not active: return

	if bleed_stacks > 0:
		bleed_timer -= delta
		bleed_tick_timer -= delta
		if bleed_tick_timer <= 0.0:
			bleed_tick_timer = 0.45
			var dot_dmg := float(bleed_stacks) * 4.5 * bleed_power
			GameEvents.blood_splatter_requested.emit(global_position, Vector2(randf_range(-1, 1), randf_range(-1, 1)), 0.35)
			take_damage(dot_dmg, Vector2.ZERO, "bleed", false, 0, bleed_power, bleed_owner)
			if not active: return
		if bleed_timer <= 0.0:
			bleed_stacks = 0
			_mat.set_shader_parameter("bleed_tint", 0.0)

	# Touch damage against player -> trigger 3D melee attack animation!
	if _attack_cd > 0.0:
		_attack_cd -= delta
	elif dist_sq < (hit_radius + 14.0) * (hit_radius + 14.0):
		_atk_anim_timer = _atk_anim_dur
		player_ref.take_damage(touch_damage)
		_attack_cd = 0.55

func take_damage(amount: float, hit_dir: Vector2, damage_type: String, is_crit: bool, add_bleed: int, blood_mult: float, attacker_id: int = 1) -> void:
	if not active:
		return

	var curse_mult := 1.25 if curse_timer > 0.0 else 1.0
	var final_dmg := amount * curse_mult * (blood_mult if (damage_type == "blood" or damage_type == "bleed") else 1.0)
	var prev_hp := hp
	hp -= final_dmg

	# Boss Phase transitions!
	if is_boss and hp > 0.0:
		var ratio := hp / maxf(1.0, max_hp)
		var new_phase := 3 if ratio < 0.25 else (2 if ratio < 0.60 else 1)
		if new_phase > boss_phase:
			boss_phase = new_phase
			AudioSynth.play_announcer_stinger()
			GameEvents.wave_announced.emit("%s – PHASE %d!" % [boss_name, boss_phase], "Neue Spezialattacken entfesselt!")
			GameEvents.screen_shake_requested.emit(12.0, 0.3)
		GameEvents.boss_hp_changed.emit(hp, max_hp, boss_phase)

	# Hit flash & knockback
	_flash_timer = 1.0
	_mat.set_shader_parameter("flash_color", Color(1.0, 0.25, 0.3) if damage_type == "bleed" else Color(1.0, 0.95, 0.95))
	_mat.set_shader_parameter("flash_amount", 1.0)
	if hit_dir.length_squared() > 0.01 and not is_boss:
		var kb := 85.0 if enemy_type == "knight" else (195.0 if not is_elite else 55.0)
		knockback_vel = hit_dir.normalized() * kb
		GameEvents.blood_splatter_requested.emit(global_position, hit_dir, 0.85 if is_crit else 0.45)

	var overkill_ratio := 0.0
	var is_overkill := false
	if hp <= 0.0 and not is_boss and final_dmg > prev_hp * 1.85 and final_dmg >= 30.0:
		is_overkill = true
		overkill_ratio = final_dmg / maxf(1.0, prev_hp)

	GameEvents.damage_dealt.emit(global_position + Vector2(0, -14), int(round(final_dmg)), damage_type, is_crit, is_overkill, attacker_id)
	if damage_type != "bleed":
		AudioSynth.play_hit(is_crit)
	if is_crit:
		GameEvents.screen_shake_requested.emit(3.2, 0.07)

	# Apply 6 Elements & Check Elemental / Co-op Reactions!
	if hp > 0.0:
		if damage_type == "frost":
			frost_timer = 3.5
			frost_owner = attacker_id
		elif damage_type == "curse":
			curse_timer = 4.5
		elif damage_type == "poison":
			poison_timer = 4.0
			poison_owner = attacker_id
		elif damage_type == "fire":
			if bleed_stacks >= 1:
				var is_coop := (bleed_owner != attacker_id)
				bleed_stacks = 0
				GameEvents.elemental_reaction_triggered.emit(global_position, "BLUTEXPLOSION", Color(1.0, 0.25, 0.15), 130.0, 58.0 * blood_mult, is_coop)
			elif poison_timer > 0.0:
				var is_coop := (poison_owner != attacker_id)
				poison_timer = 0.0
				GameEvents.elemental_reaction_triggered.emit(global_position, "SEUCHENBRAND", Color(0.55, 1.0, 0.25), 135.0, 54.0 * blood_mult, is_coop)
			else:
				burn_timer = 3.5
				burn_owner = attacker_id
		elif damage_type == "lightning" and frost_timer > 0.0:
			var is_coop := (frost_owner != attacker_id)
			frost_timer = 0.0
			GameEvents.elemental_reaction_triggered.emit(global_position, "ZERSCHMETTERN", Color(0.45, 0.92, 1.0), 140.0, 72.0 * blood_mult, is_coop)

		# Stackable Bleed -> 5 Stacks = Blood Explosion!
		if add_bleed > 0:
			bleed_stacks += add_bleed
			bleed_timer = 4.2
			bleed_power = blood_mult
			bleed_owner = attacker_id
			_mat.set_shader_parameter("bleed_tint", clampf(float(bleed_stacks) / 5.0, 0.0, 1.0))
			if bleed_stacks >= 5:
				bleed_stacks = 0
				_mat.set_shader_parameter("bleed_tint", 0.0)
				GameEvents.blood_explosion_triggered.emit(global_position, 118.0, 50.0 * blood_mult, attacker_id)

	if hp <= 0.0:
		var death_pos := global_position
		var elite_flag := is_elite
		var boss_flag := is_boss
		var b_name := boss_name
		var was_exploder := (enemy_type == "exploder")
		var xp := xp_value
		deactivate()
		AudioSynth.play_blood_splat()
		GameEvents.blood_splatter_requested.emit(death_pos, hit_dir, 1.6 if (is_overkill or elite_flag or boss_flag) else 0.95)
		if was_exploder and _main:
			if _main.has_method("spawn_3d_vfx"):
				_main.spawn_3d_vfx("plague_burst", death_pos, 92.0)
			if _main.player and death_pos.distance_to(_main.player.global_position) < 88.0:
				_main.player.take_damage(touch_damage * 0.9)
		if is_overkill:
			GameEvents.blood_explosion_triggered.emit(death_pos, 95.0, final_dmg * 0.55, attacker_id)
			GameEvents.hit_stop_requested.emit(0.025)
		if boss_flag:
			GameEvents.boss_defeated.emit(b_name)
		GameEvents.enemy_killed.emit(death_pos, elite_flag, boss_flag, overkill_ratio, xp, attacker_id)
