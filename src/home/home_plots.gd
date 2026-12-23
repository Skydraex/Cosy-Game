class_name HomePlots
extends Node3D
## Home plots (DESIGN v12) → node "Home" under WorldRoot, group "home_plots". Plan: team/PLOTS_V12_PLAN.md.
## Every character has one instanced plot, reached through the Home Gate ([E] at the garden gate by the west road, or
## "Go home" on the map / pause menu - SPEC v34: never by walking through anything). This node:
##   * knows which instance each peer is in (`where`, host-authoritative, replicated),
##   * loads a HomePlot scene for every occupied instance (host) / the one you stand in (client),
##   * moves players between the valley and instances with a short fade,
##   * creates a character's plot the first time they go home (no claim step),
##   * keeps the visiting rule (everyone / friends / nobody) and the owner's friends list for the host's check,
##   * keeps a copy of your own plot in your character save (single-player first).
## Plot records themselves stay in GameState.world.plots[str(pid)] (Farm + Housing own their parts of it).

signal plots_changed                  # a plot was created / its visiting rule or friends changed
signal instance_loaded(pid: int)      # a HomePlot scene now exists on this machine
signal instance_unloaded(pid: int)
signal travel_finished(pid: int)      # the LOCAL player arrived (pid, or -1 = the valley)
signal where_changed                  # somebody moved between instances

const VALLEY := -1
const POLICIES := ["everyone", "friends", "nobody"]
const FADE_OUT := 0.35
const FADE_IN := 0.45
const MAX_BLOB_CHARS := 2_000_000

## peer id -> pid (VALLEY when absent). Same on every peer.
var where: Dictionary = {}
## pid -> HomePlot (loaded instances on this machine)
var instances: Dictionary = {}
## True once Farm + Housing run on instanced plots (Stage 2); until then no plot records are created.
var plots_enabled := true

var _travelling := false
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _fade_tween: Tween
var _valley_gate: HomeGate
var _friends_sent := ""
var _poll := 0.0
var _mirror_hash := 0
var _rev_hash: Dictionary = {}          # host: pid -> content hash at the last revision (SPEC v27 M6)
var _pending_friends: Dictionary = {}   # host: owner name -> friends (sent before their plot existed)
var _test_sender := 0

# ================================================================= setup
func _ready() -> void:
	name = "Home"
	add_to_group("home_plots")
	_build_fade()
	_build_valley_gate()
	Net.peer_ready.connect(_on_peer_ready)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	if GameState.has_signal("character_saving"):
		GameState.connect("character_saving", _mirror_to_profile)
	FarmManager.plot_provider = self
	if Net.is_host():
		where[1] = VALLEY
		_migrate_world()
		_hello(1, _profile_blob(), _my_friends())
	else:
		_say_hello.call_deferred()

func _say_hello() -> void:
	_rq_hello.rpc_id(1, _profile_blob(), _my_friends())
	_friends_sent = JSON.stringify(_my_friends())

func _exit_tree() -> void:
	_mirror_to_profile()

func _process(delta: float) -> void:
	_tick_channel(delta)
	_poll += delta
	if _poll < 3.0: return
	_poll = 0.0
	var f := JSON.stringify(_my_friends())
	if f != _friends_sent:
		_friends_sent = f
		_send("_rq_set_friends", [_my_friends()])
	_mirror_to_profile()

# ================================================================= identity helpers
func my_name() -> String:
	var n := String(Net.players.get(Net.my_id(), {}).get("name", ""))
	return n if n != "" else String(GameState.profile.get("name", "Traveller"))

func peer_name(peer: int) -> String:
	if peer == Net.my_id() or peer == 0: return my_name()
	return Net.player_name(peer)

func _peer_of(who: String) -> int:
	for id in Net.players:
		if String(Net.players[id].get("name", "")) == who: return int(id)
	return 0

func is_online(who: String) -> bool:
	return _peer_of(who) != 0

func _my_friends() -> Array:
	var f = GameState.profile.get("friends", [])
	return f if f is Array else []

func _plots() -> Dictionary:
	if not (GameState.world.get("plots", null) is Dictionary): GameState.world["plots"] = {}
	return GameState.world.plots

