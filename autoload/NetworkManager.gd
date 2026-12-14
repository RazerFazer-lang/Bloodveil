extends Node
## 4-Player Host-Authoritative LAN Co-op Manager (ENetMultiplayerPeer + UDP Auto-Discovery!)

const GAME_PORT := 7777
const DISCOVERY_PORT := 4242
const MAX_PLAYERS := 4

signal lobby_updated()
signal lan_servers_updated(servers: Dictionary)
signal connection_failed_msg(msg: String)
signal run_starting(config: Dictionary)

var is_multiplayer_active: bool = false
var players: Dictionary = {} # peer_id -> {name, character, skin, ready, meta_bonus}
var discovered_servers: Dictionary = {} # ip -> {host_name, player_count, last_seen}

var run_config: Dictionary = {
	"biome": "verdant_forest",
	"mode": "standard", # standard, endless, boss_rush, arena
	"difficulty": "normal", # normal, hard, nightmare, bloodmoon
	"tarot": "none",
	"curses": [],
	"seed_val": 0,
}

var _udp_broadcaster: PacketPeerUDP
var _udp_listener: PacketPeerUDP
var _broadcast_timer: float = 0.0
var _is_listening: bool = false

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func _process(delta: float) -> void:
	# Host UDP LAN Broadcast
	if is_multiplayer_active and multiplayer.is_server() and _udp_broadcaster:
		_broadcast_timer -= delta
		if _broadcast_timer <= 0.0:
			_broadcast_timer = 1.0
			var payload := JSON.stringify({
				"game": "BLOODVEIL",
				"host_name": SaveManager.data.player_name,
				"players": players.size(),
				"max_players": MAX_PLAYERS,
				"port": GAME_PORT,
			})
			_udp_broadcaster.put_packet(payload.to_utf8_buffer())

	# Client UDP LAN Listener
	if _is_listening and _udp_listener:
		while _udp_listener.get_available_packet_count() > 0:
			var pkt := _udp_listener.get_packet().get_string_from_utf8()
			var ip := _udp_listener.get_packet_ip()
			var parsed: Variant = JSON.parse_string(pkt)
			if parsed is Dictionary and str(parsed.get("game", "")) == "BLOODVEIL":
				discovered_servers[ip] = {
					"ip": ip,
					"host_name": str(parsed.get("host_name", "Host")),
					"players": int(parsed.get("players", 1)),
					"max_players": int(parsed.get("max_players", MAX_PLAYERS)),
					"last_seen": Time.get_ticks_msec(),
				}
				lan_servers_updated.emit(discovered_servers)
		# Prune stale LAN hosts (>4s old)
		var now := Time.get_ticks_msec()
		var changed := false
		for ip in discovered_servers.keys():
			if now - int(discovered_servers[ip].last_seen) > 4000:
				discovered_servers.erase(ip)
				changed = true
		if changed:
			lan_servers_updated.emit(discovered_servers)

func start_solo() -> void:
	disconnect_network()
	is_multiplayer_active = false
	players.clear()
	players[1] = _build_local_player_info()
	lobby_updated.emit()

func host_lan() -> Error:
	disconnect_network()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(GAME_PORT, MAX_PLAYERS)
	if err != OK:
		connection_failed_msg.emit("Port %d bereits belegt (Fehler %d)" % [GAME_PORT, err])
		return err
	multiplayer.multiplayer_peer = peer
	is_multiplayer_active = true
	players.clear()
	players[1] = _build_local_player_info()

	# Start UDP LAN Broadcast
	_udp_broadcaster = PacketPeerUDP.new()
	_udp_broadcaster.set_broadcast_enabled(true)
	_udp_broadcaster.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	lobby_updated.emit()
	return OK

func join_lan(ip: String) -> Error:
	disconnect_network()
	stop_lan_discovery()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), GAME_PORT)
	if err != OK:
		connection_failed_msg.emit("Verbindung zu %s fehlgeschlagen!" % ip)
		return err
	multiplayer.multiplayer_peer = peer
	is_multiplayer_active = true
	return OK

