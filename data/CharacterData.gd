class_name CharacterData
extends RefCounted
## Heroes + unlockable achievement skins.
## Only PLAYABLE heroes can be picked; the others are work in progress and stay
## in the data (and in save files) untouched until they are rebuilt in 3D.

const PLAYABLE := ["blood_knight", "crimson_cleric", "woodland_archer", "shadow_assassin"]
const DEFAULT_HERO := "blood_knight"

const CHARACTERS := {
	"vampire_hunter": {
		"id": "vampire_hunter", "name": "Vampirjäger", "role": "Allrounder / Blutung",
		"start_weapon": "crimson_scythe", "passive": "+15% Blutschaden & +10% Crit",
		"hp": 120.0, "speed": 158.0, "armor": 2.0, "blood_mult": 1.15, "crit": 0.15,
		"color": Color(0.95, 0.25, 0.35), "lore": "Geschworen auf die Blutsense, um die ewige Nacht zu brechen."
	},
	"blood_mage": {
		"id": "blood_mage", "name": "Blutmagier", "role": "Feuer/Blut Explosionen",
		"start_weapon": "hellfire_nova", "passive": "+25% Fläche & +20% Blutschaden",
		"hp": 100.0, "speed": 152.0, "armor": 1.0, "blood_mult": 1.25, "crit": 0.12, "area": 1.25,
		"color": Color(1.0, 0.38, 0.18), "lore": "Entfacht brennendes Blut, das ganze Horden sprengt."
	},
	"frost_warden": {
		"id": "frost_warden", "name": "Frostwächter", "role": "Kontrolle / Koop-Setup",
		"start_weapon": "frost_crossbow", "passive": "+20% Cooldown-Reduktion & Frost-Synergie",
		"hp": 135.0, "speed": 150.0, "armor": 4.0, "blood_mult": 1.0, "crit": 0.10, "cd": 0.85,
		"color": Color(0.35, 0.85, 1.0), "lore": "Friert ganze Wellen ein – perfekt für Koop-Zerschmettern!"
	},
	"woodland_archer": {
		"id": "woodland_archer", "name": "Bogenschütze", "role": "Fernkampf / Krit",
		"start_weapon": "moonbow", "passive": "+22% Lauftempo & +12% Krit-Chance",
		"hp": 105.0, "speed": 174.0, "armor": 1.0, "blood_mult": 1.0, "crit": 0.22,
		"color": Color(0.34, 0.9, 0.46), "lore": "Liest Wind und Wurzeln. Kein Gegner kommt nah genug für einen zweiten Schlag."
	},
	"necromancer": {
		"id": "necromancer", "name": "Nekromant", "role": "Beschwörer / Fluch",
		"start_weapon": "bone_minions", "passive": "+25% XP & Skelett-Armee",
		"hp": 105.0, "speed": 154.0, "armor": 1.0, "blood_mult": 1.10, "crit": 0.10,
		"color": Color(0.75, 0.35, 1.0), "lore": "Befehligt gefallene Knochenkrieger im Dienst des Blutes."
	},
	"blood_knight": {
		"id": "blood_knight", "name": "Krieger", "role": "Nahkampf / Tank",
		"start_weapon": "knight_sword", "passive": "+60 Max HP, +5 Rüstung, +5% Lebensraub",
		"hp": 180.0, "speed": 144.0, "armor": 7.0, "blood_mult": 1.20, "crit": 0.08, "lifesteal": 0.07,
		"color": Color(0.78, 0.12, 0.22), "lore": "Ein wandelnder Blutpanzer, der im Zentrum des Sturms steht."
	},
	"plague_doctor": {
		"id": "plague_doctor", "name": "Seuchenarzt", "role": "Gift / DoT-Meister",
		"start_weapon": "plague_flask", "passive": "+30% DoT-Kraft & Giftwolken",
		"hp": 115.0, "speed": 162.0, "armor": 2.0, "blood_mult": 1.18, "crit": 0.12,
		"color": Color(0.35, 0.92, 0.38), "lore": "Seine alchemistischen Kolben lassen Monster in Gift platzen."
	},
	"shadow_assassin": {
		"id": "shadow_assassin", "name": "Schurke", "role": "Dolche / Krit-Schaden",
		"start_weapon": "blood_daggers", "passive": "+20% Crit-Chance, +25 Tempo, kürzerer Dash",
		"hp": 95.0, "speed": 182.0, "armor": 1.0, "blood_mult": 1.12, "crit": 0.32,
		"color": Color(0.95, 0.2, 0.72), "lore": "Tödlich präzise – jeder Krit zerreißt die Dunkelheit."
	},
	"storm_inquisitor": {
		"id": "storm_inquisitor", "name": "Sturm-Inquisitor", "role": "Blitz / Kettenreaktion",
		"start_weapon": "lightning_storm", "passive": "Kettenblitze & -15% Cooldown",
		"hp": 115.0, "speed": 160.0, "armor": 3.0, "blood_mult": 1.05, "crit": 0.18, "cd": 0.85,
		"color": Color(1.0, 0.88, 0.32), "lore": "Ruft himmlische Blitze herab, die vereiste Gegner sprengen."
	},
	"crimson_cleric": {
		"id": "crimson_cleric", "name": "Priester", "role": "Heiler / Team-Aura",
		"start_weapon": "seraphic_bell", "passive": "Heilt nahe Teammates & 2x schnellerer Grabstein-Revive!",
		"hp": 140.0, "speed": 156.0, "armor": 4.0, "blood_mult": 1.10, "crit": 0.10, "team_heal": 3.5,
		"color": Color(1.0, 0.62, 0.78), "lore": "Hält jede Koop-Gruppe selbst im Blutmond am Leben."
	},
}

const SKINS := {
	"default": {"name": "Standard", "tint": Color(1.0, 1.0, 1.0)},
	"crimson_gold": {"name": "Blutgold (10k Kills)", "tint": Color(1.35, 1.05, 0.55)},
	"abyssal_red": {"name": "Abgrund-Rot (250k Blut)", "tint": Color(1.45, 0.35, 0.45)},
	"neon_blood": {"name": "Neon-Blut (SS-Rang)", "tint": Color(1.5, 0.35, 1.35)},
	"obsidian_crown": {"name": "Obsidian-Krone (6 Evos)", "tint": Color(0.75, 0.82, 1.35)},
	"bloodmoon_aura": {"name": "Blutmond-Aura (Albtraum)", "tint": Color(1.6, 0.22, 0.32)},
}

const UNLOCK_LEVELS := {
	"vampire_hunter": 1, "blood_mage": 1, "frost_warden": 1,
	"woodland_archer": 1, "blood_knight": 1, "crimson_cleric": 1,
	"necromancer": 5, "plague_doctor": 6, "shadow_assassin": 1, "storm_inquisitor": 8,
}

static func get_char(id: String) -> Dictionary:
	return CHARACTERS.get(id, CHARACTERS[DEFAULT_HERO])

static func is_playable(id: String) -> bool:
	return PLAYABLE.has(id)

static func get_skin_tint(id: String) -> Color:
	var s: Dictionary = SKINS.get(id, SKINS["default"])
	return s.tint

static func get_unlock_level(id: String) -> int:
	return int(UNLOCK_LEVELS.get(id, 1))
