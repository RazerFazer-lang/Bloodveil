extends Node
## Opt-in 3D smoke test. Run with --resolution 1440x810 res://tools/tests/BestiaryTest.tscn
## Append -- --shots to save a portrait of each boss in user://bestiary.
func _ready() -> void:
	SaveManager.saving_enabled = false
	AudioServer.set_bus_mute(0,true)
	NetworkManager.start_solo()
	var shots := "--shots" in OS.get_cmdline_user_args()
	if shots:
		DirAccess.make_dir_recursive_absolute("user://bestiary")
		print(ProjectSettings.globalize_path("user://bestiary"))
	for id in BiomeData.BIOMES:
		NetworkManager.run_config.biome = id
		var game = load("res://scenes/game/Main.tscn").instantiate()
		add_child(game)
		game.set_process(false)
		game.set_physics_process(false)
		game.hud.visible = false
		game.player.process_mode = Node.PROCESS_MODE_DISABLED
		for child in game.get_children():
			if child is MapInteractable:
				child.queue_free()
		var stage: ArenaView3D = game.view3d
		var boss: String = stage.LORDS[id]
		assert(stage._lord == boss)
		assert(stage.spells.library.has("Burst_"+boss))
		assert(stage.spells.library.has("Burst_commander"))
		var crowd := stage.ENEMY_MODELS.keys()
		crowd.append("endboss")
		for i in crowd.size():
			var e: Enemy = game.enemy_pool[i]
			e.spawn(game,Vector2(0,-95),crowd[i],1.0,false,boss)
			e._atk_anim_timer = .34
		stage._update_enemies(.016)
		for batch: MultiMesh in stage._multimesh.values():
			assert(batch.visible_instance_count == 1 and batch.mesh.get_surface_count() == 1)
		for i in crowd.size():
			game.enemy_pool[i].deactivate()
		stage._update_enemies(.016)
		for batch: MultiMesh in stage._multimesh.values():
			assert(batch.visible_instance_count == 0)
		if shots:
			await get_tree().create_timer(.92).timeout
			stage._cam_pitch = deg_to_rad(19)
			stage._cam_dist = 9.5
			var unit: Enemy = game.enemy_pool[0]
			unit.spawn(game,game.player.global_position+Vector2(2.4,-3.2)*stage.PX,"endboss",1.0,true,boss)
			stage._enemy_prev[0] = unit.global_position
			stage._enemy_yaw[0] = -.28
			unit.boss_phase = 2
			await get_tree().create_timer(.28).timeout
			await _save(boss)
			unit.deactivate()
			stage._update_enemies(.016)
			if id == "verdant_forest":
				stage._cam_pitch = deg_to_rad(26)
				stage._cam_dist = 6.7
				for group in [["ghoul","bat","charger","exploder"],["knight","miniboss","mage"]]:
					for i in group.size():
						var point := Vector2((i-(group.size()-1)*.5)*2.35,-4.1)
						game.enemy_pool[i].spawn(game,game.player.global_position+point*stage.PX,group[i],1.0,false)
						stage._enemy_prev[i] = game.enemy_pool[i].global_position
						stage._enemy_yaw[i] = -.12
					await get_tree().create_timer(.97).timeout
					await _save(group[0])
					for i in group.size():
						game.enemy_pool[i].deactivate()
		# Trigger a real special attack. The hit must follow the warning even
		# when the damage lands well outside the player's current position.
		var caster: Enemy = game.enemy_pool[0]
		caster.spawn(game,Vector2(200,-120),"endboss",1.0,true,boss)
		caster._special_cd = 0
		caster.step_enemy(.016,game.player.global_position+Vector2(0,-155),game.player)
		assert(stage.spells.running.any(func(fx): return fx.name == "Sigil"))
		await get_tree().create_timer(1.19).timeout
		assert(stage.spells.running.any(func(fx): return fx.name == "Burst_"+boss))
		if id == "verdant_forest":
			stage._cam_pitch = deg_to_rad(52)
			stage._cam_dist = 17
			caster.global_position = game.player.global_position+Vector2(0,-174)
			for i in range(1,game.enemy_pool.size()):
				var a := i*2.4
				var r := 4.5+sqrt(float(i))*.96
				var pt := Vector2(cos(a),sin(a))*r*stage.PX
				game.enemy_pool[i].spawn(game,pt,crowd[i%6],1.0,i%9==0)
			await get_tree().create_timer(.65).timeout
			var total := 0
			for batch: MultiMesh in stage._multimesh.values():
				total += batch.visible_instance_count
			assert(total == game.enemy_pool.size())
			print("Full pool ",total)
			if shots:
				await _save("horde")
		print("Bestiary OK ",id," ",boss)
		game.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().quit()

func _save(key: String) -> void:
	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png("user://bestiary/"+key+".png")
	assert(err == OK)
