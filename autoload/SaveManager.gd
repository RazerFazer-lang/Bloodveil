extends Node
## Multi-Slot Local JSON Save System + Meta-Upgrades + Settings + Backup Export

const SAVE_DIR := "user://saves/"
const STARTER_WEAPONS := ["knight_sword", "crimson_scythe", "blood_daggers", "soul_orbitals", "frost_crossbow", "hellfire_nova"]
var current_slot: int = 1
var data: Dictionary = {}
var _profile_save_ticks: int = 0
## Benchmarks switch this off so a measurement run never touches the player's save.
var saving_enabled: bool = true

const META_UPGRADES := {
	"meta_hp": {"name": "Blutvitalität", "desc": "+15 Max HP pro Stufe", "max": 5, "cost": 60},
	"meta_blood": {"name": "Sanguin-Macht", "desc": "+8% Blutschaden pro Stufe", "max": 5, "cost": 80},
	"meta_speed": {"name": "Nachtläufer", "desc": "+10 Tempo pro Stufe", "max": 5, "cost": 70},
	"meta_crit": {"name": "Scharfrichter", "desc": "+3% Crit-Chance pro Stufe", "max": 5, "cost": 90},
	"meta_greed": {"name": "Goldgier", "desc": "+15% Gold & Kristalle pro Stufe", "max": 5, "cost": 75},
	"meta_haste": {"name": "Bluthast", "desc": "-4% Cooldown pro Stufe", "max": 5, "cost": 100},
	"meta_armor": {"name": "Eisenhaut", "desc": "+1 Rüstung pro Stufe", "max": 5, "cost": 65},
	"meta_reroll": {"name": "Schicksalswürfel", "desc": "+1 Reroll & Bann pro Stufe", "max": 3, "cost": 120},
}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	load_slot(1)

func _default_data() -> Dictionary:
	return {
		"player_name": "Vampirjäger",
		"gold": 250,
		"blood_shards": 0,
		"wallet_history": [],
		"profile_xp": 0,
		"selected_character": CharacterData.DEFAULT_HERO,
		"selected_skin": "default",
		"unlocked_characters": CharacterData.PLAYABLE.duplicate(),
		"unlocked_skins": ["default"],
		"unlocked_biomes": ["verdant_forest"],
		"unlocked_weapons": STARTER_WEAPONS.duplicate(),
		"hero_inventories": {},
		"last_run_loot": [],
		"stash": [],
		"hub_buildings": {},
		"merchant": {"refreshes": 0, "sold": []},
		"quests": [],
		"discovered_evolutions": [],
		"meta_upgrades": {},
		"achievements": {},
		"stats": {
			"total_kills": 0,
			"total_blood_damage": 0,
			"total_runs": 0,
			"total_wins": 0,
			"total_revives": 0,
			"total_coop_combos": 0,
			"best_combo": 0,
			"best_time": 0.0,
			"torches_broken": 0,
		},
		"settings": {
			"language": "de",
			"gore_scale": 1.0,
			"effect_opacity": 1.0,
			"screen_shake": 1.0,
			"colorblind_outlines": false,
			"announcer_enabled": true,
			"music_volume": 0.75,
			"ambience_volume": 0.62,
			"sfx_volume": 0.85,
			"graphics_preset": "high",
			"vsync": false,
			"fps_limit": 0,
			"show_fps": false,
		}
	}

