class_name NpcManager
extends Node3D
const PerfSpans = preload("res://src/debug/perf_spans.gd")   # telemetry per-system time (Performance, P33)
## Villager runtime (node "NPCs" under WorldRoot). See src/npc/README.md for the public API.
##  - Loads Narrative's data (NpcData), spawns NpcVillager nodes, drives their daily schedules by game
##    hour (host-authoritative, replicated with low-rate MultiplayerSynchronizers), runs NPC-to-NPC
##    conversations with speech bubbles, barks, rain/event reactions.
##  - Talking to a villager (local per player): dialogue box with portrait, typewriter, choices,
##    gifts and friendship (saved in GameState.profile["npc"], i.e. the character save).

signal talked_to(npc_id: String)
signal gift_given(npc_id: String, item_id: String, reaction: String)
signal friendship_changed(npc_id: String, points: int, level: int)
signal dialogue_choice(npc_id: String, dialogue_id: String, node_id: String, index: int, choice: Dictionary)
signal dialogue_closed(npc_id: String)
signal conversation_started(convo_id: String, npc_ids: Array)
signal _box_result(r: int)

const LEVEL_POINTS := [0, 100, 250, 450, 700]           # level 1..5 thresholds (Narrative's rules)
const LEVEL_NAMES := ["Stranger", "Acquaintance", "Friend", "Close Friend", "Best Friend"]
const GIFT_POINTS := {"love": 80, "like": 40, "neutral": 15, "dislike": -20}
const TALK_POINTS := 10
const GIFT_DEFAULT_LINES := {"love": "I love it! Thank you so much!", "like": "Oh, that's lovely. Thank you!",
	"neutral": "Thank you!", "dislike": "Oh... um. Thanks, I suppose."}
const SCHEDULE_TICK := 0.5
const CONVO_TICK := 1.25
const WEATHER_TICK := 3.0
const CONVO_RANGE := 5.0
const MIN_SEPARATION := 1.2                 # villagers never stand closer than this (playtest P13: chatting inside each other)
const SCRIPTED_COOLDOWN_MIN := 18 * 60      # a scripted conversation plays at most once per ~day
const SMALLTALK_COOLDOWN_MIN := 45
const HURRY_DIST := 55.0
const BARK_RANGE := 4.5
const BARK_COOLDOWN_MS := 70000
const TIME_JUMP_MIN := 30
const PET_ID := "biscuit"
const PET_SCRIPT := preload("res://src/npc/npc_pet.gd")
const OUTDOOR_LEISURE := ["sit", "eat", "idle", "stroll", "chat", "cheer", "fish"]

## Quests team hook: func(npc_id: String) -> String (dialogue id to open instead of small talk, or "").
static var talk_hook: Callable
## v13 interiors hook: Callable(npc_id) -> Array of {text, panel, data}: keeper services offered as small-talk choices
## ("Repair my tools", "Browse the shop"...). Picking one closes the talk and opens that panel.
static var service_hook: Callable
var _pending_service: Dictionary = {}

var data: NpcData
var places: NpcPlaces
var world: Node
var villagers: Dictionary = {}        # id -> NpcVillager
var _order: Array = []                # ids in data order
var _box: NpcDialogueBox
var _talking_id := ""
var _talk_player: Node
var _abort_talk := false
var _keys: Dictionary = {}            # id -> key of the entry being followed
var _overrides: Dictionary = {}       # id -> {place, do, anim, until}
var _raining := false
var _last_total := -1
var _sched_t := 0.0
var _convo_t := 0.0
var _weather_t := 0.0
var _bark_t := 0.0
var _convo_cd: Dictionary = {}        # convo id -> total minute allowed again
var _pair_cd: Dictionary = {}         # "a|b" -> total minute allowed again
var _bark_cd: Dictionary = {}         # id -> msec allowed again
var _last_line: Dictionary = {}       # id -> last small-talk line (avoid repeats)
var _played_once: Dictionary = {}
var pet                               # NpcPet (Pip's dog)
var _pending_unlock_line := ""
var _weather_seen := ""
const WorkStations = preload("res://src/npc/npc_work_stations.gd")   # P58 (Systems)
var stations_placed: Array = []      # P58: spots that needed a station prop
var _stations_done := false
var _stations_t := 0.0

func _ready() -> void:
	name = "NPCs"
	add_to_group("npcs")
	world = get_node_or_null("../World")
	data = NpcData.new()
	data.load_all()
	places = NpcPlaces.new(world)
	# Performance (staged load): one villager per frame instead of all eleven in one frame (their models/rigs are the
	# heavy part). Ids and order exist at once (so every lookup works), the nodes join the tree over ~12 frames.
	var i := 0
	for v in data.villagers:
		_order.append(v.id)
		_spawn_queue.append([v, i])
		i += 1
	_raining = _poll_rain()
	_weather_seen = weather_state()
	_spawn_staged.call_deferred()
	var ev := get_node_or_null("../Events")
	if ev:
		if ev.has_signal("event_started"): ev.event_started.connect(_on_event_started)
		if ev.has_signal("event_ended"): ev.event_ended.connect(_on_event_ended)
	if Net.is_host() and not Net.peer_ready.is_connected(_on_peer_ready):
		Net.peer_ready.connect(_on_peer_ready)
	_box = NpcDialogueBox.new()
	_box.close_requested.connect(func():
		_abort_talk = true
		_box_result.emit(-2))
	_box.advanced.connect(func(): _box_result.emit(-1))
	_box.chose.connect(func(idx: int): _box_result.emit(idx))
	# Added after the HUD (deferred) so the box gets keyboard input before the HUD's own shortcuts.
	get_parent().add_child.call_deferred(_box)

# =================================================================== public API
func get_npc(npc_id: String) -> Node3D:
	return villagers.get(npc_id, null)

func npc_ids() -> Array:
	return _order.duplicate()