func _rec(pid: int) -> Dictionary:
	var r = _plots().get(str(pid), null)
	return r if r is Dictionary else {}

func farm() -> Node:
	return get_node_or_null("../Farm")

# ================================================================= public queries
func has_plot(pid: int) -> bool:
	return pid >= 0 and String(_rec(pid).get("owner", "")) != ""

func plot_ids() -> Array:
	var out := []
	for k in _plots():
		if String(k).is_valid_int() and has_plot(int(k)): out.append(int(k))
	out.sort()
	return out

func plot_owner(pid: int) -> String:
	return String(_rec(pid).get("owner", ""))

func plot_of(who: String) -> int:
	if who == "": return -1
	for k in _plots():
		var r = _plots()[k]
		if r is Dictionary and String(r.get("owner", "")) == who and String(k).is_valid_int(): return int(k)
	return -1

func center(pid: int) -> Vector3:
	return Layout.plot_center(pid)

## Where the return gate of a plot stands (quest markers route valley targets through it).
func return_gate_position(pid: int) -> Vector3:
	return center(pid) + Layout.HOME_RETURN_GATE

## Where the Visiting Board of a plot stands.
func board_position(pid: int) -> Vector3:
	return center(pid) + Layout.HOME_BOARD

func pid_of_peer(peer: int) -> int:
	return int(where.get(peer, VALLEY))

func same_instance(peer_a: int, peer_b: int) -> bool:
	return pid_of_peer(peer_a) == pid_of_peer(peer_b)

func current_pid() -> int:
	return pid_of_peer(Net.my_id())

func current_plot_owner() -> String:
	var pid := current_pid()
	return plot_owner(pid) if pid >= 0 else ""

func is_loaded(pid: int) -> bool:
	return instances.has(pid)

func loaded_pids() -> Array:
	return instances.keys()

func is_travelling() -> bool:
	return _travelling

func peers_in(pid: int) -> Array:
	var out := []
	for id in where:
		if int(where[id]) == pid: out.append(int(id))
	return out

func visit_policy(pid: int) -> String:
	var v := String(_rec(pid).get("visit", "everyone"))
	return v if v in POLICIES else "everyone"

## "" when `visitor` may travel to `owner_name`'s plot, else a short friendly reason.
func visit_block_reason(owner_name: String, visitor := "") -> String:
	if visitor == "": visitor = my_name()
	if owner_name == "": return "Pick someone to visit."
	if owner_name == visitor: return ""
	var pid := plot_of(owner_name)
	if pid < 0:
		return "" if is_online(owner_name) else "%s has no home in this valley yet." % owner_name
	match visit_policy(pid):
		"nobody": return "%s isn't taking visitors right now." % owner_name
		"friends":
			var fr = _rec(pid).get("friends", [])
			if not (fr is Array and visitor in fr): return "%s only lets friends visit." % owner_name
	return ""

func can_visit(owner_name: String) -> bool:
	return visit_block_reason(owner_name) == ""

# ================================================================= public actions (local player)
## Through the Home Gate: to your own plot (created on the first trip).
func go_home() -> void:
	_request("home", "")

## From the Visiting Board: to another character's plot, if they allow it.
func visit(owner_name: String) -> void:
	if owner_name == my_name():
		go_home()
		return
	var why := visit_block_reason(owner_name)
	if why != "":
		Events.toast.emit(why, "warn")
		return
	_request("visit", owner_name)

## Through the return gate: back to the valley, in front of the Home Gate.
func leave() -> void:
	_request("valley", "")

## Owner: who may visit your plot. mode: "everyone" | "friends" | "nobody".
func set_visit_policy(mode: String) -> void:
	if mode in POLICIES: _send("_rq_set_policy", [mode])

## Host: send a visitor back to the valley gate (Farm's push_visitor / kick).
func send_peer_to_valley(peer: int) -> void:
	if not Net.is_host() or pid_of_peer(peer) == VALLEY: return
	_move_peer(peer, VALLEY)

## Host (tests / tools): give `owner_name` a plot without travelling. Returns the pid.
func debug_make_plot(owner_name: String) -> int:
	return _ensure_plot(owner_name) if Net.is_host() else -1

