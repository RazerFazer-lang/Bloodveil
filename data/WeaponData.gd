class_name WeaponData
extends RefCounted
## Full weapon, passive, evolution and elemental catalog with rarity tiers!

enum Rarity { COMMON, RARE, EPIC, LEGENDARY }

const RARITY_COLORS := {
	Rarity.COMMON: Color(0.75, 0.78, 0.84),
	Rarity.RARE: Color(0.25, 0.68, 1.0),
	Rarity.EPIC: Color(0.78, 0.28, 0.98),
	Rarity.LEGENDARY: Color(1.0, 0.72, 0.18),
}

const RARITY_NAMES := {
	Rarity.COMMON: "Gewöhnlich",
	Rarity.RARE: "Selten",
	Rarity.EPIC: "Episch",
	Rarity.LEGENDARY: "Legendär",
}

const RARITY_MULT := {
	Rarity.COMMON: 1.0,
	Rarity.RARE: 1.3,
	Rarity.EPIC: 1.65,
	Rarity.LEGENDARY: 2.2,
}

# Weapons bought in the hub. Starters are granted by SaveManager; the rest
# become available as the hunter's profile grows.
const FORGE := {
	"moonbow": {"level": 2, "shards": 4},
	"frost_crossbow": {"level": 2, "shards": 4},
	"hellfire_nova": {"level": 4, "shards": 7},
	"lightning_storm": {"level": 6, "shards": 10},
	"plague_flask": {"level": 8, "shards": 13},
	"bone_minions": {"level": 10, "shards": 16},
	"seraphic_bell": {"level": 4, "shards": 8},
}

# 6 Passives paired with Weapons for Evolutions!
const PASSIVES := {
	"blood_heart": {"id": "blood_heart", "name": "Blutherz", "desc": "+20% Blutschaden & Lebensraub", "evolves": "crimson_scythe"},
	"shadow_boots": {"id": "shadow_boots", "name": "Schattenstiefel", "desc": "+22 Tempo & kürzerer Dash", "evolves": "blood_daggers"},
	"soul_lantern": {"id": "soul_lantern", "name": "Seelenlaterne", "desc": "+18% Fläche & Sammelradius", "evolves": "soul_orbitals"},
	"frost_rune": {"id": "frost_rune", "name": "Frostrune", "desc": "-10% Cooldown & längeres Einfrieren", "evolves": "frost_crossbow"},
	"pyro_tome": {"id": "pyro_tome", "name": "Feuer-Grimoire", "desc": "+12% Crit-Chance & Overkill-Kraft", "evolves": "hellfire_nova"},
	"storm_amulet": {"id": "storm_amulet", "name": "Sturm-Amulett", "desc": "+25 Max HP & +10% Glück", "evolves": "lightning_storm"},
	"thorn_quiver": {"id": "thorn_quiver", "name": "Dornenköcher", "desc": "+15% Projektilschaden & +1 Durchschlag", "evolves": "moonbow"},
	"healing_aura": {"id": "healing_aura", "name": "Heilkreis", "desc": "+0,8 Heilung pro Sekunde und +28 Reichweite für die Aura", "evolves": "seraphic_bell", "healer_only": true},
	"sanctuary": {"id": "sanctuary", "name": "Sanktum", "desc": "Verringert den erlittenen Schaden und erweitert die Heilzone", "evolves": "", "healer_only": true},
	"soul_conduit": {"id": "soul_conduit", "name": "Seelenband", "desc": "Beschleunigt Wiederbelebungen und verstärkt Gruppenheilung", "evolves": "", "healer_only": true},
}

