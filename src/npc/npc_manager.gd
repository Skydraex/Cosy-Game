class_name NpcManager
extends Node3D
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

const LEVEL_POINTS := [0, 100, 300, 600, 1000]          # level 1..5 thresholds
const LEVEL_NAMES := ["Stranger", "Acquaintance", "Friend", "Close Friend", "Best Friend"]
const GIFT_POINTS := {"love": 80, "like": 40, "neutral": 15, "dislike": -25}
const TALK_POINTS := 10
const GIFT_DEFAULT_LINES := {"love": "I love it! Thank you so much!", "like": "Oh, that's lovely. Thank you!",
	"neutral": "Thank you!", "dislike": "Oh... um. Thanks, I suppose."}
const SCHEDULE_TICK := 0.5
const CONVO_TICK := 1.25
const WEATHER_TICK := 3.0
const CONVO_RANGE := 5.0
const SCRIPTED_COOLDOWN_MIN := 18 * 60      # a scripted conversation plays at most once per ~day
const SMALLTALK_COOLDOWN_MIN := 45
const HURRY_DIST := 55.0
const BARK_RANGE := 4.5
const BARK_COOLDOWN_MS := 70000
const TIME_JUMP_MIN := 30
const OUTDOOR_LEISURE := ["sit", "eat", "idle", "stroll", "chat", "cheer", "fish"]

## Quests team hook: func(npc_id: String) -> String (dialogue id to open instead of small talk, or "").
static var talk_hook: Callable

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

func _ready() -> void:
	name = "NPCs"
	add_to_group("npcs")
	world = get_node_or_null("../World")
	data = NpcData.new()
	data.load_all()
	places = NpcPlaces.new(world)
	var i := 0
	for v in data.villagers:
		var n := NpcVillager.new()
		n.setup(v.id, v, i, self)
		add_child(n)
		villagers[v.id] = n
		_order.append(v.id)
		if not Net.offline:
			_add_sync(n)
		i += 1
	_raining = _poll_rain()
	_resync()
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
	if _box and _box.is_open and _talking_id == npc_id:
		_box.set_hearts(lvl, _level_progress(r.points))
	if lvl > before:
		Events.toast.emit("%s now sees you as a %s!" % [villagers[npc_id].data.name, LEVEL_NAMES[lvl - 1]], "good")

## Events team: send villagers somewhere for a while. place: marker name or Vector3. ids empty = everyone.
func gather(place, npc_ids: Array = [], hours := 2.0, activity := "cheer") -> void:
	if not Net.is_host(): return
	var ids := npc_ids if not npc_ids.is_empty() else _order
	var until := GameState.total_minutes() + int(hours * 60.0)
	for id in ids:
		if villagers.has(id):
			_overrides[id] = {"place": place, "do": activity, "anim": "", "held": "", "until": until, "at": -1.0}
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
	_resync()

# =================================================================== frame
func _process(delta: float) -> void:
	_weather_t -= delta
	if _weather_t <= 0.0:
		_weather_t = WEATHER_TICK
		var r := _poll_rain()
		if r != _raining:
			_raining = r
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
	_bark_t -= delta
	if _bark_t <= 0.0:
		_bark_t = 1.0
		_try_bark()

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
	var sched: Array = d.rain_schedule if _raining and not d.rain_schedule.is_empty() else d.schedule
	var e := NpcData.entry_at(sched, h)
	if _raining and d.rain_schedule.is_empty() and String(d.get("umbrella", "")) == "" and OUTDOOR_LEISURE.has(String(e.do)):
		# no umbrella: shelter indoors until it clears
		e = e.duplicate()
		e.place = d.home
		e.do = "inside"
	return e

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
			if place == d.home or place.begins_with("home_") or act == "sleep" or act == "inside":
				if place == d.home or place == "home_" + id or act == "sleep" or act == "inside":
					place = places.home_door(id, d.home, i)
		var gkey: String = str(place) + "|" + ("seat" if act in ["sit", "eat"] else ("stand" if act in ["chat", "idle", "cheer", "stroll"] else act))
		raw[id] = {"entry": e, "place": place, "act": act, "gkey": gkey}
		if not groups.has(gkey): groups[gkey] = []
		groups[gkey].append(id)
	var out := {}
	for id in _order:
		var r: Dictionary = raw[id]
		var base := places.pos(r.place)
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
		var e: Dictionary = r.entry
		var key := "%s|%s|%s|%.2f|%d" % [str(r.place), r.act, String(e.get("anim", "")), float(e.get("at", -1.0)), k]
		out[id] = {"entry": e, "place": r.place, "dest": dest, "yaw": yaw, "key": key}
	return out

func _is_elevated(p: Vector3) -> bool:
	return world != null and world.has_method("height_at") and p.y > world.height_at(p.x, p.z) + 0.25