# ================================================================= travel
func _request(kind: String, arg: String) -> void:
	if _travelling: return
	var me := _local_player()
	if me == null: return
	_travelling = true
	if me.has_method("set_input_locked"): me.set_input_locked(true)
	_fade_to(1.0, FADE_OUT)
	_send("_rq_travel", [kind, arg])

@rpc("any_peer", "call_remote", "reliable")
func _rq_travel(kind: String, arg: String) -> void:
	if not Net.is_host(): return
	var peer := _sender()
	var who := peer_name(peer)
	var dest := VALLEY
	if kind in ["home", "valley"]:
		var busy := busy_reason(peer)
		if busy != "":
			_to_peer(peer, "_travel_failed", [busy])
			return
	match kind:
		"home":
			dest = _ensure_plot(who)
			if dest < 0:
				_to_peer(peer, "_travel_failed", ["Your home isn't ready yet."])
				return
		"visit":
			var why := visit_block_reason(arg, who)
			if why != "":
				_to_peer(peer, "_travel_failed", [why])
				return
			dest = _ensure_plot(arg) if (plot_of(arg) < 0 and is_online(arg)) else plot_of(arg)
			if dest < 0:
				_to_peer(peer, "_travel_failed", ["%s has no home in this valley yet." % arg])
				return
		"valley":
			dest = VALLEY
		_:
			return
	_move_peer(peer, dest)

## Host: put a peer into an instance and tell everyone.
func _move_peer(peer: int, dest: int) -> void:
	var from := pid_of_peer(peer)
	where[peer] = dest
	if from >= 0: _stamp(from)
	_refresh_instances()
	_sync_where()
	if dest >= 0 and peer != Net.my_id():
		# the traveller gets a fresh copy of the record, whatever it missed while its world was loading
		_to_peer(peer, "_apply_plot", [dest, _rec(dest)])
	_to_peer(peer, "_do_travel", [dest])

@rpc("authority", "call_remote", "reliable")
func _travel_failed(reason: String) -> void:
	Events.toast.emit(reason, "warn")
	_end_travel()

@rpc("authority", "call_remote", "reliable")
func _do_travel(dest: int) -> void:
	_travelling = true
	where[Net.my_id()] = dest
	_refresh_instances()
	where_changed.emit()
	# let the fade reach black before the cut (the host can also move us without a request: start the fade here)
	if _fade_rect.color.a < 0.99:
		if not (_fade_tween and _fade_tween.is_running()): _fade_to(1.0, FADE_OUT)
		await _fade_tween.finished
	if not is_inside_tree(): return
	var me := _local_player()
	if me:
		var at := arrival_point(dest, Net.my_id())
		_teleport(me, at[0], at[1])
	_end_travel()
	travel_finished.emit(dest)
	if dest >= 0:
		var o := plot_owner(dest)
		Events.toast.emit("Welcome home." if o == my_name() else "%s's home" % o, "info")

func _end_travel() -> void:
	_fade_to(0.0, FADE_IN)
	var me := _local_player()
	if me and me.has_method("set_input_locked"): me.set_input_locked(false)
	_travelling = false
	if _valley_gate: _valley_gate.rest()
	for pid in instances:
		instances[pid].rest_gate()

## [position, yaw] where a peer appears after travelling to `dest`.
func arrival_point(dest: int, peer := 1) -> Array:
	if dest >= 0:
		var spread := Vector3(((peer * 7) % 5 - 2) * 0.9, 0, 0)
		return [center(dest) + Layout.HOME_ARRIVE + spread + Vector3(0, 0.05, 0), 0.0]
	if _valley_gate and _valley_gate.is_inside_tree():
		# SPEC v34: back in front of the garden gate, facing the road (never inside the archway)
		var ap := _valley_gate.arrive_point()
		var gw := get_node_or_null("../World")
		if gw and gw.has_method("height_at"): ap.y = gw.height_at(ap.x, ap.z)
		return [ap + Vector3(0, 0.05, 0), _valley_gate.rotation.y]
	var w := get_node_or_null("../World")
	if w and w.has_method("markers") and w.markers().has("home_gate_arrive"):
		var p: Vector3 = w.get_marker("home_gate_arrive")
		var yaw: float = w.get_marker_yaw("home_gate_arrive") if w.has_method("get_marker_yaw") else 0.0
		return [p + Vector3(0, 0.05, 0), yaw]
	return [Layout.SPAWN + Vector3(0, 0.05, 0), 0.0]

