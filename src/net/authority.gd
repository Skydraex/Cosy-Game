extends Node
const PerfSpans = preload("res://src/debug/perf_spans.gd")   # telemetry per-system time (Performance, P33)
## Authority (autoload "Authority") - SPEC v27 anti-cheat / anti-dupe. Owner: Security.
##
## ONE place for server-side validation, so the host today and a dedicated server tomorrow run the same code.
## Every economy RPC handler on the authority should call these before it changes state:
##   Authority.peer_ok(peer)                       the sender is a registered player (or the host itself)
##   Authority.rate(peer, key, per_sec, burst)     token-bucket rate limit (rapid clicks, spam, scripted loops)
##   Authority.once(peer, rid)                     request id seen before (in a window)? -> false = replay, drop it
##   Authority.qty_ok(n, hi) / clamp_qty(n, hi)    quantity bounds (no zero, negative, huge or overflowing amounts)
##   Authority.item_ok(id)                         a real item id
##   Authority.near(peer, pos, radius)             range check against the host's TRUSTED position of that player
##   Authority.flag(peer, sys, why)                log a rejected / suspicious request (never kicks)
## Transfers that move items between a client-owned bag and host-held state (storage pool, displays, boxes...)
## use the journaled handshake (exactly-once, crash safe, see AuthClient):
##   client: Authority.deposit(sys, op, args, items)  -> host handler registered with Authority.register(sys, fn)
##   host:   Authority.grant(peer, sys, payload)       -> parked in world.authority.outbox until the client acks
## Host -> remote messages that hand items out are only sent AFTER the world that records the change has been
## saved (write-ahead, Authority.after_commit), so a host crash can never leave the items in both places.
## Movement: the host watches every remote player's position (speed + teleport sanity); see _physics_process.
##
## Honest limit (SPEC v27): in peer-hosted co-op the HOST's machine is the authority and could be modified, and bags
## are still client-owned. See team/SECURITY_AUDIT.md for what that means and the dedicated-server path.

signal flagged(peer: int, sys: String, why: String)

const AuthClient := preload("res://src/net/authority_client.gd")

const LOG_MAX := 500
const SEEN_WINDOW_MS := 10 * 60 * 1000       # request ids remembered this long (replays inside it are dropped)
const SEEN_MAX := 20000
const TX_KEEP_S := 7 * 24 * 3600             # decided transactions remembered (reconnect recovery)
const TX_MAX := 20000
const MAX_QTY := 999 * 400                   # largest single transfer anything in the game can need
const RANGE_TOL := 2.0                       # metres of lag slack on every range check

# movement sanity (host, remote players only)
const MOVE_SAMPLE_S := 0.1
const MOVE_WINDOW_S := 2.0
const MOVE_MAX_SPEED := 9.5                  # m/s averaged over the window (sprint is 6.5; slack for slopes/jumps/lag)
const MOVE_SLACK_M := 3.0
const TELEPORT_M := 15.0                     # a single-sample jump this far = a teleport (travel, interiors, respawn)
const TELEPORT_SETTLE_S := 2.0               # after an unexplained teleport, ranges use the old position this long
const STRIKES_TO_CORRECT := 2                # speed strikes inside STRIKE_WINDOW_S before a gentle correction
const STRIKE_WINDOW_S := 6.0
const SPAWN_GRACE_S := 5.0

var reject_log: Array = []                   # [{t, peer, who, sys, why}]
var counts: Dictionary = {}                  # peer -> number of flags this session
var handlers: Dictionary = {}                # sys -> Callable(peer, who, op, args, items, coins) -> {ok, why, refund, refund_coins}
var appliers: Dictionary = {}                # sys -> Callable(payload) client-side non-item parts of a grant
var client: AuthClient                       # this machine's player
var overflow_sink: Callable                  # (who, items, payload) host: where bag-full leftovers go (Farm: pool / Returned Items)
var _local_grants: Dictionary = {}           # gid -> payload, grants to the host's own player (bounds their leftovers)