func npc_data(npc_id: String) -> Dictionary:
	return data.by_id.get(npc_id, {})

## A short speech bubble over the villager (host: everyone sees it; client: local only).
func say(npc_id: String, text: String, secs := -1.0) -> void:
	if not villagers.has(npc_id): return
	if Net.is_host() and not Net.offline:
		_rpc_line.rpc(npc_id, text, secs, "")
	else:
		_rpc_line(npc_id, text, secs, "")

## Open a scripted dialogue (Narrative's dialogues) with this villager for the local player.
func start_dialogue(npc_id: String, dialogue_id: String) -> void:
	if not villagers.has(npc_id) or _talking_id != "": return
	if not data.dialogues.has(dialogue_id):
		push_warning("NPCs: unknown dialogue '%s'" % dialogue_id)
		return
	await _begin_talk(npc_id, Net.local_player())
	await _run_dialogue(npc_id, dialogue_id)
	_end_talk()

## kind: "" | "available" | "progress" | "turn_in" | "main"   (local, per player)
func set_quest_marker(npc_id: String, kind: String) -> void:
	var v: NpcVillager = villagers.get(npc_id)
	if v: v.set_quest_marker(kind)

func friendship(npc_id: String) -> int:
	return int(_rec(npc_id).get("points", 0))

## 1..5 (Stranger, Acquaintance, Friend, Close Friend, Best Friend)
func friendship_level(npc_id: String) -> int:
	return _level_for(friendship(npc_id))

func friendship_level_name(npc_id: String) -> String:
	return LEVEL_NAMES[friendship_level(npc_id) - 1]

func add_friendship(npc_id: String, amount: int) -> void:
	if not villagers.has(npc_id) or amount == 0: return
	var r := _rec(npc_id)
	var before := _level_for(int(r.get("points", 0)))
	r.points = clampi(int(r.get("points", 0)) + amount, 0, LEVEL_POINTS[LEVEL_POINTS.size() - 1])
	var lvl := _level_for(r.points)
	friendship_changed.emit(npc_id, r.points, lvl)
	Audio.play("friendship_up" if amount > 0 else "friendship_down")
	if _box and _box.is_open and _talking_id == npc_id:
		_box.set_hearts(lvl, _level_progress(r.points))
	if lvl > before:
		var title: String = LEVEL_NAMES[lvl - 1]
		for fl in villagers[npc_id].data.get("friendship_levels", []):
			if fl is Dictionary and int(fl.get("level", 0)) == lvl:
				title = String(fl.get("title", title))
				var ul := String(fl.get("unlock_line", ""))
				if ul != "": _pending_unlock_line = _fmt(ul)
		Events.toast.emit("%s now sees you as a %s!" % [villagers[npc_id].data.name, title], "good")

## Events team: send villagers somewhere for a while. place: marker name or Vector3. ids empty = everyone.
func gather(place, npc_ids: Array = [], hours := 2.0, activity := "cheer") -> void:
	if not Net.is_host(): return
	var ids := npc_ids if not npc_ids.is_empty() else _order
	var until := GameState.total_minutes() + int(hours * 60.0)
	for id in ids:
		if villagers.has(id):
			_overrides[id] = {"place": place, "do": activity, "activity": activity, "anim": "", "held": "", "bubble": "", "until": until, "at": -1.0}
	_update_schedules()

func release(npc_ids: Array = []) -> void:
	if not Net.is_host(): return
	var ids := npc_ids if not npc_ids.is_empty() else _overrides.keys()
	for id in ids:
		_overrides.erase(id)
	_update_schedules()

func raining() -> bool:
	return _raining

func can_talk(_npc_id: String) -> bool:
	return _talking_id == ""

func is_dialogue_open() -> bool:
	return _talking_id != ""

## Re-place every villager at its scheduled activity (after a time skip / world load).
func resync() -> void:
	if not spawned: return          # staged spawn still running: it ends with its own _resync()
	_resync()

# =================================================================== frame
func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	_process_body(delta)
	PerfSpans.add("npc_manager", Time.get_ticks_usec() - t0)

func _process_body(delta: float) -> void:
	if not spawned: return
	if not _stations_done: _try_stations(delta)
	_weather_t -= delta
	if _weather_t <= 0.0:
		_weather_t = WEATHER_TICK
		var r := _poll_rain()
		var ws := weather_state()
		if r != _raining or ws != _weather_seen:
			_raining = r
			_weather_seen = ws
			_sched_cache.clear()
			if Net.is_host(): _on_rain_changed()
	if Net.is_host():
		var total := GameState.total_minutes()
		if _last_total >= 0 and (total - _last_total > TIME_JUMP_MIN or total < _last_total):
			_resync()
		_last_total = total
		_sched_t -= delta
		if _sched_t <= 0.0:
			_sched_t = SCHEDULE_TICK
			_update_schedules()
		_convo_t -= delta
		if _convo_t <= 0.0:
			_convo_t = CONVO_TICK
			_try_conversations()
		_separate(delta)
	_bark_t -= delta
	if _bark_t <= 0.0:
		_bark_t = 1.0
		_try_bark()

## Host: soft personal space. Any two visible, standing villagers closer than MIN_SEPARATION slide apart (walking pace),
## so chat partners end up facing each other ~1.2 m apart whatever spots their schedules gave them.
func _separate(delta: float) -> void:
	for i in _order.size():
		var a: NpcVillager = villagers.get(_order[i])
		if a == null or a.net_hidden or a._sitting: continue
		for j in range(i + 1, _order.size()):
			var b: NpcVillager = villagers.get(_order[j])
			if b == null or b.net_hidden or b._sitting: continue
			var d := Vector3(b.global_position.x - a.global_position.x, 0, b.global_position.z - a.global_position.z)
			var dist := d.length()
			if dist >= MIN_SEPARATION or absf(b.global_position.y - a.global_position.y) > 2.0: continue
			var dir := d / dist if dist > 0.02 else Vector3(cos(float(i) * 2.4 + float(j)), 0, sin(float(i) * 2.4 + float(j)))
			var push := minf((MIN_SEPARATION - dist) * 0.5, 1.1 * delta)
			# someone walking past keeps their line; the one standing still gives way a little more
			var wa := 0.4 if a.state == "travel" else 1.0
			var wb := 0.4 if b.state == "travel" else 1.0
			_nudge(a, -dir * push * wa)
			_nudge(b, dir * push * wb)

