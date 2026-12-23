extends Node3D
## Gameplay entry point: node "Resources" under /root/Main/WorldRoot.
## Spawns gatherable nodes, fishing spots, bugs and the village stations; owns the host-authoritative
## depletion/respawn state (GameState.world.nodes) and its RPCs; handles eating + net swings.

const NodeDefs := preload("res://src/gameplay/node_defs.gd")
const MAX_DMG_PER_HIT := 4.0
## Node lifecycle (DESIGN v5): ready -> (hp 0) grace [~60 s, others may take one harvest each]
##   -> despawned [respawn timer in GameState.world.nodes] -> respawn (only when nobody stands on it).
## GameState.world.node_grace = {id: {"until": total_minute, "who": [peer ids that harvested]}}.

## Quest hooks (local player only).
signal bug_caught(bug_id: String)
signal crafted(recipe_id: String, item_id: String, qty: int)
## SPEC v21: host-side, a swing's contact was accepted for this node (after the reach check). Fired on the host only,
## once per accepted damaging hit, before the hit is broadcast. hit_pos: where the tool met the node (world).
signal hit_confirmed(node_id: String, peer_id: int, hit_pos: Vector3)

var nodes: Dictionary = {}      # node_id -> ResourceNode
var fish_spots: Array = []      # legacy; fishing is owned by src/fishing now
var bugs: Node3D                # BugSpawner (local, cosmetic per client)
var stations: Node3D
var ambience: Node
var _hp: Dictionary = {}        # host: node_id -> {"hp": float, "t": msec, "who": {peer: true}}
var _grace_end_ms: Dictionary = {}  # host: node_id -> Time msec when the grace window closes
var _grace_tick := 0.0
var _scripts: Dictionary = {}
var _eating := false
var _used_fallback := false

func _ready() -> void:
	add_to_group("gameplay_resources")
	_spawn_nodes()
	_spawn_bugs()
	_spawn_stations()
	_spawn_content()
	var gs: Node = GatherSwing.new()     # SPEC v21: left-click axe/pickaxe swings with real contact
	gs.set("manager", self)
	add_child(gs)
	ambience = preload("res://src/gameplay/ambience.gd").new()
	ambience.name = "Ambience"
	add_child(ambience)
	Events.use_item.connect(_on_use_item)
	Events.time_changed.connect(_on_time_changed)
	GameState.world_loaded.connect(_on_world_loaded)
	if not GameState.world.has("node_grace"):
		GameState.world["node_grace"] = {}
	if Net.is_host():
		_restore_grace_timers()
		_check_respawns()

func _process(delta: float) -> void:
	_grace_tick += delta
	if _grace_tick >= 0.5:
		_grace_tick = 0.0
		if Net.is_host():
			tick_grace(Time.get_ticks_msec())
		_update_cues()

const CUE_RADIUS := 16.0
var _cued: Dictionary = {}

## Gatherable trees/rocks near the local player get a faint glint so they read apart from scenery.
func _update_cues() -> void:
	var me := Net.local_player()
	if me == null:
		return
	var p := me.global_position
	var now_cued := {}
	for id in nodes:
		var n: ResourceNode = nodes[id]
		if n.state != ResourceNode.READY or not (n.kind.begins_with("tree") or n.kind.begins_with("rock")):
			continue
		var d := n.global_position - p
		if absf(d.x) < CUE_RADIUS and absf(d.z) < CUE_RADIUS and Vector2(d.x, d.z).length() < CUE_RADIUS:
			now_cued[id] = true
	for id in _cued:
		if not now_cued.has(id) and nodes.has(id):
			nodes[id].set_cue(false)
	for id in now_cued:
		if not _cued.has(id):
			nodes[id].set_cue(true)
	_cued = now_cued

static func tuning(key: String):
	return NodeDefs.TUNING[key]

static func grace() -> Dictionary:
	if not GameState.world.has("node_grace"):
		GameState.world["node_grace"] = {}
	return GameState.world.node_grace

## After loading a save, re-arm grace windows from their saved end minute.
func _restore_grace_timers() -> void:
	var now_ms := Time.get_ticks_msec()
	for id in grace().keys():
		var left_min: int = int(grace()[id].get("until", 0)) - GameState.total_minutes()
		_grace_end_ms[id] = now_ms + int(maxf(1.0, left_min * GameState.REAL_SECONDS_PER_GAME_MINUTE) * 1000.0)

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

func _spawn_bugs() -> void:
	bugs = BugSpawner.new()
	bugs.name = "Bugs"
	add_child(bugs)
	bugs.setup(spawn_points("bug"))

## Content Systems (SPEC v19/v21): rare nodes, tonics, party + loot relay, compass. Child "Content" (src/content).
func _spawn_content() -> void:
	var cs = load("res://src/content/content_manager.gd") if ResourceLoader.exists("res://src/content/content_manager.gd") else null
	if cs and cs.can_instantiate():
		var c: Node = cs.new()
		c.set("res", self)
		add_child(c)