func load_slot(slot: int) -> void:
	current_slot = clampi(slot, 1, 3)
	var path := SAVE_DIR + "slot_%d.json" % current_slot
	data = _default_data()
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_merge_dict(data, parsed)
	if not data.unlocked_biomes.has("verdant_forest"):
		data.unlocked_biomes.push_front("verdant_forest")
	if data.unlocked_weapons.is_empty():
		data.unlocked_weapons = STARTER_WEAPONS.duplicate()
	if not data.get("hero_inventories", {}) is Dictionary:
		data["hero_inventories"] = {}
	if not data.get("last_run_loot", []) is Array:
		data["last_run_loot"] = []
	if not data.get("wallet_history", []) is Array:
		data["wallet_history"] = []
	if not data.get("stash", []) is Array:
		data["stash"] = []
	if not data.get("hub_buildings", {}) is Dictionary:
		data["hub_buildings"] = {}
	if not data.get("merchant", {}) is Dictionary:
		data["merchant"] = {"refreshes": 0, "sold": []}
	if not data.merchant.get("sold", []) is Array:
		data.merchant["sold"] = []
	if not data.get("quests", []) is Array:
		data["quests"] = []
	if not data.get("unlocked_characters", []) is Array:
		data["unlocked_characters"] = CharacterData.PLAYABLE.duplicate()
	# the 4 main heroes are always playable; work-in-progress heroes keep their
	# items in the save but cannot be selected
	for hero_id in CharacterData.PLAYABLE:
		if not data.unlocked_characters.has(hero_id):
			data.unlocked_characters.append(hero_id)
	if not CharacterData.is_playable(str(data.get("selected_character", ""))):
		data["selected_character"] = CharacterData.DEFAULT_HERO
	for character_id in data.unlocked_characters:
		var signature_weapon := str(CharacterData.get_char(str(character_id)).get("start_weapon", ""))
		if not signature_weapon.is_empty() and not data.unlocked_weapons.has(signature_weapon):
			data.unlocked_weapons.append(signature_weapon)
	unlock_available_biomes()
	unlock_available_characters()
	Localization.set_language(str(data.settings.get("language", "de")))
	# Slot switches change VSync / frame limit; on the first load GraphicsSettings applies itself.
	var graphics := get_node_or_null("/root/GraphicsSettings")
	if graphics:
		graphics.apply()

func save_current() -> void:
	if not saving_enabled:
		return
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	var path := SAVE_DIR + "slot_%d.json" % current_slot
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))

func export_backup() -> String:
	var path := SAVE_DIR + "backup_slot_%d_%d.json" % [current_slot, int(Time.get_unix_time_from_system())]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))
	return ProjectSettings.globalize_path(path)

func get_meta_level(id: String) -> int:
	return int(data.meta_upgrades.get(id, 0))

func get_meta_cost(id: String) -> int:
	var def: Dictionary = META_UPGRADES[id]
	return int(def.cost * (get_meta_level(id) + 1))

func buy_meta_upgrade(id: String) -> bool:
	var def: Dictionary = META_UPGRADES[id]
	var cur := get_meta_level(id)
	if cur >= int(def.max):
		return false
	var cost := get_meta_cost(id)
	if int(data.gold) < cost:
		return false
	data.gold = int(data.gold) - cost
	data.meta_upgrades[id] = cur + 1
	_record_wallet_transaction("gold", -cost, "Rune: " + str(def.name))
	GameEvents.wallet_updated.emit()
	save_current()
	return true

func refund_all_meta() -> void:
	var total_refund := 0
	for id in data.meta_upgrades.keys():
		if not META_UPGRADES.has(id):
			continue
		var lvl := int(data.meta_upgrades[id])
		var base_cost := int(META_UPGRADES[id].cost)
		for i in range(1, lvl + 1):
			total_refund += base_cost * i
	data.meta_upgrades.clear()
	data.gold = int(data.gold) + total_refund
	if total_refund > 0:
		_record_wallet_transaction("gold", total_refund, "Runen zurückgesetzt")
		GameEvents.wallet_updated.emit()
	save_current()

func add_gold(amount: int, source: String = "Run-Belohnung") -> void:
	if amount <= 0:
		return
	var mult := 1.0 + float(get_meta_level("meta_greed")) * 0.15
	var earned := int(round(float(amount) * mult))
	data.gold = int(data.gold) + earned
	_record_wallet_transaction("gold", earned, source)
	GameEvents.wallet_updated.emit()
	save_current()

func add_blood_shards(amount: int, source: String = "Elite-Beute") -> void:
	if amount <= 0:
		return
	data.blood_shards = int(data.get("blood_shards", 0)) + amount
	_record_wallet_transaction("blood_shards", amount, source)
	GameEvents.wallet_updated.emit()
	save_current()

func get_wallet_history(limit: int = 12) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var history: Array = data.get("wallet_history", [])
	for i in range(history.size() - 1, maxi(-1, history.size() - limit - 1), -1):
		if history[i] is Dictionary:
			result.append((history[i] as Dictionary).duplicate(true))
	return result

func _record_wallet_transaction(currency: String, delta: int, reason: String) -> void:
	var history: Array = data.get("wallet_history", [])
	history.append({
		"currency": currency,
		"delta": delta,
		"reason": reason,
		"time": Time.get_datetime_string_from_system(),
	})
	while history.size() > 40:
		history.pop_front()
	data["wallet_history"] = history

