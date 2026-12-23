extends Node3D
## Random world events (Events team). Node "Events" under WorldRoot — NOT the `Events` signal-bus
## autoload. Get it with get_node("/root/Main/WorldRoot/Events").
##
## Host-driven + replicated:
##   * The host rolls a plan for each in-game day (2-4 events at sensible times) and starts them.
##   * Every peer builds the same event node from a replicated state dict; the host owns all changes.
##   * State lives in GameState.world["events"] so late joiners and saved worlds rebuild active events.
##
## Public API:
##   signal event_started(id: String)
##   signal event_ended(id: String, participants: Array)   # participant display names
##   signal event_attended(id: String)                     # LOCAL player took part (Quests: attend_event)
##   active_events() -> Array[Dictionary]  {id, uid, name, pos: Vector3, ends_at: int (total minutes), done}
##   is_active(id) -> bool
##   force_event(id) -> String   (host; starts it now, returns uid or "" if it can't run here)
##   end_event(id_or_uid)        (host; ends early, rewards as on timeout)
##   plan_today() -> Array       [{id, at (total minute), started}]
##   event_node(uid) -> Node3D
##   start_event(id) -> String   alias of force_event (Quests / story beats, e.g. Lantern Night finale)
##   get_event_position(id) -> Vector3   (Vector3.INF if not active)

signal event_started(id: String)
signal event_ended(id: String, participants: Array)
signal event_attended(id: String)
signal event_participated(id: String)                  # alias of event_attended (Quests' name)

const EvDefs = preload("res://src/events/event_defs.gd")
const EvFx = preload("res://src/events/event_fx.gd")
const EvHud = preload("res://src/events/event_hud.gd")

var _nodes: Dictionary = {}       # uid -> event node
var _hud: CanvasLayer
var _poll := 0.0
var _attended: Dictionary = {}    # uid -> true (local)
var _ending: Dictionary = {}      # uid -> real seconds until host ends it (after completion)

func _ready() -> void:
	name = "Events"
	add_to_group("event_manager")
	EvDefs.register_items()
	_ensure_state()
	_hud = EvHud.new()
	_hud.name = "EventHud"
	add_child(_hud)
	Events.time_changed.connect(_on_time_changed)
	Events.new_day.connect(_on_new_day)
	_hook_weather.call_deferred()
	# rebuild events already running (late joiner / loaded save)
	var active: Dictionary = _st().active
	for u in active.keys():
		var s: Dictionary = active[u]
		if is_host() and int(s.get("end", 0)) <= GameState.total_minutes():
			active.erase(u)        # expired while the world was saved
			continue
		_spawn(s, false)
	if is_host():
		_ensure_plan()

# ================================================================== state
func _ensure_state() -> void:
	var w: Dictionary = GameState.world
	if not w.has("events") or not (w.events is Dictionary):
		w["events"] = {}
	var e: Dictionary = w.events
	for k in ["active", "last", "plan"]:
		if not e.has(k): e[k] = {} if k != "plan" else []
	if not e.has("plan_day"): e["plan_day"] = -1
	if not e.has("next_uid"): e["next_uid"] = 1
	if not e.has("rain_day"): e["rain_day"] = -99

func _st() -> Dictionary:
	_ensure_state()
	return GameState.world.events

func is_host() -> bool:
	return Net.is_host()

# ================================================================== public API
func active_events() -> Array:
	var out := []
	for u in _st().active:
		var s: Dictionary = _st().active[u]
		var p: Array = s.get("pos", [0, 0, 0])
		var d := EvDefs.get_def(String(s.id))
		out.append({"id": s.id, "uid": u, "name": d.get("name", s.id), "pos": Vector3(float(p[0]), float(p[1]), float(p[2])),
			"ends_at": int(s.get("end", 0)), "done": bool(s.get("done", false)), "color": d.get("color", Color.WHITE),
			"icon": d.get("icon", "star")})
	return out

func is_active(event_id: String) -> bool:
	event_id = EvDefs.canonical(event_id)
	for u in _st().active:
		if String(_st().active[u].id) == event_id:
			return true
	return false

func event_node(u: String) -> Node3D:
	return _nodes.get(u, null)

func plan_today() -> Array:
	return _st().plan

func all_event_ids() -> Array:
	return EvDefs.ORDER.duplicate()

