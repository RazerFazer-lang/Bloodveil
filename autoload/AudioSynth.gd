extends Node
## Shared combat, UI, music, and biome ambience playback.

const SFX_FILES := {
	"scythe": "res://assets/audio/sourced/sword-swing.wav",
	"dagger": "res://assets/audio/sourced/dagger-stab.wav",
	"frost": "res://assets/audio/sourced/magic/ice.ogg",
	"bow": "res://assets/audio/sourced/shoot.ogg",
	"fire": "res://assets/audio/sourced/magic/fireball.ogg",
	"lightning": "res://assets/audio/sourced/magic/lightning.ogg",
	"plague": "res://assets/audio/sourced/magic/poison.ogg",
	"hit_flesh": "res://assets/audio/sourced/punch.wav",
	"hit_crit": "res://assets/audio/sourced/hammer-smash.wav",
	"blood_splat": "res://assets/audio/sourced/body-fall.wav",
	"blood_explosion": "res://assets/audio/sourced/hammer-smash.wav",
	"shatter": "res://assets/audio/sourced/magic/ice.ogg",
	"dash": "res://assets/audio/sourced/magic/teleport.ogg",
	"xp": "res://assets/audio/sourced/pickups/gem.ogg",
	"health": "res://assets/audio/sourced/pickups/health.ogg",
	"blood_crystal": "res://assets/audio/sourced/pickups/coin-bag.ogg",
	"level_up": "res://assets/audio/veil/ascend.wav",
	"treasure": "res://assets/audio/veil/treasure.wav",
	"relic": "res://assets/audio/veil/relic.wav",
	"chest_open": "res://assets/audio/sourced/pickups/chest-open.ogg",
	"chest_reward": "res://assets/audio/sourced/pickups/coin-bag.ogg",
	"announcer": "res://assets/audio/sourced/magic/summon.ogg",
	"ui_hover": [
		"res://assets/audio/sourced/rollover1.ogg",
		"res://assets/audio/sourced/rollover2.ogg",
	],
	"ui_click": [
		"res://assets/audio/sourced/click1.ogg",
		"res://assets/audio/sourced/click3.ogg",
	],
}

const MUSIC_FILES := {
	"hub": "res://assets/audio/music/music_hub.ogg",
	"wave_forest": "res://assets/audio/music/music_wave_forest.ogg",
	"wave_graveyard": "res://assets/audio/music/music_wave_graveyard.ogg",
	"wave_cathedral": "res://assets/audio/music/music_wave_cathedral.ogg",
	"wave_crypt": "res://assets/audio/music/music_wave_crypt.ogg",
	"wave_castle": "res://assets/audio/music/music_wave_castle.ogg",
	"boss_dark": "res://assets/audio/music/music_boss_dark.ogg",
	"boss_epic": "res://assets/audio/music/music_boss_epic.ogg",
}

const AMBIENCE_SCENES := {
	"hub": {
		"paths": ["res://assets/audio/sourced/ambience_dungeon.ogg", "res://assets/audio/sourced/ambience_campfire.ogg"],
		"weights": [0.12, 0.045],
	},
	"verdant_forest": {
		"paths": ["res://assets/audio/sourced/ambience_forest.ogg", "res://assets/audio/sourced/ambience_river.ogg"],
		"weights": [0.15, 0.075],
	},
	"cursed_graveyard": {
		"paths": ["res://assets/audio/sourced/ambience_night.ogg", "res://assets/audio/sourced/ambience_wind.ogg"],
		"weights": [0.2, 0.11],
	},
	"blood_cathedral": {
		"paths": ["res://assets/audio/sourced/ambience_dungeon.ogg", "res://assets/audio/sourced/ambience_rain.ogg"],
		"weights": [0.17, 0.065],
	},
	"scorched_crypt": {
		"paths": ["res://assets/audio/sourced/ambience_cave.ogg", "res://assets/audio/sourced/ambience_campfire.ogg"],
		"weights": [0.18, 0.075],
	},
	"castle_battlements": {
		"paths": ["res://assets/audio/sourced/ambience_wind.ogg", "res://assets/audio/sourced/ambience_rain.ogg"],
		"weights": [0.2, 0.085],
	},
}

const EXCLUSIVE_SFX := ["lightning", "announcer", "chest_open", "blood_explosion"]
const SFX_RATE_LIMIT_MS := {
	"treasure": 145, "relic": 145, "level_up": 300,
	"hit_flesh": 55,
	"hit_crit": 110,
	"blood_splat": 85,
	"blood_explosion": 240,
}