func _nudge(v: NpcVillager, off: Vector3) -> void:
	var p := v.global_position + off
	if world and world.has_method("height_at") and not _is_elevated(p):
		p.y = world.height_at(p.x, p.z)
	v.global_position = p

## Spread planned standing spots so no two villagers are sent to (nearly) the same point.
func _spread_plan(out: Dictionary) -> void:
	for pass_i in 3:
		for i in _order.size():
			var pa: Dictionary = out.get(_order[i], {})
			if pa.is_empty() or String(pa.entry.get("do", "")) in ["sleep", "inside", "sit", "eat"]: continue
			for j in range(i + 1, _order.size()):
				var pb: Dictionary = out.get(_order[j], {})
				if pb.is_empty() or String(pb.entry.get("do", "")) in ["sleep", "inside", "sit", "eat"]: continue
				var d := Vector3(pb.dest.x - pa.dest.x, 0, pb.dest.z - pa.dest.z)
				var dist := d.length()
				if dist >= MIN_SEPARATION or absf(pb.dest.y - pa.dest.y) > 2.0: continue
				var dir := d / dist if dist > 0.02 else Vector3(cos(float(i) * 2.4 + float(j)), 0, sin(float(i) * 2.4 + float(j)))
				var half := (MIN_SEPARATION - dist) * 0.5 + 0.02
				pa.dest -= dir * half
				pb.dest += dir * half
				if world and world.has_method("height_at"):
					if not _is_elevated(pa.dest): pa.dest.y = world.height_at(pa.dest.x, pa.dest.z)
					if not _is_elevated(pb.dest): pb.dest.y = world.height_at(pb.dest.x, pb.dest.z)

# =================================================================== schedules (host)
func _resync() -> void:
	var plans := _plan_all()
	for id in _order:
		var v: NpcVillager = villagers[id]
		var p: Dictionary = plans[id]
		_keys[id] = p.key
		v.in_convo = false
		v.place_at(p.entry, p.place, p.dest, p.yaw)
		v.net_pos = p.dest
	_last_total = GameState.total_minutes()

func _update_schedules() -> void:
	if not spawned: return
	var now := GameState.total_minutes()
	for id in _overrides.keys():
		if now >= int(_overrides[id].until): _overrides.erase(id)
	var plans := _plan_all()
	for id in _order:
		var v: NpcVillager = villagers[id]
		var p: Dictionary = plans[id]
		if _keys.get(id, "") == p.key: continue
		if v.in_convo: continue                    # finish the conversation first
		_keys[id] = p.key
		var far := v.global_position.distance_to(p.dest) > HURRY_DIST
		v.go(p.entry, p.place, p.dest, p.yaw, far and String(p.entry.get("do", "")) != "stroll")

func _entry_for(id: String) -> Dictionary:
	if _overrides.has(id): return _overrides[id]
	var d: Dictionary = data.by_id[id]
	var h := GameState.hour_float()
	var w := weather_state()
	var sched := _schedule(id, d, w)
	var e := NpcData.entry_at(sched, h)
	var has_rain_variant: bool = not d.rain_schedule.is_empty() or data.story_db != null
	if _raining and not has_rain_variant and not _has_umbrella(d) and OUTDOOR_LEISURE.has(String(e.do)):
		# no umbrella and nothing planned for rain: shelter indoors until it clears
		e = e.duplicate()
		e.place = d.home
		e.do = "inside"
	return e

var _sched_cache: Dictionary = {}

func _schedule(id: String, d: Dictionary, w: String) -> Array:
	var key := "%s|%d|%s" % [id, GameState.day(), w]
	if _sched_cache.has(key): return _sched_cache[key]
	var out: Array = []
	var story = data.story("schedule_for", [id, GameState.day(), w], null)
	if story is Array and not story.is_empty():
		out = NpcData._norm_schedule(story)
	else:
		var weekday := (GameState.day() - 1) % 7
		if w in ["storm", "thunderstorm"] and not d.get("storm_schedule", []).is_empty(): out = d.storm_schedule
		elif _raining and not d.rain_schedule.is_empty(): out = d.rain_schedule
		elif weekday == int(d.get("rest_day", -1)) and not d.get("restday_schedule", []).is_empty(): out = d.restday_schedule
		else: out = d.schedule
	if _sched_cache.size() > 200: _sched_cache.clear()
	_sched_cache[key] = out
	return out

static func _has_umbrella(d: Dictionary) -> bool:
	return String(d.get("umbrella", d.get("portrait_color", ""))) != ""

## Weather team's state id ("clear", "rain", "storm", "rainbow"...), or a guess from rain.
func weather_state() -> String:
	var w := get_node_or_null("../Weather")
	if w and w.has_method("current"): return String(w.current())
	return "rain" if _raining else "clear"