func add_profile_xp(amount: int) -> void:
	if amount <= 0:
		return
	var before := get_profile_level()
	data.profile_xp = int(data.get("profile_xp", 0)) + amount
	var unlocked_new_world := unlock_available_biomes()
	var unlocked_new_character := unlock_available_characters()
	var after := get_profile_level()
	if after > before:
		GameEvents.profile_level_up.emit(after)
		save_current()
	elif unlocked_new_world or unlocked_new_character:
		save_current()
	else:
		_profile_save_ticks += amount
		if _profile_save_ticks >= 80:
			_profile_save_ticks = 0
			save_current()

func get_profile_level() -> int:
	var xp := int(data.get("profile_xp", 0))
	var level := 1
	while level < 99:
		var needed := 100 + (level - 1) * 60
		if xp < needed:
			break
		xp -= needed
		level += 1
	return level

func get_profile_xp_to_next() -> int:
	return 100 + (get_profile_level() - 1) * 60

func get_profile_xp_in_level() -> int:
	var xp := int(data.get("profile_xp", 0))
	for level in range(1, get_profile_level()):
		xp -= 100 + (level - 1) * 60
	return maxi(0, xp)

func unlock_available_biomes() -> bool:
	if not data.has("unlocked_biomes") or not (data.unlocked_biomes is Array):
		data.unlocked_biomes = ["verdant_forest"]
	var changed := false
	var profile_level := get_profile_level()
	for biome_id in BiomeData.BIOMES:
		var definition: Dictionary = BiomeData.BIOMES[biome_id]
		if profile_level >= int(definition.get("unlock_level", 1)) and not data.unlocked_biomes.has(biome_id):
			data.unlocked_biomes.append(biome_id)
			changed = true
	if changed:
		GameEvents.biome_unlocked.emit()
	return changed

func unlock_available_characters() -> bool:
	if not data.get("unlocked_characters", []) is Array:
		data["unlocked_characters"] = CharacterData.PLAYABLE.duplicate()
	var changed := false
	var level := get_profile_level()
	for character_id in CharacterData.CHARACTERS.keys():
		if level < CharacterData.get_unlock_level(str(character_id)) or data.unlocked_characters.has(character_id):
			continue
		data.unlocked_characters.append(character_id)
		var signature_weapon := str(CharacterData.get_char(str(character_id)).get("start_weapon", ""))
		if not signature_weapon.is_empty() and not data.unlocked_weapons.has(signature_weapon):
			data.unlocked_weapons.append(signature_weapon)
		changed = true
		if CharacterData.is_playable(str(character_id)):
			GameEvents.character_unlocked.emit(str(character_id))
	return changed

func is_weapon_unlocked(weapon_id: String) -> bool:
	return data.get("unlocked_weapons", STARTER_WEAPONS).has(weapon_id)

func unlock_weapon(weapon_id: String) -> bool:
	if not WeaponData.FORGE.has(weapon_id) or is_weapon_unlocked(weapon_id):
		return false
	var forge: Dictionary = WeaponData.FORGE[weapon_id]
	if get_profile_level() < int(forge.level) or int(data.get("blood_shards", 0)) < int(forge.shards):
		return false
	data.blood_shards = int(data.blood_shards) - int(forge.shards)
	data.unlocked_weapons.append(weapon_id)
	_record_wallet_transaction("blood_shards", -int(forge.shards), "Geschmiedet: " + str(WeaponData.get_all_weapons().get(weapon_id, {}).get("name", weapon_id)))
	GameEvents.wallet_updated.emit()
	save_current()
	return true

func begin_run_loot() -> void:
	data["last_run_loot"] = []

func add_equipment(item: Dictionary, hero_id: String = "") -> bool:
	if item.is_empty() or not EquipmentData.ITEMS.has(str(item.get("id", ""))):
		return false
	var target_hero := hero_id if not hero_id.is_empty() else str(data.get("selected_character", CharacterData.DEFAULT_HERO))
	var item_copy := item.duplicate(true)
	if not item_copy.has("instance_id"):
		item_copy["instance_id"] = "%s-%d-%d" % [str(item_copy.id), Time.get_ticks_msec(), randi_range(1000, 999999)]
	var inventory := get_hero_inventory(target_hero)
	inventory.items.append(item_copy)
	var run_loot: Array = data.get("last_run_loot", [])
	run_loot.append(item_copy.duplicate(true))
	data["last_run_loot"] = run_loot
	GameEvents.equipment_looted.emit(item_copy, target_hero)
	save_current()
	return true