var _players: Array[AudioStreamPlayer] = []
var _idx := 0
var _milestone := AudioStreamPlayer.new()
var _xp_pitch_step := 0
var _xp_reset_timer := 0.0
var _sfx_cache: Dictionary = {}
var _music_streams: Dictionary = {}
var _ambience_streams: Dictionary = {}
var _music_players: Array[AudioStreamPlayer] = []
var _ambience_players: Array[AudioStreamPlayer] = []
var _music_active_idx := -1
var _ambience_active_start := -1
var _active_sfx_by_key: Dictionary = {}
var _last_sfx_msec: Dictionary = {}
var _music_tween: Tween
var _ambience_tween: Tween
var _music_mode: String = "none"
var _music_key: String = ""
var _music_biome: String = "cursed_graveyard"
var _ambience_mode: String = "none"

func _ready() -> void:
	_milestone.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_milestone)
	for i in range(18):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_players.append(player)

	for i in range(2):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_music_players.append(player)

	for i in range(4):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_ambience_players.append(player)

	for key in SFX_FILES.keys():
		var path_spec: Variant = SFX_FILES[key]
		if path_spec is Array:
			var variations: Array[AudioStream] = []
			for path in path_spec:
				var variation := _load_audio(str(path), false)
				if variation:
					variations.append(variation)
			_sfx_cache[key] = variations
		else:
			_sfx_cache[key] = _load_audio(str(path_spec), false)

	for id in WeaponData.get_all_weapons().keys() + ["dash"]:
		_sfx_cache["veil_" + id] = _load_audio("res://assets/audio/veil/%s.wav" % id, false)

	for key in MUSIC_FILES.keys():
		_music_streams[key] = _load_audio(str(MUSIC_FILES[key]), true)

	for scene_data in AMBIENCE_SCENES.values():
		for path in scene_data.paths:
			if not _ambience_streams.has(path):
				_ambience_streams[path] = _load_audio(str(path), true)