## Resolve every villager's current entry to a concrete spot, spreading groups around shared places.
func _plan_all() -> Dictionary:
	var raw := {}
	var groups := {}
	for i in _order.size():
		var id: String = _order[i]
		var d: Dictionary = data.by_id[id]
		var e := _entry_for(id)
		var place = e.get("place", "plaza_centre")
		var act := String(e.get("do", "idle"))
		if place is String:
			if (place == d.home or place == "home_" + id or act == "sleep" or act == "inside") and not places.has_marker(place):
				place = places.home_door(id, d.home, i)
			if (act == "sleep" or act == "inside") and not places.is_indoor_place(place):
				e = e.duplicate()
				e.do = "inside"
				act = "inside"
		var gkey: String = str(place) + "|" + ("seat" if act in ["sit", "eat"] else ("stand" if act in ["chat", "idle", "cheer", "stroll"] else act))
		raw[id] = {"entry": e, "place": place, "act": act, "gkey": gkey}
		if not groups.has(gkey): groups[gkey] = []
		groups[gkey].append(id)
	var out := {}
	for id in _order:
		var r: Dictionary = raw[id]
		var base := places.entry_pos(r.place)
		var dest := base
		var yaw := places.facing(r.place, base)
		var grp: Array = groups[r.gkey]
		var k := grp.find(id)
		var n := grp.size()
		match r.act:
			"sit", "eat":
				dest = places.seat(r.place, base)
				if n > 1:
					var side := Vector3(cos(yaw), 0, -sin(yaw)) if not is_nan(yaw) else Vector3.RIGHT
					dest += side * ((k - (n - 1) * 0.5) * 0.62)
			"chat", "idle", "cheer", "stroll":
				if n > 1:
					var radius := 0.85 + 0.22 * n
					var a0 := float(hash(r.gkey) % 628) / 100.0
					var a := a0 + TAU * k / n
					dest = base + Vector3(cos(a), 0, sin(a)) * radius
					yaw = atan2(base.x - dest.x, base.z - dest.z)        # face the group's centre
			"sleep", "inside":
				pass
			_:
				if n > 1:
					var side2 := Vector3(cos(yaw), 0, -sin(yaw)) if not is_nan(yaw) else Vector3.RIGHT
					dest += side2 * ((k - (n - 1) * 0.5) * 1.5)
		if dest != base and world and world.has_method("height_at") and not _is_elevated(base):
			dest.y = world.height_at(dest.x, dest.z)
		if r.act != "fish": dest = places.dry(dest)      # QA S1: never send anyone to stand in the lake (fishers keep the shore)
		var e: Dictionary = r.entry
		var key := "%s|%s|%s|%.2f|%d" % [str(r.place), r.act, String(e.get("anim", "")), float(e.get("at", -1.0)), k]
		out[id] = {"entry": e, "place": r.place, "dest": dest, "yaw": yaw, "key": key}
	_spread_plan(out)
	return out

signal villagers_spawned
var _spawn_queue: Array = []
var spawned := false

func _spawn_staged() -> void:
	for e in _spawn_queue:
		var v: Dictionary = e[0]
		var n := NpcVillager.new()
		n.setup(v.id, v, int(e[1]), self)
		villagers[v.id] = n
		add_child(n)
		if not Net.offline:
			_add_sync(n)
		await get_tree().process_frame
		if not is_inside_tree(): return
	_spawn_queue.clear()
	for id in _order:
		var pd = data.by_id[id].get("pet", null)
		if pd is Dictionary and pet == null:
			pet = PET_SCRIPT.new()
			pet.setup(id, villagers[id], Color(String(pd.get("colour", pd.get("color", "#d9a05b")))))
			add_child(pet)
	_resync()
	if pet: pet.global_position = villagers[pet.owner_id].global_position + Vector3(0.9, 0, 0)
	spawned = true
	villagers_spawned.emit()

## P58: once the world's colliders exist, make sure every outdoor work spot has its station (see npc_work_stations.gd).
func _try_stations(delta: float) -> void:
	_stations_t -= delta
	if _stations_t > 0.0: return
	_stations_t = 1.0
	if world == null or not world.is_inside_tree() or not (world is Node3D): return
	var space := (world as Node3D).get_world_3d().direct_space_state
	var s := Vector3(Layout.SPAWN)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(s + Vector3(0, 50, 0), s - Vector3(0, 50, 0), 1))
	if hit.is_empty(): return            # world still loading
	_stations_done = true
	stations_placed = WorkStations.ensure(self, world as Node3D)
	if not stations_placed.is_empty():
		print("[npc] P58 placed %d missing work stations: %s" % [stations_placed.size(), stations_placed.map(func(x): return "%s@%s" % [x.id, x.place])])
		_resync()
		# QA S2: the navmesh was baked before these tables existed; bake once more so routes go around them
		var nv = world.get("nav")
		if nv is NavigationRegion3D and not (OS.get_cmdline_user_args().has("--no-nav")):
			if bool(world.get("nav_ready")): (nv as NavigationRegion3D).bake_navigation_mesh(true)
			elif world.has_signal("nav_baked"):
				world.connect("nav_baked", func(): (nv as NavigationRegion3D).bake_navigation_mesh(true), CONNECT_ONE_SHOT)

func _is_elevated(p: Vector3) -> bool:
	if world == null or not world.has_method("height_at") or p.y <= world.height_at(p.x, p.z) + 0.25: return false
	return places == null or places.surface_above_ground(p) > -INF      # P54: only on something really solid

func _on_rain_changed() -> void:
	if not spawned: return
	for id in _order:
		var v: NpcVillager = villagers[id]
		v.net_umbrella = _raining and v._has_umbrella() and v.state != "hidden" and not v._is_indoor_entry()
		if v.net_hidden or randf() > 0.45: continue
		var wl: Dictionary = v.data.get("weather_lines", {})
		var line = wl.get(_weather_seen, wl.get("rain" if _raining else "clear", ""))
		if line is Array: line = line[randi() % line.size()] if not line.is_empty() else ""
		if String(line) == "" and _raining:
			line = ["Oh! Rain!", "Here it comes...", "Better find some cover!", "Lovely weather for ducks."][randi() % 4]
		if String(line) != "": say(id, _fmt(String(line)), 3.0)
		if _weather_seen == "rainbow" and v.is_settled() and v.talks_with_body():
			v.gesture("Cheer")
	_update_schedules()