# tests: impersonated peers and a wire instead of RPCs
var test_names: Dictionary = {}              # peer -> name
var test_wire: Callable                      # (peer, kind, data) host -> fake client
var test_sender := 0

var _buckets: Dictionary = {}                # "peer|key" -> [tokens, last_s]
var _seen: Dictionary = {}                   # "peer|rid" -> expiry ms
var _print_gate: Dictionary = {}             # "peer|sys" -> next print ms
var _move: Dictionary = {}                   # peer -> state
var _pending_sends: Array = []
var _flush_queued := false
var _sample_acc := 0.0

func _ready() -> void:
	name = "Authority"
	Net.peer_ready.connect(_on_peer_ready)
	Net.connected_ok.connect(_on_connected)
	Net.session_ended.connect(_on_session_ended)
	multiplayer.peer_disconnected.connect(func(id: int): _move.erase(id))
	Events.world_ready.connect(_on_connected)

func _on_session_ended(_reason: String) -> void:
	client = null
	_move.clear()

# ====================================================================== identity / helpers
func now_ms() -> int:
	return Time.get_ticks_msec()

func now_s() -> float:
	return Time.get_ticks_msec() / 1000.0

func is_authority() -> bool:
	return Net.is_host()

func name_of(peer: int) -> String:
	if test_names.has(peer): return String(test_names[peer])
	if peer == Net.my_id() or peer == 0:
		return String(Net.players.get(Net.my_id(), {}).get("name", GameState.profile.get("name", "Traveller")))
	return String(Net.players.get(peer, {}).get("name", ""))

func my_name() -> String:
	return name_of(Net.my_id())

## The sender of the RPC being handled (the host itself for local calls).
func sender() -> int:
	if test_sender != 0: return test_sender
	var s := multiplayer.get_remote_sender_id()
	return s if s != 0 else Net.my_id()

func peer_ok(peer: int) -> bool:
	return peer == Net.my_id() or test_names.has(peer) or Net.players.has(peer)

func body(peer: int) -> Node3D:
	var n = Net.player_nodes.get(peer, null)
	return n if n is Node3D and is_instance_valid(n) else null

## Token bucket. Returns false (and flags) when `peer` is over `per_sec` with a burst of `burst`.
func rate(peer: int, key: String, per_sec: float, burst: float = 0.0, sys := "") -> bool:
	if peer == Net.my_id() and not test_names.has(peer): return true   # the authority's own player (trusted machine)
	if burst <= 0.0: burst = maxf(1.0, per_sec)
	var k := "%d|%s" % [peer, key]
	var t := now_s()
	var b: Array = _buckets.get(k, [burst, t])
	var tokens := minf(burst, float(b[0]) + (t - float(b[1])) * per_sec)
	if tokens < 1.0:
		_buckets[k] = [tokens, t]
		flag(peer, sys if sys != "" else key, "rate limit (%s)" % key)
		return false
	_buckets[k] = [tokens - 1.0, t]
	return true

## First time this request id is seen from this peer inside the window? A replay or duplicate returns false.
func once(peer: int, rid: String, window_ms := SEEN_WINDOW_MS) -> bool:
	if rid == "": return true
	var k := "%d|%s" % [peer, rid]
	var t := now_ms()
	if int(_seen.get(k, 0)) > t:
		flag(peer, "replay", "duplicate request " + rid.left(40))
		return false
	_seen[k] = t + window_ms
	if _seen.size() > SEEN_MAX:
		for key in _seen.keys():
			if int(_seen[key]) <= t: _seen.erase(key)
	return true

static func qty_ok(n: int, hi: int = MAX_QTY) -> bool:
	return n >= 1 and n <= hi

static func clamp_qty(n: int, hi: int = MAX_QTY) -> int:
	return clampi(n, 0, hi)

static func item_ok(id: String) -> bool:
	return id != "" and ItemDB.has(id)

## Where the host trusts `peer` to be: the live body, unless its movement is under suspicion (then the last clean spot).
func trusted_pos(peer: int) -> Variant:
	var b := body(peer)
	if b == null: return null
	var st: Dictionary = _move.get(peer, {})
	if not st.is_empty() and now_s() < float(st.get("suspect_until", 0.0)):
		return st.get("clean", b.global_position)
	return b.global_position

