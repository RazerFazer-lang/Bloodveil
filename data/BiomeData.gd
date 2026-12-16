class_name BiomeData
extends RefCounted
## 5 Dark Fantasy Biomes + Difficulty Modifiers + Tarot Cards + Game Modes

const BIOMES := {
	"verdant_forest": {
		"id": "verdant_forest", "name": "Smaragdwald",
		"desc": "Alte Riesen, leuchtende Quellen & ein erwachender Waldkönig.",
		"long_desc": "Ein verwunschener Hain, in dem uralte Wurzeln ganze Ruinen verschlingen. Die Lichter im Moos weisen den Weg — oder locken dich tiefer hinein.",
		"weather_name": "Sporenflug · Wurzelnebel",
		"unlock_level": 1, "recommended_level": 1, "world_tone": "GREENWILD",
		"ambient": Color(0.35, 0.48, 0.38), "floor_tint": Color(0.82, 1.12, 0.83),
		"torch_color": Color(0.35, 0.85, 0.48), "ash_color": Color(0.55, 1.0, 0.62, 0.56),
		"weather_color": Color(0.055, 0.22, 0.12), "weather_alpha": 0.13, "weather_speed": 0.012,
		"particle_texture": "forest", "particle_settings": {"amount": 180, "lifetime": 8.0, "direction": Vector2(0.08, -0.5), "spread": 50.0, "gravity": Vector2(3, -9), "velocity_min": 5.0, "velocity_max": 22.0, "scale_min": 0.09, "scale_max": 0.2},
		"boss_name": "EIKTHYRN, HIRSCHKÖNIG DER WURZELN", "win_ach": "win_forest",
	},
	"sakura_ford": {
		"id":"sakura_ford", "name":"Blütenfurt", "garden":true,
		"desc":"Kirschblüten an einem glasklaren Bach.",
		"long_desc":"Zwischen rosa Baumkronen führt eine Furt zum alten Sonnentor. Der Bach ist flach genug, um ihn überall zu durchqueren.",
		"weather_name":"Blütenregen", "unlock_level":1, "recommended_level":1, "world_tone":"MORGENROT",
		"ambient":Color("ffede0"), "floor_tint":Color("a8dcaa"), "torch_color":Color("ffd190"), "ash_color":Color("ffacd4"),
		"weather_color":Color("96c8ed"), "particle_texture":"forest", "particle_settings":{"amount":145},
		"boss_name":"AYAME, HÜTERIN DER FURT", "win_ach":"win_ford"
	},
	"honey_vale": {
		"id":"honey_vale", "name":"Lavendeltal", "garden":true,
		"desc":"Goldenes Abendlicht und alte Windmühlen.",
		"long_desc":"Über den Lavendel ziehen die Schatten der Mühlenflügel. Folge dem geschwungenen Feldweg durch das Tal bis zum letzten Licht.",
		"weather_name":"Goldstaub", "unlock_level":1, "recommended_level":1, "world_tone":"GOLDENE STUNDE",
		"ambient":Color("ffda9e"), "floor_tint":Color("ede6af"), "torch_color":Color("ffcf74"), "ash_color":Color("ffed95"),
		"weather_color":Color("efbb89"), "particle_texture":"forest", "particle_settings":{"amount":92},
		"boss_name":"AUREL, DER ERNTEKÖNIG", "win_ach":"win_vale"
	},
	"cursed_graveyard": {
		"id": "cursed_graveyard", "name": "Verfluchter Friedhof",
		"desc": "Nebelige Gräber, Fackeln & endlose Untote.",
		"long_desc": "Zwischen verwitterten Grabsteinen hebt sich ein kalter Nebel. Das Licht der Fackeln reicht nie weit genug.",
		"weather_name": "Kalter Bodennebel · Seelenlichter",
		"unlock_level": 3, "recommended_level": 3, "world_tone": "GOTHIC HORROR",
		"ambient": Color(0.45, 0.40, 0.56), "floor_tint": Color(0.95, 0.92, 1.0),
		"torch_color": Color(1.0, 0.48, 0.18), "ash_color": Color(0.78, 0.82, 0.95, 0.45),
		"weather_color": Color(0.18, 0.21, 0.38), "weather_alpha": 0.18, "weather_speed": 0.022,
		"particle_texture": "graveyard", "particle_settings": {"amount": 115, "lifetime": 8.5, "direction": Vector2(-0.35, 0.12), "spread": 34.0, "gravity": Vector2(8, -3), "velocity_min": 8.0, "velocity_max": 22.0, "scale_min": 0.11, "scale_max": 0.23},
		"boss_name": "LORD MORVATH, GRAVENKÖNIG", "win_ach": "win_graveyard",
	},
	"blood_cathedral": {
		"id": "blood_cathedral", "name": "Blut-Kathedrale",
		"desc": "Karmesinrote Hallen, Blut-Schreine & Vampirfürsten.",
		"long_desc": "Eine versiegelte Kathedrale voller Glasfenster, alter Rituale und eines Kardinals, der noch immer predigt.",
		"weather_name": "Blutglut · rote Funken",
		"unlock_level": 5, "recommended_level": 5, "world_tone": "SANGUINE GOTHIC",
		"ambient": Color(0.55, 0.28, 0.36), "floor_tint": Color(1.15, 0.78, 0.82),
		"torch_color": Color(1.0, 0.16, 0.28), "ash_color": Color(1.0, 0.25, 0.35, 0.55),
		"weather_color": Color(0.38, 0.028, 0.085), "weather_alpha": 0.16, "weather_speed": 0.034,
		"particle_texture": "cathedral", "particle_settings": {"amount": 150, "lifetime": 6.2, "direction": Vector2(-0.18, -0.82), "spread": 26.0, "gravity": Vector2(5, -12), "velocity_min": 12.0, "velocity_max": 30.0, "scale_min": 0.08, "scale_max": 0.19},
		"boss_name": "KARDINAL SANGUIS, BLUTPAPST", "win_ach": "win_cathedral",
	},
	"scorched_crypt": {
		"id": "scorched_crypt", "name": "Verbrannte Krypta",
		"desc": "Glühende Asche, Feuerfallen & explodierende Dämonen.",
		"long_desc": "Unter der Kathedrale bricht heißes Gestein auf. Jeder Schritt kann die Asche in Brand setzen.",
		"weather_name": "Ascheregen · aufsteigende Glut",
		"unlock_level": 8, "recommended_level": 8, "world_tone": "VOLCANIC DREAD",
		"ambient": Color(0.56, 0.35, 0.26), "floor_tint": Color(1.15, 0.85, 0.72),
		"torch_color": Color(1.0, 0.58, 0.12), "ash_color": Color(1.0, 0.55, 0.18, 0.65),
		"weather_color": Color(0.42, 0.095, 0.025), "weather_alpha": 0.14, "weather_speed": 0.052,
		"particle_texture": "crypt", "particle_settings": {"amount": 195, "lifetime": 4.7, "direction": Vector2(0.0, -1.0), "spread": 30.0, "gravity": Vector2(8, -38), "velocity_min": 28.0, "velocity_max": 84.0, "scale_min": 0.09, "scale_max": 0.22},
		"boss_name": "IGNIS REX, ASCHE-ÜBERLORD", "win_ach": "win_crypt",
	},
	"castle_battlements": {
		"id": "castle_battlements", "name": "Schloss-Zinnen",
		"desc": "Gewittersturm hoch über dem Abgrund. Maximale Gefahr!",
		"long_desc": "Regen peitscht über die Zinnen. Ein Blitz schlägt ein, und etwas auf dem Turm öffnet die Augen.",
		"weather_name": "Starkregen · Blitzschläge",
		"unlock_level": 12, "recommended_level": 12, "world_tone": "STORMFRONT",
		"ambient": Color(0.34, 0.38, 0.58), "floor_tint": Color(0.85, 0.92, 1.12),
		"torch_color": Color(0.45, 0.75, 1.0), "ash_color": Color(0.65, 0.82, 1.0, 0.55),
		"weather_color": Color(0.07, 0.16, 0.31), "weather_alpha": 0.12, "weather_speed": 0.072,
		"particle_texture": "battlements", "particle_settings": {"amount": 300, "lifetime": 2.2, "direction": Vector2(0.2, 1.0), "spread": 12.0, "gravity": Vector2(-18, 65), "velocity_min": 90.0, "velocity_max": 168.0, "scale_min": 0.42, "scale_max": 0.78, "rain": true, "lightning": true},
		"boss_name": "DRACULIS, ERZVAMPIR DER NACHT", "win_ach": "win_castle",
	},
}

