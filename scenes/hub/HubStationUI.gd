class_name HubStationUI
extends RefCounted
## Modal contents for the village stations added in Phase 2: smithy upgrades,
## storehouse, merchant, tavern, quest board, hall of fame and building upgrades.
## The hub passes its modal container and a callback that reopens a station.

var content: VBoxContainer
var reopen: Callable      # reopen.call(station_id)

func _init(container: VBoxContainer, reopen_station: Callable) -> void:
	content = container
	reopen = reopen_station

func _hero_id() -> String:
	return str(SaveManager.data.get("selected_character", CharacterData.DEFAULT_HERO))

# ----------------------------------------------------------------- helpers --

func _label(parent: Control, text: String, size: int = 13, color: Color = GothicTheme.COL_TEXT_MUTED) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l

func _heading(parent: Control, text: String) -> Label:
	return _label(parent, text, 14, GothicTheme.COL_GOLD)

func _card(parent: Control) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_IRON, Color(0.035, 0.03, 0.05, 0.92), 1, 10))
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	return row

func _icon(parent: Control, item: Dictionary, size: int = 48) -> void:
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(size, size)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = SpriteFactory.get_loot_icon(str(item.get("icon", "loot_charm")))
	parent.add_child(icon)

func _item_text(parent: Control, item: Dictionary, extra: String = "") -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var rarity := int(item.get("rarity", 0))
	_label(box, "%s  ·  %s" % [str(EquipmentData.RARITY_NAMES.get(rarity, "")).to_upper(), str(EquipmentData.SLOT_NAMES.get(str(item.get("slot", "")), "Relikt")).to_upper()], 9)
	_label(box, str(item.get("name", "Gegenstand")), 13, EquipmentData.get_rarity_color(rarity))
	_label(box, str(item.get("bonus_text", "")) + ("" if extra.is_empty() else "   ·   " + extra), 11)

func _button(parent: Control, text: String, enabled: bool, action: Callable, primary: bool = false) -> Button:
	var b := GothicTheme.make_gothic_button(text, primary, 34)
	b.disabled = not enabled
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _columns() -> Array[VBoxContainer]:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	content.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	row.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	row.add_child(right)
	return [left, right]

## NPC greeting at the top of every station (Q32).
func npc_header(building_id: String) -> void:
	var def: Dictionary = HubData.BUILDINGS.get(building_id, {})
	var row := _card(content)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(box)
	_label(box, str(def.get("npc", "")), 12, GothicTheme.COL_GOLD)
	_label(box, "„%s“" % HubData.npc_line(building_id), 14, Color(0.92, 0.88, 0.8))

## Building upgrade footer (Q40).
func building_panel(building_id: String) -> void:
	var def: Dictionary = HubData.BUILDINGS[building_id]
	var level := HubData.building_level(building_id)
	var row := _card(content)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(box)
	_label(box, "%s  ·  STUFE %d / %d" % [str(def.name).to_upper(), level, HubData.MAX_BUILDING_LEVEL], 12, GothicTheme.COL_GOLD)
	_label(box, "Jetzt: " + str(def.levels[level - 1]), 12, Color(0.85, 0.85, 0.85))
	var cost := HubData.upgrade_cost(building_id)
	if cost < 0:
		_label(box, "Voll ausgebaut.", 11)
		return
	_label(box, "Nächste Stufe: " + str(def.levels[level]), 11)
	_button(row, "Ausbauen  ·  ✦ %d" % cost, int(SaveManager.data.gold) >= cost, func():
		if SaveManager.upgrade_building(building_id):
			AudioSynth.play_level_up()
		reopen.call(building_id)
	, true)

# ------------------------------------------------------------------ smithy --

func fill_smithy(open_weapon_forge: Callable) -> void:
	npc_header("smithy")
	var top := HBoxContainer.new()
	content.add_child(top)
	_label(top, "Verbessere Ausrüstung bis +%d. Jede Stufe erhöht alle Boni um %d %%." % [HubData.smith_max_upgrade(), roundi(HubData.SMITH_BONUS_PER_LEVEL * 100)], 12).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(top, "Waffen schmieden", true, open_weapon_forge)
	var hero_id := _hero_id()
	var inventory := SaveManager.get_hero_inventory(hero_id)
	var cols := _columns()
	_heading(cols[0], "AUSGERÜSTET")
	var any := false
	for slot in inventory.equipped.keys():
		any = true
		_upgrade_row(cols[0], inventory.equipped[slot], "equipped", str(slot))
	if not any:
		_label(cols[0], "Nichts ausgerüstet.")
	_heading(cols[1], "RUCKSACK")
	if inventory.items.is_empty():
		_label(cols[1], "Rucksack ist leer.")
	for i in range(inventory.items.size()):
		_upgrade_row(cols[1], inventory.items[i], "items", i)
	building_panel("smithy")