func start_lan_discovery() -> void:
	stop_lan_discovery()
	discovered_servers.clear()
	_udp_listener = PacketPeerUDP.new()
	var err := _udp_listener.bind(DISCOVERY_PORT)
	if err == OK:
		_is_listening = true

func stop_lan_discovery() -> void:
	_is_listening = false
	if _udp_listener:
		_udp_listener.close()
		_udp_listener = null

func disconnect_network() -> void:
	stop_lan_discovery()
	if _udp_broadcaster:
		_udp_broadcaster.close()
		_udp_broadcaster = null
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	is_multiplayer_active = false
	players.clear()

func is_host() -> bool:
	return (not is_multiplayer_active) or multiplayer.is_server()

func get_local_id() -> int:
	return multiplayer.get_unique_id() if is_multiplayer_active else 1

func _build_local_player_info() -> Dictionary:
	return {
		"name": str(SaveManager.data.player_name),
		"character": str(SaveManager.data.selected_character),
		"skin": str(SaveManager.data.selected_skin),
		"equipment": SaveManager.get_equipped_items(str(SaveManager.data.selected_character)),
		"ready": false,
	}

func update_local_profile() -> void:
	var info := _build_local_player_info()
	if not is_multiplayer_active:
		players[1] = info
		lobby_updated.emit()
	else:
		_rpc_register_player.rpc(info)

func launch_run(cfg: Dictionary) -> void:
	run_config = cfg.duplicate(true)
	if int(run_config.get("seed_val", 0)) == 0:
		run_config.seed_val = randi_range(1000, 999999)
	if not is_multiplayer_active:
		run_starting.emit(run_config)
		var b_name: String = str(BiomeData.get_biome(str(run_config.biome)).name)
		SceneLoader.load_scene("res://scenes/game/Main.tscn", b_name.to_upper(), "Entfessele den Blutmond...")
	elif multiplayer.is_server():
		_rpc_start_run.rpc(run_config)

func return_all_to_hub() -> void:
	if not is_multiplayer_active:
		get_tree().paused = false
		SceneLoader.load_scene("res://scenes/hub/HubCathedral.tscn", "BLUT-KATHEDRALE", "Kehre ins Sanktuarium zurück...")
	elif multiplayer.is_server():
		_rpc_return_hub.rpc()

@rpc("any_peer", "call_local", "reliable")
func _rpc_register_player(info: Dictionary) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = 1
	players[sender] = info
	if multiplayer.is_server():
		_rpc_sync_lobby.rpc(players, run_config)

@rpc("authority", "call_local", "reliable")
func _rpc_sync_lobby(all_players: Dictionary, cfg: Dictionary) -> void:
	players = all_players
	run_config = cfg
	lobby_updated.emit()

@rpc("authority", "call_local", "reliable")
func _rpc_start_run(cfg: Dictionary) -> void:
	run_config = cfg
	get_tree().paused = false
	run_starting.emit(run_config)
	var b_name: String = str(BiomeData.get_biome(str(run_config.biome)).name)
	SceneLoader.load_scene("res://scenes/game/Main.tscn", b_name.to_upper(), "LAN-Koop Run wird geladen...")

@rpc("authority", "call_local", "reliable")
func _rpc_return_hub() -> void:
	get_tree().paused = false
	SceneLoader.load_scene("res://scenes/hub/HubCathedral.tscn", "BLUT-KATHEDRALE", "Kehre ins Sanktuarium zurück...")

func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_rpc_sync_lobby.rpc_id(id, players, run_config)

func _on_peer_disconnected(id: int) -> void:
	players.erase(id)
	lobby_updated.emit()

func _on_connected_to_server() -> void:
	_rpc_register_player.rpc(_build_local_player_info())
	SceneLoader.load_scene("res://scenes/hub/HubCathedral.tscn", "BLUT-KATHEDRALE", "Verbinde zur LAN-Lobby...")

func _on_connection_failed() -> void:
	disconnect_network()
	connection_failed_msg.emit("Konnte nicht verbinden!")

func _on_server_disconnected() -> void:
	disconnect_network()
	get_tree().paused = false
	SceneLoader.load_scene("res://scenes/ui/MainMenu.tscn", "BLOODVEIL", "Verbindung zum Host getrennt...")