# =================================================================== world events
func _on_event_started(ev_id: String) -> void:
	if ev_id.contains("lost_pet") and pet:
		pet.set_hidden(true)
		if Net.is_host() and villagers.has(pet.owner_id):
			gather(places.home_door(pet.owner_id, String(data.by_id[pet.owner_id].home), _order.find(pet.owner_id)), [pet.owner_id], 3.0, "worried")
	if not Net.is_host() or not spawned: return
	for id in _order:
		var v: NpcVillager = villagers[id]
		var el: Dictionary = v.data.get("event_lines", {})
		var line = el.get(ev_id, "")
		if line is Array: line = line[randi() % line.size()] if not line.is_empty() else ""
		if String(line) != "" and not v.net_hidden and randf() < 0.6:
			say(id, _fmt(String(line)), 3.5)

func _on_event_ended(ev_id: String, _participants: Array = []) -> void:
	if ev_id.contains("lost_pet") and pet:
		pet.set_hidden(false)
		if Net.is_host() and villagers.has(pet.owner_id):
			release([pet.owner_id])
			villagers[pet.owner_id].gesture("Cheer")

func _poll_rain() -> bool:
	var w := get_node_or_null("../Weather")
	if w == null: return false
	if w.has_method("is_raining"): return bool(w.is_raining())
	for prop in ["state", "current", "weather"]:
		var s = w.get(prop)
		if s is String or s is StringName:
			return String(s) in ["rain", "storm", "thunderstorm"]
	return false

# =================================================================== conversations (host)
func _try_conversations() -> void:
	var now := GameState.total_minutes()
	var avail: Array = []
	for id in _order:
		if villagers[id].is_available_for_chat(): avail.append(id)
	if avail.size() < 2: return
	# scripted conversations first (largest groups first)
	var scripted := data.conversations.duplicate()
	scripted.sort_custom(func(a, b): return a.with.size() > b.with.size())
	var h := GameState.hour_float()
	for c in scripted:
		if now < int(_convo_cd.get(c.id, -1)) or now < int(_convo_cd.get(c.group, -1)): continue
		var ok := true
		for w in c.with:
			if w == PET_ID: continue
			if not avail.has(w):
				ok = false
				break
		var people: Array = c.with.filter(func(x): return x != PET_ID)
		if not ok or people.size() < 2 and not (people.size() == 1 and c.with.has(PET_ID)): continue
		if people.size() < 1 or not _close_together(people): continue
		if c.hours.size() >= 2 and not _in_hours(h, float(c.hours[0]), float(c.hours[1])): continue
		if not _weather_ok(String(c.weather)): continue
		if not c.days.is_empty() and not c.days.has((GameState.day() - 1) % 7): continue
		if c.event != "" and not _event_active(c.event): continue
		if c.once and _played_once.has(c.group): continue
		if not c.places.is_empty() and not _at_any_place(c.with, c.places): continue
		if c.weight < 1.0 and randf() > c.weight: continue
		_convo_cd[c.id] = now + SCRIPTED_COOLDOWN_MIN
		_convo_cd[c.group] = now + SCRIPTED_COOLDOWN_MIN
		if c.once: _played_once[c.group] = true
		_run_convo(c.id, people, c.lines)
		return
	# otherwise small talk between two villagers who are hanging out together
	for i in avail.size():
		for j in range(i + 1, avail.size()):
			var a: String = avail[i]
			var b: String = avail[j]
			var va: NpcVillager = villagers[a]
			var vb: NpcVillager = villagers[b]
			if va.global_position.distance_to(vb.global_position) > CONVO_RANGE: continue
			var social := ["chat", "idle", "sit", "eat", "cheer"]
			if not (social.has(va.activity()) and social.has(vb.activity())): continue
			var pk := a + "|" + b
			if now < int(_pair_cd.get(pk, -1)): continue
			if randf() > (0.6 if va.activity() == "chat" else 0.25): continue
			_pair_cd[pk] = now + SMALLTALK_COOLDOWN_MIN
			if data.smalltalk.is_empty(): return
			var lines: Array = data.smalltalk[randi() % data.smalltalk.size()]
			var mapped: Array = []
			for l in lines:
				var who := String(l.get("who", "a")) if l is Dictionary else "a"
				var text := String(l.get("text", "")) if l is Dictionary else String(l)
				mapped.append({"who": a if who == "a" else b, "text": text})
			_run_convo("smalltalk", [a, b], mapped)
			return

func _run_convo(cid: String, ids: Array, lines: Array) -> void:
	var centre := Vector3.ZERO
	for id in ids:
		var v: NpcVillager = villagers[id]
		v.in_convo = true
		centre += v.global_position
	centre /= float(ids.size())
	for id in ids:
		var v: NpcVillager = villagers[id]
		v.face_yaw(atan2(centre.x - v.global_position.x, centre.z - v.global_position.z))
		v.convo_role("listen")
	conversation_started.emit(cid, ids)
	var names := {}
	for id in ids: names[id] = String(data.by_id[id].name)
	for l in lines:
		var who := String(l.who)
		var is_pet := who == PET_ID
		if is_pet:
			if pet == null or not ids.has(pet.owner_id): continue
		elif not villagers.has(who) or not ids.has(who): continue
		# everyone still here?
		var broken := false
		for id in ids:
			var vv: NpcVillager = villagers[id]
			if not is_instance_valid(vv) or vv.state != "act" or vv.net_hidden: broken = true
		if broken: break
		var text := String(l.text)
		if ids.size() >= 2:
			text = text.replace("{a}", names[ids[0]]).replace("{b}", names[ids[1]])
		text = text.replace("{player}", "friend").replace("{pet}", "Biscuit")
		var secs := clampf(2.0 + text.length() * 0.055, 2.4, 7.0)
		var g := ""
		if not is_pet:
			var sp: NpcVillager = villagers[who]
			for id in ids:
				if id == who: continue
				var lv: NpcVillager = villagers[id]
				lv.face_yaw(atan2(sp.global_position.x - lv.global_position.x, sp.global_position.z - lv.global_position.z))
				lv.convo_role("listen")
			if ids.size() >= 2:
				var other: NpcVillager = villagers[ids[0] if ids[0] != who else ids[1]]
				sp.face_yaw(atan2(other.global_position.x - sp.global_position.x, other.global_position.z - sp.global_position.z))
			if sp.talks_with_body():
				sp.convo_role("talk")
				if text.strip_edges().ends_with("!") and randf() < 0.25: g = sp.A("hv/talk_laugh", "Cheer")
			else:
				g = _gesture_for(text)
		if Net.offline: _rpc_line(who, text, secs, g, ids)
		else: _rpc_line.rpc(who, text, secs, g, ids)
		await get_tree().create_timer(secs + 0.35).timeout
		if not is_inside_tree(): return
	for id in ids:
		var v: NpcVillager = villagers.get(id)
		if v:
			v.in_convo = false
			v.convo_face = NAN
			v.convo_role("")
	if Net.offline: _rpc_convo_end(ids)
	else: _rpc_convo_end.rpc(ids)

