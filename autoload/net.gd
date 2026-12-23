extends Node
## Co-op networking (ENet, host + join). Designed so a Steam transport (GodotSteam's
## SteamMultiplayerPeer) can replace ENet later without touching gameplay code:
## only _make_server_peer/_make_client_peer change.
##
## Authority model:
##   * Each player's character node is owned by its peer (client-authoritative movement).
##   * World state (resource nodes, farm tiles, buildings, time) is owned by the HOST (peer 1).
##     Clients ask: some_world_node.request_x.rpc_id(1, ...)
##     Host validates, mutates GameState.world, then broadcasts: apply_x.rpc(...)  (call_local)
##   * Joiners receive a full GameState.world snapshot, then GameState.world_loaded fires.

signal connected_ok          # we are in a session (host started, or client connected + registered)
signal connection_failed(reason: String)
signal session_ended(reason: String)
signal players_changed
signal peer_ready(peer_id: int)   # HOST ONLY: this peer has built its world scene and can receive spawns

const DEFAULT_PORT := 24680
const MAX_PLAYERS := 8
const PROTOCOL := 1

var players: Dictionary = {}     # peer_id -> {"name": String, "appearance": Dictionary}
var player_nodes: Dictionary = {}# peer_id -> Node3D (registered by the player scene)
var offline := false
var ready_peers: Dictionary = {} # host: peer_id -> true once their world scene exists

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(func(): _fail("Couldn't reach the host."))
	multiplayer.server_disconnected.connect(func(): end_session("The host closed the world."))

# ------------------------------------------------------------ transport (swap for Steam later)
func _make_server_peer(port: int) -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port, MAX_PLAYERS - 1)
	return p if err == OK else null

func _make_client_peer(address: String, port: int) -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(address, port)
	return p if err == OK else null

# ------------------------------------------------------------ public API
## Start a world on this machine. open_to_friends=false plays solo (no port opened).
func host(open_to_friends: bool = true, port: int = DEFAULT_PORT) -> bool:
	players.clear()
	ready_peers.clear()
	var peer: MultiplayerPeer
	if open_to_friends:
		peer = _make_server_peer(port)
		if peer == null:
			_fail("Port %d is busy. Close other copies of the game and try again." % port)
			return false
		offline = false
	else:
		peer = OfflineMultiplayerPeer.new()
		offline = true
	multiplayer.multiplayer_peer = peer
	players[1] = _my_public_profile()
	players_changed.emit()
	connected_ok.emit()
	return true

func join(address: String, port: int = DEFAULT_PORT) -> bool:
	players.clear()
	offline = false
	var peer := _make_client_peer(address.strip_edges(), port)
	if peer == null:
		_fail("That address doesn't look right.")
		return false
	multiplayer.multiplayer_peer = peer
	return true

func end_session(reason: String = "") -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	player_nodes.clear()
	ready_peers.clear()
	session_ended.emit(reason)

func is_host() -> bool:
	return multiplayer.multiplayer_peer == null or multiplayer.is_server()

func my_id() -> int:
	return multiplayer.get_unique_id() if multiplayer.multiplayer_peer else 1

func player_name(peer_id: int) -> String:
	return players.get(peer_id, {}).get("name", "Traveller")

func local_player() -> Node3D:
	return player_nodes.get(my_id(), null)

func register_player_node(peer_id: int, node: Node3D) -> void:
	player_nodes[peer_id] = node

func unregister_player_node(peer_id: int) -> void:
	player_nodes.erase(peer_id)

## Broadcast a chat line to everyone.
func send_chat(text: String) -> void:
	text = text.strip_edges().left(200)
	if text == "": return
	_chat.rpc(GameState.profile.name, text)

@rpc("any_peer", "call_local", "reliable")
func _chat(from_name: String, text: String) -> void:
	# SPEC v27: a peer can't speak as someone else - remote lines always show the SENDER's registered name
	var sender := multiplayer.get_remote_sender_id()
	if sender != 0 and sender != my_id():
		if not players.has(sender): return
		from_name = player_name(sender)
	Events.chat_message.emit(from_name, text.left(200))