func _teleport(p: Node3D, pos: Vector3, yaw: float) -> void:
	if p.has_method("cancel_action"): p.cancel_action()
	p.global_position = pos
	if "velocity" in p: p.velocity = Vector3.ZERO
	if "net_pos" in p: p.net_pos = pos
	if p.has_method("face_towards"): p.face_towards(pos + Vector3(-sin(yaw), 0, -cos(yaw)) * 4.0)
	if "_yaw" in p: p.set("_yaw", yaw)
	p.rotation.y = yaw
	var cam = p.get("camera")
	if cam and cam.has_method("snap"): cam.snap()

func _local_player() -> Node3D:
	var p := Net.local_player()
	if p == null: p = get_tree().get_first_node_in_group("local_player") as Node3D
	return p

# ================================================================= where map + instances
func _on_peer_ready(id: int) -> void:
	if not Net.is_host(): return
	if not where.has(id): where[id] = VALLEY
	if id != Net.my_id(): _to_peer(id, "_apply_count", [plot_count()])
	_sync_where()

func _on_peer_disconnected(id: int) -> void:
	if not Net.is_host() or not where.has(id): return
	var from := pid_of_peer(id)
	where.erase(id)
	if from >= 0: _stamp(from)
	_refresh_instances()
	_sync_where()

func _sync_where() -> void:
	where_changed.emit()
	_to_others("_set_where", [where])

@rpc("authority", "call_remote", "reliable")
func _set_where(w: Dictionary) -> void:
	var mine := current_pid()
	where.clear()
	for k in w: where[int(k)] = int(w[k])
	# my own move is applied by _do_travel (after the fade), never by somebody else's update
	where[Net.my_id()] = mine
	where_changed.emit()

## Host: every occupied instance. Client: the one it stands in.
func _refresh_instances() -> void:
	var want := {}
	if Net.is_host():
		for id in where:
			if int(where[id]) >= 0: want[int(where[id])] = true
	elif current_pid() >= 0:
		want[current_pid()] = true
	for pid in instances.keys():
		if not want.has(pid):
			var n: Node = instances[pid]
			instances.erase(pid)
			instance_unloaded.emit(pid)
			n.queue_free()
	for pid in want:
		if not instances.has(pid):
			var hp := HomePlot.new()
			hp.setup(self, pid)
			add_child(hp)
			instances[pid] = hp
			instance_loaded.emit(pid)

# ================================================================= old saves
## Host, once per world: plots used to sit on the shared map (ids 0-3 at Layout.LEGACY_PLOTS). Owned ones keep their id and
## move to their instance position (only building x/z are absolute); the count of plot ids is rebuilt from the records.
func _migrate_world() -> void:
	var plots := _plots()
	var flags = GameState.world.get("flags", null)
	if not (flags is Dictionary):
		flags = {}
		GameState.world["flags"] = flags
	if not bool(flags.get("plots_v12", false)):
		for i in Layout.LEGACY_PLOTS.size():
			var r = plots.get(str(i), null)
			if not (r is Dictionary): continue
			if String(r.get("owner", "")) == "":
				plots.erase(str(i))
				continue
			_shift_buildings(r, Layout.plot_center(i) - Layout.LEGACY_PLOTS[i])
			var log = r.get("log", [])
			if log is Array:
				for e in log:
					if e is Dictionary: e.erase("undo")     # old positions: nothing to restore to
			if not r.has("visit"): r["visit"] = "everyone"
		flags["plots_v12"] = true
	var n := int(GameState.world.get("home_count", 0))
	for k in plots:
		if String(k).is_valid_int(): n = maxi(n, int(k) + 1)
	GameState.world["home_count"] = n