static func _gesture_for(text: String) -> String:
	var t := text.strip_edges()
	if t.ends_with("!") and randf() < 0.3: return "Cheer"
	if t.begins_with("...") or t.ends_with("..."): return ""
	return ["Interact", "Interact", "Use_Item", ""][randi() % 4]

## Every peer: show the bubble, voice blips, heads turn towards the speaker.
@rpc("authority", "call_local", "reliable")
func _rpc_line(npc_id: String, text: String, secs: float, gesture: String, listeners: Array = []) -> void:
	if npc_id == PET_ID:
		if pet: pet.bark(text, secs)
		return
	var v: NpcVillager = villagers.get(npc_id)
	if v == null: return
	v.bubble.show_text(text, secs)
	v.speak_voice(text)
	if gesture != "" and NpcVillager.model_has(v.model, gesture):
		v.model.play_upper(gesture, false)
		v._gesture_left = CharacterModel.anim_length(gesture)
	for lid in listeners:
		var lv: NpcVillager = villagers.get(lid)
		if lv == null: continue
		if lid == npc_id:
			var other_id = listeners[0] if listeners[0] != npc_id else (listeners[1] if listeners.size() > 1 else null)
			if other_id != null and villagers.has(other_id):
				v.model.look_at_point(villagers[other_id].head_point())
		else:
			lv.model.look_at_point(v.head_point())

@rpc("authority", "call_local", "reliable")
func _rpc_convo_end(ids: Array) -> void:
	for id in ids:
		var v: NpcVillager = villagers.get(id)
		if v: v.model.look_at_point(null)

func _close_together(ids: Array) -> bool:
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			if villagers[ids[i]].global_position.distance_to(villagers[ids[j]].global_position) > CONVO_RANGE:
				return false
	return true

func _at_any_place(ids: Array, plist: Array) -> bool:
	for place in plist:
		var p := places.pos(place)
		var ok := true
		for id in ids:
			if villagers[id].global_position.distance_to(p) > CONVO_RANGE + 3.0:
				ok = false
				break
		if ok: return true
	return false

func _weather_ok(w: String) -> bool:
	if w == "": return true
	var cur := weather_state()
	for x in w.split(","):
		var t := x.strip_edges()
		if t == cur: return true
		if t == "rain" and _raining: return true
		if t == "cloudy" and cur in ["partly_cloudy", "overcast", "cloudy"]: return true
	return false

func _event_active(ev: String) -> bool:
	var e := get_node_or_null("../Events")
	return e != null and e.has_method("is_active") and bool(e.is_active(ev))

static func _in_hours(h: float, a: float, b: float) -> bool:
	return (h >= a and h < b) if a <= b else (h >= a or h < b)

# =================================================================== barks (local)
func _try_bark() -> void:
	var me := Net.local_player()
	if me == null or _talking_id != "": return
	var now := Time.get_ticks_msec()
	for id in _order:
		var v: NpcVillager = villagers[id]
		if v.net_hidden or v.bubble.visible or v.in_convo: continue
		if v.global_position.distance_to(me.global_position) > BARK_RANGE: continue
		if now < int(_bark_cd.get(id, 0)): continue
		_bark_cd[id] = now + BARK_COOLDOWN_MS + randi() % 30000
		var barks: Array = v.data.get("barks", [])
		if barks.is_empty() or randf() < 0.35: continue
		v.bubble.show_text(_fmt(String(barks[randi() % barks.size()])), 3.2)
		v.model.play_upper(v.A("hv/emote_wave", "Cheer") if randf() < 0.25 else "Interact", false)
		v._gesture_left = 1.3
		return

# =================================================================== talking (local per player)
func open_talk(npc_id: String, player: Node) -> void:
	if _talking_id != "" or not villagers.has(npc_id): return
	await _begin_talk(npc_id, player)
	var did := ""
	if talk_hook.is_valid():
		var r = talk_hook.call(npc_id)
		if r is String: did = r
	if did != "" and data.dialogues.has(did):
		await _run_dialogue(npc_id, did)
	elif not bool(_rec(npc_id).get("met", false)) and data.dialogues.has("meet_" + npc_id):
		_rec(npc_id).met = true
		await _run_dialogue(npc_id, "meet_" + npc_id)
	else:
		await _small_talk(npc_id)
	if _pending_service.is_empty():
		_farewell(npc_id)
	_end_talk()
	if not _pending_service.is_empty():   # v13 interiors hook
		var sv := _pending_service
		_pending_service = {}
		Events.open_panel.emit(String(sv.get("panel", "")), (sv.get("data", {}) as Dictionary).duplicate(true))

## A goodbye bubble over the villager after the box closes (local).
func _farewell(npc_id: String) -> void:
	if _abort_talk: return
	var v: NpcVillager = villagers.get(npc_id)
	var lines: Array = v.data.get("farewell", []) if v else []
	if v and not lines.is_empty():
		v.bubble.show_text(_fmt(String(lines[randi() % lines.size()])), 2.6)
		v.speak_voice("bye")

