extends HBoxContainer
## In-memory fitting room for Screenshot.tscn. No inventory writes.
const Preview = preload("res://scenes/heroes3d/HeroPreview.gd")

func _ready() -> void:
	var weapons := ["moonbow", "crimson_scythe", "knight_sword", "hellfire_nova"]
	var chests := ["moss_heart", "phoenix_mantle", "wool_mantle", "phoenix_mantle"]
	for i in range(4):
		var id: String = CharacterData.PLAYABLE[i]
		var preview := Preview.new()
		preview.size_flags_horizontal = SIZE_EXPAND_FILL
		preview.full_height = 3.02
		add_child(preview)
		preview.display(id, "default")
		preview._manual_turn = true
		preview._yaw = [-0.25, 0.49, -0.06, 0.22][i]
		var avatar := preview._avatar
		for weapon in WeaponData.get_all_weapons():
			avatar.set_equipment({"weapon": {"id": weapon}})
			var active := []
			for mesh in avatar.model.find_children("*", "MeshInstance3D", true, false):
				if mesh.visible and (str(mesh.name).begins_with("13 ") or str(mesh.name).begins_with("kit_")):
					active.append(mesh.name)
			var count := 2 if weapon in ["knight_sword", "blood_daggers", "seraphic_bell", "moonbow"] else 1
			assert(active.size() == count, str(id, " ", weapon, " ", active))
			for part in active:
				if weapon == CharacterData.get_char(id).start_weapon:
					assert(str(part).begins_with("13 "))
				else:
					assert(str(part).begins_with("kit_" + weapon))
		for gear in EquipmentData.ITEMS:
			var slot: String = EquipmentData.ITEMS[gear].slot
			if slot in EquipmentData.SLOT_NAMES:
				avatar.set_equipment({slot: {"id": gear}})
				var part := avatar.model.find_child("gear_" + gear, true, false) as MeshInstance3D
				assert(part.visible)
				avatar.set_equipment({})
				assert(not part.visible)
		print("Loadout checks passed for ", id)
		var outfit := {"weapon":{"id":weapons[i]}, "chest":{"id":chests[i]},
			"boots":{"id":"hunter_grips" if i % 2 else "nightstalker_boots"}}
		if i == 1 or i == 3:
			outfit["head"] = {"id":"storm_crown"}
		outfit["ring"] = {"id":"mist_ring"}
		outfit["charm"] = {"id":"bone_charm" if i % 2 else "stormglass_pendant"}
		outfit["relic"] = {"id":["spirit_lantern","blood_chalice","worldroot_seed","spirit_lantern"][i]}
		avatar.set_equipment(outfit)