func _load_audio(res_path: String, looping: bool) -> AudioStream:
	var stream: AudioStream = null
	if ResourceLoader.exists(res_path):
		stream = load(res_path) as AudioStream
	if stream == null and res_path.ends_with(".wav"):
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			stream = AudioStreamWAV.load_from_file(abs_path)
	if not looping:
		return stream
	if stream is AudioStreamWAV:
		var wav := (stream as AudioStreamWAV).duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / 2
		return wav
	if stream is AudioStreamOggVorbis:
		var ogg := (stream as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		ogg.loop = true
		ogg.loop_offset = 0.0
		return ogg
	return stream

func _process(delta: float) -> void:
	if _xp_reset_timer > 0.0:
		_xp_reset_timer -= delta
		if _xp_reset_timer <= 0.0:
			_xp_pitch_step = 0

func set_music_biome(biome_id: String) -> void:
	_music_biome = biome_id if BiomeData.BIOMES.has(biome_id) else "cursed_graveyard"
	if _music_mode == "wave" or _music_mode == "boss" or _music_mode == "bloodlust":
		set_music_mode(_music_mode)

func _resolve_music_key(mode: String) -> String:
	match mode:
		"hub":
			return "hub"
		"wave":
			match _music_biome:
				"verdant_forest": return "wave_forest"
				"blood_cathedral": return "wave_cathedral"
				"scorched_crypt": return "wave_crypt"
				"castle_battlements": return "wave_castle"
				_: return "wave_graveyard"
		"boss":
			return "boss_epic" if _music_biome == "blood_cathedral" or _music_biome == "castle_battlements" else "boss_dark"
		"bloodlust":
			return "boss_epic"
		_:
			return ""

func set_music_mode(mode: String) -> void:
	var next_key := _resolve_music_key(mode)
	if mode == _music_mode and next_key == _music_key:
		return
	_music_mode = mode
	if next_key.is_empty() or not _music_streams.has(next_key) or _music_streams[next_key] == null:
		_music_key = ""
		if _music_tween and _music_tween.is_running():
			_music_tween.kill()
		for player in _music_players:
			player.stop()
		_music_active_idx = -1
		return
	if next_key == _music_key and _music_active_idx >= 0 and _music_players[_music_active_idx].playing:
		return
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()

	var old_idx := _music_active_idx
	var next_idx := 0 if old_idx != 0 else 1
	if old_idx < 0:
		next_idx = 0
	var next_player := _music_players[next_idx]
	next_player.stop()
	next_player.stream = _music_streams[next_key]
	next_player.volume_db = -80.0
	next_player.play()
	_music_key = next_key
	_music_active_idx = next_idx

	var fade := create_tween().set_parallel(true)
	fade.tween_property(next_player, "volume_db", _music_target_db(), 1.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old_idx >= 0:
		var old_player := _music_players[old_idx]
		fade.tween_property(old_player, "volume_db", -80.0, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		fade.chain().tween_callback(func(): old_player.stop())
	_music_tween = fade

func set_ambience_mode(mode: String) -> void:
	if mode in ["sakura_ford", "honey_vale"]:
		mode = "verdant_forest"
	if mode == _ambience_mode:
		return
	if mode == "none":
		_ambience_mode = mode
		if _ambience_tween and _ambience_tween.is_running():
			_ambience_tween.kill()
		for start in [0, 2]:
			_stop_ambience_group(start)
		_ambience_active_start = -1
		return
	if not AMBIENCE_SCENES.has(mode):
		return
	if _ambience_tween and _ambience_tween.is_running():
		_ambience_tween.kill()

	var old_start := _ambience_active_start
	var new_start := 0 if old_start != 0 else 2
	if old_start < 0:
		new_start = 0
	var stale_start := 2 if new_start == 0 else 0
	if stale_start != old_start:
		_stop_ambience_group(stale_start)

	var config: Dictionary = AMBIENCE_SCENES[mode]
	var paths: Array = config.paths
	var weights: Array = config.weights
	for layer in range(2):
		var player := _ambience_players[new_start + layer]
		player.stop()
		var stream: AudioStream = _ambience_streams.get(str(paths[layer]), null)
		if stream == null:
			continue
		player.stream = stream
		player.set_meta("ambience_weight", float(weights[layer]))
		player.volume_db = -80.0
		player.play()

	_ambience_mode = mode
	_ambience_active_start = new_start
	var fade := create_tween().set_parallel(true)
	for layer in range(2):
		var player := _ambience_players[new_start + layer]
		if player.stream:
			fade.tween_property(player, "volume_db", _ambience_target_db(float(player.get_meta("ambience_weight", 0.0))), 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old_start >= 0:
		for layer in range(2):
			var old_player := _ambience_players[old_start + layer]
			fade.tween_property(old_player, "volume_db", -80.0, 1.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		fade.chain().tween_callback(func(): _stop_ambience_group(old_start))
	_ambience_tween = fade

func _stop_ambience_group(start: int) -> void:
	if start < 0:
		return
	for layer in range(2):
		var player := _ambience_players[start + layer]
		player.stop()
		player.stream = null

func update_volumes() -> void:
	if _music_tween and _music_tween.is_running():
		_music_tween.kill()
	for i in range(_music_players.size()):
		if i == _music_active_idx:
			_music_players[i].volume_db = _music_target_db()
		else:
			_music_players[i].stop()
	if _ambience_tween and _ambience_tween.is_running():
		_ambience_tween.kill()
	for i in range(_ambience_players.size()):
		var group_start := 0 if i < 2 else 2
		if group_start == _ambience_active_start and _ambience_players[i].playing:
			_ambience_players[i].volume_db = _ambience_target_db(float(_ambience_players[i].get_meta("ambience_weight", 0.0)))
		else:
			_ambience_players[i].stop()

func _music_target_db() -> float:
	return _setting_db("music_volume", 0.75, 0.48)

func _ambience_target_db(weight: float) -> float:
	return _setting_db("ambience_volume", 0.62, weight)

func _setting_db(key: String, default_value: float, multiplier: float) -> float:
	var volume := default_value
	if SaveManager and not SaveManager.data.is_empty():
		volume = float(SaveManager.data.settings.get(key, default_value))
	var linear := clampf(volume * multiplier, 0.0, 1.0)
	return -80.0 if linear <= 0.0001 else linear_to_db(linear)

func play_drop(rarity: int) -> void:
	_play_key("relic" if rarity >= EquipmentData.Rarity.EPIC else "treasure", 0.94 + rarity * 0.035, -9.0)

func play_weapon(wid: String) -> void:
	var layer := "veil_" + wid
	if _sfx_cache.has(layer) and Time.get_ticks_msec() - int(_last_sfx_msec.get(layer, -100)) >= 95:
		_play_key(layer, randf_range(0.975, 1.025), -11.5)
	match wid:
		"crimson_scythe": _play_key("scythe", randf_range(0.92, 1.08), -7.5)
		"knight_sword": _play_key("scythe", randf_range(0.78, 0.9), -7.0)
		"blood_daggers": _play_key("dagger", randf_range(0.95, 1.18), -10.5)
		"frost_crossbow": _play_key("frost", randf_range(0.95, 1.15), -9.0)
		"moonbow": _play_key("bow", randf_range(0.94, 1.08), -9.0)
		"hellfire_nova": _play_key("fire", randf_range(0.9, 1.08), -5.0)
		"lightning_storm": _play_key("lightning", randf_range(0.92, 1.15), -6.5)
		"plague_flask": _play_key("plague", randf_range(0.92, 1.12), -8.5)
		"seraphic_bell", "bone_minions", "soul_orbitals": pass
		_: _play_key("dagger", randf_range(0.9, 1.1), -10.0)

func play_hit(is_crit: bool = false) -> void:
	if is_crit:
		_play_key("hit_crit", randf_range(0.97, 1.03), -8.0)
	else:
		_play_key("hit_flesh", randf_range(0.98, 1.025), -12.0)

func play_blood_splat() -> void:
	_play_key("blood_splat", randf_range(0.97, 1.03), -12.0)

func play_blood_explosion() -> void:
	_play_key("blood_explosion", randf_range(0.88, 1.06), -4.5)

func play_shatter_combo() -> void:
	_play_key("shatter", randf_range(0.92, 1.1), -4.5)

func play_dash() -> void:
	_play_key("veil_dash", 1.0, -11.0)
	_play_key("dash", randf_range(0.94, 1.12), -10.0)

func play_xp() -> void:
	play_pickup("xp")

func play_pickup(kind: String) -> void:
	match kind:
		"health":
			_play_key("health", randf_range(0.96, 1.04), -7.0)
		"blood_crystal":
			_play_key("blood_crystal", randf_range(0.94, 1.06), -7.5)
		"equipment":
			_play_key("chest_reward", randf_range(0.94, 1.06), -7.0)
		_:
			var pitch := 1.0 + minf(_xp_pitch_step, 10) * 0.035
			_xp_pitch_step += 1
			_xp_reset_timer = 0.65
			_play_key("xp", pitch, -10.0)

func play_level_up() -> void:
	_play_key("level_up", 1.0, -7.0)

func play_chest_jingle() -> void:
	_play_key("chest_open", 1.0, -6.0)
	get_tree().create_timer(0.75).timeout.connect(func(): _play_key("chest_reward", 1.0, -8.0))

func play_announcer_stinger() -> void:
	if SaveManager and not SaveManager.data.is_empty() and not bool(SaveManager.data.settings.get("announcer_enabled", true)):
		return
	_play_key("announcer", randf_range(0.9, 0.98), -5.5)

func play_ui_hover() -> void:
	_play_key("ui_hover", randf_range(0.96, 1.06), -13.0)

func play_ui_click() -> void:
	_play_key("ui_click", randf_range(0.95, 1.05), -8.0)

func _play_key(key: String, pitch: float, vol_db: float) -> void:
	var now_msec := Time.get_ticks_msec()
	var rate_limit := int(SFX_RATE_LIMIT_MS.get(key, 0))
	if rate_limit > 0 and now_msec - int(_last_sfx_msec.get(key, -rate_limit)) < rate_limit:
		return
	_last_sfx_msec[key] = now_msec
	var entry: Variant = _sfx_cache.get(key, null)
	var stream: AudioStream = null
	if entry is Array:
		var choices: Array = entry
		if not choices.is_empty():
			stream = choices[randi() % choices.size()] as AudioStream
	else:
		stream = entry as AudioStream
	if stream == null:
		return
	if key in EXCLUSIVE_SFX:
		var previous: AudioStreamPlayer = _active_sfx_by_key.get(key, null)
		if previous and previous.playing:
			previous.stop()
	var sfx_volume := 0.85
	if SaveManager and not SaveManager.data.is_empty():
		sfx_volume = float(SaveManager.data.settings.get("sfx_volume", 0.85))
	var player := _milestone if key == "level_up" else _players[_idx]
	if player != _milestone:
		_idx = (_idx + 1) % _players.size()
	for old_key in _active_sfx_by_key.keys():
		if _active_sfx_by_key[old_key] == player:
			_active_sfx_by_key.erase(old_key)
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = vol_db + (-80.0 if sfx_volume <= 0.0001 else linear_to_db(sfx_volume))
	player.play()
	if key in EXCLUSIVE_SFX:
		_active_sfx_by_key[key] = player
