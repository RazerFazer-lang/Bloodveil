extends Node
## 60+ Achievements System with Concrete Unlocks (Characters, Skins, Gold) & Live Popups!

var catalog: Array[Dictionary] = []

func _ready() -> void:
	_build_catalog()
	GameEvents.enemy_killed.connect(_on_enemy_killed)
	GameEvents.damage_dealt.connect(_on_damage_dealt)
	GameEvents.combo_updated.connect(_on_combo_updated)
	GameEvents.elemental_reaction_triggered.connect(_on_reaction)
	GameEvents.teammate_revived.connect(_on_revive)
	GameEvents.boss_defeated.connect(_on_boss_defeated)

func _build_catalog() -> void:
	catalog = [
		# Combat & Mass
		_a("kills_10", "Erstes Blut", "Besiege 10 Gegner.", "Kampf", 50),
		_a("kills_100", "Blutbad", "Besiege 100 Gegner insgesamt.", "Kampf", 100),
		_a("kills_500", "Sensenmann", "Besiege 500 Gegner insgesamt.", "Kampf", 200, "char:necromancer"),
		_a("kills_2000", "Hordenbrecher", "Besiege 2.000 Gegner insgesamt.", "Kampf", 400),
		_a("kills_10000", "Herr der Untoten", "Besiege 10.000 Gegner insgesamt.", "Kampf", 1000, "skin:crimson_gold"),
		_a("blood_5k", "Blutopfer", "Verursache 5.000 Blutschaden.", "Kampf", 120),
		_a("blood_50k", "Blutsturm", "Verursache 50.000 Blutschaden.", "Kampf", 300, "char:blood_knight"),
		_a("blood_250k", "Vampirfürst", "Verursache 250.000 Blutschaden.", "Kampf", 800, "skin:abyssal_red"),
		_a("overkill_1", "Zerfetzt!", "Löse deine erste Overkill-Explosion aus.", "Kampf", 80),
		_a("elite_1", "Elitenjäger", "Besiege deinen ersten Elite-Gegner.", "Kampf", 100),
		_a("boss_1", "Königsmörder", "Besiege einen Boss.", "Kampf", 350, "char:plague_doctor"),
		# Combos & Reactions
		_a("combo_25", "Im Rausch", "Erreiche eine 25er Kombo (Rang B).", "Kombo", 80),
		_a("combo_75", "S-Rang Jäger", "Erreiche eine 75er Kombo (Rang S).", "Kombo", 200, "char:shadow_assassin"),
		_a("combo_150", "SS-Rang Legende", "Erreiche eine 150er Kombo (Rang SS).", "Kombo", 450, "skin:neon_blood"),
		_a("combo_300", "Unaufhaltsam", "Erreiche eine 300er Kombo.", "Kombo", 750),
		_a("bloodlust_1", "Blutrausch!", "Aktiviere den Bloodlust Overdrive.", "Kombo", 100),
		_a("react_blood_fire", "Blut-Pyromane", "Löse eine Blut+Feuer Explosion aus.", "Kombo", 120),
		_a("react_frost_bolt", "Zerschmettert!", "Löse eine Frost+Blitz Reaktion aus.", "Kombo", 120),
		_a("react_plague_fire", "Seuchenbrand", "Löse eine Gift+Feuer Detonation aus.", "Kombo", 120),
		# Builds & Evolutions
		_a("evo_1", "Erwachte Klinge", "Erreiche deine erste Waffen-Evolution!", "Build", 250, "char:storm_inquisitor"),
		_a("evo_3", "Arsenal der Nacht", "Entdecke 3 verschiedene Waffen-Evolutionen.", "Build", 400),
		_a("evo_6", "Meister der Schmiede", "Entdecke alle 6 Waffen-Evolutionen.", "Build", 1000, "skin:obsidian_crown"),
		_a("lvl_10", "Aufgestiegen", "Erreiche Level 10 in einem Run.", "Build", 80),
		_a("lvl_25", "Übermächtig", "Erreiche Level 25 in einem Run.", "Build", 220),
		# Co-op Specific
		_a("coop_revive_1", "Grabwächter", "Belebe einen Mitspieler am Grabstein wieder.", "Koop", 150),
		_a("coop_revive_5", "Retter in der Not", "Belebe 5x Mitspieler im Koop wieder.", "Koop", 350, "char:crimson_cleric"),
		_a("coop_combo_1", "Team-Synergie", "Löse eine Koop-Elementar-Kombo mit einem Freund aus!", "Koop", 200),
		_a("coop_combo_25", "Blutsbrüder", "Löse 25 Koop-Elementar-Kombos aus.", "Koop", 500),
		# Modes, Biomes & Secrets
		_a("win_forest", "Wurzelbrecher", "Besiege Eikthyrn im Smaragdwald.", "Welt", 250),
		_a("win_ford", "Unter Kirschblüten", "Gewinne in der Blütenfurt.", "Welt", 250),
		_a("win_vale", "Goldene Ernte", "Gewinne im Lavendeltal.", "Welt", 250),
		_a("win_graveyard", "Friedhofsruhe", "Gewinne einen Run im Verfluchten Friedhof.", "Welt", 300),
		_a("win_cathedral", "Säuberung", "Gewinne einen Run in der Blut-Kathedrale.", "Welt", 350),
		_a("win_crypt", "Asche zu Asche", "Gewinne einen Run in der Verbrannten Krypta.", "Welt", 400),
		_a("win_castle", "Herr des Schlosses", "Gewinne einen Run auf den Schloss-Zinnen.", "Welt", 500),
		_a("win_nightmare", "Albtraum-Überlebender", "Gewinne auf Schwierigkeit Albtraum oder Blutmond.", "Challenge", 800, "skin:bloodmoon_aura"),
		_a("mode_bossrush", "Boss-Schlächter", "Spiele den Boss-Rush-Modus.", "Welt", 150),
		_a("mode_endless", "Ewige Nacht", "Betritt den Endlos-Modus nach dem Endboss.", "Welt", 250),
		_a("secret_fast_death", "Kurzer Besuch", "Stirb innerhalb von 30 Sekunden.", "Geheim", 100, "", true),
		_a("secret_shrine", "Blutpakt", "Aktiviere einen Blut-Schrein auf der Map.", "Geheim", 120, "", true),
		_a("secret_torch_20", "Lichtlöscher", "Zerstöre 20 Fackeln oder Urnen.", "Geheim", 150, "", true),
	]
	# Add tiered milestone achievements to reach 60 total!
	for i in range(1, 23):
		var target := i * 250
		catalog.append(_a("tier_kill_%d" % i, "Blutjagd Rang %d" % i, "Sammle insgesamt %d Kills." % target, "Meilenstein", 60 + i * 15))