# ================================================================= plot records (host)
## Host: the plot of `who`, created on the spot if they have none. -1 if it cannot be made.
func _ensure_plot(who: String) -> int:
	if who == "" or not Net.is_host(): return -1
	var pid := plot_of(who)
	if pid >= 0 or not plots_enabled: return pid
	var f := farm()
	if f and f.has_method("ensure_home_plot"):
		# Farm hands out the first free plot of the provider (us); grow the range until one is free
		pid = int(f.ensure_home_plot(who))
		if pid < 0:
			_set_count(plot_count() + 1)
			pid = int(f.ensure_home_plot(who))
	else:
		pid = plot_count()
		_set_count(pid + 1)
		_plots()[str(pid)] = {"owner": who, "tiles": {}, "buildings": {}}
		_to_all("_apply_plot", [pid, _rec(pid)])
		Events.plot_claimed.emit(pid, who)
	if pid < 0: return -1
	var meta := {"visit": "everyone", "friends": _pending_friends.get(who, []), "saved_at": Time.get_unix_time_from_system()}
	_pending_friends.erase(who)
	_to_all("_apply_meta", [pid, meta])
	return pid

## Number of plot ids in use (ids are 0..count-1). Farm's plot_provider contract.
func plot_count() -> int:
	return int(GameState.world.get("home_count", 0))

func plot_center(pid: int) -> Vector3:
	return Layout.plot_center(pid)

func plot_at(pos: Vector3) -> int:
	var pid := Layout.home_cell_at(pos)
	if pid < 0 or pid >= plot_count(): return -1
	var c := Layout.plot_center(pid)
	var h := Layout.PLOT_SIZE * 0.5
	return pid if absf(pos.x - c.x) <= h and absf(pos.z - c.z) <= h else -1

## Edge of the plot that has the entrance (unit vector from the centre): always south.
func plot_gate_dir(_pid: int) -> Vector3:
	return Vector3(0, 0, 1)

## Host: make sure plot ids 0..n-1 exist (Farm's test-only claim path uses this).
func ensure_count(n: int) -> void:
	if Net.is_host() and n > plot_count(): _set_count(n)

func _set_count(n: int) -> void:
	_to_all("_apply_count", [n])

@rpc("authority", "call_remote", "reliable")
func _apply_count(n: int) -> void:
	GameState.world["home_count"] = n
	var f := farm()
	if f and f.has_method("sync_plot_nodes"): f.sync_plot_nodes()
	var h := get_node_or_null("../Housing")
	if h and h.has_method("sync_views"): h.sync_views()

@rpc("authority", "call_remote", "reliable")
func _apply_plot(pid: int, rec: Dictionary) -> void:
	if pid >= plot_count(): _apply_count(pid + 1)
	_plots()[str(pid)] = rec
	plots_changed.emit()
	_rebuild_views(pid)

@rpc("authority", "call_remote", "reliable")
func _apply_meta(pid: int, meta: Dictionary) -> void:
	var r := _rec(pid)
	if r.is_empty(): return
	for k in meta: r[k] = meta[k]
	plots_changed.emit()

func _rebuild_views(pid: int) -> void:
	var f := farm()
	if f and "plot_nodes" in f and pid < f.plot_nodes.size() and f.plot_nodes[pid].has_method("rebuild"):
		f.plot_nodes[pid].rebuild()
	var h := get_node_or_null("../Housing")
	if h and h.has_method("view") and h.view(pid) and h.has_method("house_data"):
		h.view(pid).rebuild(h.house_data(pid))

func _stamp(pid: int) -> void:
	var r := _rec(pid)
	if not r.is_empty(): r["saved_at"] = Time.get_unix_time_from_system()

@rpc("any_peer", "call_remote", "reliable")
func _rq_set_policy(mode: String) -> void:
	if not Net.is_host() or not (mode in POLICIES): return
	var pid := plot_of(peer_name(_sender()))
	if pid >= 0: _to_all("_apply_meta", [pid, {"visit": mode}])

@rpc("any_peer", "call_remote", "reliable")
func _rq_set_friends(list: Array) -> void:
	if not Net.is_host(): return
	_set_friends(peer_name(_sender()), list)

