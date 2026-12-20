extends Node3D
## Gameplay entry point: node "Resources" under /root/Main/WorldRoot.
## Spawns gatherable nodes, fishing spots, bugs and the village stations; owns the host-authoritative
## depletion/respawn state (GameState.world.nodes) and its RPCs; handles eating + net swings.

const NodeDefs := preload("res://src/gameplay/node_defs.gd")
const HIT_RESET_MS := 30000     # partially-chopped trees heal if left alone this long
const MAX_DMG_PER_HIT := 4.0

var nodes: Dictionary = {}      # node_id -> ResourceNode
var fish_spots: Array = []
var bugs: Node3D                # BugSpawner (local, cosmetic per client)
var stations: Node3D
var ambience: Node
var _hp: Dictionary = {}        # host: node_id -> {"hp": float, "t": msec, "who": {peer: true}}
var _scripts: Dictionary = {}
var _eating := false
var _used_fallback := false

func _ready() -> void:
	add_to_group("gameplay_resources")
	_spawn_nodes()
	_spawn_fish_spots()
	_spawn_bugs()
	_spawn_stations()
	ambience = preload("res://src/gameplay/ambience.gd").new()
	ambience.name = "Ambience"
	add_child(ambience)
	Events.use_item.connect(_on_use_item)
	Events.time_changed.connect(_on_time_changed)
	GameState.world_loaded.connect(_on_world_loaded)
	if Net.is_host():
		_check_respawns()

# ====================================================================== spawning
func spawn_points(kind: String) -> Array:
	var w := GameplayAssets.world()
	var pts: Array = []
	if w and w.has_method("get_spawn_points"):
		pts = Array(w.get_spawn_points(kind))
	if pts.is_empty():
		pts = _fallback_points(kind)
	return pts

## Deterministic scatter inside the biome from Layout (only when the World gives no points).
func _fallback_points(kind: String) -> Array:
	if not NodeDefs.FALLBACK.has(kind):
		return []
	_used_fallback = true
	var spec: Array = NodeDefs.FALLBACK[kind]
	var biomes := {"FOREST": Layout.FOREST, "QUARRY": Layout.QUARRY, "LAKE": Layout.LAKE, "MEADOW": Layout.MEADOW}
	var biome: Dictionary = biomes[spec[0]]
	var rng := RandomNumberGenerator.new()
	rng.seed = Layout.SEED + hash(kind)
	var w := GameplayAssets.world()
	var out: Array = []
	var tries := 0
	while out.size() < spec[1] and tries < spec[1] * 30:
		tries += 1
		var a := rng.randf() * TAU
		var r: float = sqrt(rng.randf()) * biome.radius * (0.55 if kind == "fish_spot" else 0.85)
		var p: Vector3 = biome.center + Vector3(cos(a) * r, 0, sin(a) * r)
		if kind != "fish_spot":
			if w and w.has_method("is_water") and w.is_water(p.x, p.z):
				continue
			var too_close := false
			for q in out:
				if Vector2(q.x, q.z).distance_to(Vector2(p.x, p.z)) < (3.5 if kind.begins_with("tree") else 1.8):
					too_close = true
					break
			if too_close:
				continue
			p.y = GameplayAssets.ground_y(p.x, p.z)
		else:
			p.y = Layout.WATER_Y
		out.append(p)
	return out

func _node_script(path: String) -> Script:
	if not _scripts.has(path):
		_scripts[path] = load(path)
	return _scripts[path]

func _spawn_nodes() -> void:
	var holder := Node3D.new()
	holder.name = "Nodes"
	add_child(holder)
	for kind in NodeDefs.DEFS:
		var def: Dictionary = NodeDefs.DEFS[kind]
		var pts := spawn_points(kind)
		for i in pts.size():
			var id := "%s_%d" % [kind, i]
			var n: ResourceNode = _node_script(def.script).new()
			n.setup(id, kind, def, self)
			n.position = pts[i]
			holder.add_child(n)
			nodes[id] = n

func _spawn_fish_spots() -> void:
	var holder := Node3D.new()
	holder.name = "FishSpots"
	add_child(holder)
	var pts := spawn_points("fish_spot")
	for i in pts.size():
		var s := FishingSpot.new()
		s.spot_id = "fish_spot_%d" % i
		s.name = s.spot_id
		var p: Vector3 = pts[i]
		var w := GameplayAssets.world()
		if not (w and w.has_method("get_spawn_points")):
			p.y = Layout.WATER_Y
		s.position = p
		holder.add_child(s)
		fish_spots.append(s)

func _spawn_bugs() -> void:
	bugs = BugSpawner.new()
	bugs.name = "Bugs"
	add_child(bugs)
	bugs.setup(spawn_points("bug"))

func _spawn_stations() -> void:
	stations = preload("res://src/gameplay/stations.gd").new()
	stations.name = "Stations"
	add_child(stations)

func _on_world_loaded() -> void:
	# A fresh snapshot arrived (e.g. host loaded a save after we were built): resync depletion.
	var dep: Dictionary = GameState.world.get("nodes", {})
	for id in nodes:
		nodes[id].set_depleted(dep.has(id), true)

# ====================================================================== depletion (host-authoritative)
## Called by a ResourceNode on the gathering peer at the moment of impact.
func send_hit(id: String, dmg: float) -> void:
	if Net.is_host():
		_host_hit(id, dmg, Net.my_id())
	else:
		request_hit.rpc_id(1, id, dmg)