const EVOLUTIONS := {
	"knight_sword": {"passive": "blood_heart", "evo_name": "KLINGE DES BLUTEIDS", "desc": "Rundumhiebe, die alles im Umkreis aufreißen und den Krieger heilen!"},
	"crimson_scythe": {"passive": "blood_heart", "evo_name": "SENSE DES BLUTMONDS", "desc": "Riesige 360°-Blutsensen, die sofort 4 Stapel Blutung & Lebensraub auslösen!"},
	"blood_daggers": {"passive": "shadow_boots", "evo_name": "PHANTOM-DOLCHSTURM", "desc": "Endloser Fächer aus durchschlagenden Blutdolchen mit Mega-Crit!"},
	"soul_orbitals": {"passive": "soul_lantern", "evo_name": "EWIGER SEELENWIRBEL", "desc": "Rasend schnelle 8er-Klingen-Barriere mit Fluch & Blutung!"},
	"frost_crossbow": {"passive": "frost_rune", "evo_name": "GLETSCHER-SALVE", "desc": "Durchschlagende Eisspeere, die ganze Reihen einfrieren!"},
	"hellfire_nova": {"passive": "pyro_tome", "evo_name": "APOKALYPSE-INFERNO", "desc": "Doppelte Feuer-Schockwellen – löst sofort Blut+Feuer Explosionen aus!"},
	"lightning_storm": {"passive": "storm_amulet", "evo_name": "ZORN DER GÖTTER", "desc": "Dauer-Kettenblitze, die vereiste Gegner massiv Zerschmettern!"},
	"moonbow": {"passive": "thorn_quiver", "evo_name": "MONDLICHT-SALVE", "desc": "Ein Fächer aus durchschlagenden Mondpfeilen markiert Gegner mit Fluch!"},
	"seraphic_bell": {"passive": "healing_aura", "evo_name": "GLOCKE DES ERLÖSERS", "desc": "Ein heiliger Klang heilt die Gruppe weit über den Sanktumkreis hinaus."},
}

static func primary(hero_id: String, equipment: Dictionary) -> String:
	var id := str(equipment.get("weapon", {}).get("id", ""))
	if FORGE.has(id) or EVOLUTIONS.has(id):
		return id
	return str(CharacterData.get_char(hero_id).get("start_weapon", "knight_sword"))