func _set_friends(who: String, list: Array) -> void:
	var clean := []
	for n in list:
		if n is String and n.length() <= 24 and clean.size() < 200: clean.append(n)
	var pid := plot_of(who)
	if pid < 0:
		_pending_friends[who] = clean
	elif JSON.stringify(_rec(pid).get("friends", [])) != JSON.stringify(clean):
		_to_all("_apply_meta", [pid, {"friends": clean}])

# ================================================================= per-character copy (single-player first)
## The local character's plot as stored in the character file: positions relative to the plot centre.
## rev = the host's revision of this plot when it was mirrored; a copy replaces a world's plot only with a higher rev
## (SPEC v27 M6). saved_at is kept for display / old saves only.
func export_home() -> Dictionary:
	var pid := plot_of(my_name())
	if pid < 0: return {}
	var rec: Dictionary = _rec(pid).duplicate(true)
	rec.erase("log")
	rec.erase("saved_at")
	_shift_buildings(rec, -center(pid))
	var h := hash(rec)
	var old := _profile_blob()
	var t := float(old.get("saved_at", 0.0))
	if _mirror_hash == 0 and old.get("plot", null) is Dictionary:
		var op: Dictionary = (old.plot as Dictionary).duplicate(true)
		op.erase("saved_at")
		_mirror_hash = hash(op)
	if h != _mirror_hash or t <= 0.0:
		t = Time.get_unix_time_from_system()
	_mirror_hash = h
	return {"saved_at": t, "rev": int(_rec(pid).get("rev", 0)), "plot": rec}

func _profile_blob() -> Dictionary:
	var b = GameState.profile.get("home", {})
	return b if b is Dictionary else {}

func _mirror_to_profile() -> void:
	if Net.is_host():
		for pid in instances:
			_stamp(pid)
			_bump_rev(int(pid))
	if plot_of(my_name()) < 0: return
	GameState.profile["home"] = export_home()

# ---------------------------------------------------------------- SPEC v27 M6: revision counter, not wall-clock time
## Every plot record carries "rev", raised by the HOST whenever the plot's content changes. A character's copy
## remembers the rev it mirrored; on joining, the copy replaces the world's plot only if its rev is HIGHER.
## (saved_at was this machine's clock: a joiner with a different clock could bring back an older copy and
## duplicate what sits in displays.)
const REV_SKIP := ["log", "saved_at", "rev", "visit", "friends"]

static func content_hash(rec: Dictionary) -> int:
	var r: Dictionary = rec.duplicate(true)
	for k in REV_SKIP: r.erase(k)
	return hash(r)

## Host: raise the plot's revision if its content changed since the last check (first look only records it).
func _bump_rev(pid: int) -> void:
	var r := _rec(pid)
	if r.is_empty(): return
	var h := content_hash(r)
	if _rev_hash.has(pid) and int(_rev_hash[pid]) != h:
		_to_all("_apply_meta", [pid, {"rev": int(r.get("rev", 0)) + 1}])
	_rev_hash[pid] = h

## Host decision for a joiner's plot copy (pure, tested by tests/exploit_suite.gd M6):
## no plot here -> take it; a copy without a revision (old save) or with a rev not above ours -> keep ours.
static func should_import(blob: Dictionary, host_rec: Dictionary) -> bool:
	if not (blob.get("plot", null) is Dictionary): return false
	if host_rec.is_empty(): return true
	if not blob.has("rev"): return false
	return int(blob.rev) > int(host_rec.get("rev", 0))

@rpc("any_peer", "call_remote", "reliable")
func _rq_hello(blob: Dictionary, friends: Array) -> void:
	if Net.is_host(): _hello(_sender(), blob, friends)

## Host: a character arrived with its own copy of its plot. Take it when we have none or ours is older.
func _hello(peer: int, blob: Dictionary, friends: Array) -> void:
	var who := peer_name(peer)
	if plots_enabled and blob.get("plot", null) is Dictionary and JSON.stringify(blob).length() <= MAX_BLOB_CHARS:
		var mine := plot_of(who)
		if should_import(blob, _rec(mine) if mine >= 0 else {}):   # SPEC v27 M6: revision, not clock time
			_import_home(who, blob)
	_set_friends(who, friends)