func _upgrade_row(parent: Control, item: Dictionary, where: String, key: Variant) -> void:
	var row := _card(parent)
	_icon(row, item)
	var level := int(item.get("upgrade_level", 0))
	_item_text(row, item, "Stufe +%d" % level)
	if level >= HubData.smith_max_upgrade():
		_label(row, "Maximum", 11, GothicTheme.COL_GOLD)
		return
	var cost := HubData.smith_upgrade_cost(item)
	var text := "+%d  ·  ✦ %d" % [level + 1, int(cost.gold)]
	if int(cost.shards) > 0:
		text += "  ◈ %d" % int(cost.shards)
	var affordable := int(SaveManager.data.gold) >= int(cost.gold) and int(SaveManager.data.get("blood_shards", 0)) >= int(cost.shards)
	_button(row, text, affordable, func():
		if SaveManager.smith_upgrade_item(_hero_id(), where, key):
			AudioSynth.play_weapon("crimson_scythe")
			NetworkManager.update_local_profile()
		reopen.call("smithy")
	)

# -------------------------------------------------------------- storehouse --

func fill_storehouse() -> void:
	npc_header("storehouse")
	var hero_id := _hero_id()
	var inventory := SaveManager.get_hero_inventory(hero_id)
	var hero_name := str(CharacterData.get_char(hero_id).get("name", hero_id))
	var stash: Array = SaveManager.data.stash
	var capacity := HubData.stash_capacity()
	_label(content, "Das Lager teilen sich alle Jäger. Lege Gegenstände ab und hole sie mit einem anderen Helden wieder heraus.", 12)
	var cols := _columns()
	_heading(cols[0], "RUCKSACK  ·  %s" % hero_name.to_upper())
	if inventory.items.is_empty():
		_label(cols[0], "Rucksack ist leer.")
	for i in range(inventory.items.size()):
		var row := _card(cols[0])
		_icon(row, inventory.items[i])
		_item_text(row, inventory.items[i])
		var idx := i
		_button(row, "Einlagern →", stash.size() < capacity, func():
			SaveManager.stash_put(_hero_id(), idx)
			reopen.call("storehouse")
		)
	_heading(cols[1], "LAGER  ·  %d / %d PLÄTZE" % [stash.size(), capacity])
	if stash.is_empty():
		_label(cols[1], "Das Lager ist leer.")
	for i in range(stash.size()):
		var row := _card(cols[1])
		_icon(row, stash[i])
		_item_text(row, stash[i])
		var idx := i
		_button(row, "← Nehmen", true, func():
			SaveManager.stash_take(idx, _hero_id())
			reopen.call("storehouse")
		)
	building_panel("storehouse")

# ---------------------------------------------------------------- merchant --

func fill_merchant() -> void:
	npc_header("merchant")
	var top := HBoxContainer.new()
	content.add_child(top)
	_label(top, "Neue Ware nach jeder Expedition. Gekauftes landet im Rucksack deines aktuellen Helden.", 12).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(top, "Neue Ware  ·  ✦ %d" % HubData.MERCHANT_REFRESH_COST, int(SaveManager.data.gold) >= HubData.MERCHANT_REFRESH_COST, func():
		SaveManager.refresh_merchant()
		reopen.call("merchant")
	)
	var cols := _columns()
	_heading(cols[0], "ANGEBOT")
	var sold: Array = SaveManager.data.merchant.get("sold", [])
	for offer in HubData.merchant_stock():
		var row := _card(cols[0])
		_icon(row, offer)
		_item_text(row, offer)
		var is_sold := sold.has(str(offer.offer_key))
		var price := int(offer.price)
		var o: Dictionary = offer
		_button(row, "Verkauft" if is_sold else "✦ %d" % price, not is_sold and int(SaveManager.data.gold) >= price, func():
			if SaveManager.buy_merchant_offer(o, _hero_id()):
				AudioSynth.play_chest_jingle()
			reopen.call("merchant")
		, not is_sold)
	_heading(cols[1], "VERKAUFEN  ·  RUCKSACK")
	var inventory := SaveManager.get_hero_inventory(_hero_id())
	if inventory.items.is_empty():
		_label(cols[1], "Nichts zu verkaufen. Ausgerüstete Gegenstände musst du erst ablegen.")
	for i in range(inventory.items.size()):
		var row := _card(cols[1])
		_icon(row, inventory.items[i])
		_item_text(row, inventory.items[i])
		var idx := i
		_button(row, "Verkaufen  ·  ✦ %d" % HubData.sell_price(inventory.items[i]), true, func():
			SaveManager.sell_hero_item(_hero_id(), idx)
			reopen.call("merchant")
		)
	building_panel("merchant")

# ------------------------------------------------------------ quest board --

func fill_board(open_portal: Callable) -> void:
	SaveManager.refill_quests()
	var top := HBoxContainer.new()
	content.add_child(top)
	_label(top, "Aufträge zählen ab dem Annehmen. Belohnungen holst du hier oder am Stammtisch ab.", 12).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(top, "Welt wählen", true, open_portal, true)
	_quest_list(content, "board")
	_boss_news(content)

