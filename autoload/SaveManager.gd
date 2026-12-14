extends Node
## Multi-Slot Local JSON Save System + Meta-Upgrades + Settings + Backup Export

const SAVE_DIR := "user://saves/"
const STARTER_WEAPONS := ["crimson_scythe", "blood_daggers", "soul_orbitals", "frost_crossbow", "hellfire_nova"]
var current_slot: int = 1
var data: Dictionary = {}
var _profile_save_ticks: int = 0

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
		"profile_xp": 0,
		"selected_character": "vampire_hunter",
		"selected_skin": "default",
		"unlocked_characters": ["vampire_hunter", "blood_mage", "frost_warden"],
		"unlocked_skins": ["default"],
		"unlocked_biomes": ["verdant_forest"],
		"unlocked_weapons": STARTER_WEAPONS.duplicate(),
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
	for character_id in data.unlocked_characters:
		var signature_weapon := str(CharacterData.get_char(str(character_id)).get("start_weapon", ""))
		if not signature_weapon.is_empty() and not data.unlocked_weapons.has(signature_weapon):
			data.unlocked_weapons.append(signature_weapon)
	unlock_available_biomes()
	Localization.set_language(str(data.settings.get("language", "de")))

func save_current() -> void:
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
	save_current()

func add_gold(amount: int) -> void:
	if amount <= 0:
		return
	var mult := 1.0 + float(get_meta_level("meta_greed")) * 0.15
	data.gold = int(data.gold) + int(round(float(amount) * mult))
	GameEvents.wallet_updated.emit()

func add_blood_shards(amount: int) -> void:
	if amount <= 0:
		return
	data.blood_shards = int(data.get("blood_shards", 0)) + amount
	GameEvents.wallet_updated.emit()
	save_current()

func add_profile_xp(amount: int) -> void:
	if amount <= 0:
		return
	var before := get_profile_level()
	data.profile_xp = int(data.get("profile_xp", 0)) + amount
	var unlocked_new_world := unlock_available_biomes()
	var after := get_profile_level()
	if after > before:
		GameEvents.profile_level_up.emit(after)
		save_current()
	elif unlocked_new_world:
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
	GameEvents.wallet_updated.emit()
	save_current()
	return true

func _merge_dict(target: Dictionary, src: Dictionary) -> void:
	for k in src.keys():
		if target.has(k) and target[k] is Dictionary and src[k] is Dictionary:
			_merge_dict(target[k], src[k])
		else:
			target[k] = src[k]