func _import_home(who: String, blob: Dictionary) -> void:
	var rec: Dictionary = (blob.plot as Dictionary).duplicate(true)
	if not (rec.get("tiles", null) is Dictionary) or not (rec.get("buildings", null) is Dictionary): return
	var pid := plot_of(who)
	if pid < 0:
		pid = _first_free_pid()
	rec["owner"] = who
	rec["saved_at"] = float(blob.get("saved_at", 0.0))
	rec["rev"] = maxi(0, int(blob.get("rev", 0)))
	_rev_hash.erase(pid)
	if not (rec.get("log", null) is Array): rec["log"] = []
	if pid >= plot_count(): _set_count(pid + 1)
	_shift_buildings(rec, center(pid))
	_to_all("_apply_plot", [pid, rec])

func _first_free_pid() -> int:
	for i in plot_count():
		if plot_owner(i) == "": return i
	return plot_count()

## Buildings store world x/z; the character copy stores them relative to the plot centre.
static func _shift_buildings(rec: Dictionary, by: Vector3) -> void:
	var bs = rec.get("buildings", {})
	if not (bs is Dictionary): return
	for uid in bs:
		var b = bs[uid]
		if b is Dictionary and b.has("x") and b.has("z"):
			b["x"] = float(b.x) + by.x
			b["z"] = float(b.z) + by.z

# ================================================================= rpc plumbing
func _sender() -> int:
	if _test_sender != 0: return _test_sender
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else Net.my_id()

## Tests: run a request on the host as if `peer` had sent it.
func as_peer(peer: int, method: String, args: Array) -> void:
	_test_sender = peer
	callv(method, args)
	_test_sender = 0

## Local player → host.
func _send(method: String, args: Array) -> void:
	if Net.is_host(): callv(method, args)
	else: callv("rpc_id", [1, method] + args)

## Host → one peer (itself included).
func _to_peer(peer: int, method: String, args: Array) -> void:
	if peer == Net.my_id() or Net.offline: callv(method, args)
	elif Net.ready_peers.has(peer): callv("rpc_id", [peer, method] + args)

## Host → every peer whose world exists, itself first.
func _to_all(method: String, args: Array) -> void:
	callv(method, args)
	_to_others(method, args)

func _to_others(method: String, args: Array) -> void:
	if Net.offline or not Net.is_host(): return
	for id in Net.ready_peers:
		if id != Net.my_id(): callv("rpc_id", [id, method] + args)

# ================================================================= fade + valley gate
func _build_fade() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 90
	add_child(_fade_layer)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.09, 0.08, 0.11, 0.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)

func _fade_to(alpha: float, secs: float) -> void:
	if _fade_tween: _fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "color:a", alpha, secs)

## SPEC v34 (P83): the village archway is just an archway now. The Home Gate is a small garden gate in a hedge beside the
## road just outside the arch, used with [E]. World's marker `home_garden_gate` places it when World builds the final
## structure (World then also builds the model: we only add the interaction); until then it goes 6 m out along the
## road and 6.5 m to the side of the arch (`home_gate` marker = arch centre, yaw = way out), facing the road.
const GATE_OUT := 6.0
const GATE_SIDE := 6.5
func _build_valley_gate() -> void:
	var w := get_node_or_null("../World")
	if w == null or not w.has_method("markers"): return
	var m: Dictionary = w.markers()
	var pos := Vector3(-48, 0, 0)
	var yaw := PI * 0.5
	var world_built := m.has("home_garden_gate")
	if world_built:
		pos = m["home_garden_gate"]
		yaw = w.get_marker_yaw("home_garden_gate") if w.has_method("get_marker_yaw") else yaw
	else:
		if m.has("home_gate"):
			var arch: Vector3 = m["home_gate"]
			var ayaw: float = w.get_marker_yaw("home_gate") if w.has_method("get_marker_yaw") else yaw
			var out := Vector3(-sin(ayaw), 0, -cos(ayaw))          # the way out through the arch (marker yaw: front -Z)
			var side := Vector3(-out.z, 0, out.x)
			pos = arch + out * GATE_OUT + side * GATE_SIDE
			yaw = atan2(side.x, side.z)                            # front (-Z) looks back at the road
		if w.has_method("height_at"): pos.y = w.height_at(pos.x, pos.z)
	_valley_gate = HomeGate.new()
	_valley_gate.setup(self, "home", not world_built)
	_valley_gate.position = pos
	_valley_gate.rotation.y = yaw
	add_child(_valley_gate)

