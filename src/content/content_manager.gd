class_name ContentManager
extends Node
const _CD = preload("res://src/content/content_defs.gd")
const _CL = preload("res://src/content/content_loot.gd")
const _CP = preload("res://src/content/content_party.gd")
const _CPi = preload("res://src/content/content_pity.gd")
const _CRL = preload("res://src/content/rare_look.gd")
const _CRS = preload("res://src/content/rare_spot.gd")
const _CT = preload("res://src/content/content_tonics.gd")
const _SC = preload("res://src/gameplay/spawn_check.gd")
## Content Systems (SPEC v19 + v21). Node "Content" (group "content_manager"), created by Gameplay's
## resource_manager (one-line hook) so it exists on every peer at the same path.
##  - Rare nodes: one family per gathering skill, host-authoritative slots in GameState.world.rare_nodes,
##    respawn 20-40 real minutes after the shared harvest window at a different curated spot; each family always
##    keeps >= 1 node up (floor rule). Trees/rocks are Gameplay ResourceNodes (health bar, chopping/mining feel,
##    SPEC v5 window); fishing uses Fishing's special pools; bugs/creatures are ContentRareSpot nodes.
##  - Tracking tonics (ContentTonics): drink -> that family's rare nodes show on the compass within range.
##  - Party (ContentParty) + SPEC v21 loot relay (ContentLoot).
##  - Mounts the compass (src/ui/hud/ui_compass.gd) and the tonic buff strip into the HUD.

const BIG := 1 << 30
const DORMANT := 1.0e18            # slot "at" for a slot that isn't scheduled
const RareTree := preload("res://src/content/rare_tree.gd")
const RareRock := preload("res://src/content/rare_rock.gd")
const RareBug := preload("res://src/content/rare_bug.gd")
const RareCreature := preload("res://src/content/rare_creature.gd")
const UiCompassScript := preload("res://src/ui/hud/ui_compass.gd")
const UiTonicBuffs := preload("res://src/content/ui_tonic_buffs.gd")

## Real-time clock for respawn timers (SPEC v17). Tests advance it instead of waiting.
static var clock_offset := 0.0
static func now_s() -> float:
	return Time.get_unix_time_from_system() + clock_offset

var res: Node                     # Gameplay's Resources node
var spots: Dictionary = {}        # family -> Array[Vector3] curated spot list (host)
var spot_nodes: Dictionary = {}   # slot id -> _CRS (bug / creature)
var compass: Control
var buffs: Control
var _tick := 0.0
var _setup_done := false
var _rng := RandomNumberGenerator.new()
var _pool_granted: Dictionary = {}   # pool id -> true (Moonscale once per player per pool)
var _pending_invite_from := 0
var _mount_tries := 0

static func instance() -> Node:
	var t := Engine.get_main_loop() as SceneTree
	if t == null:
		return null
	return t.get_first_node_in_group("content_manager")

func _ready() -> void:
	name = "Content"
	add_to_group("content_manager")
	_rng.randomize()
	if res == null:
		res = get_parent()
	if not GameState.world.has("rare_nodes") or not (GameState.world.rare_nodes is Dictionary):
		GameState.world["rare_nodes"] = {"slots": {}}
	Events.use_item.connect(_on_use_item)
	Events.xp_gained.connect(func(skill: String, _a: int, _t: int): _CPi.note_xp(skill))
	Events.world_ready.connect(_late_setup, CONNECT_ONE_SHOT)
	GameState.world_loaded.connect(_apply_state)
	Net.players_changed.connect(_on_players_changed)
	if Net.has_signal("peer_ready"):
		Net.peer_ready.connect(_on_peer_ready)
	# world_ready may never come in a test harness: set up on the next frames anyway
	get_tree().create_timer(0.5).timeout.connect(_late_setup)

func _late_setup() -> void:
	if _setup_done:
		return
	_setup_done = true
	var fm := _fishing()
	if fm and fm.has_signal("fish_landed"):
		fm.fish_landed.connect(_on_fish_landed)
	if Net.is_host():
		host_init()
	_apply_state()
	_mount_ui()

var _pity_t := 0.0
var _assist_t := 0.0

func _process(delta: float) -> void:
	_assist_t += delta
	if _assist_t >= float(_CD.TUNING.assist_poll_s):
		_assist_t = 0.0
		_assist_poll()
	_pity_t += delta
	if _pity_t >= 60.0:
		_pity_t = 0.0
		for fam in _CPi.active_s:
			if float(_CPi.active_s[fam]) >= float(_CD.TUNING.pity_start_s):
				report_pity(fam, float(_CPi.active_s[fam]))
	_tick += delta
	if _tick < float(_CD.TUNING.tick_s):
		return
	_tick = 0.0
	if Net.is_host() and _setup_done:
		host_tick()

# ====================================================================== state helpers
func slots() -> Dictionary:
	var rn: Dictionary = GameState.world.get("rare_nodes", {})
	if not rn.has("slots"):
		rn["slots"] = {}
		GameState.world["rare_nodes"] = rn
	return rn.slots

static func slot_pos(s: Dictionary) -> Vector3:
	return Vector3(float(s.get("x", 0.0)), float(s.get("y", 0.0)), float(s.get("z", 0.0)))

## Live = up somewhere (ready, or in its shared harvest window). Pending = waiting to respawn.
func live_count(family: String) -> int:
	var n := 0
	for id in slots():
		var s: Dictionary = slots()[id]
		if String(s.fam) == family and int(s.live) > 0:
			n += 1
	return n

func ready_slots(family: String) -> Array:
	var out: Array = []
	for id in slots():
		var s: Dictionary = slots()[id]
		if String(s.fam) == family and int(s.live) == 1:
			out.append(id)
	return out

## Current world position of a slot (pools drift, so ask Fishing).
func slot_world_pos(id: String) -> Vector3:
	var s: Dictionary = slots().get(id, {})
	if s.is_empty():
		return Vector3.ZERO
	if String(_CD.FAMILIES[s.fam].kind) == "pool" and String(s.get("pool", "")) != "":
		var fm := _fishing()
		if fm and fm.has_method("pool_pos") and GameState.world.get("fishing", {}).get("pools", {}).has(s.pool):
			return fm.pool_pos(String(s.pool))
	return slot_pos(s)

func _fishing() -> Node:
	return get_node_or_null("/root/Main/WorldRoot/Fishing")