const DIFFICULTIES := {
	"normal": {"name": "Normal", "hp_mult": 1.0, "dmg_mult": 1.0, "spawn_mult": 1.0, "gold_mult": 1.0},
	"hard": {"name": "Schwer (+50% Gold)", "hp_mult": 1.45, "dmg_mult": 1.3, "spawn_mult": 1.25, "gold_mult": 1.5},
	"nightmare": {"name": "Albtraum (+120% Gold)", "hp_mult": 2.1, "dmg_mult": 1.75, "spawn_mult": 1.5, "gold_mult": 2.2},
	"bloodmoon": {"name": "BLUTMOND (+250% Gold)", "hp_mult": 3.0, "dmg_mult": 2.3, "spawn_mult": 1.85, "gold_mult": 3.5},
}

const TAROT_CARDS := {
	"none": {"name": "Keine Tarot-Karte", "desc": "Klassischer Run ohne Sonder-Effekt."},
	"blood_chalice": {"name": "Kelch des Blutes", "desc": "+40% Blutschaden, aber -20% Max HP."},
	"twin_moons": {"name": "Zwillingsmond", "desc": "+1 Extra-Projektil auf alle Waffen, Gegner +20% schneller."},
	"glass_executioner": {"name": "Gläserner Henker", "desc": "+30% Crit-Chance & Overkill-Power, aber +50% erlittener Schaden."},
	"greedy_pact": {"name": "Pakt der Gier", "desc": "Doppeltes Gold & XP, aber 35% mehr Gegner!"},
}

const MODES := {
	"standard": {"name": "Standard (15 Min + Endboss)", "boss_time": 900.0},
	"quick": {"name": "Schnell-Run (5 Min + Endboss)", "boss_time": 300.0},
	"boss_rush": {"name": "Boss-Rush (Bosse alle 45s!)", "boss_time": 225.0},
	"arena": {"name": "Wellen-Arena (Kompakte Map)", "boss_time": 360.0},
	"endless": {"name": "Endlos-Modus (Bis zum Tod)", "boss_time": 999999.0},
}

static func get_biome(id: String) -> Dictionary:
	return BIOMES.get(id, BIOMES["cursed_graveyard"])

static func get_difficulty(id: String) -> Dictionary:
	return DIFFICULTIES.get(id, DIFFICULTIES["normal"])
