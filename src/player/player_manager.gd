extends Node3D
## Players (child of WorldRoot). Spawns one Player per peer through a MultiplayerSpawner.
##  - host: on Net.peer_ready(id) (incl. itself) spawns that peer's Player and makes every existing
##    player visible to the new peer (late joiners get everyone; everyone gets the newcomer)
##  - player synchronizers use a visibility filter driven by the host's list of world-ready peers,
##    so nothing is replicated to a peer before its world scene (and our spawner) exists
##  - despawns on disconnect; emits Events.player_spawned / local_player_spawned / player_despawned

const PLAYER_SCRIPT := preload("res://src/player/player.gd")

var spawner: MultiplayerSpawner
## peer ids whose world scene is ready (kept in sync on every peer by the host)
var ready_peers: Dictionary = {}

func _ready() -> void:
	name = "Players"
	spawner = MultiplayerSpawner.new()
	spawner.name = "Spawner"
	add_child(spawner)
	spawner.spawn_path = NodePath("..")
	spawner.spawn_function = _spawn_player
	Net.peer_ready.connect(_on_peer_ready)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	Net.players_changed.connect(_on_players_changed)
	# instanced home plots (SPEC v12): players only sync with, and see, peers in the same instance
	var home := _home()
	if home and home.has_signal("where_changed"):
		home.connect("where_changed", _on_where_changed)
	Events.player_spawned.connect(func(_id, _p): _apply_instances.call_deferred())

func _on_peer_ready(id: int) -> void:
	if not Net.is_host(): return
	ready_peers[id] = true
	_broadcast_ready()
	if get_node_or_null(str(id)) == null:
		spawner.spawn({
			"peer_id": id,
			"name": Net.player_name(id) if Net.players.has(id) else (GameState.profile.get("name", "Traveller") if id == 1 else "Traveller"),
			"appearance": Net.players.get(id, {}).get("appearance", GameState.profile.get("appearance", {}) if id == 1 else {}),
			"position": _spawn_point(id),
		})
	# refresh visibility so the newcomer receives every existing player (and vice versa)
	_refresh_visibility()

func _broadcast_ready() -> void:
	if Net.offline: return
	# only peers whose world exists have this node; an rpc to the others would error
	for id in ready_peers:
		if id != multiplayer.get_unique_id():
			_set_ready_peers.rpc_id(id, ready_peers.keys())

@rpc("authority", "call_remote", "reliable")
func _set_ready_peers(ids: Array) -> void:
	ready_peers.clear()
	for i in ids: ready_peers[int(i)] = true
	_refresh_visibility()

func _refresh_visibility() -> void:
	for p in get_children():
		if p is Player:
			for n in ["Sync", "SpawnVis"]:
				var sync := p.get_node_or_null(n) as MultiplayerSynchronizer
				if sync: sync.update_visibility()

# ---------------------------------------------------------------- instances (SPEC v12)
const PARKED := Vector3(0, -500, 0)     # where the stand-in of a player in another instance waits on a client

func _home() -> Node:
	return get_node_or_null("../Home")

func _same_instance(a: int, b: int) -> bool:
	var home := _home()
	return home == null or not home.has_method("same_instance") or bool(home.same_instance(a, b))

func _on_where_changed() -> void:
	_refresh_visibility()
	_apply_instances()

## Hide every player who is not in the local player's instance. On clients their stand-in is parked far below the
## world (no fresh positions arrive for it); the host keeps real positions because it validates everyone's requests.
func _apply_instances() -> void:
	var me := multiplayer.get_unique_id()
	for p in get_children():
		if not (p is Player) or p.peer_id == me: continue
		var same := _same_instance(p.peer_id, me)
		if same and not p.visible:
			# coming back into view: stay hidden until a fresh position has arrived (clients), never show the parked spot
			if Net.is_host() or p.net_pos.distance_to(PARKED) > 1.0:
				p.visible = true
		elif not same:
			p.visible = false
			if not Net.is_host():
				p.net_pos = PARKED
				p.global_position = PARKED

func _process(_delta: float) -> void:
	# reveal players whose first position in our instance has arrived
	if Net.is_host() or Net.offline: return
	var me := multiplayer.get_unique_id()
	for p in get_children():
		if p is Player and not p.visible and p.peer_id != me and p.net_pos.distance_to(PARKED) > 1.0 and _same_instance(p.peer_id, me):
			p.global_position = p.net_pos
			p.visible = true

func _on_peer_disconnected(id: int) -> void:
	ready_peers.erase(id)
	if Net.is_host():
		var n := get_node_or_null(str(id))
		if n: n.queue_free()
		_broadcast_ready()

func _on_players_changed() -> void:
	# host may have renamed duplicates ("Sam (2)"): keep name tags in step
	for p in get_children():
		if p is Player and Net.players.has(p.peer_id):
			var n: String = Net.players[p.peer_id].get("name", p.display_name)
			if n != p.display_name: p.set_display_name(n)

func _spawn_point(id: int) -> Vector3:
	var idx := maxi(0, Net.players.keys().find(id))
	var ang := float(idx) * 2.399963     # golden angle: spread players around the spawn
	var r := 0.0 if idx == 0 else 1.6 + 0.4 * idx
	var p: Vector3 = Layout.SPAWN + Vector3(cos(ang) * r, 0, sin(ang) * r)
	var world := get_node_or_null("../World")
	if world and world.has_method("height_at"):
		p.y = world.height_at(p.x, p.z) + 0.05
	return p

func _spawn_player(data: Variant) -> Node:
	var p: Player = PLAYER_SCRIPT.new()
	p.setup(data)
	p.add_child(_make_synchronizer(p))
	# Spawn visibility is decided only by synchronizers the HOST owns. "Sync" belongs to the player's own peer,
	# so without a host-owned one a client's character was spawned to every connected peer at once, including
	# a late joiner whose world scene did not exist yet ("Spawner not found", character never appears).
	var vis := MultiplayerSynchronizer.new()
	vis.name = "SpawnVis"
	vis.replication_config = SceneReplicationConfig.new()
	vis.public_visibility = true
	vis.add_visibility_filter(_visible_to)
	vis.root_path = NodePath("..")
	p.add_child(vis)
	# Player._enter_tree hands the whole subtree to its peer; give this one back to the host right after.
	p.tree_entered.connect(func(): vis.set_multiplayer_authority(1))
	return p

func _make_synchronizer(p: Player) -> MultiplayerSynchronizer:
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_interval = Player.SYNC_INTERVAL
	sync.delta_interval = Player.SYNC_INTERVAL
	sync.public_visibility = true
	# position/animation state goes to the host (always) and to peers in the same instance as this player
	var owner_id := p.peer_id
	sync.add_visibility_filter(func(peer: int) -> bool:
		return _visible_to(peer) and (peer == 1 or peer == owner_id or _same_instance(owner_id, peer)))
	var cfg := SceneReplicationConfig.new()
	for prop in ["net_pos", "net_yaw", "net_speed", "net_air"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var app := NodePath(".:net_appearance")
	cfg.add_property(app)
	cfg.property_set_spawn(app, true)
	cfg.property_set_replication_mode(app, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	sync.replication_config = cfg
	sync.root_path = NodePath("..")
	return sync

func _visible_to(peer: int) -> bool:
	# only send to peers whose world (and our spawner) exists; never "broadcast to all" (peer 0)
	return peer != 0 and ready_peers.has(peer)

## Local player node or null.
func local_player() -> Player:
	return Net.local_player() as Player

func get_player(peer_id: int) -> Player:
	return get_node_or_null(str(peer_id)) as Player