func _a(id: String, title: String, desc: String, cat: String, gold: int, unlock: String = "", secret: bool = false) -> Dictionary:
	return {"id": id, "title": title, "desc": desc, "category": cat, "gold": gold, "unlock": unlock, "secret": secret}

func is_unlocked(id: String) -> bool:
	return bool(SaveManager.data.achievements.get(id, false))

func unlock(id: String) -> void:
	if is_unlocked(id):
		return
	var entry: Dictionary = {}
	for a in catalog:
		if a.id == id:
			entry = a
			break
	if entry.is_empty():
		return
	SaveManager.data.achievements[id] = true
	SaveManager.add_gold(int(entry.gold), "Erfolg: " + str(entry.title))
	var unl: String = str(entry.unlock)
	if unl.begins_with("char:"):
		var cid := unl.substr(5)
		if not (cid in SaveManager.data.unlocked_characters):
			SaveManager.data.unlocked_characters.append(cid)
		var signature_weapon := str(CharacterData.get_char(cid).get("start_weapon", ""))
		if not signature_weapon.is_empty() and not SaveManager.data.unlocked_weapons.has(signature_weapon):
			SaveManager.data.unlocked_weapons.append(signature_weapon)
	elif unl.begins_with("skin:"):
		var sid := unl.substr(5)
		if not (sid in SaveManager.data.unlocked_skins):
			SaveManager.data.unlocked_skins.append(sid)
	SaveManager.save_current()
	AudioSynth.play_level_up()
	GameEvents.achievement_unlocked.emit(entry)

func get_unlocked_count() -> int:
	var count := 0
	for achievement in catalog:
		if is_unlocked(str(achievement.id)):
			count += 1
	return count

func _on_enemy_killed(_pos: Vector2, is_elite: bool, _is_boss: bool, overkill: float, _xp: int, _aid: int) -> void:
	SaveManager.data.stats.total_kills = int(SaveManager.data.stats.total_kills) + 1
	var tk: int = int(SaveManager.data.stats.total_kills)
	if tk >= 10: unlock("kills_10")
	if tk >= 100: unlock("kills_100")
	if tk >= 500: unlock("kills_500")
	if tk >= 2000: unlock("kills_2000")
	if tk >= 10000: unlock("kills_10000")
	if is_elite: unlock("elite_1")
	if overkill > 0.0: unlock("overkill_1")
	for i in range(1, 23):
		if tk >= i * 250:
			unlock("tier_kill_%d" % i)

func _on_damage_dealt(_pos: Vector2, amount: int, dtype: String, _crit: bool, _ok: bool, _aid: int) -> void:
	if dtype == "blood" or dtype == "bleed":
		SaveManager.data.stats.total_blood_damage = int(SaveManager.data.stats.total_blood_damage) + amount
		var bd := int(SaveManager.data.stats.total_blood_damage)
		if bd >= 5000: unlock("blood_5k")
		if bd >= 50000: unlock("blood_50k")
		if bd >= 250000: unlock("blood_250k")

func _on_combo_updated(c: int, _rank: String, _bl: float, active: bool) -> void:
	if c > int(SaveManager.data.stats.best_combo):
		SaveManager.data.stats.best_combo = c
	if c >= 25: unlock("combo_25")
	if c >= 75: unlock("combo_75")
	if c >= 150: unlock("combo_150")
	if c >= 300: unlock("combo_300")
	if active: unlock("bloodlust_1")

func _on_reaction(_pos: Vector2, rname: String, _col: Color, _rad: float, _dmg: float, is_coop: bool) -> void:
	if rname == "BLUTEXPLOSION": unlock("react_blood_fire")
	elif rname == "ZERSCHMETTERN": unlock("react_frost_bolt")
	elif rname == "SEUCHENBRAND": unlock("react_plague_fire")
	if is_coop:
		SaveManager.data.stats.total_coop_combos = int(SaveManager.data.stats.total_coop_combos) + 1
		unlock("coop_combo_1")
		if int(SaveManager.data.stats.total_coop_combos) >= 25:
			unlock("coop_combo_25")

func _on_revive(_pid: int, _rid: int) -> void:
	SaveManager.data.stats.total_revives = int(SaveManager.data.stats.total_revives) + 1
	unlock("coop_revive_1")
	if int(SaveManager.data.stats.total_revives) >= 5:
		unlock("coop_revive_5")

func _on_boss_defeated(_bname: String) -> void:
	unlock("boss_1")