## Range check (flat distance) against the trusted position. Unknown body (headless tools, the instant a peer
## joins) passes: never punish a legit player for the host not having seen them yet.
func near(peer: int, pos: Vector3, radius: float, sys := "range") -> bool:
	var p = trusted_pos(peer)
	if p == null: return true
	var d := Vector2((p as Vector3).x - pos.x, (p as Vector3).z - pos.z).length()
	if d <= radius + RANGE_TOL: return true
	flag(peer, sys, "out of range (%.1f m > %.1f m)" % [d, radius])
	return false

## Log a rejected or suspicious request. Never kicks: legit lag can look odd, the log is for the host / tuning.
func flag(peer: int, sys: String, why: String) -> void:
	var who := name_of(peer)
	reject_log.append({"t": int(Time.get_unix_time_from_system()), "peer": peer, "who": who, "sys": sys, "why": why})
	while reject_log.size() > LOG_MAX: reject_log.pop_front()
	counts[peer] = int(counts.get(peer, 0)) + 1
	var gk := "%d|%s" % [peer, sys]
	if now_ms() >= int(_print_gate.get(gk, 0)):
		_print_gate[gk] = now_ms() + 5000
		print("[authority] %s (%d) %s: %s" % [who, peer, sys, why])
	flagged.emit(peer, sys, why)

func flags_for(peer: int, sys := "") -> int:
	var n := 0
	for e in reject_log:
		if int(e.peer) == peer and (sys == "" or String(e.sys) == sys): n += 1
	return n

# ====================================================================== identity binding (name -> character token)
## Host: the first character to use a name in this world binds it to its private token (trust on first use).
## Returns false if the name belongs to another character (impersonation: storage, plot, boxes, tokens, outbox).
func bind_identity(who: String, token: String) -> bool:
	var ids: Dictionary = _st().ids
	if token == "": return not ids.has(who)
	var h := ("hv-id:" + token).sha256_text()
	if not ids.has(who):
		ids[who] = h
		return true
	return String(ids[who]) == h

## This machine's character token (created once, saved in the character file, never broadcast).
static func my_token() -> String:
	var t := String(GameState.profile.get("cid", ""))
	if t.length() < 32:
		var c := Crypto.new()
		t = c.generate_random_bytes(24).hex_encode()
		GameState.profile["cid"] = t
		GameState.save_character()      # a lost token would lock this character out of its own name
	return t

# ====================================================================== write-ahead commit
## Run `fn` (usually: send items to a remote peer) only after the world that records the change has been saved.
## Batches everything queued in the same frame into one save.
func after_commit(fn: Callable) -> void:
	_pending_sends.append(fn)
	if not _flush_queued:
		_flush_queued = true
		call_deferred("flush_now")

func flush_now() -> void:
	_flush_queued = false
	if _pending_sends.is_empty(): return
	var fns := _pending_sends
	_pending_sends = []
	if Net.is_host() and not Net.offline and GameState.in_game:
		GameState.save_world()
	for fn in fns:
		if fn.is_valid(): fn.call()

# ====================================================================== handshake: host side
func _st() -> Dictionary:
	var a = GameState.world.get("authority", null)
	if not (a is Dictionary):
		a = {}
		GameState.world["authority"] = a
	for k in ["tx", "outbox", "ids"]:
		if not (a.get(k) is Dictionary): a[k] = {}
	a["seq"] = int(a.get("seq", 0))
	return a

func register(sys: String, handler: Callable) -> void:
	handlers[sys] = handler

func register_apply(sys: String, applier: Callable) -> void:
	appliers[sys] = applier