func _quest_list(parent: Control, station: String) -> void:
	_heading(parent, "AUFTRÄGE  ·  %d PLÄTZE" % HubData.quest_slots())
	var mult: float = HubData.QUEST_REWARD_MULT[HubData.building_level("tavern") - 1]
	for i in range(SaveManager.data.quests.size()):
		var quest: Dictionary = SaveManager.data.quests[i]
		var def: Dictionary = HubData.QUESTS.get(str(quest.get("id", "")), {})
		if def.is_empty():
			continue
		var row := _card(parent)
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(box)
		_label(box, str(def.title), 14, Color(0.95, 0.9, 0.8))
		_label(box, str(def.desc), 12)
		var progress := HubData.quest_progress(quest)
		var bar := ProgressBar.new()
		bar.max_value = float(def.goal)
		bar.value = float(progress)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		box.add_child(bar)
		var reward := "✦ %d" % int(round(int(def.gold) * mult))
		if int(def.shards) > 0:
			reward += "   ◈ %d" % int(def.shards)
		reward += "   %d EP" % int(def.xp)
		_label(box, "%d / %d   ·   Belohnung: %s" % [progress, int(def.goal), reward], 11, GothicTheme.COL_GOLD)
		var idx := i
		var done := progress >= int(def.goal)
		_button(row, "Abholen", done, func():
			SaveManager.claim_quest(idx)
			reopen.call(station)
		, done)
		_button(row, "Ablehnen", true, func():
			SaveManager.abandon_quest(idx)
			reopen.call(station)
		)

## Boss announcements (Q47).
func _boss_news(parent: Control) -> void:
	_heading(parent, "GERÜCHTE AUS DEN WELTEN")
	for biome_id in SaveManager.data.unlocked_biomes:
		var biome: Dictionary = BiomeData.BIOMES.get(str(biome_id), {})
		if biome.is_empty():
			continue
		_label(parent, "%s  ·  %s erwartet Herausforderer." % [str(biome.get("name", biome_id)), str(biome.get("boss_name", "Ein Boss"))], 12, Color(0.92, 0.72, 0.72))

# ------------------------------------------------------------------ tavern --

func fill_tavern(day_phase: String) -> void:
	npc_header("tavern")
	SaveManager.refill_quests()
	var cols := _columns()
	_heading(cols[0], "AM STAMMTISCH")
	if NetworkManager.is_multiplayer_active:
		for pid in NetworkManager.players.keys():
			var info: Dictionary = NetworkManager.players[pid]
			var hero := CharacterData.get_char(str(info.get("character", CharacterData.DEFAULT_HERO)))
			_label(cols[0], "%s  ·  %s" % [str(info.get("name", "Jäger")), str(hero.get("name", ""))], 13, Color(0.55, 0.9, 1.0))
	else:
		_label(cols[0], "Du sitzt allein. Lade Freunde über das Hauptmenü in deine LAN-Runde ein.", 12)
	_label(cols[0], "Tageszeit im Dorf: " + day_phase, 12)
	var stats: Dictionary = SaveManager.data.stats
	_label(cols[0], "Der Wirt erzählt von deinen Taten: %d Expeditionen, %d Siege, %d besiegte Gegner." % [int(stats.total_runs), int(stats.total_wins), int(stats.total_kills)], 12, Color(0.9, 0.85, 0.75))
	_boss_news(cols[0])
	_quest_list(cols[1], "tavern")
	building_panel("tavern")

# ------------------------------------------------------------- trophy hall --

func fill_trophy_hall(open_codex: Callable) -> void:
	npc_header("trophy_hall")
	var top := HBoxContainer.new()
	content.add_child(top)
	_label(top, "Erfolge: %d freigeschaltet" % AchievementManager.get_unlocked_count(), 13, GothicTheme.COL_GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(top, "Chronik öffnen", true, open_codex, true)
	var stats: Dictionary = SaveManager.data.stats
	var records := [
		["Expeditionen", int(stats.get("total_runs", 0))],
		["Siege", int(stats.get("total_wins", 0))],
		["Besiegte Gegner", int(stats.get("total_kills", 0))],
		["Beste Kombo", int(stats.get("best_combo", 0))],
		["Längstes Überleben", "%d:%02d" % [int(float(stats.get("best_time", 0.0))) / 60, int(float(stats.get("best_time", 0.0))) % 60]],
		["Blutschaden gesamt", int(stats.get("total_blood_damage", 0))],
		["Wiederbelebungen", int(stats.get("total_revives", 0))],
		["Entdeckte Evolutionen", SaveManager.data.discovered_evolutions.size()],
		["Profilstufe", SaveManager.get_profile_level()],
	]
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	content.add_child(grid)
	for record in records:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(360, 70)
		panel.add_theme_stylebox_override("panel", GothicTheme.make_panel_style(GothicTheme.COL_GOLD, Color(0.06, 0.04, 0.03, 0.92), 1, 10))
		grid.add_child(panel)
		var box := VBoxContainer.new()
		panel.add_child(box)
		_label(box, str(record[0]).to_upper(), 10)
		_label(box, str(record[1]), 22, Color(1.0, 0.86, 0.5))
	building_panel("trophy_hall")