static func get_all_weapons() -> Dictionary:
	return {
		"crimson_scythe": {
			"id": "crimson_scythe", "name": "Blutsense", "category": "melee", "element": "blood",
			"desc": "Breiter blutiger Sensenschwung (+2 Blutung).", "evo_hint": "Evo mit: Blutherz",
			"level": 0, "max_level": 8, "evolved": false,
			"damage": 24.0, "cooldown": 1.25, "area": 1.0, "count": 1, "bleed_stacks": 2, "crit_bonus": 0.08,
			"color": Color(1.0, 0.15, 0.28),
		},
		"knight_sword": {
			"id": "knight_sword", "name": "Breitschwert", "category": "melee", "element": "blood",
			"desc": "Wuchtiger Schwerthieb vor dem Krieger (+1 Blutung).", "evo_hint": "Evo mit: Blutherz",
			"level": 0, "max_level": 8, "evolved": false,
			"damage": 30.0, "cooldown": 1.1, "area": 1.1, "count": 1, "bleed_stacks": 1, "crit_bonus": 0.05,
			"color": Color(0.9, 0.85, 0.75),
		},
		"blood_daggers": {
			"id": "blood_daggers", "name": "Blutdolche", "category": "projectile", "element": "blood",
			"desc": "Schnelle Wurfdolche auf das nächste Ziel (+1 Blutung).", "evo_hint": "Evo mit: Schattenstiefel",
			"level": 0, "max_level": 8, "evolved": false,
			"damage": 15.0, "cooldown": 0.62, "area": 1.0, "count": 2, "pierce": 1, "bleed_stacks": 1, "crit_bonus": 0.14,
			"color": Color(1.0, 0.35, 0.45),
		},
		"soul_orbitals": {
			"id": "soul_orbitals", "name": "Seelenklingen", "category": "orbital", "element": "curse",
			"desc": "Kreisende Gothic-Klingen um dich herum (Fluch + Blutung).", "evo_hint": "Evo mit: Seelenlaterne",
			"level": 0, "max_level": 8, "evolved": false,
			"damage": 12.0, "cooldown": 0.0, "area": 1.0, "count": 2, "orbit_radius": 88.0, "orbit_speed": 2.9, "bleed_stacks": 1, "crit_bonus": 0.05,
			"color": Color(0.85, 0.25, 1.0),
		},
		"frost_crossbow": {
			"id": "frost_crossbow", "name": "Frost-Armbrust", "category": "projectile", "element": "frost",
			"desc": "Friert Gegner ein (Kombo mit Blitz = Zerschmettern!).", "evo_hint": "Evo mit: Frostrune",
			"level": 0, "max_level": 8, "evolved": false,
			"damage": 19.0, "cooldown": 0.85, "area": 1.0, "count": 2, "pierce": 2, "bleed_stacks": 0, "crit_bonus": 0.10,
			"color": Color(0.35, 0.88, 1.0),
		},
		"moonbow": {
			"id": "moonbow", "name": "Mondbogen", "category": "projectile", "element": "curse",
			"desc": "Schnelle, präzise Pfeile markieren Gegner mit Fluch.", "evo_hint": "Evo mit: Dornenköcher",
			"level": 0, "max_level": 8, "evolved": false,
			"damage": 18.0, "cooldown": 0.72, "area": 1.0, "count": 1, "pierce": 2, "bleed_stacks": 0, "crit_bonus": 0.18,
			"color": Color(0.46, 0.95, 0.62),
		},
		"hellfire_nova": {
			"id": "hellfire_nova", "name": "Höllenfeuer-Nova", "category": "zone", "element": "fire",
			"desc": "Entzündet Gegner im Umkreis (Kombo mit Blutung = Blutexplosion!).", "evo_hint": "Evo mit: Feuer-Grimoire",
			"level": 0, "max_level": 8, "evolved": false,
			"damage": 26.0, "cooldown": 2.1, "area": 1.0, "count": 1, "bleed_stacks": 0, "crit_bonus": 0.10,
			"color": Color(1.0, 0.45, 0.12),
		},
		"lightning_storm": {
			"id": "lightning_storm", "name": "Blutblitz-Sturm", "category": "zone", "element": "lightning",
			"desc": "Trifft zufällige Gegner mit Blitzen (Kombo mit Frost = Zerschmettern!).", "evo_hint": "Evo mit: Sturm-Amulett",
			"level": 0, "max_level": 8, "evolved": false,
			"damage": 32.0, "cooldown": 1.45, "area": 1.0, "count": 2, "bleed_stacks": 0, "crit_bonus": 0.15,
			"color": Color(1.0, 0.92, 0.35),
		},
		"plague_flask": {
			"id": "plague_flask", "name": "Seuchen-Kolben", "category": "projectile", "element": "poison",
			"desc": "Vergiftet Horden (Kombo mit Feuer = Seuchenbrand!).", "evo_hint": "Synergie mit Feuer",
			"level": 0, "max_level": 8, "evolved": false,
			"damage": 16.0, "cooldown": 1.1, "area": 1.0, "count": 2, "pierce": 3, "bleed_stacks": 0, "crit_bonus": 0.08,
			"color": Color(0.35, 0.95, 0.38),
		},
		"bone_minions": {
			"id": "bone_minions", "name": "Knochen-Beschwörer", "category": "summon", "element": "curse",
			"desc": "Beschwört suchende Blut-Schädel, die Gegner jagen & verfluchen.", "evo_hint": "Beschwörungs-Waffe",
			"level": 0, "max_level": 8, "evolved": false,
			"damage": 22.0, "cooldown": 1.35, "area": 1.0, "count": 2, "pierce": 2, "bleed_stacks": 1, "crit_bonus": 0.10,
			"color": Color(0.75, 0.42, 1.0),
		},
		"seraphic_bell": {
			"id": "seraphic_bell", "name": "Seraphen-Glocke", "category": "zone", "element": "holy",
			"desc": "Schickt alle paar Sekunden einen heilenden Klang durch den Kreis und verwundet nahe Untote.", "evo_hint": "Evo mit: Heilkreis",
			"level": 0, "max_level": 8, "evolved": false,
			"damage": 18.0, "heal": 12.0, "cooldown": 5.2, "area": 1.0, "count": 1, "bleed_stacks": 0, "crit_bonus": 0.04,
			"color": Color(0.72, 1.0, 0.75),
		},
	}

