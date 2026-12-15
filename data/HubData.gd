class_name HubData
extends RefCounted
## Rules for the fortress-village hub: building upgrades, smith upgrades,
## merchant stock, stash size, quests and NPC dialogue.

const BUILDINGS := {
	"smithy": {
		"name": "Schmiede", "npc": "Meisterschmiedin Hilde",
		"costs": [0, 400, 1200],
		"levels": ["Verbessern bis +2", "Verbessern bis +4", "Verbessern bis +6"],
	},
	"storehouse": {
		"name": "Lagerhaus", "npc": "Lagermeister Oswin",
		"costs": [0, 300, 900],
		"levels": ["20 Lagerplätze", "40 Lagerplätze", "80 Lagerplätze"],
	},
	"merchant": {
		"name": "Händlerstand", "npc": "Händlerin Saphira",
		"costs": [0, 500, 1500],
		"levels": ["4 Angebote", "6 Angebote, bessere Ware", "8 Angebote, beste Ware"],
	},
	"tavern": {
		"name": "Taverne „Zum Grauen Eber“", "npc": "Wirt Bertram",
		"costs": [0, 350, 1000],
		"levels": ["2 Aufträge", "3 Aufträge, +10 % Belohnung", "4 Aufträge, +25 % Belohnung"],
	},
	"trophy_hall": {
		"name": "Ruhmeshalle", "npc": "Chronistin Elsbeth",
		"costs": [0, 600, 1800],
		"levels": ["Grundausstattung", "Banner am Platz", "Goldene Laternen im ganzen Dorf"],
	},
}
const MAX_BUILDING_LEVEL := 3

const SMITH_MAX_UPGRADE := [2, 4, 6]
const SMITH_BONUS_PER_LEVEL := 0.12
const STASH_CAPACITY := [20, 40, 80]
const MERCHANT_OFFERS := [4, 6, 8]
const MERCHANT_REFRESH_COST := 150
const QUEST_SLOTS := [2, 3, 4]
const QUEST_REWARD_MULT := [1.0, 1.1, 1.25]
## Buy prices per rarity (COMMON … MYTHIC); selling pays SELL_RATIO of that.
const RARITY_PRICES := [80, 160, 320, 640, 1280, 2500]
const SELL_RATIO := 0.3

## Quests track the growth of a profile stat after they were accepted.
const QUESTS := {
	"slay_300": {"title": "Säuberung", "desc": "Besiege 300 Gegner.", "stat": "total_kills", "goal": 300, "gold": 180, "shards": 0, "xp": 60},
	"slay_1500": {"title": "Große Jagd", "desc": "Besiege 1.500 Gegner.", "stat": "total_kills", "goal": 1500, "gold": 600, "shards": 2, "xp": 180},
	"runs_3": {"title": "Ausdauer", "desc": "Starte 3 Expeditionen.", "stat": "total_runs", "goal": 3, "gold": 220, "shards": 0, "xp": 80},
	"win_1": {"title": "Sieg über das Dunkel", "desc": "Gewinne eine Expedition.", "stat": "total_wins", "goal": 1, "gold": 500, "shards": 3, "xp": 200},
	"combo_80": {"title": "Klingenwirbel", "desc": "Erreiche eine Kombo von 80.", "stat": "best_combo", "goal": 80, "gold": 260, "shards": 1, "xp": 90, "absolute": true},
	"blood_20k": {"title": "Blutzoll", "desc": "Verursache 20.000 Blutschaden.", "stat": "total_blood_damage", "goal": 20000, "gold": 320, "shards": 1, "xp": 110},
	"torches_10": {"title": "Fackelbrecher", "desc": "Zerstöre 10 Fackeln oder Urnen.", "stat": "torches_broken", "goal": 10, "gold": 150, "shards": 0, "xp": 50},
	"revive_2": {"title": "Kameradschaft", "desc": "Belebe im Koop 2 Mal einen Mitspieler wieder.", "stat": "total_revives", "goal": 2, "gold": 300, "shards": 1, "xp": 120},
	"coop_combo_5": {"title": "Gemeinsam stark", "desc": "Löse 5 Koop-Kombos aus.", "stat": "total_coop_combos", "goal": 5, "gold": 280, "shards": 1, "xp": 100},
}

const NPC_LINES := {
	"smithy": [
		"Gutes Eisen verzeiht keinen Fehler. Zeig her, was du trägst.",
		"Jeder Hammerschlag macht deine Ausrüstung ein Stück zäher.",
		"Wenn die Esse rot glüht, ist das Metall bereit. Und ich auch.",
	],
	"storehouse": [
		"Alles, was hier liegt, gehört allen deinen Jägern. Ich führe Buch.",
		"Platz ist knapp. Bau das Lager aus, dann stapeln wir höher.",
		"Nichts geht verloren, solange Oswin die Schlüssel hat.",
	],
	"merchant": [
		"Frische Ware aus fernen Ländern! Nach jeder Expedition etwas Neues.",
		"Ich kaufe auch, was du nicht brauchst. Zu fairen Preisen. Meistens.",
		"Diese Amulette? Garantiert echt. Fast garantiert.",
	],
	"tavern": [
		"Setz dich an den Stammtisch! Hier hört man die besten Aufträge.",
		"Man sagt, in den Zinnen regt sich etwas Großes. Pass auf dich auf.",
		"Wer zurückkommt, bekommt das erste Bier aufs Haus.",
	],
	"trophy_hall": [
		"Jede Tat wird hier aufgeschrieben. Die guten wie die törichten.",
		"Deine Rekorde stehen auf diesen Tafeln. Noch ist Platz.",
		"Die Banner draußen zeigen allen, wie weit unser Dorf gekommen ist.",
	],
}