func get_hero_inventory(hero_id: String) -> Dictionary:
	var inventories: Dictionary = data.get("hero_inventories", {})
	var inventory: Dictionary = inventories.get(hero_id, {})
	if inventory.is_empty():
		inventory = {"items": [], "equipped": {}}
		inventories[hero_id] = inventory
		data["hero_inventories"] = inventories
	if not inventory.get("items", []) is Array:
		inventory["items"] = []
	if not inventory.get("equipped", {}) is Dictionary:
		inventory["equipped"] = {}
	return inventory

func get_equipped_items(hero_id: String) -> Dictionary:
	var inventory := get_hero_inventory(hero_id)
	var result: Dictionary = inventory.equipped.duplicate(true)
	var id := str(inventory.get("primary", ""))
	if is_weapon_unlocked(id):
		result["weapon"] = {"id": id}
	return result

func equip_primary(hero_id: String, id: String) -> bool:
	if not CharacterData.is_playable(hero_id) or not is_weapon_unlocked(id) or not WeaponData.get_all_weapons().has(id):
		return false
	var inventory := get_hero_inventory(hero_id)
	inventory["primary"] = id
	save_current()
	GameEvents.inventory_updated.emit(hero_id)
	return true

func equip_inventory_item(hero_id: String, item_index: int) -> bool:
	var inventory := get_hero_inventory(hero_id)
	var items: Array = inventory.items
	if item_index < 0 or item_index >= items.size():
		return false
	var item: Dictionary = items[item_index]
	var slot := str(item.get("slot", ""))
	if not EquipmentData.SLOT_NAMES.has(slot):
		return false
	var equipped: Dictionary = inventory.equipped
	if equipped.has(slot):
		items.append(equipped[slot])
	items.remove_at(item_index)
	equipped[slot] = item
	inventory["items"] = items
	inventory["equipped"] = equipped
	save_current()
	GameEvents.inventory_updated.emit(hero_id)
	return true

func unequip_inventory_slot(hero_id: String, slot: String) -> bool:
	var inventory := get_hero_inventory(hero_id)
	var equipped: Dictionary = inventory.equipped
	if not equipped.has(slot):
		return false
	var items: Array = inventory.items
	items.append(equipped[slot])
	equipped.erase(slot)
	inventory["items"] = items
	inventory["equipped"] = equipped
	save_current()
	GameEvents.inventory_updated.emit(hero_id)
	return true

# ------------------------------------------------------------------ hub ----

func spend_gold(amount: int, reason: String) -> bool:
	if amount < 0 or int(data.gold) < amount:
		return false
	data.gold = int(data.gold) - amount
	if amount > 0:
		_record_wallet_transaction("gold", -amount, reason)
	GameEvents.wallet_updated.emit()
	return true

func spend_blood_shards(amount: int, reason: String) -> bool:
	if amount < 0 or int(data.get("blood_shards", 0)) < amount:
		return false
	data.blood_shards = int(data.get("blood_shards", 0)) - amount
	if amount > 0:
		_record_wallet_transaction("blood_shards", -amount, reason)
	GameEvents.wallet_updated.emit()
	return true

func upgrade_building(building_id: String) -> bool:
	var cost := HubData.upgrade_cost(building_id)
	if cost < 0 or not spend_gold(cost, "Ausbau: " + str(HubData.BUILDINGS[building_id].name)):
		return false
	data.hub_buildings[building_id] = HubData.building_level(building_id) + 1
	save_current()
	return true

## Moves a backpack item of a hero into the shared stash.
func stash_put(hero_id: String, item_index: int) -> bool:
	var inventory := get_hero_inventory(hero_id)
	if item_index < 0 or item_index >= inventory.items.size() or data.stash.size() >= HubData.stash_capacity():
		return false
	data.stash.append(inventory.items[item_index])
	inventory.items.remove_at(item_index)
	save_current()
	GameEvents.inventory_updated.emit(hero_id)
	return true

func stash_take(stash_index: int, hero_id: String) -> bool:
	if stash_index < 0 or stash_index >= data.stash.size():
		return false
	var inventory := get_hero_inventory(hero_id)
	inventory.items.append(data.stash[stash_index])
	data.stash.remove_at(stash_index)
	save_current()
	GameEvents.inventory_updated.emit(hero_id)
	return true