## Host -> everyone: authoritative time.
func broadcast_time() -> void:
	if is_host() and not offline:
		_sync_time.rpc(GameState.day(), GameState.minute())

@rpc("authority", "call_remote", "unreliable_ordered")
func _sync_time(day: int, minute: int) -> void:
	GameState.set_time(day, minute)

## Called by WorldRoot once the world scene is built on this machine.
func notify_world_ready() -> void:
	if is_host():
		ready_peers[1] = true
		peer_ready.emit(1)
	else:
		_peer_world_ready.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func _peer_world_ready() -> void:
	if not is_host(): return
	var id := multiplayer.get_remote_sender_id()
	ready_peers[id] = true
	peer_ready.emit(id)

# ------------------------------------------------------------ internals
func _my_public_profile() -> Dictionary:
	return {"name": GameState.profile.get("name", "Traveller"), "appearance": GameState.profile.get("appearance", {})}

func _on_connected_to_server() -> void:
	_relax_timeout(1)
	var info := _my_public_profile()
	info["cid"] = Authority.my_token()   # private character token (SPEC v27 identity); the host strips it
	_register.rpc_id(1, PROTOCOL, info)

## A joiner's world build can block its main thread for a minute on slow PCs; don't drop it meanwhile.
func _relax_timeout(peer_id: int) -> void:
	var p := multiplayer.multiplayer_peer
	if p is ENetMultiplayerPeer:
		var pp: ENetPacketPeer = p.get_peer(peer_id)
		if pp: pp.set_timeout(0, 120000, 240000)

@rpc("any_peer", "call_remote", "reliable")
func _register(protocol: int, info: Dictionary) -> void:
	if not is_host(): return
	var id := multiplayer.get_remote_sender_id()
	if protocol != PROTOCOL:
		_kick.rpc_id(id, "Version mismatch: update your game.")
		return
	if players.has(id): return            # registers once per connection
	# SPEC v27: only name + appearance are kept (and broadcast); the character token is checked, never stored raw
	var token := String(info.get("cid", "")).left(128)
	var app = info.get("appearance", {})
	info = {"name": String(info.get("name", "Traveller")).strip_edges().left(20), "appearance": app if app is Dictionary else {}}
	if String(info.name) == "": info.name = "Traveller"
	# unique names in a session
	var name := String(info.name)
	for pid in players:
		if players[pid].name == name:
			name += " (%d)" % id
	# a name in this world belongs to the character that first used it (storage, plot, boxes, tokens...)
	if not Authority.bind_identity(name, token):
		Authority.flag(id, "identity", "name '%s' belongs to another character" % name)
		name = "%s (guest %d)" % [name.left(12), id]
		Authority.bind_identity(name, token)
	info.name = name
	players[id] = info
	_set_players.rpc(players)
	_receive_world.rpc_id(id, GameState.world_name, GameState.world)
	Events.toast.emit("%s joined the valley" % name, "info")

@rpc("authority", "call_remote", "reliable")
func _kick(reason: String) -> void:
	end_session(reason)
	_fail(reason)

@rpc("authority", "call_local", "reliable")
func _set_players(p: Dictionary) -> void:
	players = p
	players_changed.emit()

@rpc("authority", "call_remote", "reliable")
func _receive_world(name: String, w: Dictionary) -> void:
	GameState.world_name = name
	GameState.load_world_snapshot(w)
	connected_ok.emit()

func _on_peer_connected(id: int) -> void:
	_relax_timeout(id)  # then wait for _register

func _on_peer_disconnected(id: int) -> void:
	if players.has(id):
		var n: String = players[id].name
		players.erase(id)
		ready_peers.erase(id)
		if is_host():
			_set_players.rpc(players)
		Events.toast.emit("%s left" % n, "info")
	players_changed.emit()

func _fail(reason: String) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	connection_failed.emit(reason)