## Host: durable grant. Remote peers get it after the world is saved; it stays parked until they ack.
func grant(peer: int, sys: String, payload: Dictionary) -> String:
	var who := name_of(peer)
	if who == "": return ""
	if peer == Net.my_id() and not test_names.has(peer):
		var lg := "local-%d-%d" % [now_ms(), randi() % 100000]
		_local_grants[lg] = payload.duplicate(true)
		_local_client_msg("grant", {"gid": lg, "sys": sys, "p": payload})
		return ""
	var st := _st()
	st.seq = int(st.seq) + 1
	var gid := "g%d" % int(st.seq)
	if not (st.outbox.get(who) is Dictionary): st.outbox[who] = {}
	st.outbox[who][gid] = {"sys": sys, "p": payload.duplicate(true), "t": int(Time.get_unix_time_from_system())}
	var msg := {"gid": gid, "sys": sys, "p": payload.duplicate(true)}
	after_commit(func(): _to_client(peer, "grant", msg))
	return gid

func _host_handle(peer: int, kind: String, d: Dictionary) -> void:
	if not peer_ok(peer): return
	match kind:
		"dep": _host_dep(peer, d)
		"status": _host_status(peer, d.get("txids", []))
		"ack": _host_ack(peer, String(d.get("gid", "")), d.get("left", {}))
		"overflow": _host_overflow(peer, String(d.get("txid", "")), d.get("items", {}))

func _host_dep(peer: int, d: Dictionary) -> void:
	var who := name_of(peer)
	var txid := String(d.get("txid", "")).left(80)
	if txid == "" or who == "": return
	var st := _st()
	if st.tx.has(txid):
		if String(st.tx[txid].by) == who: _send_res(peer, txid)
		else: flag(peer, "replay", "someone else's txid")
		return
	var items := AuthClient.clean_items(d.get("items", {}))
	var coins := int(d.get("coins", 0))
	var res: Dictionary
	var sys := String(d.get("sys", ""))
	var args = d.get("args", [])
	if coins < 0 or coins > 100000000 or items.size() > 16:
		res = {"ok": false, "why": "That request doesn't look right."}
		flag(peer, sys, "bad deposit shape")
	elif not rate(peer, "dep", 10.0, 20.0, sys):
		res = {"ok": false, "why": "Slow down a little."}
	elif not handlers.has(sys) or not (args is Array):
		res = {"ok": false, "why": "That isn't available."}
	else:
		res = handlers[sys].call(peer, who, String(d.get("op", "")), args, items, coins)
	var refund := AuthClient.clean_items(res.get("refund", {})) if bool(res.get("ok", false)) else items
	st.tx[txid] = {"by": who, "ok": bool(res.get("ok", false)), "why": String(res.get("why", "")),
		"refund": refund, "refund_coins": clampi(int(res.get("refund_coins", 0)), 0, coins) if bool(res.get("ok", false)) else coins,
		"t": int(Time.get_unix_time_from_system())}
	_prune_tx()
	_send_res(peer, txid)

func _send_res(peer: int, txid: String) -> void:
	var t: Dictionary = _st().tx[txid]
	var msg := {"txid": txid, "ok": t.ok, "why": t.why, "refund": t.refund, "refund_coins": int(t.get("refund_coins", 0))}
	after_commit(func(): _to_client(peer, "res", msg))

## Reconnect recovery: decided txids re-send their result; unknown ones were never received (or the host crashed
## before saving) -> tombstoned as rejected, so the client gets its items back exactly once.
func _host_status(peer: int, txids) -> void:
	if not (txids is Array): return
	var who := name_of(peer)
	var st := _st()
	for i in mini(txids.size(), 200):
		var txid := String(txids[i]).left(80)
		if st.tx.has(txid):
			if String(st.tx[txid].by) == who: _send_res(peer, txid)
			continue
		st.tx[txid] = {"by": who, "ok": false, "why": "lost", "refund": {}, "refund_coins": 0, "t": int(Time.get_unix_time_from_system())}
		_send_res(peer, txid)