func buy_merchant_offer(offer: Dictionary, hero_id: String) -> bool:
	var key := str(offer.get("offer_key", ""))
	if key.is_empty() or data.merchant.sold.has(key):
		return false
	if not spend_gold(int(offer.get("price", 0)), "Gekauft: " + str(offer.get("name", "Ware"))):
		return false
	data.merchant.sold.append(key)
	var item := EquipmentData.make_instance(str(offer.id))
	get_hero_inventory(hero_id).items.append(item)
	save_current()
	GameEvents.inventory_updated.emit(hero_id)
	return true

func refresh_merchant() -> bool:
	if not spend_gold(HubData.MERCHANT_REFRESH_COST, "Händler: neue Ware"):
		return false
	data.merchant["refreshes"] = int(data.merchant.get("refreshes", 0)) + 1
	data.merchant["sold"] = []
	save_current()
	return true

## Sells a backpack item (never an equipped one).
func sell_hero_item(hero_id: String, item_index: int) -> bool:
	var inventory := get_hero_inventory(hero_id)
	if item_index < 0 or item_index >= inventory.items.size():
		return false
	var item: Dictionary = inventory.items[item_index]
	var price := HubData.sell_price(item)
	inventory.items.remove_at(item_index)
	data.gold = int(data.gold) + price
	_record_wallet_transaction("gold", price, "Verkauft: " + str(item.get("name", "Gegenstand")))
	GameEvents.wallet_updated.emit()
	save_current()
	GameEvents.inventory_updated.emit(hero_id)
	return true

## Upgrades an item in a hero's backpack ("items") or equipment ("equipped", by slot).
func smith_upgrade_item(hero_id: String, where: String, key: Variant) -> bool:
	var inventory := get_hero_inventory(hero_id)
	var item: Dictionary = {}
	if where == "equipped" and inventory.equipped.has(str(key)):
		item = inventory.equipped[str(key)]
	elif where == "items" and int(key) >= 0 and int(key) < inventory.items.size():
		item = inventory.items[int(key)]
	if item.is_empty():
		return false
	var level := int(item.get("upgrade_level", 0))
	if level >= HubData.smith_max_upgrade():
		return false
	var cost := HubData.smith_upgrade_cost(item)
	if int(data.gold) < int(cost.gold) or int(data.get("blood_shards", 0)) < int(cost.shards):
		return false
	spend_gold(int(cost.gold), "Schmied: " + str(item.get("name", "Gegenstand")))
	spend_blood_shards(int(cost.shards), "Schmied: " + str(item.get("name", "Gegenstand")))
	HubData.apply_upgrade_level(item, level + 1)
	save_current()
	GameEvents.inventory_updated.emit(hero_id)
	return true

## Fills empty quest slots; quests remember the stat value at acceptance.
func refill_quests() -> void:
	var quests: Array = data.quests
	var taken: Array = []
	for q in quests:
		taken.append(str(q.get("id", "")))
	while quests.size() < HubData.quest_slots():
		var quest_id := HubData.random_quest_id(taken)
		if quest_id.is_empty():
			break
		var def: Dictionary = HubData.QUESTS[quest_id]
		quests.append({"id": quest_id, "baseline": int(data.stats.get(str(def.stat), 0))})
		taken.append(quest_id)
	data["quests"] = quests

func claim_quest(index: int) -> bool:
	if index < 0 or index >= data.quests.size():
		return false
	var quest: Dictionary = data.quests[index]
	var def: Dictionary = HubData.QUESTS.get(str(quest.get("id", "")), {})
	if def.is_empty() or HubData.quest_progress(quest) < int(def.goal):
		return false
	var mult: float = HubData.QUEST_REWARD_MULT[HubData.building_level("tavern") - 1]
	data.quests.remove_at(index)
	add_gold(int(round(int(def.gold) * mult)), "Auftrag: " + str(def.title))
	add_blood_shards(int(def.shards), "Auftrag: " + str(def.title))
	add_profile_xp(int(def.xp))
	refill_quests()
	save_current()
	return true

func abandon_quest(index: int) -> void:
	if index < 0 or index >= data.quests.size():
		return
	data.quests.remove_at(index)
	refill_quests()
	save_current()

func _merge_dict(target: Dictionary, src: Dictionary) -> void:
	for k in src.keys():
		if target.has(k) and target[k] is Dictionary and src[k] is Dictionary:
			_merge_dict(target[k], src[k])
		else:
			target[k] = src[k]