func _on_rain_changed() -> void:
	for id in _order:
		var v: NpcVillager = villagers[id]
		v.net_umbrella = _raining and v._has_umbrella() and v.state != "hidden" and not v._is_indoor_entry()
		if _raining and randf() < 0.5 and not v.net_hidden:
			say(id, ["Oh! Rain!", "Here it comes...", "Better find some cover!", "Lovely weather for ducks."][randi() % 4], 2.5)
	_update_schedules()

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
		if now < int(_convo_cd.get(c.id, -1)): continue
		var ok := true
		for w in c.with:
			if not avail.has(w):
				ok = false
				break
		if not ok or c.with.size() < 2: continue
		if not _close_together(c.with): continue
		if c.hours.size() >= 2 and not _in_hours(h, float(c.hours[0]), float(c.hours[1])): continue
		if c.weather != "" and ((c.weather == "rain") != _raining): continue
		if c.place != "" and not _all_at_place(c.with, c.place): continue
		_convo_cd[c.id] = now + SCRIPTED_COOLDOWN_MIN
		_run_convo(c.id, c.with, c.lines)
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
	conversation_started.emit(cid, ids)
	var names := {}
	for id in ids: names[id] = String(data.by_id[id].name)
	for l in lines:
		var who := String(l.who)
		if not villagers.has(who) or not ids.has(who): continue
		# everyone still here?
		var broken := false
		for id in ids:
			var vv: NpcVillager = villagers[id]
			if not is_instance_valid(vv) or vv.state != "act" or vv.net_hidden: broken = true
		if broken: break
		var text := String(l.text)
		if ids.size() >= 2:
			text = text.replace("{a}", names[ids[0]]).replace("{b}", names[ids[1]])
		text = text.replace("{player}", "friend")
		var secs := clampf(2.0 + text.length() * 0.055, 2.4, 7.0)
		# listeners turn towards the speaker
		var sp: NpcVillager = villagers[who]
		for id in ids:
			if id == who: continue
			var lv: NpcVillager = villagers[id]
			lv.face_yaw(atan2(sp.global_position.x - lv.global_position.x, sp.global_position.z - lv.global_position.z))
		var other: NpcVillager = villagers[ids[0] if ids[0] != who else ids[1]]
		sp.face_yaw(atan2(other.global_position.x - sp.global_position.x, other.global_position.z - sp.global_position.z))
		var g := _gesture_for(text)
		if Net.offline: _rpc_line(who, text, secs, g)
		else: _rpc_line.rpc(who, text, secs, g)
		await get_tree().create_timer(secs + 0.35).timeout
		if not is_inside_tree(): return
	for id in ids:
		var v: NpcVillager = villagers.get(id)
		if v:
			v.in_convo = false
			v.convo_face = NAN

static func _gesture_for(text: String) -> String:
	var t := text.strip_edges()
	if t.ends_with("!") and randf() < 0.3: return "Cheer"
	if t.begins_with("...") or t.ends_with("..."): return ""
	return ["Interact", "Interact", "Use_Item", ""][randi() % 4]

@rpc("authority", "call_local", "reliable")
func _rpc_line(npc_id: String, text: String, secs: float, gesture: String) -> void:
	var v: NpcVillager = villagers.get(npc_id)
	if v == null: return
	v.bubble.show_text(text, secs)
	if gesture != "": v.model.play_upper(gesture, false)
	v._gesture_left = CharacterModel.anim_length(gesture) if gesture != "" else 0.0

func _close_together(ids: Array) -> bool:
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			if villagers[ids[i]].global_position.distance_to(villagers[ids[j]].global_position) > CONVO_RANGE:
				return false
	return true

func _all_at_place(ids: Array, place: String) -> bool:
	var p := places.pos(place)
	for id in ids:
		if villagers[id].global_position.distance_to(p) > CONVO_RANGE + 2.0: return false
	return true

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
		v.model.play_upper("Cheer" if randf() < 0.25 else "Interact", false)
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
	else:
		await _small_talk(npc_id)
	_end_talk()

func _begin_talk(npc_id: String, player: Node) -> void:
	_talking_id = npc_id
	_talk_player = player
	_abort_talk = false
	var v: NpcVillager = villagers[npc_id]
	if player and player.has_method("set_input_locked"): player.set_input_locked(true)
	if player and player.has_method("face_towards"): player.face_towards(v.global_position)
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
	_last_line[npc_id] = line
	var text := _fmt(line)
	var asked_about := false
	while not _abort_talk:
		var opts: Array = []
		var acts: Array = []
		var held := Inventory.selected_id()
		if held != "" and _giftable(held) and int(r.get("gift_day", -1)) != GameState.day():
			opts.append("Give %s" % ItemDB.display_name(held))
			acts.append("gift")
		if not asked_about and String(d.get("bio", "")) != "":
			opts.append("Tell me about yourself.")
			acts.append("about")
		opts.append("Goodbye!")
		acts.append("bye")
		_box.show_line(text, opts)
		var res: int = await _box_result
		if res < 0: return
		match acts[res]:
			"gift":
				var reaction := _give_gift(npc_id, held)
				if reaction == "": continue
				var gl: Dictionary = d.get("gift_lines", {})
				text = _fmt(String(gl.get(reaction, GIFT_DEFAULT_LINES[reaction])))
				var g: String = {"love": "Cheer", "like": "", "neutral": "", "dislike": "Hit_B"}[reaction]
				_box.show_line(text, [], g)
				if g != "":
					v.model.play_upper(g, false)
					v._gesture_left = CharacterModel.anim_length(g)
				if await _box_result == -2: return
				text = _fmt(String(lines[randi() % lines.size()]))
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

func _give_gift(npc_id: String, item_id: String) -> String:
	if not Inventory.has(item_id, 1): return ""
	if not Inventory.remove(item_id, 1): return ""
	var d: Dictionary = data.by_id[npc_id]
	var reaction := NpcData.gift_reaction(d, item_id)
	_rec(npc_id).gift_day = GameState.day()
	add_friendship(npc_id, int(GIFT_POINTS[reaction]))
	gift_given.emit(npc_id, item_id, reaction)
	UiStyle.sfx("coin" if reaction in ["love", "like"] else "ui_click")
	return reaction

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
	for id in _order:
		var s: MultiplayerSynchronizer = villagers[id].get_node_or_null("Sync")
		if s: s.set_visibility_for(peer_id, true)