func _world() -> Node:
	return get_node_or_null("/root/Main/WorldRoot/World")

# ====================================================================== curated spots (host)
## Deterministic per family: anchors from the World's spawn kinds, offset onto clear, gentle, dry ground
## (or deep water for pools), outside the village and home space, away from other gatherables, spread apart.
func spots_for(family: String) -> Array:
	if spots.has(family):
		return spots[family]
	var f: Dictionary = _CD.FAMILIES[family]
	var T := _CD.TUNING
	var out: Array = []
	for xz in f.get("spots", []):
		out.append(Vector3(float(xz[0]), _ground(float(xz[0]), float(xz[1])), float(xz[1])))
	if out.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = Layout.SEED + hash(family)
		var anchors: Array = []
		for k in f.spots_from:
			if res and res.has_method("spawn_points"):
				anchors.append_array(res.spawn_points(k))
		# shuffle deterministically
		for i in range(anchors.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = anchors[i]
			anchors[i] = anchors[j]
			anchors[j] = tmp
		var cands: Array = []
		for a in anchors:
			var p := _offset_spot(a, String(f.kind), rng)
			if p != Vector3.INF:
				cands.append(p)
			if cands.size() >= 80:
				break
		# farthest-point sampling for a spread-out list
		var want := int(T.candidates)
		if not cands.is_empty():
			out.append(cands[0])
			while out.size() < want:
				var best := -1.0
				var bi := -1
				for i in cands.size():
					var dmin := INF
					for o in out:
						dmin = minf(dmin, Vector2(cands[i].x - o.x, cands[i].z - o.z).length())
					if dmin > best:
						best = dmin
						bi = i
				if bi < 0 or best < float(T.spot_spacing):
					break
				out.append(cands[bi])
	spots[family] = out
	return out

func _offset_spot(a: Vector3, kind: String, rng: RandomNumberGenerator) -> Vector3:
	var T := _CD.TUNING
	var w := _world()
	if kind == "pool":
		return a    # Fishing snaps pools to deep water itself
	for attempt in 8:
		var ang := rng.randf() * TAU
		var r := rng.randf_range(3.5, 7.0)
		var x := a.x + cos(ang) * r
		var z := a.z + sin(ang) * r
		if Vector2(x - Layout.VILLAGE.x, z - Layout.VILLAGE.z).length() < maxf(float(T.village_clear), Layout.VILLAGE_RADIUS + 15.0):
			continue
		if Layout.in_home_space(x, z) or absf(x) > Layout.WORLD_HALF - 8.0 or absf(z) > Layout.WORLD_HALF - 8.0:
			continue
		if w and w.has_method("is_water") and (w.is_water(x, z) or w.is_water(x + 1.5, z) or w.is_water(x, z + 1.5)):
			continue
		var y := _ground(x, z)
		var slope := maxf(absf(_ground(x + 1.0, z) - y), absf(_ground(x, z + 1.0) - y))
		if slope > 0.45:
			continue
		if w and "spawns" in w and w.spawns and w.spawns.has_method("is_occupied") and w.spawns.is_occupied(x, z, 1.2):
			continue
		if _near_gatherable(x, z, float(T.node_clearance)):
			continue
		if not _SC.clear_at(get_viewport().get_world_3d() if is_inside_tree() else null, Vector3(x, y, z), 0.6, 1.2):
			continue          # QA S2: never inside or under a wall / prop collider
		return Vector3(x, y, z)
	return Vector3.INF

## Adds up to 6 valid spots for `family` in the band [rmin, rmax] around `center` (same ground rules as the curated list).
func _extend_spots(family: String, center: Vector3, rmin: float, rmax: float) -> int:
	var list := spots_for(family)
	var kind := String(_CD.FAMILIES[family].kind)
	var added := 0
	for i in 60:
		if added >= 6:
			break
		var ang := _rng.randf() * TAU
		var r := _rng.randf_range(rmin + 8.0, rmax - 8.0)
		var anchor := center + Vector3(cos(ang) * r, 0, sin(ang) * r)
		var p := _offset_spot(anchor, kind, _rng)
		if p == Vector3.INF:
			continue
		var d := _flat_d(p, center)
		if d < rmin or d > rmax:
			continue
		list.append(p)
		added += 1
	return added

func _near_gatherable(x: float, z: float, r: float) -> bool:
	if res == null or not ("nodes" in res):
		return false
	for id in res.nodes:
		var n: Node3D = res.nodes[id]
		if String(id).begins_with("rare_"):
			continue
		var p := n.position
		if absf(p.x - x) < r and absf(p.z - z) < r:
			return true
	return false

func _ground(x: float, z: float) -> float:
	return GameplayAssets.ground_y(x, z)

# ====================================================================== host lifecycle (SPEC v19.1)
## Live target per family right now (map + player count, capped by the map's hard max).
var target_override := -1          # tests: force a population target

func target(_family: String) -> int:
	if target_override >= 0:
		return target_override
	return _CD.target_live(maxi(1, Net.players.size()))

func host_init() -> void:
	var t := now_s()
	for fam in _CD.FAMILIES:
		if not _CD.enabled(fam):
			continue
		var f: Dictionary = _CD.FAMILIES[fam]
		for i in _CD.hard_max():
			var id := "rare_%s_%d" % [fam, i]
			if slots().has(id):
				var s: Dictionary = slots()[id]
				if int(s.live) == 2 and String(f.kind) in ["bug", "creature"]:
					_start_timer(s, t)   # a saved grace window is over by now
				continue
			slots()[id] = {"fam": fam, "live": 0, "at": DORMANT, "spot": -1, "x": 0.0, "y": 0.0, "z": 0.0}
	host_tick()
	_broadcast_state()

func _recent(family: String) -> Array:
	var rn: Dictionary = GameState.world.rare_nodes
	if not rn.has("recent") or not (rn.recent is Dictionary):
		rn["recent"] = {}
	if not rn.recent.has(family):
		rn.recent[family] = []
	return rn.recent[family]

func host_tick() -> void:
	var changed := false
	var t := now_s()
	var grace: Dictionary = GameState.world.get("node_grace", {})
	var gone: Dictionary = GameState.world.get("nodes", {})
	var pools: Dictionary = GameState.world.get("fishing", {}).get("pools", {})
	for id in slots().keys():
		var s: Dictionary = slots()[id]
		var f: Dictionary = _CD.FAMILIES.get(String(s.fam), {})
		if f.is_empty():
			continue
		var live := int(s.live)
		match String(f.kind):
			"tree", "rock":
				if live == 1 and grace.has(id):
					s.live = 2
					changed = true
				elif live >= 1 and not grace.has(id) and gone.has(id) and int(gone[id]) < BIG:
					_start_timer(s, t)
					changed = true
			"pool":
				var pid := String(s.get("pool", ""))
				if live >= 1 and not pools.has(pid):
					_start_timer(s, t)
					changed = true
				elif live == 1 and bool(pools.get(pid, {}).get("exhausted", false)):
					s.live = 2
					changed = true
			_:
				if live == 2 and t >= float(s.get("grace_until", 0.0)):
					_start_timer(s, t)
					changed = true
	for fam in _CD.FAMILIES:
		if not _CD.enabled(fam):
			continue
		var tgt := target(fam)
		var pending: Array = []
		var queued := 0
		for id in slots():
			var s: Dictionary = slots()[id]
			if String(s.fam) == fam and int(s.live) == 0:
				pending.append(id)
				if float(s.get("at", DORMANT)) < DORMANT:
					queued += 1
		# wake dormant slots only when live + already-timed replacements fall short of the target (first fill,
		# or more players joined); a harvested slot's own 2.5-5 min timer is the replacement otherwise
		for id in pending:
			if live_count(fam) + queued >= tgt:
				break
			if float(slots()[id].get("at", DORMANT)) >= DORMANT:
				slots()[id].at = t
				queued += 1
		pending.sort_custom(func(a, b): return float(slots()[a].at) < float(slots()[b].at))
		for id in pending:
			if live_count(fam) >= tgt:
				break
			# floor rule: a family never sits at zero; the earliest replacement skips its delay
			if t >= float(slots()[id].at) or live_count(fam) == 0:
				if _respawn(id, t):
					changed = true
	if changed:
		_broadcast_state()

func _start_timer(s: Dictionary, t: float) -> void:
	s.live = 0
	s.at = t + _rng.randf_range(float(_CD.TUNING.respawn_min_s), float(_CD.TUNING.respawn_max_s))
	for k in ["who", "contrib", "hp", "fail_since"]:
		s.erase(k)

## Picks a curated spot for a new rare (pure: the sim test uses it too). Returns the index in `list`, or -1.
##   others: live positions of the same family (>= spacing apart), players: positions (>= clear away),
##   recent: excluded spot indices, near: optional {pos, min, max} band around one player (soft pity).
static func pick_spot(list: Array, others: Array, players: Array, recent: Array, spacing: float, clear: float,
		rng: RandomNumberGenerator, near: Dictionary = {}) -> int:
	var ok: Array = []
	for i in list.size():
		if i in recent:
			continue
		var p: Vector3 = list[i]
		var bad := false
		for o in others:
			if _flat_d(p, o) < spacing:
				bad = true
				break
		if not bad:
			for q in players:
				if _flat_d(p, q) < clear:
					bad = true
					break
		if not bad and not near.is_empty():
			var d := _flat_d(p, near.pos)
			bad = d < float(near.min) or d > float(near.max)
			if not bad and near.has("dir") and (near.dir as Vector3).length() > 0.01:
				var to := Vector3(p.x - near.pos.x, 0, p.z - near.pos.z).normalized()
				var dir: Vector3 = near.dir
				bad = to.dot(Vector3(dir.x, 0, dir.z).normalized()) < cos(deg_to_rad(float(near.get("cone", 180.0))))
		if not bad:
			ok.append(i)
	if ok.is_empty():
		return -1
	return ok[rng.randi_range(0, ok.size() - 1)]

static func _flat_d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _player_positions() -> Array:
	var out: Array = []
	for pid in Net.player_nodes:
		var n = Net.player_nodes[pid]
		if is_instance_valid(n):
			out.append((n as Node3D).global_position)
	return out

## Brings slot `id` up at a new spot (SPEC v19.1 rules, relaxed step by step only if nothing fits for a while).
func _respawn(id: String, t: float, near: Dictionary = {}) -> bool:
	var s: Dictionary = slots()[id]
	var fam := String(s.fam)
	var f: Dictionary = _CD.FAMILIES[fam]
	var T := _CD.TUNING
	var list := spots_for(fam)
	if list.is_empty():
		return false
	var others: Array = []
	for oid in slots():
		var o: Dictionary = slots()[oid]
		if String(o.fam) == fam and oid != id and int(o.live) > 0:
			others.append(slot_pos(o))
	var waited := t - float(s.get("fail_since", t))
	var recent: Array = _recent(fam).duplicate()
	if int(s.get("spot", -1)) >= 0 and not (int(s.spot) in recent):
		recent.append(int(s.spot))
	var clear := float(T.player_clear)
	# floor rule: a family at zero tries the strict rules once, then relaxes at once (busy servers: 80 m from
	# everyone may exist nowhere)
	var floor_relax := live_count(fam) == 0 and bool(s.get("strict_failed", false))
	if waited >= float(T.relax_after_s) or floor_relax:
		recent = [int(s.get("spot", -1))]
	if waited >= 2.0 * float(T.relax_after_s) or floor_relax:
		clear = float(T.player_clear_min)
	var spacing := float(near.get("spacing", f.get("spacing", T.family_spacing)))
	var pick := pick_spot(list, others, _player_positions(), recent, spacing, clear, _rng, near)
	if pick < 0 and near.has("spacing"):
		pick = pick_spot(list, [], _player_positions(), [], 0.0, float(T.player_clear_min), _rng, near)   # assist: any spot in the band
	if pick < 0:
		if near.is_empty():
			s["fail_since"] = float(s.get("fail_since", t))
			s["strict_failed"] = true
		return false
	var p: Vector3 = list[pick]
	if String(f.kind) == "pool":
		var fm := _fishing()
		if fm == null or not fm.has_method("spawn_special_pool"):
			return false
		if String(s.get("pool", "")) != "" and fm.has_method("remove_pool"):
			fm.remove_pool(String(s.pool))       # relocation (pity) of a live pool
		var pid: String = fm.spawn_special_pool({"kind": String(f.pool_kind), "pos": p, "radius": float(f.radius),
			"minutes": 1.0e7, "charges": int(f.charges), "bonus": int(f.bonus), "label": String(f.name),
			"ptype": String(f.get("ptype", "rare")), "table": f.get("table", {}), "finds_mult": float(f.get("finds_mult", 1.0))})
		if pid == "":
			var r := _recent(fam)
			r.append(pick)     # unusable water here: skip it next time
			return false
		s.pool = pid
	var r2 := _recent(fam)
	r2.append(pick)
	while r2.size() > int(T.recent_spots):
		r2.pop_front()
	s.spot = pick
	s.x = p.x
	s.y = p.y
	s.z = p.z
	s.live = 1
	s.born = t
	for k in ["who", "contrib", "fail_since", "strict_failed"]:
		s.erase(k)
	if String(f.kind) == "creature":
		s.hp = float(f.get("hp", 3.0))
	return true

# ---------------------------------------------------------------- tonic assist (owner, SPEC v31)
## Client: my tonic window is running short of finds and nothing of that family is in reach: ask the host.
func request_assist(family: String) -> void:
	if Net.is_host():
		host_assist(Net.my_id(), family)
	else:
		_req_assist.rpc_id(1, family)

@rpc("any_peer", "call_remote", "reliable")
func _req_assist(family: String) -> void:
	if Net.is_host() and _auth_ok(multiplayer.get_remote_sender_id(), "rare_assist", 0.05, 2.0):
		host_assist(multiplayer.get_remote_sender_id(), family)

## Host: place one rare 90-140 m ahead of the player (never in view), unless one is already within reach or the
## family is at its cap. Returns true if it placed one.
func host_assist(peer: int, family: String) -> bool:
	if not _CD.enabled(family):
		return false
	var pn = Net.player_nodes.get(peer)
	if not is_instance_valid(pn):
		return false
	var T := _CD.TUNING
	var me: Vector3 = (pn as Node3D).global_position
	for id in ready_slots(family):
		if _flat_d(slot_world_pos(id), me) <= float(T.assist_max):
			return false
	if live_count(family) >= _CD.live_cap(maxi(1, Net.players.size())):
		return false
	var slot := ""
	var best_at := INF
	for id in slots():
		var s: Dictionary = slots()[id]
		if String(s.fam) == family and int(s.live) == 0 and float(s.get("at", DORMANT)) < best_at:
			best_at = float(s.get("at", DORMANT))
			slot = id
	if slot == "":
		return false
	var heading := -(pn as Node3D).global_transform.basis.z
	if pn.has_method("get_velocity") or "velocity" in pn:
		var v: Vector3 = pn.get("velocity")
		if Vector2(v.x, v.z).length() > 0.5:
			heading = v
	var near := {"pos": me, "min": float(T.assist_min), "max": float(T.assist_max), "dir": heading,
		"cone": float(T.assist_cone_deg), "spacing": float(T.assist_spacing)}
	if not _respawn(slot, now_s(), near):
		near.erase("dir")      # nothing ahead: anywhere in the band
		if not _respawn(slot, now_s(), near):
			# no curated spot in the band (sparse family / map edge): add a few valid spots there and try again
			if _extend_spots(family, me, float(T.assist_min), float(T.assist_max)) == 0 or not _respawn(slot, now_s(), near):
				return false
	_broadcast_state()
	return true

## Client: once every assist_poll_s, for each running tonic.
func _assist_poll() -> void:
	var T := _CD.TUNING
	var me := Net.local_player()
	if me == null:
		return
	for fam in _CT.families():
		var a: Dictionary = _CT.active[fam]
		if int(a.get("finds", 0)) >= int(T.assist_min_finds):
			continue
		var since := _CT.now() - maxf(float(a.get("start", 0.0)), float(a.get("last_find", 0.0)))
		if since < float(T.assist_after_s):
			continue
		var tracked := false
		for id in ready_slots(fam):
			if _flat_d(slot_world_pos(id), me.global_position) <= float(T.assist_max):
				tracked = true
				break
		if not tracked:
			request_assist(fam)

# ---------------------------------------------------------------- soft pity (SPEC v19.1)
var _pity_cool: Dictionary = {}    # "peer|family" -> time when pity may fire again

## Client: I've been actively gathering in `family` for `active_s` without a rare.
func report_pity(family: String, active_s: float) -> void:
	if Net.is_host():
		host_pity(Net.my_id(), family, active_s)
	else:
		_req_pity.rpc_id(1, family, active_s)

@rpc("any_peer", "call_remote", "reliable")
func _req_pity(family: String, active_s: float) -> void:
	if Net.is_host() and _auth_ok(multiplayer.get_remote_sender_id(), "rare_pity", 0.05, 2.0):
		host_pity(multiplayer.get_remote_sender_id(), family, active_s)

static func pity_chance(active_s: float) -> float:
	var T := _CD.TUNING
	var over := (active_s - float(T.pity_start_s)) / 60.0
	return clampf(over * float(T.pity_rate_per_min), 0.0, float(T.pity_max_chance))

## Host: maybe spawn (or move an unseen one) into the player's wider area. Returns true if it did.
func host_pity(peer: int, family: String, active_s: float, force := false) -> bool:
	if not _CD.enabled(family):
		return false
	var key := "%d|%s" % [peer, family]
	var t := now_s()
	if t < float(_pity_cool.get(key, 0.0)) and not force:
		return false
	if not force and _rng.randf() >= pity_chance(active_s):
		return false
	var pn = Net.player_nodes.get(peer)
	if not is_instance_valid(pn):
		return false
	var T := _CD.TUNING
	var near := {"pos": (pn as Node3D).global_position, "min": float(T.pity_near_min), "max": float(T.pity_near_max)}
	var slot := ""
	for id in slots():
		var s: Dictionary = slots()[id]
		if String(s.fam) == family and int(s.live) == 0:
			slot = id
			break
	if slot == "" or live_count(family) >= _CD.live_cap(maxi(1, Net.players.size())):
		# all up: move the live one that nobody is near (>= 150 m from every player)
		var best := -1.0
		slot = ""
		for id in slots():
			var s: Dictionary = slots()[id]
			if String(s.fam) != family or int(s.live) != 1:
				continue
			var d := INF
			for q in _player_positions():
				d = minf(d, _flat_d(slot_pos(s), q))
			if d >= 150.0 and d > best:
				best = d
				slot = id
		if slot == "":
			return false
	if not _respawn(slot, t, near):
		if _extend_spots(family, near.pos, float(near.min), float(near.max)) == 0 or not _respawn(slot, t, near):
			return false
	_pity_cool[key] = t + 600.0
	_broadcast_state()
	return true

func _min_player_dist(p: Vector3) -> float:
	var d := INF
	for pid in Net.player_nodes:
		var n = Net.player_nodes[pid]
		if is_instance_valid(n):
			d = minf(d, (n as Node3D).global_position.distance_to(p))
	return d

# ====================================================================== replication
func _broadcast_state() -> void:
	var json := JSON.stringify(slots())
	if _is_offline():
		_apply_state()
		return
	_rpc_state.rpc(json)

@rpc("authority", "call_local", "reliable")
func _rpc_state(json: String) -> void:
	if not Net.is_host():
		var d = JSON.parse_string(json)
		if d is Dictionary:
			GameState.world["rare_nodes"] = {"slots": d}
	_apply_state()

func _on_peer_ready(peer_id: int) -> void:
	if Net.is_host() and not _is_offline():
		_rpc_state.rpc_id(peer_id, JSON.stringify(slots()))
		_rpc_party.rpc_id(peer_id, _CP.to_json())

func _is_offline() -> bool:
	var p := multiplayer.multiplayer_peer
	return p == null or p is OfflineMultiplayerPeer

## Builds / moves / shows every slot's node from GameState.world.rare_nodes (every peer).
func _apply_state() -> void:
	if res == null or not ("nodes" in res):
		return
	for id in slots():
		var s: Dictionary = slots()[id]
		var fam := String(s.fam)
		if not _CD.FAMILIES.has(fam):
			continue
		var f: Dictionary = _CD.FAMILIES[fam]
		var live := int(s.live)
		if live == 0 and int(s.get("spot", -1)) < 0 and not (res.nodes.has(id) or spot_nodes.has(id)):
			continue      # a slot that has never been up: build its node only when it first appears
		match String(f.kind):
			"tree", "rock":
				var n: ResourceNode = res.nodes.get(id)
				if n == null:
					n = _make_resource_node(id, fam)
				if live == 1:
					# revive only when the host moved it here, or it is waiting on OUR timer (BIG); never undo a
					# fresh fell/despawn that the host tick hasn't recorded yet
					var moved := n.position.distance_to(slot_pos(s)) > 0.05
					var ours := int(GameState.world.get("nodes", {}).get(id, BIG)) >= BIG
					var in_grace: bool = GameState.world.get("node_grace", {}).has(id)
					if moved or (n.state != ResourceNode.READY and ours and not in_grace):
						GameState.world.get("nodes", {}).erase(id)
						GameState.world.get("node_grace", {}).erase(id)
						n.position = slot_pos(s)
						n.harvested_by.clear()
						n.set_state(ResourceNode.READY, false)
				elif live == 0:
					GameState.world["nodes"][id] = BIG
					if n.state != ResourceNode.GONE:
						n.set_state(ResourceNode.GONE, false)
			"bug", "creature":
				var sp = spot_nodes.get(id)
				if sp == null:
					sp = (RareBug if String(f.kind) == "bug" else RareCreature).new()
					sp.setup(id, fam)
					add_child(sp)
					spot_nodes[id] = sp
				sp.position = slot_pos(s)
				sp.harvested_by = Array(s.get("who", []))
				sp.set_state([_CRS.GONE, _CRS.READY, _CRS.GRACE][clampi(live, 0, 2)])

func _make_resource_node(id: String, fam: String) -> ResourceNode:
	var f: Dictionary = _CD.FAMILIES[fam]
	var n: ResourceNode = (RareTree if String(f.kind) == "tree" else RareRock).new()
	n.set("family", fam)
	n.setup(id, "rare_" + fam, _CRL.node_def(fam), res)
	n.position = slot_pos(slots()[id])
	var holder: Node = res.get_node_or_null("Nodes")
	if holder == null:
		holder = res
	holder.add_child(n)
	res.nodes[id] = n
	return n

# ====================================================================== bug / creature harvest (host-authoritative)
func request_spot_harvest(id: String) -> void:
	if Net.is_host():
		_host_spot_harvest(id, Net.my_id())
	else:
		_req_spot_harvest.rpc_id(1, id)

@rpc("any_peer", "call_remote", "reliable")
func _req_spot_harvest(id: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	var s: Dictionary = slots().get(id, {})
	if not Net.is_host() or s.is_empty():
		return
	# SPEC v27 M5: rate + range on the host's trusted position (net reach 3 m + latency slack)
	var reach := float(_CD.FAMILIES.get(String(s.fam), {}).get("reach", 3.0)) + 3.0
	if not _auth_ok(peer, "rare_spot", 2.0, 3.0, slot_pos(s), reach):
		return
	_host_spot_harvest(id, peer)

## SPEC v27 host checks through the Authority autoload when it exists (looked up, so Content parses without it).
func _auth_ok(peer: int, key: String, per_sec: float, burst: float, pos = null, radius := 0.0) -> bool:
	var A := get_node_or_null("/root/Authority")
	if A == null:
		return true
	if not A.rate(peer, key, per_sec, burst, "content"):
		return false
	if pos is Vector3 and not A.near(peer, pos, radius, "content"):
		return false
	return true

func _host_spot_harvest(id: String, peer: int, who_override: Array = []) -> void:
	var s: Dictionary = slots().get(id, {})
	if s.is_empty():
		return
	var who: Array = Array(s.get("who", []))
	if int(s.live) == 1:
		who = who_override if not who_override.is_empty() else [peer]
		s.live = 2
		s.who = who
		s.grace_until = now_s() + float(_CD.TUNING.grace_s)
		_broadcast_state()
		_spot_event("deplete", id, peer, who)
	elif int(s.live) == 2 and not (peer in who):
		who.append(peer)
		s.who = who
		_broadcast_state()
		_spot_event("take", id, peer, who)

func _spot_event(action: String, id: String, peer: int, who: Array) -> void:
	if _is_offline():
		_rpc_spot(action, id, peer, who)
	else:
		_rpc_spot.rpc(action, id, peer, who)

@rpc("authority", "call_local", "reliable")
func _rpc_spot(action: String, id: String, peer: int, who: Array) -> void:
	var sp = spot_nodes.get(id)
	if sp == null:
		return
	sp.harvested_by = who.duplicate()
	match action:
		"deplete":
			sp.set_state(_CRS.GRACE)
			_CL.on_deplete(sp, who, peer)
		"take":
			_CL.on_grace_take(sp, peer)

## SPEC v21 hunting leniency (hook for the future bow). A shot landing within the family's `leniency` metres of the
## creature makes `peer` a contributor; a direct hit also does damage. When it drops, every contributor gets loot.
func report_shot(id: String, land_pos: Vector3, hit: bool, dmg := 1.0) -> void:
	if Net.is_host():
		host_shot(id, Net.my_id(), land_pos, hit, dmg)
	else:
		_req_shot.rpc_id(1, id, land_pos, hit, dmg)

@rpc("any_peer", "call_remote", "reliable")
func _req_shot(id: String, land_pos: Vector3, hit: bool, dmg: float) -> void:
	var s: Dictionary = slots().get(id, {})
	# SPEC v27 M5: a bow shot can land far away, but the shooter must be within bow range of the animal
	if Net.is_host() and not s.is_empty() and _auth_ok(multiplayer.get_remote_sender_id(), "rare_shot", 3.0, 4.0, slot_pos(s), 45.0):
		host_shot(id, multiplayer.get_remote_sender_id(), land_pos, hit, clampf(dmg, 0.0, 4.0))

static func is_contributing_shot(animal_pos: Vector3, land_pos: Vector3, leniency: float, hit: bool) -> bool:
	if hit:
		return true
	var d := land_pos - animal_pos
	return Vector2(d.x, d.z).length() <= leniency and absf(d.y) <= leniency + 1.0

## Returns true when the creature dropped from this shot.
func host_shot(id: String, peer: int, land_pos: Vector3, hit: bool, dmg := 1.0) -> bool:
	var s: Dictionary = slots().get(id, {})
	if s.is_empty() or int(s.live) != 1:
		return false
	var f: Dictionary = _CD.FAMILIES[s.fam]
	if not is_contributing_shot(slot_pos(s), land_pos, float(f.get("leniency", 2.5)), hit):
		return false
	var contrib: Array = Array(s.get("contrib", []))
	if not (peer in contrib):
		contrib.append(peer)
	s.contrib = contrib
	if hit:
		s.hp = float(s.get("hp", f.get("hp", 3.0))) - dmg
		if float(s.hp) <= 0.0:
			_host_spot_harvest(id, peer, contrib)
			return true
	return false

# ====================================================================== fishing: Moonscale from the rare shoal
func _on_fish_landed(info: Dictionary) -> void:
	var pid := String(info.get("pool_id", ""))
	if pid == "" or _pool_granted.has(pid):
		return
	for id in slots():
		var s: Dictionary = slots()[id]
		if String(s.get("pool", "")) == pid and String(s.fam) == "fishing":
			_pool_granted[pid] = true
			var f: Dictionary = _CD.FAMILIES.fishing
			var r := {"items": [[String(f.material), randi_range(int(f.mat_min), int(f.mat_max))]], "rares": [],
				"skill": "fishing", "xp": int(f.xp)}
			var me := Net.local_player()
			var pos: Vector3 = me.global_position if me else slot_world_pos(id)
			_CL.grant(r, pos, true)
			if _CP.in_party(Net.my_id()):
				share_loot(id, r, [Net.my_id()], pos)
			return

# ====================================================================== party loot relay (SPEC v21)
func share_loot(node_id: String, result: Dictionary, who: Array, pos: Vector3) -> void:
	if Net.is_host():
		host_share(Net.my_id(), node_id, JSON.stringify(result), who, pos)
	else:
		_req_share.rpc_id(1, node_id, JSON.stringify(result), who, pos)

@rpc("any_peer", "call_remote", "reliable")
func _req_share(node_id: String, json: String, who: Array, pos: Vector3) -> void:
	var A := get_node_or_null("/root/Authority")   # SPEC v27 (looked up, so Content still parses without that autoload)
	if Net.is_host() and json.length() <= 4000 and (A == null or A.rate(multiplayer.get_remote_sender_id(), "share", 4.0, 8.0, "party_loot")):
		host_share(multiplayer.get_remote_sender_id(), node_id, json, who, pos)

## Host: copy `sharer`'s result to their present party members. Returns the recipients (tests).
## SPEC v27: the result is rolled on the sharer's machine, so the host checks it before copying it into anyone
## else's bag: the sharer really harvested this node (this cycle), shares it once, and the loot is something this
## node can drop in sane amounts. The "near" test uses the node's own position, never the client's.
func host_share(sharer: int, node_id: String, json: String, who: Array, pos: Vector3) -> Array:
	var chk := _share_check(sharer, node_id, json)
	if chk.is_empty():
		return []
	pos = chk.pos
	json = chk.json
	var positions := {}
	for pid in Net.player_nodes:
		var n = Net.player_nodes[pid]
		if is_instance_valid(n):
			positions[int(pid)] = (n as Node3D).global_position
	var recips := _CL.recipients(sharer, who, pos, positions)
	for r in recips:
		var p := int(r[0])
		_mark_harvested(node_id, p)
		if p == Net.my_id():
			_rpc_grant(node_id, json, bool(r[1]), Net.player_name(sharer))
		elif not _is_offline() and p in multiplayer.get_peers():
			_rpc_grant.rpc_id(p, node_id, json, bool(r[1]), Net.player_name(sharer))
	return recips

const SHARE_MAX_STACK := 12           # SPEC v27 party-loot sanity: per item stack in one shared result
const SHARE_MAX_STACKS := 6
const SHARE_MAX_XP := 400
const SHARE_RANGE_M := 60.0           # fishing-pool shares: the sharer must be this close to the pool
var _shared: Dictionary = {}           # "sharer|node|cycle" -> true (one share per harvest)

## {} = reject (and flag). Else {"pos": node position, "json": the cleaned result}.
func _share_check(sharer: int, node_id: String, json: String) -> Dictionary:
	var A := get_node_or_null("/root/Authority")
	var gr: Dictionary = GameState.world.get("node_grace", {})
	var s: Dictionary = slots().get(node_id, {})
	var cycle := ""
	var npos = null
	if res and "nodes" in res and res.nodes.has(node_id) and is_instance_valid(res.nodes[node_id]):
		npos = (res.nodes[node_id] as Node3D).global_position
	if gr.has(node_id):
		if not _has_peer(gr[node_id].get("who", []), sharer):
			return _share_reject(A, sharer, "share from a node they didn't harvest")
		cycle = "g%d" % int(gr[node_id].get("until", 0))
	elif not s.is_empty() and int(s.get("live", 0)) == 2 and _has_peer(s.get("who", []), sharer):
		cycle = "s%d" % int(s.get("born", 0))
	elif not s.is_empty() and String(s.get("fam", "")) == "fishing" and String(s.get("pool", "")) != "":
		cycle = "p%d" % int(s.get("born", 0))
		if A and not A.near(sharer, slot_pos(s), SHARE_RANGE_M, "party_loot"):
			return {}
	else:
		return _share_reject(A, sharer, "share from a node that isn't in a harvest window")
	if npos == null:
		npos = slot_pos(s) if not s.is_empty() else null
	if npos == null:
		var b = Net.player_nodes.get(sharer, null)
		npos = (b as Node3D).global_position if b is Node3D and is_instance_valid(b) else Vector3.ZERO
	var key := "%d|%s|%s" % [sharer, node_id, cycle]
	if _shared.has(key):
		return _share_reject(A, sharer, "same harvest shared twice")
	var r = JSON.parse_string(json)
	if not (r is Dictionary):
		return _share_reject(A, sharer, "bad loot")
	var allow := _share_allowed(node_id, s)
	var items: Array = r.get("items", []) if r.get("items", []) is Array else []
	var rares: Array = r.get("rares", []) if r.get("rares", []) is Array else []
	if items.size() > SHARE_MAX_STACKS or rares.size() > 3 or int(r.get("xp", 0)) > SHARE_MAX_XP or int(r.get("xp", 0)) < 0:
		return _share_reject(A, sharer, "loot too large")
	for it in items:
		if not (it is Array) or it.size() < 2 or not allow.items.has(String(it[0])) or int(it[1]) < 1 or int(it[1]) > SHARE_MAX_STACK:
			return _share_reject(A, sharer, "loot this node can't drop: %s" % str(it).left(60))
	for rr in rares:
		if not allow.rares.has(String(rr)):
			return _share_reject(A, sharer, "rare this node can't drop: %s" % String(rr).left(40))
	_shared[key] = true
	if _shared.size() > 5000:
		_shared.clear()
	return {"pos": npos, "json": JSON.stringify({"items": items, "rares": rares, "skill": String(r.get("skill", "")), "xp": int(r.get("xp", 0))})}

func _share_reject(A: Node, sharer: int, why: String) -> Dictionary:
	if A: A.flag(sharer, "party_loot", why)
	return {}

static func _has_peer(arr, peer: int) -> bool:
	if not (arr is Array): return false
	for p in arr:
		if int(p) == peer: return true
	return false

## What a node can drop: its own table when known (normal nodes), else every gatherable drop + rare + family material.
func _share_allowed(node_id: String, s: Dictionary) -> Dictionary:
	var items := {}
	var rares := {}
	var kind := node_id.substr(0, node_id.rfind("_")) if node_id.rfind("_") > 0 else node_id
	if GameplayNodeDefs.DEFS.has(kind) and s.is_empty():
		for d in GameplayNodeDefs.DEFS[kind].get("drops", []): items[String(d[0])] = true
		for x in GameplayNodeDefs.RARE.get(kind, []): rares[String(x[0])] = true
		for x in rares: items[x] = true
		return {"items": items, "rares": rares}
	for k in GameplayNodeDefs.DEFS:
		for d in GameplayNodeDefs.DEFS[k].get("drops", []): items[String(d[0])] = true
	for k in GameplayNodeDefs.RARE:
		for x in GameplayNodeDefs.RARE[k]: rares[String(x[0])] = true
	for f in _CD.FAMILIES:
		var m := String(_CD.FAMILIES[f].get("material", ""))
		if m != "": items[m] = true
	for x in rares: items[x] = true
	return {"items": items, "rares": rares}

@rpc("authority", "call_remote", "reliable")
func _rpc_grant(node_id: String, json: String, with_xp: bool, from_name: String) -> void:
	var r = JSON.parse_string(json)
	if not (r is Dictionary):
		return
	var s: Dictionary = slots().get(node_id, {})
	if String(s.get("pool", "")) != "":
		_pool_granted[String(s.pool)] = true
	var me := Net.local_player()
	_CL.grant(r, me.global_position if me else Vector3.ZERO, with_xp, from_name)

## A party member who received a copy can't also take their own share in the window.
func _mark_harvested(node_id: String, peer: int) -> void:
	var gr: Dictionary = GameState.world.get("node_grace", {})
	if gr.has(node_id):
		var who: Array = gr[node_id].who
		if not (peer in who):
			who.append(peer)
			if _is_offline():
				_rpc_mark(node_id, peer)
			else:
				_rpc_mark.rpc(node_id, peer)
		return
	var s: Dictionary = slots().get(node_id, {})
	if not s.is_empty() and int(s.live) == 2:
		var w: Array = Array(s.get("who", []))
		if not (peer in w):
			w.append(peer)
			s.who = w
			_broadcast_state()

@rpc("authority", "call_local", "reliable")
func _rpc_mark(node_id: String, peer: int) -> void:
	var gr: Dictionary = GameState.world.get("node_grace", {})
	if gr.has(node_id) and not (peer in gr[node_id].who):
		gr[node_id].who.append(peer)
	if res and "nodes" in res and res.nodes.has(node_id):
		var n: ResourceNode = res.nodes[node_id]
		if not (peer in n.harvested_by):
			n.harvested_by.append(peer)

# ====================================================================== party (host-authoritative)
## Chat commands (UI calls this from its chat box): /invite <name>, /accept, /decline, /leave, /party.
## Returns true if the text was a party command.
static func handle_chat(text: String) -> bool:
	var m := instance()
	var t := text.strip_edges()
	var low := t.to_lower()
	if m == null or not low.begins_with("/"):
		return false
	if low.begins_with("/invite "):
		m.invite_name(t.substr(8).strip_edges())
	elif low == "/accept":
		m.accept()
	elif low == "/decline":
		m.decline()
	elif low == "/leave":
		m.leave()
	elif low == "/party":
		var names: Array = []
		for p in _CP.members(Net.my_id()):
			names.append(Net.player_name(p))
		Events.toast.emit("Party: " + (", ".join(names) if names.size() > 1 else "you're not in a party (/invite <name>)"), "info")
	else:
		return false
	return true

func invite_name(n: String) -> void:
	for pid in Net.players:
		if String(Net.players[pid].get("name", "")).to_lower() == n.to_lower():
			invite(int(pid))
			return
	Events.toast.emit("No player called %s here." % n, "warn")

func invite(peer: int) -> void:
	_party_req("invite", peer)

func accept() -> void:
	if _pending_invite_from == 0:
		Events.toast.emit("No party invite to accept.", "info")
		return
	_party_req("accept", _pending_invite_from)
	_pending_invite_from = 0

func decline() -> void:
	_pending_invite_from = 0

func leave() -> void:
	_party_req("leave", 0)

func _party_req(action: String, arg: int) -> void:
	if Net.is_host():
		host_party(Net.my_id(), action, arg)
	else:
		_req_party.rpc_id(1, action, arg)

@rpc("any_peer", "call_remote", "reliable")
func _req_party(action: String, arg: int) -> void:
	if Net.is_host() and _auth_ok(multiplayer.get_remote_sender_id(), "party", 1.0, 4.0):
		host_party(multiplayer.get_remote_sender_id(), action, arg)

func host_party(peer: int, action: String, arg: int) -> String:
	var err := ""
	match action:
		"invite":
			err = _CP.host_invite(peer, arg)
			if err == "":
				_party_note(arg, "%s invited you to a party. Type /accept to join." % Net.player_name(peer), peer)
				_party_note(peer, "Invited %s to your party." % Net.player_name(arg), 0)
		"accept":
			err = _CP.host_accept(peer, arg)
			if err == "":
				for m in _CP.members(peer):
					_party_note(int(m), "%s joined the party." % Net.player_name(peer), 0)
		"leave":
			var was := _CP.members(peer)
			_CP.host_leave(peer)
			for m in was:
				_party_note(int(m), "%s left the party." % Net.player_name(peer), 0)
	if err != "":
		_party_note(peer, err, 0)
	else:
		_broadcast_party()
	return err

func _party_note(to: int, text: String, invite_from: int) -> void:
	if to == Net.my_id() or _is_offline():
		_rpc_party_note(text, invite_from)
	else:
		_rpc_party_note.rpc_id(to, text, invite_from)

@rpc("authority", "call_remote", "reliable")
func _rpc_party_note(text: String, invite_from: int) -> void:
	if invite_from != 0:
		_pending_invite_from = invite_from
	Events.toast.emit(text, "info")

func _broadcast_party() -> void:
	if _is_offline():
		return
	_rpc_party.rpc(_CP.to_json())

@rpc("authority", "call_remote", "reliable")
func _rpc_party(json: String) -> void:
	_CP.from_json(json)

func _on_players_changed() -> void:
	if Net.is_host():
		var present: Array = []
		for p in Net.players:
			present.append(int(p))
		if present.is_empty():
			present = [Net.my_id()]
		if _CP.host_prune(present):
			_broadcast_party()

# ====================================================================== tonics
func _on_use_item(item_id: String, player: Node3D) -> void:
	if not _CD.TONICS.has(item_id) or player == null or player != Net.local_player():
		return
	drink(item_id, player)

func drink(item_id: String, player: Node3D = null) -> bool:
	var fam: String = _CD.TONICS[item_id].family
	if not _CD.enabled(fam):
		Events.toast.emit("Nothing to track yet: %s is coming soon." % String(_CD.FAMILIES[fam].skill).capitalize(), "info")
		return false
	if not Inventory.remove(item_id, 1):
		return false
	_CT.drink(item_id)
	var f: Dictionary = _CD.FAMILIES[fam]
	Events.toast.emit("%s: %ss within %d m show on your compass." % [ItemDB.display_name(item_id), String(f.name),
		int(_CT.range_of(fam))], "good")
	if player:
		Sfx.play("eat", player.global_position)
		GameplayFx.burst(player.global_position + Vector3(0, 1.4, 0), "sparkle", Color(f.get("glow", Color.WHITE)), 12, 0.9)
		if player.has_method("play_action") and not player.is_busy():
			player.play_action("Use_Item", -1, "")
	return true

# ====================================================================== compass feed
## Markers for the compass, in world space: [{kind, pos, range, id}]. Cheap; the compass calls it ~4x a second.
func compass_markers() -> Array:
	var out: Array = []
	var T := _CD.TUNING
	var q := get_node_or_null("/root/Main/WorldRoot/Quests")
	if q and q.has_method("waypoint_position"):
		var wp = q.waypoint_position()
		if wp is Vector3:
			out.append({"kind": "quest", "pos": wp, "range": float(T.quest_range), "id": "quest"})
	var w := _world()
	if w and w.has_method("markers"):
		if not has_meta("home_gate"):
			var mk: Dictionary = w.markers()
			set_meta("home_gate", mk.get("home_gate", null))
		var hg = get_meta("home_gate")
		if hg is Vector3:
			out.append({"kind": "home", "pos": hg, "range": float(T.home_range), "id": "home"})
	var me := Net.my_id()
	for p in _CP.members(me):
		if int(p) != me and Net.player_nodes.has(p) and is_instance_valid(Net.player_nodes[p]):
			out.append({"kind": "party", "pos": (Net.player_nodes[p] as Node3D).global_position, "range": float(T.party_range),
				"id": "party_%d" % p, "label": Net.player_name(int(p))})
	for fam in _CT.families():
		var rng := _CT.range_of(fam)
		for id in ready_slots(fam):
			out.append({"kind": String(_CD.FAMILIES[fam].icon), "pos": slot_world_pos(id), "range": rng, "id": id,
				"label": String(_CD.FAMILIES[fam].name)})
	return out

# ====================================================================== HUD mounting
func _mount_ui() -> void:
	var hud := get_node_or_null("/root/Main/WorldRoot/HUD")
	if hud == null or not hud.has_method("get_slot"):
		_mount_tries += 1
		if _mount_tries < 40:
			get_tree().create_timer(0.5).timeout.connect(_mount_ui)
		return
	compass = hud.find_child("Compass", true, false) as Control
	if compass == null:
		compass = UiCompassScript.new()
		compass.name = "Compass"
		hud.add_widget("top_center", compass)
		var box: Node = compass.get_parent()
		box.move_child(compass, 0)
	if hud.find_child("TonicBuffs", true, false) == null:
		buffs = UiTonicBuffs.new()
		buffs.name = "TonicBuffs"
		var layer = hud.get("_hud_widgets")
		(layer if layer is Control else hud.root).add_child(buffs)
