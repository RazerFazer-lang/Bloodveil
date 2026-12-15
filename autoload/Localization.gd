extends Node
## DE / EN Localization System (switchable live!)

var current_lang: String = "de"

const STRINGS := {
	"de": {
		"play_solo": "Sanktuarium betreten",
		"menu_eyebrow": "DER BLUTMOND STEHT HOCH",
		"menu_tagline": "Vier Jäger. Eine Kathedrale. Kein Entkommen.",
		"loading_sanctuary": "Das Sanktuarium erwacht...",
		"lan_sanctuary": "LAN-SANKTUARIUM",
		"loading_host": "Öffne die Kathedrale für bis zu vier Jäger...",
		"lan_host": "Koop hosten",
		"lan_join": "Spiel beitreten",
		"settings": "Optionen",
		"quit": "Beenden",
		"lang_btn": "Sprache: Deutsch",
		"hub_title": "Grauwacht · Festungsdorf",
		"hub_hint": "Lauf zu den Stationen & drücke [E]: Portal (Run starten) | Schmiede (Upgrades) | Krypta (Charaktere) | Kodex (Erfolge)",
		"start_run": "Run Starten!",
		"ready": "Bereit",
		"not_ready": "Nicht Bereit",
		"back": "Zurück",
		"level_up": "LEVEL %d – WÄHLE EIN UPGRADE",
		"reroll": "Neu würfeln (%d)",
		"ban": "Bannen (%d)",
		"select": "Auswählen",
		"victory": "SIEG ÜBER DEN BLUTMOND!",
		"defeat": "GEFALLEN IM BLUTNEBEL",
		"endless_continue": "Im Endlos-Modus weiterspielen!",
		"return_hub": "Zurück zur Kathedrale",
		"restart": "Neuer Run",
		"ach_unlocked": "ERFOLG FREIGESCHALTET!",
	},
	"en": {
		"play_solo": "Enter sanctuary",
		"menu_eyebrow": "THE BLOOD MOON IS HIGH",
		"menu_tagline": "Four hunters. One cathedral. No way out.",
		"loading_sanctuary": "The sanctuary stirs...",
		"lan_sanctuary": "LAN SANCTUARY",
		"loading_host": "Opening the cathedral to up to four hunters...",
		"lan_host": "Host co-op",
		"lan_join": "Join game",
		"settings": "Options",
		"quit": "Quit",
		"lang_btn": "Language: English",
		"hub_title": "Greywatch · Fortress Village",
		"hub_hint": "Walk to stations & press [E]: Portal (Start Run) | Forge (Upgrades) | Crypt (Characters) | Codex (Achievements)",
		"start_run": "Start Run!",
		"ready": "Ready",
		"not_ready": "Not Ready",
		"back": "Back",
		"level_up": "LEVEL %d – CHOOSE AN UPGRADE",
		"reroll": "Reroll (%d)",
		"ban": "Ban (%d)",
		"select": "Select",
		"victory": "VICTORY OVER THE BLOODMOON!",
		"defeat": "FALLEN IN THE BLOODVEIL",
		"endless_continue": "Continue in Endless Mode!",
		"return_hub": "Return to Cathedral",
		"restart": "New Run",
		"ach_unlocked": "ACHIEVEMENT UNLOCKED!",
	}
}

func tr_key(key: String) -> String:
	var table: Dictionary = STRINGS.get(current_lang, STRINGS["de"])
	return str(table.get(key, key))

func set_language(lang: String) -> void:
	if lang in STRINGS:
		current_lang = lang
		GameEvents.language_changed.emit(lang)
