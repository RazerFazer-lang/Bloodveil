extends Node
## Run in the editor with --resolution 1440x810 res://tools/tests/TreasuryTest.tscn -- --shots
func _ready() -> void:
	SaveManager.saving_enabled = false
	AudioServer.set_bus_mute(0,true)
	NetworkManager.start_solo()
	NetworkManager.run_config.biome = "cursed_graveyard"
	var game = load("res://scenes/game/Main.tscn").instantiate()
	add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.player.process_mode = Node.PROCESS_MODE_DISABLED
	game.hud.visible = false
	for child in game.get_children():
		if child is MapInteractable:
			child.queue_free()
	var view: ArenaView3D = game.view3d
	view._cam_dist = 10.1
	view._cam_pitch = deg_to_rad(32)
	var ui: BossChestUI = game.boss_chest_ui
	var p: Vector2 = game.player.global_position
	var list := ["mist_ring","nightstalker_boots","spirit_lantern","storm_crown","worldroot_seed"]
	var chests: Array[MapInteractable] = []
	for i in list.size():
		var chest := MapInteractable.new()
		game.add_child(chest)
		chest.setup(game,"chest",p+Vector2((i-2)*2.65,-4.0)*view.PX)
		chest.reward = EquipmentData.make_instance(list[i])
		chest.tier = i+1
		chest._lbl.text = ui.Art.NAMES[i+1]
		chest._light.color = EquipmentData.get_rarity_color(i+1)
		chest._lbl.add_theme_color_override("font_color",chest._light.color)
		chests.append(chest)
	view._scan_interactables()
	for i in EquipmentData.ITEMS.size():
		var item := EquipmentData.make_instance(EquipmentData.ITEMS.keys()[i])
		assert(ui.Art.meshes.has("gear_"+str(item.id)))
		game.spawn_equipment_pickup(p+Vector2((i%6-2.5)*2.05,1.94-floor(i/6.)*3.23)*view.PX,item)
	for i in 3:
		game.spawn_pickup(p+Vector2(45+i*13,0),["xp","health","blood_crystal"][i],1)
	await get_tree().create_timer(1.25).timeout
	await _save("LootField")
	var before: int = SaveManager.data.last_run_loot.size()
	for pk in game.pickup_pool:
		if pk.active:
			pk.pull_to_player()
			pk.step_pickup(.4,game.player)
	await get_tree().create_timer(.9).timeout
	assert(view.treasure.gear.is_empty())
	assert(SaveManager.data.last_run_loot.size()==before+12)
	await _save("Coffers")
	for i in [4,3,2,1,0]:
		var chest := chests[i]
		var instance: String = chest.reward.instance_id
		var start: int = SaveManager.data.last_run_loot.size()
		chest.global_position = p
		chest._process(.01)
		assert(ui.visible and get_tree().paused)
		if i==4:
			await get_tree().create_timer(.23).timeout
			await _save("Unlock")
			await get_tree().create_timer(.47).timeout
			await _save("Swing")
		if i>=3:
			await get_tree().create_timer(1.65).timeout
			await _save("Reward"+str(i+1))
		else:
			ui._skip.pressed.emit()
		ui._claim_btn.pressed.emit()
		assert(not get_tree().paused and not ui.visible)
		assert(SaveManager.data.last_run_loot.size()==start+1)
		assert(SaveManager.data.last_run_loot.back().instance_id == instance)
		print("Treasury OK ",i+1)
		await get_tree().process_frame
	game._begin_run_end(true)
	game.spawn_equipment_pickup(p+Vector2(146,0),EquipmentData.make_instance("mist_ring"))
	var final_chest := MapInteractable.new()
	game.add_child(final_chest)
	final_chest.setup(game,"chest",p+Vector2(365,0))
	final_chest._process(.01)
	assert(ui.visible and final_chest.used)
	ui._skip.pressed.emit()
	ui._claim_btn.pressed.emit()
	for pk in game.pickup_pool:
		if pk.active and pk.kind == "equipment":
			assert(pk.magnetized)
			pk.step_pickup(.25,game.player)
			assert(not pk.active)
	assert(SaveManager.data.last_run_loot.size()==before+19)
	print("Final boss collection OK")
	get_tree().quit()

func _save(key: String) -> void:
	if "--shots" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var err := get_viewport().get_texture().get_image().save_png("user://"+key+".png")
		assert(err==OK)
