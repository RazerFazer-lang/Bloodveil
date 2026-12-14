class_name EquipmentData
extends RefCounted
## Persistent hunter gear, rarity tables and rollable drops.

enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY, MYTHIC }

const RARITY_NAMES := {
	Rarity.COMMON: "Gewöhnlich",
	Rarity.UNCOMMON: "Ungewöhnlich",
	Rarity.RARE: "Selten",
	Rarity.EPIC: "Episch",
	Rarity.LEGENDARY: "Legendär",
	Rarity.MYTHIC: "Mythisch",
}

const RARITY_COLORS := {
	Rarity.COMMON: Color(0.84, 0.87, 0.91),
	Rarity.UNCOMMON: Color(0.34, 0.88, 0.48),
	Rarity.RARE: Color(0.28, 0.66, 1.0),
	Rarity.EPIC: Color(0.78, 0.36, 1.0),
	Rarity.LEGENDARY: Color(1.0, 0.73, 0.22),
	Rarity.MYTHIC: Color(1.0, 0.24, 0.32),
}

const ITEMS := {
	"wool_mantle": {
		"name": "Mantel der Grenzwacht", "slot": "chest", "rarity": Rarity.COMMON,
		"icon": "loot_mantle", "desc": "Abgewetzter Stoff, der mehr Schläge abhält, als er sollte.",
		"bonus_text": "+1 Rüstung", "bonuses": {"armor": 1.0},
	},
	"hunter_grips": {
		"name": "Ledergriff des Jägers", "slot": "boots", "rarity": Rarity.COMMON,
		"icon": "loot_boots", "desc": "Raue Stiefel mit einem festen Griff auf nassem Stein.",
		"bonus_text": "+4% Lauftempo", "bonuses": {"move_speed_pct": 0.04},
	},
	"bone_charm": {
		"name": "Kerbmarke aus Knochen", "slot": "charm", "rarity": Rarity.COMMON,
		"icon": "loot_charm", "desc": "Ein eingeritztes Jagdzeichen zieht lose Erfahrung an.",
		"bonus_text": "+12 Sammelradius", "bonuses": {"pickup_radius": 12.0},
	},
	"moss_heart": {
		"name": "Herz aus Moosglas", "slot": "chest", "rarity": Rarity.UNCOMMON,
		"icon": "loot_moss_heart", "desc": "Waldgrünes Glas hält den Puls ruhig.",
		"bonus_text": "+18 Max. Leben", "bonuses": {"max_hp": 18.0},
	},
	"mist_ring": {
		"name": "Ring der Nebelpfade", "slot": "ring", "rarity": Rarity.UNCOMMON,
		"icon": "loot_ring", "desc": "Die Gravur zeigt einen Weg, den nur Glückliche sehen.",
		"bonus_text": "+7% Glück", "bonuses": {"luck": 0.07},
	},
	"stormglass_pendant": {
		"name": "Sturmglas-Anhänger", "slot": "charm", "rarity": Rarity.RARE,
		"icon": "loot_pendant", "desc": "Ein Splitter aus den Zinnen beschleunigt jede Beschwörung.",
		"bonus_text": "−7% Abklingzeit", "bonuses": {"cooldown_reduction": 0.07},
	},
	"nightstalker_boots": {
		"name": "Stiefel des Nachtläufers", "slot": "boots", "rarity": Rarity.RARE,
		"icon": "loot_boots", "desc": "Leichtes Leder für einen schnellen Rückzug.",
		"bonus_text": "+9% Lauftempo", "bonuses": {"move_speed_pct": 0.09},
	},
	"spirit_lantern": {
		"name": "Laterne der Irrlichter", "slot": "relic", "rarity": Rarity.EPIC,
		"icon": "loot_lantern", "desc": "Ihr kaltes Feuer lässt Zauber weiter greifen.",
		"bonus_text": "+14% Fläche · +24 Sammelradius", "bonuses": {"area_mult": 0.14, "pickup_radius": 24.0},
	},
	"blood_chalice": {
		"name": "Kelch der letzten Ader", "slot": "relic", "rarity": Rarity.EPIC,
		"icon": "loot_chalice", "desc": "Ein Schluck daraus macht jeden Treffer zum Versprechen.",
		"bonus_text": "+5% Lebensraub", "bonuses": {"lifesteal": 0.05},
	},
	"storm_crown": {
		"name": "Krone des Gewittervaters", "slot": "head", "rarity": Rarity.LEGENDARY,
		"icon": "loot_crown", "desc": "Blitze springen von Waffe zu Waffe und treffen ein zusätzliches Ziel.",
		"bonus_text": "+1 Projektil · Sturm-Aura", "bonuses": {"extra_projectiles": 1},
		"aura_color": [0.28, 0.72, 1.0, 1.0],
		"aura_style": "storm",
	},
	"phoenix_mantle": {
		"name": "Mantel des Aschephoenix", "slot": "chest", "rarity": Rarity.LEGENDARY,
		"icon": "loot_mantle", "desc": "Glut läuft über die Nähte und wärmt den Träger.",
		"bonus_text": "+35 Max. Leben · +4% Lebensraub · Glut-Aura", "bonuses": {"max_hp": 35.0, "lifesteal": 0.04},
		"aura_color": [1.0, 0.34, 0.12, 1.0],
		"aura_style": "phoenix",
	},
	"worldroot_seed": {
		"name": "Samen der Weltenwurzel", "slot": "relic", "rarity": Rarity.MYTHIC,
		"icon": "loot_worldroot", "desc": "Ein lebender Kern, der den Jäger mit dem alten Wald verbindet.",
		"bonus_text": "+20 Max. Leben · +45 Sammelradius · Wurzel-Aura", "bonuses": {"max_hp": 20.0, "pickup_radius": 45.0},
		"aura_color": [0.34, 1.0, 0.48, 1.0],
		"aura_style": "worldroot",
	},
}