## Quests: add/replace a node-graph dialogue at runtime.
func register_dialogue(dialogue_id: String, dialogue: Dictionary) -> void:
	data.dialogues[dialogue_id] = dialogue

func get_npc_position(npc_id: String) -> Vector3:
	var v: NpcVillager = villagers.get(npc_id)
	return v.global_position if v else Vector3.ZERO

func _begin_talk(npc_id: String, player: Node) -> void:
	_talking_id = npc_id
	_talk_player = player
	_abort_talk = false
	var v: NpcVillager = villagers[npc_id]
	if player and player.has_method("set_input_locked"): player.set_input_locked(true)
	if player and player.has_method("face_towards"): player.face_towards(v.global_position)
	if player is Node3D: v.model.look_at_point((player as Node3D).global_position + Vector3(0, 1.5, 0))
	Events.interact_prompt.emit("")
	Events.ui_panel_toggled.emit("dialogue", true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_hold(npc_id, true, player.global_position if player is Node3D else v.global_position)
	var r := _rec(npc_id)
	if int(r.get("talk_day", -1)) != GameState.day():
		r.talk_day = GameState.day()
		add_friendship(npc_id, TALK_POINTS)
	talked_to.emit(npc_id)
	var pts := friendship(npc_id)
	_box.open_for(v.data, _level_for(pts), _level_progress(pts))
	await get_tree().process_frame

func _end_talk() -> void:
	var id := _talking_id
	if id == "": return
	_box.close()
	_set_hold(id, false, Vector3.ZERO)
	var v: NpcVillager = villagers.get(id)
	if v: v.model.look_at_point(null)
	_talking_id = ""
	var p := _talk_player
	_talk_player = null
	Events.ui_panel_toggled.emit("dialogue", false)
	if is_instance_valid(p) and p.has_method("set_input_locked"): p.set_input_locked(false)
	GameState.save_character()
	dialogue_closed.emit(id)

func _small_talk(npc_id: String) -> void:
	var v: NpcVillager = villagers[npc_id]
	var d: Dictionary = v.data
	var r := _rec(npc_id)
	var line := ""
	var lvl := friendship_level(npc_id)
	var lines := NpcData.talk_lines(d, lvl - 1)
	if not bool(r.get("met", false)):
		r.met = true
		line = String(NpcData.talk_lines(d, 0)[0])
	else:
		line = String(lines[randi() % lines.size()])
		if lines.size() > 1 and line == _last_line.get(npc_id, ""):
			line = String(lines[(lines.find(line) + 1) % lines.size()])
		var greet = data.story("greeting", [npc_id, GameState.hour_float(), weather_state(), lvl], "")
		if greet is String and greet != "" and randf() < 0.5:
			line = greet
	_last_line[npc_id] = line
	var text := _fmt(line)
	var asked_about := false
	while not _abort_talk:
		var opts: Array = []
		var acts: Array = []
		var held := Inventory.selected_id()
		# SPEC v23 lost items (fishing finds): the owner always takes it back (no daily gift limit); anyone else
		# gently points you to the owner and you keep it.
		var lost_owner := String(ItemDB.get_item(held).get("owner_npc", "")) if held != "" else ""
		if lost_owner != "":
			opts.append(("Give back %s" if lost_owner == npc_id else "Show %s") % ItemDB.display_name(held))
			acts.append("gift" if lost_owner == npc_id else "lost_wrong")
		elif held != "" and _giftable(held) and int(r.get("gift_day", -1)) != GameState.day():
			opts.append("Give %s" % ItemDB.display_name(held))
			acts.append("gift")
		var services: Array = []   # v13 interiors hook
		if service_hook.is_valid():
			var sv = service_hook.call(npc_id)
			if sv is Array: services = sv
		for si in services.size():
			opts.append(String(services[si].get("text", "...")))
			acts.append("svc:%d" % si)
		if not asked_about and String(d.get("bio", "")) != "":
			opts.append("Tell me about yourself.")
			acts.append("about")
		opts.append("Goodbye!")
		acts.append("bye")
		if _pending_unlock_line != "":
			_box.show_line(_pending_unlock_line, [], v.A("hv/emote_wave", "Cheer"))
			_pending_unlock_line = ""
			if await _box_result == -2: return
		_box.show_line(text, opts)
		var res: int = await _box_result
		if res < 0: return
		if String(acts[res]).begins_with("svc:"):
			_pending_service = services[int(String(acts[res]).trim_prefix("svc:"))]
			return
		match acts[res]:
			"gift":
				var gr := _give_gift(npc_id, held)
				var reaction: String = gr[0]
				if reaction == "": continue
				var gl: Dictionary = d.get("gift_lines", {})
				text = _fmt(String(gr[1]) if String(gr[1]) != "" else String(gl.get(reaction, GIFT_DEFAULT_LINES[reaction])))
				if text.strip_edges() == "": text = GIFT_DEFAULT_LINES[reaction]
				var g: String = {"love": v.A("hv/emote_dance", "Cheer"), "like": v.A("hv/nod", ""),
					"neutral": "", "dislike": v.A("hv/emote_shrug", "Hit_B")}[reaction]
				_box.show_line(text, [], g)
				if g != "" and NpcVillager.model_has(v.model, g):
					v.model.play_upper(g, false)
					v._gesture_left = CharacterModel.anim_length(g)
				if await _box_result == -2: return
				text = _fmt(String(lines[randi() % lines.size()]))
			"lost_wrong":
				var on := String(data.by_id.get(lost_owner, {}).get("name", lost_owner.capitalize())).split(" ")[0]
				text = _fmt("Oh, that's not mine, but how kind of you to ask. I think it belongs to %s." % on)
			"about":
				asked_about = true
				text = _fmt(String(d.bio))
			_:
				return

func _run_dialogue(npc_id: String, did: String) -> void:
	var dlg: Dictionary = data.dialogues.get(did, {})
	var nodes: Dictionary = dlg.get("nodes", {})
	var node_id := String(dlg.get("start", "start" if nodes.has("start") else (nodes.keys()[0] if not nodes.is_empty() else "")))
	var guard := 0
	while node_id != "" and nodes.has(node_id) and not _abort_talk and guard < 200:
		guard += 1
		var n: Dictionary = nodes[node_id]
		var choices: Array = n.get("choices", [])
		var labels: Array = []
		for c in choices: labels.append(_fmt(String(c.get("text", "..."))))
		_box.show_line(_fmt(String(n.get("text", ""))), labels, String(n.get("anim", "")))
		var res: int = await _box_result
		if res == -2: return
		if choices.is_empty() or res < 0:
			if n.has("friendship"): add_friendship(npc_id, int(n.friendship))
			node_id = String(n.get("next", ""))
		else:
			var c: Dictionary = choices[res]
			if c.has("friendship"): add_friendship(npc_id, int(c.friendship))
			if c.has("flag"):
				if not GameState.profile.has("flags"): GameState.profile["flags"] = {}
				GameState.profile.flags[String(c.flag)] = true
			dialogue_choice.emit(npc_id, did, node_id, res, c)
			node_id = String(c.get("next", ""))

## Returns [reaction ("" = failed), line from Narrative ("" = use gift_lines)].
func _give_gift(npc_id: String, item_id: String) -> Array:
	if not Inventory.has(item_id, 1): return ["", ""]
	if not Inventory.remove(item_id, 1): return ["", ""]
	var d: Dictionary = data.by_id[npc_id]
	var reaction := NpcData.gift_reaction(d, item_id)
	var line := ""
	var pts: int = GIFT_POINTS[reaction]
	var it := ItemDB.get_item(item_id)
	if String(it.get("owner_npc", "")) == npc_id:
		# SPEC v23: a lost item handed back. Fishing (gift_given) adds the favour; no daily limit, no extra gift points.
		Audio.play("gift")
		gift_given.emit(npc_id, item_id, "like")
		return ["like", String(it.get("return_line", "Oh! I've been looking everywhere for this. Thank you!"))]
	var sr = data.story("gift_reaction", [npc_id, item_id], null)
	if sr is Dictionary and GIFT_POINTS.has(String(sr.get("tier", ""))):
		reaction = String(sr.tier)
		line = String(sr.get("line", ""))
		pts = int(sr.get("points", GIFT_POINTS[reaction]))
	_rec(npc_id).gift_day = GameState.day()
	Audio.play("gift")
	add_friendship(npc_id, pts)
	gift_given.emit(npc_id, item_id, reaction)
	return [reaction, line]

func _giftable(item_id: String) -> bool:
	var it := ItemDB.get_item(item_id)
	if it.is_empty(): return false
	return String(it.get("category", "")) not in ["tool", "building"]

func _set_hold(npc_id: String, on: bool, pos: Vector3) -> void:
	if Net.is_host():
		_apply_hold(npc_id, Net.my_id(), on, pos)
	else:
		_req_hold.rpc_id(1, npc_id, on, pos)

@rpc("any_peer", "call_remote", "reliable")
func _req_hold(npc_id: String, on: bool, pos: Vector3) -> void:
	if not Net.is_host(): return
	_apply_hold(npc_id, multiplayer.get_remote_sender_id(), on, pos)

func _apply_hold(npc_id: String, peer: int, on: bool, pos: Vector3) -> void:
	var v: NpcVillager = villagers.get(npc_id)
	if v == null: return
	if on: v.holders[peer] = pos
	else: v.holders.erase(peer)

func _fmt(s: String) -> String:
	return s.replace("{player}", String(GameState.profile.get("name", "friend")))

# =================================================================== friendship storage
func _rec(npc_id: String) -> Dictionary:
	if not GameState.profile.has("npc") or not (GameState.profile.npc is Dictionary):
		GameState.profile["npc"] = {}
	var all: Dictionary = GameState.profile.npc
	if not all.has(npc_id) or not (all[npc_id] is Dictionary):
		all[npc_id] = {"points": 0, "met": false, "talk_day": -1, "gift_day": -1}
	return all[npc_id]

static func _level_for(points: int) -> int:
	var lvl := 1
	for i in LEVEL_POINTS.size():
		if points >= LEVEL_POINTS[i]: lvl = i + 1
	return lvl

static func _level_progress(points: int) -> float:
	var lvl := _level_for(points)
	if lvl >= LEVEL_POINTS.size(): return 0.0
	var a: int = LEVEL_POINTS[lvl - 1]
	var b: int = LEVEL_POINTS[lvl]
	return clampf(float(points - a) / float(b - a), 0.0, 1.0)

# =================================================================== replication
func _add_sync(v: NpcVillager) -> void:
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	var cfg := SceneReplicationConfig.new()
	for prop in ["net_pos", "net_yaw", "net_speed"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	for prop in ["net_anim", "net_hidden", "net_held", "net_umbrella", "net_gesture"]:
		var path := NodePath(".:" + prop)
		cfg.add_property(path)
		cfg.property_set_spawn(path, true)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
	sync.replication_config = cfg
	sync.replication_interval = 0.1
	sync.delta_interval = 0.1
	sync.public_visibility = false
	v.add_child(sync)
	sync.root_path = NodePath("..")
	if Net.is_host():
		for pid in Net.ready_peers:
			if int(pid) != 1: sync.set_visibility_for(int(pid), true)

func _on_peer_ready(peer_id: int) -> void:
	if peer_id == 1: return
	if not spawned: await villagers_spawned
	for id in _order:
		var s: MultiplayerSynchronizer = villagers[id].get_node_or_null("Sync")
		if s: s.set_visibility_for(peer_id, true)