func _spawn_stations() -> void:
	stations = preload("res://src/gameplay/stations.gd").new()
	stations.name = "Stations"
	add_child(stations)

func _on_world_loaded() -> void:
	# A fresh snapshot arrived (e.g. host loaded a save after we were built): resync node states.
	var dep: Dictionary = GameState.world.get("nodes", {})
	var gr := grace()
	for id in nodes:
		var n: ResourceNode = nodes[id]
		if gr.has(id):
			n.harvested_by = Array(gr[id].get("who", []))
			n.set_state(ResourceNode.GRACE, true)
		else:
			n.set_state(ResourceNode.GONE if dep.has(id) else ResourceNode.READY, true)
	if Net.is_host():
		_restore_grace_timers()

# ====================================================================== depletion (host-authoritative)
## Called by a ResourceNode on the gathering peer at the moment of impact.
const GatherSwing := preload("res://src/gameplay/gather_swing.gd")
## SPEC v21 host validation: the client's swing said its tool met this node; the host checks the swinger is plausibly
## close enough. Tolerance covers latency (the host sees remote players a little behind) and a sprinting swing.
const HIT_REACH_TOLERANCE := 1.5
static func hit_in_reach(n: ResourceNode, player: Node3D) -> bool:
	if player == null or not is_instance_valid(player):
		return true          # no body known on the host (headless tools, just-joined peer): trust the client's contact
	var z: Array = GatherSwing.strike_zone(n)
	var c: Vector3 = z[0]
	var flat := Vector2(c.x - player.global_position.x, c.z - player.global_position.z).length()
	return flat <= float(z[1]) + GatherSwing.max_reach() + HIT_REACH_TOLERANCE

## Where a swing from this player meets the node: the strike zone's rim, on the player's side, at tool height.
static func hit_point(n: ResourceNode, player: Node3D) -> Vector3:
	var z: Array = GatherSwing.strike_zone(n)
	var c: Vector3 = z[0]
	if player == null or not is_instance_valid(player):
		return c + Vector3(0, 0.8, 0)
	var to := player.global_position - c
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.01 else Vector3.FORWARD
	return Vector3(c.x, player.global_position.y + 0.8, c.z) + dir * float(z[1])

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
	if n == null or GameState.world.nodes.has(id) or grace().has(id):
		return
	# SPEC v27: one swing takes ~0.7 s at best, so more than 2 hits a second is a macro / rapid-click script; and a
	# player whose movement is under suspicion (speed / teleport) is range-checked from their last clean position
	if not Authority.rate(peer, "gather_hit", 2.0, 3.0, "gather"):
		return
	if not Authority.near(peer, n.global_position, 6.0, "gather"):
		return
	if not hit_in_reach(n, Net.player_nodes.get(peer, null)):
		return
	hit_confirmed.emit(id, peer, hit_point(n, Net.player_nodes.get(peer, null)))
	dmg = clampf(dmg, 0.0, MAX_DMG_PER_HIT)
	var now := Time.get_ticks_msec()
	var st: Dictionary = _hp.get(id, {})
	var max_hp: float = n.def.get("hp", 1.0)
	if st.is_empty() or now - int(st.t) > int(tuning("hit_heal_ms")):
		st = {"hp": max_hp, "t": now, "who": {}}
	st.hp = float(st.hp) - dmg
	st.t = now
	st.who[peer] = true
	_hp[id] = st
	if st.hp <= 0.001:
		_hp.erase(id)
		var secs: float = tuning("grace_seconds")
		var until := GameState.total_minutes() + int(ceil(secs / GameState.REAL_SECONDS_PER_GAME_MINUTE))
		var who: Array = st.who.keys()
		grace()[id] = {"until": until, "who": who}
		_grace_end_ms[id] = now + int(secs * 1000.0)
		_broadcast("apply_deplete", [id, until, who, peer])
		_maybe_shorten_grace(id)
	else:
		_broadcast("apply_hit", [id, st.hp / max_hp, peer])

static func instance() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("/root/Main/WorldRoot/Resources") if tree else null

static func respawn_time(def: Dictionary, kind := "") -> int:
	var r: int = NodeDefs.respawn_minutes(kind) if kind != "" else int(def.get("respawn", 1440))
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
	n.last_hitter = peer
	n.hp_changed(frac)          # before the hit reaction, so notch / cracks know the new health
	n.remote_hit(frac, peer)

@rpc("authority", "call_local", "reliable")
func apply_deplete(id: String, grace_until: int, who: Array, finisher: int) -> void:
	grace()[id] = {"until": grace_until, "who": who.duplicate()}
	var n: ResourceNode = nodes.get(id)
	if n == null: return
	n.last_hitter = finisher
	n.hp_changed(0.0)
	n.harvested_by = who.duplicate()
	n.set_state(ResourceNode.GRACE, false, finisher)
	_loot_deplete(n, who, finisher)