static func get_available_evolution(player: Node) -> String:
	for wid in EVOLUTIONS.keys():
		if not player.weapons.has(wid):
			continue
		var w: Dictionary = player.weapons[wid]
		var req_passive: String = str(EVOLUTIONS[wid].passive)
		if int(w.level) >= 5 and not bool(w.evolved) and int(player.passives.get(req_passive, 0)) >= 1:
			return wid
	return ""

static func roll_rarity(luck: float = 0.0) -> int:
	var r := randf() * 100.0
	var leg_chance := 6.0 + luck * 8.0
	var epic_chance := 20.0 + luck * 12.0
	var rare_chance := 48.0 + luck * 10.0
	if r < leg_chance: return Rarity.LEGENDARY
	elif r < epic_chance: return Rarity.EPIC
	elif r < rare_chance: return Rarity.RARE
	return Rarity.COMMON

static func generate_upgrade_choices(player: Node, banned_ids: Array[String], count: int = 3, unlocked_weapon_ids: Array = []) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	var owned_weapons := 0
	for wid in player.weapons.keys():
		if int(player.weapons[wid].level) > 0:
			owned_weapons += 1

	# Weapons (max 6 active slots!)
	for wid in player.weapons.keys():
		if ("w_" + wid) in banned_ids:
			continue
		if not unlocked_weapon_ids.is_empty() and not unlocked_weapon_ids.has(wid):
			continue
		var w: Dictionary = player.weapons[wid]
		var is_unlock := int(w.level) == 0
		if is_unlock and owned_weapons >= 6:
			continue
		if int(w.level) < int(w.max_level) and not bool(w.evolved):
			var rarity := roll_rarity(player.luck)
			var mult: float = RARITY_MULT[rarity]
			pool.append({
				"id": "w_" + wid, "type": "weapon", "weapon_id": wid, "rarity": rarity,
				"title": str(w.name) + (" (NEU!)" if is_unlock else " Lv." + str(int(w.level) + 1)),
				"desc": (str(w.desc) if is_unlock else "+%d%% Schaden, schneller & stärker" % int(22 * mult)) + "\n[" + str(w.evo_hint) + "]",
				"mult": mult,
			})

	# 6 Passive Items (max 6 passive slots!)
	var owned_passives: int = player.passives.size()
	for pid in PASSIVES.keys():
		if ("p_" + pid) in banned_ids:
			continue
		var pdef: Dictionary = PASSIVES[pid]
		if bool(pdef.get("healer_only", false)) and str(player.char_id) != "crimson_cleric":
			continue
		var cur_lvl := int(player.passives.get(pid, 0))
		if cur_lvl == 0 and owned_passives >= 6:
			continue
		if cur_lvl < 5:
			var rarity := roll_rarity(player.luck)
			var mult: float = RARITY_MULT[rarity]
			var evo_w_name := str(player.weapons[pdef.evolves].name) if player.weapons.has(pdef.evolves) else ""
			pool.append({
				"id": "p_" + pid, "type": "passive", "passive_id": pid, "rarity": rarity,
				"title": str(pdef.name) + " Lv." + str(cur_lvl + 1),
				"desc": str(pdef.desc) + ("\n[Evolution für: " + evo_w_name + "]" if not evo_w_name.is_empty() else ""),
				"mult": mult,
			})

	pool.shuffle()
	return pool.slice(0, mini(count, pool.size()))