func _host_ack(peer: int, gid: String, left) -> void:
	var who := name_of(peer)
	var ob: Dictionary = _st().outbox.get(who, {})
	var g: Dictionary
	if _local_grants.has(gid) and peer == Net.my_id():
		g = {"p": _local_grants[gid]}
		_local_grants.erase(gid)
	elif ob.has(gid):
		g = ob[gid]
		ob.erase(gid)
		if ob.is_empty(): _st().outbox.erase(who)
	else:
		return
	var lo := AuthClient.clean_items(left)
	var add: Dictionary = g.p.get("add", {})
	var back := {}
	for k in lo:      # never more than was granted
		var n: int = mini(int(lo[k]), int(add.get(k, 0)))
		if n > 0: back[k] = n
	if not back.is_empty(): _sink(who, back, g.p)

func _host_overflow(peer: int, txid: String, items) -> void:
	var who := name_of(peer)
	var st := _st()
	if not st.tx.has(txid) or String(st.tx[txid].by) != who or bool(st.tx[txid].get("overflowed", false)):
		flag(peer, "overflow", "overflow for unknown / settled txid")
		return
	var allowed: Dictionary = st.tx[txid].get("refund", {})
	var back := {}
	var it := AuthClient.clean_items(items)
	for k in it:
		var n: int = mini(int(it[k]), int(allowed.get(k, 0)))
		if n > 0: back[k] = n
	st.tx[txid]["overflowed"] = true
	if not back.is_empty(): _sink(who, back)

func _sink(who: String, items: Dictionary, payload: Dictionary = {}) -> void:
	if overflow_sink.is_valid():
		overflow_sink.call(who, items, payload)
		return
	var st := _st()
	if not (st.get("parcels") is Dictionary): st["parcels"] = {}
	var p: Dictionary = st.parcels.get(who, {})
	for k in items: p[k] = int(p.get(k, 0)) + int(items[k])
	st.parcels[who] = p

func _prune_tx() -> void:
	var st := _st()
	if st.tx.size() <= TX_MAX: return
	var cut := int(Time.get_unix_time_from_system()) - TX_KEEP_S
	for k in st.tx.keys():
		if int(st.tx[k].get("t", 0)) < cut: st.tx.erase(k)
	while st.tx.size() > TX_MAX:
		st.tx.erase(st.tx.keys()[0])

func resend_outbox(peer: int) -> void:
	var who := name_of(peer)
	var ob: Dictionary = _st().outbox.get(who, {})
	for gid in ob:
		var msg := {"gid": gid, "sys": String(ob[gid].sys), "p": (ob[gid].p as Dictionary).duplicate(true)}
		_to_client(peer, "grant", msg)

func _on_peer_ready(pid: int) -> void:
	if Net.is_host() and pid != Net.my_id(): resend_outbox(pid)

# ====================================================================== handshake: client side
func _on_connected() -> void:
	if GameState.profile.get("name", "") == "": return
	if not (GameState.profile.get("authority") is Dictionary): GameState.profile["authority"] = {}
	client = AuthClient.new(AuthClient.LiveBag.new(), GameState.profile.authority, _client_send,
		func(): GameState.save_character(), GameState.world_name, my_name())
	client.on_apply = _client_apply
	client.resync()

## Client API: pay first, then ask the authority. Returns the txid ("" when the bag doesn't hold it all).
func deposit(sys: String, op: String, args: Array, items: Dictionary, coins := 0) -> String:
	if client == null: _on_connected()
	if client == null: return ""
	return client.deposit(sys, op, args, items, coins)

func _client_apply(sys: String, p: Dictionary) -> void:
	var fn: Callable = appliers.get(sys, Callable())
	if fn.is_valid():
		var q := p.duplicate(true)
		q.erase("add")
		q.erase("coins")
		fn.call(q)

func _client_send(kind: String, data: Dictionary) -> void:
	if Net.is_host():
		_host_handle(Net.my_id(), kind, data)
	elif not Net.offline:
		_h.rpc_id(1, kind, data)

func _to_client(peer: int, kind: String, data: Dictionary) -> void:
	if test_wire.is_valid() and test_names.has(peer):
		test_wire.call(peer, kind, data)
	elif peer == Net.my_id():
		_local_client_msg(kind, data)
	elif not Net.offline and Net.players.has(peer):
		_c.rpc_id(peer, kind, data)