# ---------------------------------------------------------------- shared harvest window
## A player who didn't help fell/break it takes their own full harvest during the grace window.
func send_grace_harvest(id: String) -> void:
	if Net.is_host():
		_host_grace_harvest(id, Net.my_id())
	else:
		request_grace_harvest.rpc_id(1, id)

@rpc("any_peer", "call_remote", "reliable")
func request_grace_harvest(id: String) -> void:
	if Net.is_host():
		_host_grace_harvest(id, multiplayer.get_remote_sender_id())

func _host_grace_harvest(id: String, peer: int) -> void:
	if not grace().has(id):
		return
	if nodes.has(id) and not Authority.near(peer, nodes[id].global_position, 6.0, "gather"):
		return
	if nodes.has(id) and not hit_in_reach(nodes[id], Net.player_nodes.get(peer, null)):
		return
	var who: Array = grace()[id].who
	if peer in who:
		return
	who.append(peer)
	_broadcast("apply_grace_take", [id, peer])
	_maybe_shorten_grace(id)

@rpc("authority", "call_local", "reliable")
func apply_grace_take(id: String, peer: int) -> void:
	if grace().has(id) and not (peer in grace()[id].who):
		grace()[id].who.append(peer)
	var n: ResourceNode = nodes.get(id)
	if n == null: return
	if not (peer in n.harvested_by):
		n.harvested_by.append(peer)
	n.grace_taken(peer)
	_loot_grace_take(n, peer)

## SPEC v21 loot rules (individual rolls, party duplication) live in src/content/content_loot.gd.
## Falls back to the old per-player grant_rewards() if Content Systems isn't in the build.
func _loot_deplete(n: ResourceNode, who: Array, finisher: int) -> void:
	var cl = _content_loot()
	if cl:
		cl.on_deplete(n, who, finisher)
	elif Net.my_id() in who:
		n.grant_rewards()

func _loot_grace_take(n: ResourceNode, peer: int) -> void:
	var cl = _content_loot()
	if cl:
		cl.on_grace_take(n, peer)
	elif peer == Net.my_id():
		n.grant_rewards()

func _content_loot():
	return load("res://src/content/content_loot.gd") if ResourceLoader.exists("res://src/content/content_loot.gd") else null

## Everyone present has harvested: no need to wait the full minute.
func _maybe_shorten_grace(id: String) -> void:
	if not grace().has(id):
		return
	var who: Array = grace()[id].who
	var everyone: Array = Net.players.keys() if not Net.players.is_empty() else [Net.my_id()]
	for p in everyone:
		if not (int(p) in who):
			return
	var short := Time.get_ticks_msec() + int(float(tuning("grace_all_done_seconds")) * 1000.0)
	_grace_end_ms[id] = mini(int(_grace_end_ms.get(id, short)), short)

## Host: close expired grace windows -> despawn + start the respawn timer.
func tick_grace(now_ms: int) -> void:
	for id in grace().keys():
		var end: int = int(_grace_end_ms.get(id, 0))
		if end == 0:
			_restore_grace_timers()
			end = int(_grace_end_ms.get(id, 0))
		if now_ms >= end:
			var n: ResourceNode = nodes.get(id)
			var respawn := respawn_time(n.def if n else {}, n.kind if n else "")
			_grace_end_ms.erase(id)
			_broadcast("apply_despawn", [id, respawn])

@rpc("authority", "call_local", "reliable")
func apply_despawn(id: String, respawn: int) -> void:
	grace().erase(id)
	GameState.world.nodes[id] = respawn
	var n: ResourceNode = nodes.get(id)
	if n:
		n.set_state(ResourceNode.GONE, false)

@rpc("authority", "call_local", "reliable")
func apply_respawn(id: String) -> void:
	GameState.world.nodes.erase(id)
	var n: ResourceNode = nodes.get(id)
	if n:
		n.harvested_by.clear()
		n.set_state(ResourceNode.READY, false)

func _on_time_changed(_day: int, minute: int) -> void:
	if Net.is_host() and minute % int(tuning("respawn_check_minutes")) == 0:
		_check_respawns()

func _check_respawns() -> void:
	var now := GameState.total_minutes()
	var dep: Dictionary = GameState.world.get("nodes", {})
	for id in dep.keys():
		if nodes.has(id) and int(dep[id]) <= now and not _player_blocking(nodes[id]):
			_broadcast("apply_respawn", [id])

## Never pop a tree/rock up inside someone.
func _player_blocking(n: ResourceNode) -> bool:
	var r: float = n.footprint_radius() + float(tuning("respawn_clearance"))
	for pid in Net.player_nodes:
		var p = Net.player_nodes[pid]
		if is_instance_valid(p):
			var d: Vector3 = p.global_position - n.global_position
			if Vector2(d.x, d.z).length() < r:
				return true
	return false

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
	GameplayFx.burst(player.global_position + Vector3(0, 1.4, 0), "sparkle", Color("ffe08a"), 14, 1.0)
	Sfx.play("sparkle", player.global_position)
