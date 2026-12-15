extends Node
## Opens every hub station once and prints a line per station; script errors show up in the log.
## Run: godot --headless --path . res://tools/tests/HubStationsTest.tscn

func _ready() -> void:
	SaveManager.saving_enabled = false
	var hub: Node = (load("res://scenes/hub/HubCathedral.tscn") as PackedScene).instantiate()
	add_child(hub)
	for i in range(10):
		await get_tree().process_frame
	var ids: Array = []
	for st in hub._stations:
		ids.append(str(st.id))
	ids.append_array(["forge", "crypt", "inventory", "codex", "wallet"])
	for id in ids:
		hub._open_station(id)
		for i in range(3):
			await get_tree().process_frame
		print("[hub-test] opened ", id, " children=", hub._modal_content.get_child_count())
	hub._active_modal.visible = false
	hub._local_body.position = hub._stations[0].pos
	for i in range(3):
		await get_tree().process_frame
	print("[hub-test] prompt: ", hub._prompt_lbl.text)
	# walk checks: camera-relative movement and building colliders
	for yaw in [0.0, PI / 2]:
		hub._local_body.position = hub._world.spawn_point
		hub._cam_yaw = yaw
		Input.action_press("move_up")
		await get_tree().create_timer(4.0).timeout
		Input.action_release("move_up")
		print("[hub-test] walk up, yaw=%.2f -> %s" % [yaw, hub._local_body.position])
	get_tree().quit()