static func building_level(building_id: String) -> int:
	return clampi(int(SaveManager.data.get("hub_buildings", {}).get(building_id, 1)), 1, MAX_BUILDING_LEVEL)

static func upgrade_cost(building_id: String) -> int:
	var lvl := building_level(building_id)
	if lvl >= MAX_BUILDING_LEVEL:
		return -1
	return int(BUILDINGS[building_id].costs[lvl])

static func smith_max_upgrade() -> int:
	return SMITH_MAX_UPGRADE[building_level("smithy") - 1]

static func stash_capacity() -> int:
	return STASH_CAPACITY[building_level("storehouse") - 1]

static func quest_slots() -> int:
	return QUEST_SLOTS[building_level("tavern") - 1]

static func item_base_price(item: Dictionary) -> int:
	return RARITY_PRICES[clampi(int(item.get("rarity", 0)), 0, RARITY_PRICES.size() - 1)]

static func smith_upgrade_cost(item: Dictionary) -> Dictionary:
	var next := int(item.get("upgrade_level", 0)) + 1
	return {
		"gold": int(round(item_base_price(item) * 0.35 * next)),
		"shards": maxi(0, next - 3),
	}

static func sell_price(item: Dictionary) -> int:
	return int(round(item_base_price(item) * SELL_RATIO * (1.0 + 0.25 * int(item.get("upgrade_level", 0)))))

## Recomputes bonuses from the item definition so upgrades never compound.
static func apply_upgrade_level(item: Dictionary, level: int) -> void:
	var base := EquipmentData.get_item(str(item.get("id", "")))
	if base.is_empty():
		return
	var mult := 1.0 + SMITH_BONUS_PER_LEVEL * level
	var bonuses: Dictionary = {}
	for key in base.get("bonuses", {}):
		var value: Variant = base.bonuses[key]
		if value is int:
			bonuses[key] = value + int(floor(level / 3.0))
		else:
			bonuses[key] = snappedf(float(value) * mult, 0.001)
	item["bonuses"] = bonuses
	item["upgrade_level"] = level
	item["name"] = str(base.name) + ("" if level == 0 else " +%d" % level)
	item["bonus_text"] = str(base.get("bonus_text", "")) + ("" if level == 0 else "  (+%d %%)" % roundi(SMITH_BONUS_PER_LEVEL * level * 100.0))

## Deterministic stock for the current rotation (changes after each run or refresh).
static func merchant_stock() -> Array[Dictionary]:
	var state: Dictionary = SaveManager.data.get("merchant", {})
	var rotation := int(SaveManager.data.stats.get("total_runs", 0)) * 31 + int(state.get("refreshes", 0)) * 7919
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("bloodveil-merchant-%d-%d" % [SaveManager.current_slot, rotation])
	var level := building_level("merchant")
	var offers: Array[Dictionary] = []
	var by_rarity := {}
	for item_id in EquipmentData.ITEMS.keys():
		var r := int(EquipmentData.ITEMS[item_id].rarity)
		if not by_rarity.has(r):
			by_rarity[r] = []
		by_rarity[r].append(str(item_id))
	var weights := [40.0, 30.0, 18.0, 9.0, 2.6 + level, 0.4 + level * 0.6]
	if level >= 2:
		weights[0] = 20.0
	for i in range(MERCHANT_OFFERS[level - 1]):
		var roll := rng.randf() * _sum(weights)
		var rarity := 0
		while rarity < weights.size() - 1 and roll > weights[rarity]:
			roll -= weights[rarity]
			rarity += 1
		while not by_rarity.has(rarity) and rarity > 0:
			rarity -= 1
		var pool: Array = by_rarity.get(rarity, [])
		if pool.is_empty():
			continue
		var item_id: String = pool[rng.randi() % pool.size()]
		var offer := EquipmentData.get_item(item_id)
		offer["id"] = item_id
		offer["price"] = int(round(RARITY_PRICES[rarity] * rng.randf_range(0.9, 1.15)))
		offer["offer_key"] = "%d-%d" % [rotation, i]
		offers.append(offer)
	return offers

static func _sum(values: Array) -> float:
	var total := 0.0
	for v in values:
		total += float(v)
	return total

static func quest_progress(quest: Dictionary) -> int:
	var def: Dictionary = QUESTS.get(str(quest.get("id", "")), {})
	if def.is_empty():
		return 0
	var now := int(SaveManager.data.stats.get(str(def.stat), 0))
	if bool(def.get("absolute", false)):
		return mini(now, int(def.goal))
	return clampi(now - int(quest.get("baseline", 0)), 0, int(def.goal))

static func random_quest_id(exclude: Array) -> String:
	var pool: Array[String] = []
	for quest_id in QUESTS.keys():
		var def: Dictionary = QUESTS[quest_id]
		# record quests that are already beaten would complete instantly
		if bool(def.get("absolute", false)) and int(SaveManager.data.stats.get(str(def.stat), 0)) >= int(def.goal):
			continue
		if not exclude.has(quest_id):
			pool.append(str(quest_id))
	return "" if pool.is_empty() else pool.pick_random()

static func npc_line(building_id: String) -> String:
	var lines: Array = NPC_LINES.get(building_id, [])
	return "" if lines.is_empty() else str(lines.pick_random())