## HOST: start an event right now (testing / quests / story). Returns the uid or "".
func force_event(event_id: String) -> String:
	if not is_host():
		push_warning("force_event is host-only")
		return ""
	return _host_start(event_id, true)

func start_event(event_id: String) -> String:
	return force_event(event_id)

func get_event_position(event_id: String) -> Vector3:
	event_id = EvDefs.canonical(event_id)
	for e in active_events():
		if String(e.id) == event_id:
			var n: Node3D = _nodes.get(e.uid)
			if n and n.has_method("participation_centre"): return n.participation_centre()
			return e.pos
	return Vector3.INF

func end_event(id_or_uid: String) -> void:
	if not is_host(): return
	for u in _st().active.keys():
		if u == id_or_uid or String(_st().active[u].id) == id_or_uid:
			_host_end(u)

# ================================================================== scheduling (host)
func _on_new_day(_day: int) -> void:
	if is_host():
		_ensure_plan()

func _on_time_changed(_day: int, _minute: int) -> void:
	if not is_host(): return
	_ensure_plan()
	_welcome_newcomers()
	var now := GameState.total_minutes()
	for entry in _st().plan:
		if bool(entry.get("started", false)): continue
		if now >= int(entry.at):
			entry["started"] = true
			if now - int(entry.at) < 90:
				_host_start(String(entry.id), false)
	for u in _st().active.keys():
		var s: Dictionary = _st().active[u]
		if now >= int(s.get("end", 0)) and not _ending.has(u):
			_host_end(u)

func _ensure_plan() -> void:
	var day := GameState.day()
	if int(_st().plan_day) == day: return
	_st().plan_day = day
	var keep := []
	var now := GameState.total_minutes()
	for e in _st().plan:
		if not bool(e.get("started", false)) and int(e.at) >= now:
			keep.append(e)
	_st().plan = keep + _roll_plan(day)