const SLOT_NAMES := {
	"head": "Kopf", "chest": "Brust", "boots": "Stiefel",
	"charm": "Amulett", "ring": "Ring", "relic": "Relikt",
}

static func make_instance(item_id: String) -> Dictionary:
	if not ITEMS.has(item_id):
		return {}
	var item: Dictionary = ITEMS[item_id].duplicate(true)
	item["id"] = item_id
	item["instance_id"] = "%s-%d-%d" % [item_id, Time.get_ticks_msec(), randi_range(1000, 999999)]
	return item

static func roll_item(luck: float = 0.0, boss_drop: bool = false) -> Dictionary:
	var luck_bonus := clampf(luck, 0.0, 0.8) * 10.0
	var roll := randf() * 100.0
	var rarity := Rarity.COMMON
	if boss_drop:
		if roll < 1.5 + luck_bonus * 0.22:
			rarity = Rarity.MYTHIC
		elif roll < 10.0 + luck_bonus:
			rarity = Rarity.LEGENDARY
		elif roll < 35.0 + luck_bonus:
			rarity = Rarity.EPIC
		elif roll < 72.0 + luck_bonus:
			rarity = Rarity.RARE
		else:
			rarity = Rarity.UNCOMMON
	else:
		if roll < 0.25 + luck_bonus * 0.12:
			rarity = Rarity.MYTHIC
		elif roll < 2.75 + luck_bonus * 0.35:
			rarity = Rarity.LEGENDARY
		elif roll < 10.0 + luck_bonus:
			rarity = Rarity.EPIC
		elif roll < 27.0 + luck_bonus:
			rarity = Rarity.RARE
		elif roll < 53.0 + luck_bonus:
			rarity = Rarity.UNCOMMON
	var candidates: Array[String] = []
	for item_id in ITEMS.keys():
		if int(ITEMS[item_id].rarity) == rarity:
			candidates.append(str(item_id))
	if candidates.is_empty():
		return {}
	return make_instance(candidates.pick_random())

static func get_item(item_id: String) -> Dictionary:
	return ITEMS.get(item_id, {}).duplicate(true)

static func get_rarity_color(rarity: int) -> Color:
	return RARITY_COLORS.get(rarity, RARITY_COLORS[Rarity.COMMON])