@rpc("any_peer", "call_remote", "reliable")
func request_hit(id: String, dmg: float) -> void:
	if not Net.is_host():
		return
	_host_hit(id, dmg, multiplayer.get_remote_sender_id())

func _host_hit(id: String, dmg: float, peer: int) -> void:
	var n: ResourceNode = nodes.get(id)
	if n == null or GameState.world.nodes.has(id):
		return
	dmg = clampf(dmg, 0.0, MAX_DMG_PER_HIT)
	var now := Time.get_ticks_msec()
	var st: Dictionary = _hp.get(id, {})
	var max_hp: float = n.def.get("hp", 1.0)
	if st.is_empty() or now - int(st.t) > HIT_RESET_MS:
		st = {"hp": max_hp, "t": now, "who": {}}
	st.hp = float(st.hp) - dmg
	st.t = now
	st.who[peer] = true
	_hp[id] = st
	if st.hp <= 0.001:
		_hp.erase(id)
		var respawn := respawn_time(n.def)
		GameState.world.nodes[id] = respawn
		_broadcast("apply_deplete", [id, respawn, st.who.keys(), peer])
	else:
		_broadcast("apply_hit", [id, st.hp / max_hp, peer])

static func respawn_time(def: Dictionary) -> int:
	var r: int = def.get("respawn", 1440)
	if r < 0:   # regrow at 6am the next morning
		return (GameState.day() + 1) * GameState.MINUTES_PER_DAY + 6 * 60
	return GameState.total_minutes() + r

func _broadcast(method: String, args: Array) -> void:
	if _is_offline():
		callv(method, args)
	else:
		callv("rpc", [method] + args)

func _is_offline() -> bool:
	var p := multiplayer.multiplayer_peer
	return p == null or p is OfflineMultiplayerPeer

@rpc("authority", "call_local", "reliable")
func apply_hit(id: String, frac: float, peer: int) -> void:
	var n: ResourceNode = nodes.get(id)
	if n == null: return
	n.remote_hit(frac, peer)
	if n.has_method("hp_changed"):
		n.hp_changed(frac)

@rpc("authority", "call_local", "reliable")
func apply_deplete(id: String, respawn: int, who: Array, finisher: int) -> void:
	GameState.world.nodes[id] = respawn
	var n: ResourceNode = nodes.get(id)
	if n == null: return
	if n.has_method("hp_changed"):
		n.hp_changed(0.0)
	n.set_depleted(true, false, finisher)
	if Net.my_id() in who:
		n.grant_rewards()

@rpc("authority", "call_local", "reliable")
func apply_respawn(id: String) -> void:
	GameState.world.nodes.erase(id)
	var n: ResourceNode = nodes.get(id)
	if n:
		n.set_depleted(false, false)

func _on_time_changed(_day: int, minute: int) -> void:
	if Net.is_host() and minute % 5 == 0:
		_check_respawns()

func _check_respawns() -> void:
	var now := GameState.total_minutes()
	var dep: Dictionary = GameState.world.get("nodes", {})
	for id in dep.keys():
		if nodes.has(id) and int(dep[id]) <= now:
			_broadcast("apply_respawn", [id])

# ====================================================================== items used with left click
func _on_use_item(item_id: String, player: Node3D) -> void:
	if item_id == "" or player == null or player != Net.local_player():
		return
	var it := ItemDB.get_item(item_id)
	if it.is_empty():
		return
	if int(it.get("energy", 0)) > 0 and it.category in ["food", "forage", "crop"]:
		eat(item_id, player)
	elif it.get("tool", "") == "net":
		bugs.swing(player)
	elif it.get("tool", "") == "rod":
		var spot := nearest_fish_spot(player.global_position, 10.0)
		if spot:
			spot.interact(player)
		else:
			Events.toast.emit("Look for rippling water to cast your line.", "info")

func nearest_fish_spot(pos: Vector3, max_dist: float) -> FishingSpot:
	var best: FishingSpot = null
	var bd := max_dist
	for s in fish_spots:
		var d: float = s.global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = s
	return best

## Eat a food item: Use_Item animation holding the dish, then the Well-Fed buff.
func eat(item_id: String, player: Node3D) -> void:
	if _eating or not Inventory.has(item_id):
		return
	_eating = true
	var it := ItemDB.get_item(item_id)
	var model: String = it.get("model", "")
	if not GameplayAssets.exists(model):
		model = ""
	get_tree().create_timer(0.7).timeout.connect(func() -> void: Sfx.play("eat", player.global_position))
	if player.has_method("play_action"):
		await player.play_action("Use_Item", -1, model)
	else:
		await get_tree().create_timer(1.6).timeout
	_eating = false
	if not Inventory.remove(item_id, 1):
		return
	var minutes := float(it.get("energy", 1))
	GameplayBuffs.feed(minutes)
	var left := GameplayBuffs.well_fed_seconds_left()
	Events.toast.emit("Well-Fed! You gather 25%% faster (%d:%02d)" % [left / 60, left % 60], "good")
	GameplayFx.popup(player.global_position + Vector3(0, 2.8, 0), "Well-Fed!", Color("ffd36b"))
	GameplayFx.burst(player.global_position + Vector3(0, 1.4, 0), "sparkle", Color("ffe08a"), 14, 1.0)
	Sfx.play("sparkle", player.global_position)