func _local_client_msg(kind: String, data: Dictionary) -> void:
	if client == null: _on_connected()
	if client: client.on_msg(kind, data.duplicate(true))

@rpc("any_peer", "call_remote", "reliable")
func _h(kind: String, data: Dictionary) -> void:
	if not Net.is_host(): return
	var peer := multiplayer.get_remote_sender_id()
	if not Net.players.has(peer): return
	if not rate(peer, "auth_msg", 30.0, 60.0, "authority"): return
	_host_handle(peer, kind, data)

@rpc("authority", "call_remote", "reliable")
func _c(kind: String, data: Dictionary) -> void:
	_local_client_msg(kind, data)

# ====================================================================== movement sanity (host, remote players)
func _physics_process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_physics_process_body(delta)
	PerfSpans.add("authority", Time.get_ticks_usec() - t0)

func _physics_process_body(delta: float) -> void:
	if not Net.is_host() or Net.offline: return
	_sample_acc += delta
	if _sample_acc < MOVE_SAMPLE_S: return
	_sample_acc = 0.0
	var t := now_s()
	for pid in Net.player_nodes:
		if int(pid) == Net.my_id(): continue
		var b := body(int(pid))
		if b == null: continue
		move_sample(int(pid), b.global_position, t)

## One position sample for `peer` at time `t` (the physics loop calls this; tests call it directly).
## Returns "" (fine), "teleport" or "speed".
func move_sample(peer: int, pos: Vector3, t: float) -> String:
	var st: Dictionary = _move.get(peer, {})
	if st.is_empty():
		_move[peer] = {"hist": [[t, pos]], "clean": pos, "born": t, "strikes": [], "suspect_until": 0.0, "last": pos}
		return ""
	var hist: Array = st.hist
	var last: Vector3 = st.last
	st.last = pos
	var step := Vector2(pos.x - last.x, pos.z - last.z).length()
	if step > TELEPORT_M:
		# travel, interiors, respawn, or a teleport hack: accept the new spot, but range checks keep using the
		# last clean position until the player has stayed put for a moment
		st.hist = [[t, pos]]
		st.suspect_until = t + TELEPORT_SETTLE_S
		flag(peer, "move", "teleport %.0f m" % step)
		return "teleport"
	hist.append([t, pos])
	while hist.size() > 2 and t - float(hist[1][0]) >= MOVE_WINDOW_S:
		hist.pop_front()
	var t0: float = float(hist[0][0])
	var p0: Vector3 = hist[0][1]
	var span := t - t0
	var verdict := ""
	if span >= MOVE_WINDOW_S * 0.9 and t - float(st.born) > SPAWN_GRACE_S:
		var dist := Vector2(pos.x - p0.x, pos.z - p0.z).length()
		if dist > MOVE_MAX_SPEED * span + MOVE_SLACK_M:
			verdict = "speed"
			var strikes: Array = st.strikes
			strikes.append(t)
			while not strikes.is_empty() and t - float(strikes[0]) > STRIKE_WINDOW_S: strikes.pop_front()
			flag(peer, "move", "speed %.1f m/s over %.1f s" % [dist / span, span])
			st.suspect_until = t + TELEPORT_SETTLE_S
			if strikes.size() >= STRIKES_TO_CORRECT:
				strikes.clear()
				st.hist = [[t, st.clean]]
				st.last = st.clean
				correct(peer, st.clean)
	if verdict == "" and t >= float(st.suspect_until):
		st.clean = pos
	return verdict

## Gently put a player back at its last clean position (never a kick: a lagging player just snaps a little).
func correct(peer: int, pos: Vector3) -> void:
	if test_names.has(peer) or Net.offline or not Net.players.has(peer): return
	_c_correct.rpc_id(peer, pos)

@rpc("authority", "call_remote", "reliable")
func _c_correct(pos: Vector3) -> void:
	var me := Net.local_player()
	if me == null: return
	me.global_position = pos
	if "velocity" in me: me.set("velocity", Vector3.ZERO)