func _roll_plan(day: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var now := GameState.total_minutes()
	var base := day * GameState.MINUTES_PER_DAY
	var out := []
	var used := {}
	for e in _st().plan: used[String(e.id)] = true
	var slots := ["morning", "afternoon", "evening", "night"]
	var picks := []
	# festival every 7th day
	if _festival_day():
		picks.append(["lantern_night", "evening"])
		slots.erase("evening")
	# a giant crop some dawns, if anyone is growing something
	if rng.randf() < 0.45 and _eligible("giant_crop", day):
		picks.append(["giant_crop", "dawn"])
	var count := 2 + (1 if rng.randf() < 0.6 else 0) + (1 if rng.randf() < 0.2 else 0)
	# SPEC v17: no "first world day" bonus; newcomers get their own first event (_welcome_newcomers), on any world
	_shuffle(slots, rng)
	for slot in slots:
		if picks.size() >= count + (1 if _festival_day() else 0): break
		var cand := []
		var weights := []
		for id in EvDefs.ORDER:
			var d := EvDefs.get_def(id)
			if not d.slots.has(slot) or float(d.weight) <= 0.0: continue
			if used.has(id) or picks.any(func(p): return p[0] == id): continue
			if not _eligible(id, day): continue
			var w := float(d.weight)
			if id == "rainbow_bloom" and int(_st().rain_day) >= day - 1: w *= 3.0
			cand.append(id)
			weights.append(w)
		if cand.is_empty(): continue
		picks.append([cand[_weighted(weights, rng)], slot])
	for p in picks:
		var r: Array = EvDefs.SLOTS[p[1]]
		var at := base + rng.randi_range(int(r[0]), int(r[1]))
		at = at - at % 10
		if at < now + 3:
			continue
		out.append({"id": p[0], "at": at, "started": false})
	out.sort_custom(func(a, b): return int(a.at) < int(b.at))
	return out

func _eligible(event_id: String, day: int) -> bool:
	var d := EvDefs.get_def(event_id)
	if d.is_empty(): return false
	var last := int(_st().last.get(event_id, -999))
	if day - last < int(d.cooldown): return false
	match String(d.needs):
		"crops": return _any_crops()
		"day7": return _festival_day()
	return true

## SPEC v17: festival day follows the REAL calendar (Saturdays, UTC), never an in-game day count.
## (test hook: world events state "festival_override" = true/false)
func _festival_day() -> bool:
	var o = _st().get("festival_override", null)
	if o is bool: return o
	return int(Time.get_date_dict_from_system(true).get("weekday", 0)) == 6

## SPEC v17 (was "day 1 guarantees events"): every character's FIRST visit to a world gets an event soon after
## they arrive, however old the world is. Host remembers who was welcomed in the world's events state.
const WELCOME_DELAY_MIN := 20
func _welcome_newcomers() -> void:
	if not _st().has("welcomed") or not (_st().welcomed is Dictionary): _st()["welcomed"] = {}
	var w: Dictionary = _st().welcomed
	var newcomers: Array = []
	for peer in Net.players:
		var nm := String(Net.players[peer].get("name", ""))
		if nm != "" and not w.has(nm): newcomers.append(nm)
	if newcomers.is_empty(): return
	var now := GameState.total_minutes()
	for nm in newcomers: w[nm] = int(Time.get_unix_time_from_system())
	# already something on, or something planned within the hour: that is their first event
	if not _st().active.is_empty(): return
	for e in _st().plan:
		if not bool(e.get("started", false)) and int(e.at) >= now and int(e.at) <= now + 60: return
	var h := GameState.hour_float()
	var slot := "night"
	for s in ["dawn", "morning", "afternoon", "evening"]:
		var r: Array = EvDefs.SLOTS.get(s, [0, 0])
		var m := int(h * 60.0)
		if m >= int(r[0]) and m <= int(r[1]): slot = s
	var cand: Array = []
	for id in EvDefs.ORDER:
		var d := EvDefs.get_def(id)
		if float(d.weight) <= 0.0 or String(d.needs) != "": continue
		if not (d.slots as Array).has(slot): continue
		cand.append(id)
	if cand.is_empty():
		for id in EvDefs.ORDER:
			if float(EvDefs.get_def(id).weight) > 0.0 and String(EvDefs.get_def(id).needs) == "": cand.append(id)
	if cand.is_empty(): return
	var pick := String(cand[randi() % cand.size()])
	_st().plan.append({"id": pick, "at": now + WELCOME_DELAY_MIN, "started": false, "welcome": true})
	_st().plan.sort_custom(func(a, b): return int(a.at) < int(b.at))

## Names that have had their first-visit event (tests / debug).
func welcomed_names() -> Array:
	return (_st().get("welcomed", {}) as Dictionary).keys()

func _any_crops() -> bool:
	for pid in GameState.world.get("plots", {}):
		var p: Dictionary = GameState.world.plots[pid]
		if String(p.get("owner", "")) == "": continue
		for k in p.get("tiles", {}):
			if String(p.tiles[k].get("crop", "")) != "":
				return true
	return false

static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

static func _weighted(w: Array, rng: RandomNumberGenerator) -> int:
	var total := 0.0
	for x in w: total += float(x)
	var r := rng.randf() * total
	for i in w.size():
		r -= float(w[i])
		if r <= 0.0: return i
	return w.size() - 1

# ---------------------------------------------------------------- weather hook (rainbow after rain)
func _hook_weather() -> void:
	var w := get_node_or_null("/root/Main/WorldRoot/Weather")
	if w and w.has_signal("weather_changed"):
		w.weather_changed.connect(_on_weather_changed)

func _on_weather_changed(state_name, _a = null, _b = null) -> void:
	var s := String(state_name)
	if s in ["rain", "storm", "heavy_rain", "drizzle"]:
		_st().rain_day = GameState.day()
	elif is_host() and (s == "rainbow" or (s in ["clear", "sunny", "cloudy"] and int(_st().rain_day) == GameState.day())):
		var h := GameState.hour_float()
		if h > 6.0 and h < 17.0 and not is_active("rainbow_bloom") and _eligible("rainbow_bloom", GameState.day()):
			_host_start("rainbow_bloom", false)

# ================================================================== lifecycle (host)
func _host_start(event_id: String, forced: bool) -> String:
	event_id = EvDefs.canonical(event_id)
	var d := EvDefs.get_def(event_id)
	if d.is_empty():
		push_warning("Unknown event id: %s" % event_id)
		return ""
	if is_active(event_id):
		return ""
	var script: Script = load(d.script)
	if script == null:
		return ""
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var picked: Dictionary = script.pick(rng, self) if script.has_method("pick") else {"pos": Vector3.ZERO}
	if picked.is_empty():
		if forced: push_warning("Event %s can't run right now (no valid spot)" % event_id)
		return ""
	var u := "e%d" % int(_st().next_uid)
	_st().next_uid = int(_st().next_uid) + 1
	var now := GameState.total_minutes()
	var pos: Vector3 = picked.get("pos", Vector3.ZERO)
	# No land event may start in or beyond water (P24). Plots, the plaza and the wagon spot are exempt from "open land".
	if not event_id in WATER_EVENTS and not event_id in FIXED_SPOT_EVENTS and not EvFx.is_walkable(pos.x, pos.z):
		pos = EvFx.safe_point(pos)
	var s := {
		"uid": u, "id": event_id, "start": now, "end": now + int(d.duration),
		"pos": [pos.x, pos.y, pos.z], "seed": rng.randi(), "data": picked.get("data", {}),
		"participants": {}, "done": false, "rewarded": false,
	}
	_st().last[event_id] = GameState.day()
	_rpc_start.rpc(s)
	return u

const WATER_EVENTS := ["golden_shoal"]                             # these belong ON the water
const FIXED_SPOT_EVENTS := ["giant_crop", "lantern_night", "merchant"]   # a plot tile / the plaza / the caravan marker

func host_complete(u: String) -> void:
	var s: Dictionary = _st().active.get(u, {})
	if s.is_empty() or bool(s.get("done", false)): return
	_rpc_done.rpc(u)
	_host_reward_all(u)
	var n: Node = _nodes.get(u)
	_ending[u] = float(n.linger) if n else 6.0

func _host_reward_all(u: String) -> void:
	var s: Dictionary = _st().active.get(u, {})
	if s.is_empty() or bool(s.get("rewarded", false)): return
	s["rewarded"] = true
	var n: Node = _nodes.get(u)
	if n == null: return
	var parts: Dictionary = s.get("participants", {})
	var count := maxi(1, parts.size())
	for k in parts.keys():
		var peer := int(k)
		var pay: Dictionary = n.host_rewards(peer, count)
		if not pay.is_empty():
			host_grant(u, peer, pay)

func _host_end(u: String) -> void:
	var s: Dictionary = _st().active.get(u, {})
	if s.is_empty(): return
	_ending.erase(u)
	var n: Node = _nodes.get(u)
	if not bool(s.get("rewarded", false)) and n and n.reward_on_timeout():
		_host_reward_all(u)
	var names := []
	for k in s.get("participants", {}):
		names.append(String(s.participants[k]))
	_rpc_end.rpc(u, names)

func _process(delta: float) -> void:
	if not is_host(): return
	for u in _ending.keys():
		_ending[u] = float(_ending[u]) - delta
		if float(_ending[u]) <= 0.0:
			_host_end(u)
	for u in _nodes:
		var n: Node = _nodes[u]
		if is_instance_valid(n) and not n.is_ending:
			n.host_tick(delta)
	_poll += delta
	if _poll < 1.0: return
	_poll = 0.0
	# anyone near an active event is taking part
	for u in _st().active.keys():
		var s: Dictionary = _st().active[u]
		var d := EvDefs.get_def(String(s.id))
		var p: Array = s.get("pos", [0, 0, 0])
		var c := Vector2(float(p[0]), float(p[2]))
		var r := float(d.get("radius", 20.0))
		var n: Node3D = _nodes.get(u)
		if n and n.has_method("participation_centre"):
			var pc: Vector3 = n.participation_centre()
			c = Vector2(pc.x, pc.z)
		for pid in Net.player_nodes:
			var pl: Node3D = Net.player_nodes[pid]
			if not is_instance_valid(pl): continue
			if Vector2(pl.global_position.x, pl.global_position.z).distance_to(c) <= r:
				host_add_participant(u, int(pid))

func host_add_participant(u: String, peer: int) -> void:
	var s: Dictionary = _st().active.get(u, {})
	if s.is_empty() or bool(s.get("done", false)) and bool(s.get("rewarded", false)): return
	if s.get("participants", {}).has(str(peer)): return
	_rpc_participant.rpc(u, peer, Net.player_name(peer) if Net.players.has(peer) else String(GameState.profile.get("name", "You")))

func host_set_data(u: String, key: String, value) -> void:
	if not _st().active.has(u): return
	_rpc_data.rpc(u, key, value)

## HOST: move an event's end time (e.g. "30 more minutes to open the cache").
func host_set_end(u: String, end_total_minute: int) -> void:
	if not _st().active.has(u): return
	_rpc_set_end.rpc(u, end_total_minute)

@rpc("authority", "call_local", "reliable")
func _rpc_set_end(u: String, end_total_minute: int) -> void:
	var s: Dictionary = _st().active.get(u, {})
	if s.is_empty(): return
	s["end"] = end_total_minute

func host_fx(u: String, fx_name: String, args: Array) -> void:
	_rpc_fx.rpc(u, fx_name, args)

func host_grant(u: String, peer: int, payload: Dictionary) -> void:
	if peer == Net.my_id():
		_rpc_grant(u, payload)
	else:
		_rpc_grant.rpc_id(peer, u, payload)

func send_request(u: String, action: String, args: Array) -> void:
	if is_host():
		_handle_request(u, Net.my_id(), action, args)
	else:
		_rpc_request.rpc_id(1, u, action, args)

## SPEC v27 host checks before an event sees a request: rate, range, once-only actions, sane args.
## ONCE: actions an honest client sends one time per event (the reward would otherwise repeat on every replay).
const REQ_ONCE := {"lantern_night": ["release", "gift"], "lost_pet": ["return"], "wisp_chase": ["open"], "mushroom_ring": ["dance"]}
## SLOW: actions that take a real activity each time (a fish on the line): max rate per second.
const REQ_SLOW := {"golden_shoal": {"caught": 0.25, "catch": 0.25}}
const REQ_RANGE_M := 45.0      # events happen in one spot; casting into the shoal reaches ~25 m
var _req_once: Dictionary = {}  # "uid|peer|action" -> true

func _handle_request(u: String, peer: int, action: String, args: Array) -> void:
	var n: Node = _nodes.get(u)
	if n == null or n.is_ending: return
	if args.size() > 8 or action.length() > 32: return
	if not Authority.rate(peer, "event:" + u, 3.0, 4.0, "event"): return
	if n is Node3D and not Authority.near(peer, (n as Node3D).global_position, REQ_RANGE_M, "event"): return
	var eid := String(_st().active.get(u, {}).get("id", ""))
	var slow: Dictionary = REQ_SLOW.get(eid, {})
	if slow.has(action) and not Authority.rate(peer, "event_slow:%s:%s" % [u, action], float(slow[action]), 2.0, "event"): return
	if action in REQ_ONCE.get(eid, []):
		var k := "%s|%d|%s" % [u, peer, action]
		if _req_once.has(k):
			Authority.flag(peer, "event", "repeated once-only '%s'" % action)
			return
		_req_once[k] = true
	host_add_participant(u, peer)
	n.host_request(peer, action, args)

# ================================================================== RPCs
@rpc("any_peer", "call_remote", "reliable")
func _rpc_request(u: String, action: String, args: Array) -> void:
	if not is_host(): return
	_handle_request(u, multiplayer.get_remote_sender_id(), action, args)

@rpc("authority", "call_local", "reliable")
func _rpc_start(s: Dictionary) -> void:
	_st().active[String(s.uid)] = s
	_spawn(s, true)
	var d := EvDefs.get_def(String(s.id))
	var fl := EvFx.flavour(String(s.id))
	if fl.has("announce"): d["blurb"] = String(fl.announce)
	if fl.has("name"): d["name"] = String(fl.name)
	# SPEC v16 (P38): events are discovered, not announced. No banner, no global stinger; the event
	# chimes where it happens so players nearby hear it (positional, ~70 m), and its own lights do the rest.
	var n: Node = _nodes.get(String(s.uid))
	if n is Node3D and n.is_inside_tree():
		EvFx.play("chime", (n as Node3D).global_position + Vector3(0, 3, 0), 2.0)
	if n and n.has_method("on_started"): n.on_started()
	event_started.emit(String(s.id))

@rpc("authority", "call_local", "reliable")
func _rpc_done(u: String) -> void:
	var s: Dictionary = _st().active.get(u, {})
	if s.is_empty(): return
	s["done"] = true
	var n: Node = _nodes.get(u)
	if n and n.has_method("on_done"): n.on_done()

@rpc("authority", "call_local", "reliable")
func _rpc_end(u: String, names: Array) -> void:
	var s: Dictionary = _st().active.get(u, {})
	_st().active.erase(u)
	var was_mine := _attended.has(u)
	_attended.erase(u)
	var n: Node = _nodes.get(u)
	_nodes.erase(u)
	if n and is_instance_valid(n):
		if n.has_method("on_finished"): n.on_finished()
		n.end_event()
	if s.is_empty(): return
	var d := EvDefs.get_def(String(s.id))
	if _hud: _hud.refresh()
	# SPEC v16: only players who took part get the closing note (it is their feedback, not a broadcast)
	var me_name := String(Net.players.get(Net.my_id(), {}).get("name", GameState.profile.get("name", "")))
	if names.has(me_name) or was_mine:
		var fl := EvFx.flavour(String(s.id))
		var msg := String(fl.get("end", "%s has ended." % d.get("name", s.id)))
		if names.size() > 1:
			msg += "  (%d friends took part!)" % names.size()
		Events.toast.emit(msg, "info")
		EvFx.play("chime_end", null, -12.0)
	event_ended.emit(String(s.id), names)

@rpc("authority", "call_local", "reliable")
func _rpc_participant(u: String, peer: int, who: String) -> void:
	var s: Dictionary = _st().active.get(u, {})
	if s.is_empty(): return
	if not s.has("participants") or not (s.participants is Dictionary): s["participants"] = {}
	s.participants[str(peer)] = who
	if peer == Net.my_id() and not _attended.has(u):
		_attended[u] = true
		# SPEC v16: you only hear about an event once you have found it (first time you join in)
		var tips: Array = EvFx.flavour(String(s.id)).get("tips", [])
		if not tips.is_empty():
			Events.toast.emit(String(tips[randi() % tips.size()]), "info")
		event_attended.emit(String(s.id))
		event_participated.emit(String(s.id))
	var n: Node = _nodes.get(u)
	if n and n.has_method("on_participants"): n.on_participants(s.participants.size())

@rpc("authority", "call_local", "reliable")
func _rpc_data(u: String, key: String, value) -> void:
	var s: Dictionary = _st().active.get(u, {})
	if s.is_empty(): return
	if not s.has("data") or not (s.data is Dictionary): s["data"] = {}
	s.data[key] = value
	var n: Node = _nodes.get(u)
	if n and is_instance_valid(n) and not n.is_ending:
		n.on_data(key, value)

@rpc("authority", "call_local", "unreliable_ordered")
func _rpc_fx(u: String, fx_name: String, args: Array) -> void:
	var n: Node = _nodes.get(u)
	if n and is_instance_valid(n) and not n.is_ending:
		n.on_fx(fx_name, args)

## Grants are applied by the receiving client (inventories are client-owned).
@rpc("authority", "call_remote", "reliable")
func _rpc_grant(u: String, payload: Dictionary) -> void:
	var items: Dictionary = payload.get("items", {})
	var parts := []
	for item_id in items:
		var q := int(items[item_id])
		if q <= 0 or not ItemDB.has(item_id): continue
		Inventory.add(item_id, q)
		parts.append("%d %s" % [q, ItemDB.display_name(item_id)])
	var coins := int(payload.get("coins", 0))
	if coins > 0:
		Inventory.add_coins(coins)
		parts.append("%d coins" % coins)
	var xp: Dictionary = payload.get("xp", {})
	for sk in xp:
		Skills.add_xp(sk, int(xp[sk]))
	var note := String(payload.get("note", ""))
	if note != "":
		Events.toast.emit(note, "good")
	if payload.get("big", false):
		var me := Net.local_player()
		if me: EvFx.burst(self, me.global_position + Vector3(0, 1.4, 0), Color("ffe08a"), 30, 3.0)
		EvFx.sfx("level")
	elif not parts.is_empty():
		EvFx.sfx("coin")

# ================================================================== spawning
func _spawn(s: Dictionary, fresh: bool) -> void:
	var u := String(s.uid)
	if _nodes.has(u) and is_instance_valid(_nodes[u]): return
	var d := EvDefs.get_def(String(s.id))
	if d.is_empty(): return
	var script: Script = load(d.script)
	if script == null: return
	var n: Node3D = script.new()
	n.setup(self, s, fresh)
	_nodes[u] = n
	add_child(n)
	if _hud: _hud.refresh()