## SPEC v34: where the valley Home Gate stands (quests' waypoint, the map, arrivals).
func valley_gate_position() -> Vector3:
	return _valley_gate.global_position if _valley_gate and _valley_gate.is_inside_tree() else Vector3.INF

func valley_gate() -> HomeGate:
	return _valley_gate

# ================================================================= SPEC v34: "Go home" / "Return to village" from anywhere
## A 1.5 s channel (cozy swirl around you) that cancels if you move; then the same server-validated travel as the gate.
## From the valley it goes home; inside a plot it returns to the village. Used by the M map and the pause menu.
const CHANNEL_SECS := 1.5
signal channel_changed(active: bool)
var _channel_t := -1.0
var _channel_from := Vector3.ZERO
var _channel_kind := ""
var _swirl: Node3D = null

func channel_label() -> String:
	return "Return to village" if current_pid() >= 0 else "Go home"

func is_channeling() -> bool:
	return _channel_t >= 0.0

func start_channel() -> bool:
	if _travelling or is_channeling(): return false
	var me := _local_player()
	if me == null: return false
	_channel_kind = "valley" if current_pid() >= 0 else "home"
	_channel_t = 0.0
	_channel_from = me.global_position
	_swirl = _make_swirl()
	me.add_child(_swirl)
	channel_changed.emit(true)
	return true

func cancel_channel(why := "") -> void:
	if not is_channeling(): return
	_channel_t = -1.0
	if _swirl and is_instance_valid(_swirl): _swirl.queue_free()
	_swirl = null
	if why != "": Events.toast.emit(why, "info")
	channel_changed.emit(false)

func _tick_channel(delta: float) -> void:
	if not is_channeling(): return
	var me := _local_player()
	if me == null:
		cancel_channel()
		return
	# cancels when YOU move (movement keys or jump), or if something carries you away; settling/sliding a few cm doesn't
	var moved := Vector2(me.global_position.x - _channel_from.x, me.global_position.z - _channel_from.z).length()
	var wants := Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.2 or Input.is_action_pressed("jump")
	if wants or moved > 0.75:
		cancel_channel("Stand still to travel.")
		return
	_channel_t += delta
	if _swirl and is_instance_valid(_swirl):
		_swirl.rotation.y += delta * (3.0 + _channel_t * 4.0)
		var k := clampf(_channel_t / CHANNEL_SECS, 0.0, 1.0)
		_swirl.scale = Vector3.ONE * (0.6 + 0.5 * k)
	if _channel_t >= CHANNEL_SECS:
		var kind := _channel_kind
		cancel_channel()
		if kind == "home": go_home()
		else: leave()

## Soft ring of warm sparkles that spirals up around the player.
func _make_swirl() -> Node3D:
	var root := Node3D.new()
	root.name = "HomeSwirl"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.86, 0.55, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.45)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 14:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		sm.radial_segments = 8
		sm.rings = 4
		mi.mesh = sm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * float(i) / 14.0
		mi.position = Vector3(cos(a) * 0.8, 0.2 + float(i) * 0.12, sin(a) * 0.8)
		root.add_child(mi)
	return root

## Host: why `peer` may not travel right now ("" = fine). SPEC v34: never mid-trade or mid-event.
func busy_reason(peer: int) -> String:
	var who := peer_name(peer)
	var social := get_node_or_null("../Social")
	if social and "booths" in social:
		var booths = social.get("booths")
		if booths is Dictionary:
			for i in booths:
				var b = booths[i]
				if b is Dictionary and (String(b.get("a", "")) == who or String(b.get("b", "")) == who) and who != "":
					return "Finish your trade first."
	var ev := get_node_or_null("../Events")
	if ev and ev.has_method("active_events"):
		var st = GameState.world.get("events", {})
		if st is Dictionary:
			for u in st.get("active", {}):
				var d = st.active[u].get("data", {})
				if d is Dictionary and int(d.get("carrier", 0)) == peer and peer != 0:
					return "You're carrying something for an event: finish that first."
	return ""
