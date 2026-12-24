class_name QuestManager
extends Node3D
## Quest engine (node "Quests" under WorldRoot, group "quests").
##  - Loads quest data via QuestDB (Narrative's src/story/quest_data.gd, else sample data).
##  - Progress is per player, saved in GameState.profile["quests"] with the character.
##  - Listens to Events + other teams' signals (connected when present) with polling fallbacks.
##  - Owns the journal (J), HUD tracker, completion fanfare and the world waypoint beacon.
## Public API: see src/quests/README.md.

signal quest_accepted(quest_id: String)
signal quest_progressed(quest_id: String)
signal quest_ready(quest_id: String)          # all objectives done, waiting for turn-in
signal quest_completed(quest_id: String)
signal chapter_started(chapter: int)
signal tracked_changed(quest_id: String)
signal coop_changed
signal changed                                # anything changed (UI refresh)

const JOURNAL_SCRIPT := "res://src/quests/ui/quest_journal_panel.gd"
const POLL_SECS := 0.4
const TEAM_HOOKS := [
	# [node name under WorldRoot, signal name, handler, objective type made exact by it]
	["NPCs", "talked_to", "_sig_talked_to", "talk_to"],
	["Fishing", "fish_landed", "_sig_fish_landed", "catch_fish"],
	["Fishing", "fish_caught", "_sig_fish_caught", "catch_fish"],
	["Resources", "bug_caught", "_sig_bug_caught", "catch_bug"],
	["Resources", "crafted", "_sig_crafted", "craft"],
	["Farm", "crop_planted", "_sig_crop_planted", "plant"],
	["Farm", "crop_harvested", "_sig_crop_harvested", "harvest"],
	["Farm", "building_placed", "_sig_building_placed", "build"],
	["Housing", "room_built", "_sig_room_built", "build_room"],
	["Events", "event_attended", "_sig_event_participated", "attend_event"],
	["Events", "event_participated", "_sig_event_participated", "attend_event"],
	["World", "secret_found", "_sig_secret_found", "find_secret"],
	["Home", "travel_finished", "_sig_travel_finished", "go_home_travel"],     # DESIGN v12 Home Gate
]

var db: QuestDB
var bundles: QuestBundles
const LEDGER_SCRIPT := "res://src/quests/ui/quest_ledger_panel.gd"
var coop: Dictionary = {}          # peer_id -> {name, chapter, chapter_title, quest_title, done_main, total_main}
var _hooked: Dictionary = {}       # "Node.signal" -> true
var _exact: Dictionary = {}        # objective kinds that have a real signal (fallbacks off)
var _poll := 0.0
var _hook_retry := 0.0
var _npc_marks: Dictionary = {}    # npc_id -> last state pushed
var _recent_gains: Array = []      # [{id, qty, frame}]
var _recent_removed: Dictionary = {}  # item -> qty (this frame)
var _recent_frame := -1
var _inv_counts: Dictionary = {}
var _build_counts: Dictionary = {}
var _last_npc_call: Dictionary = {}   # npc_id -> msec
var _started := false
var _talk_hooked := false
# UI
var ui_layer: CanvasLayer
var fx_layer: CanvasLayer
var tracker: Control
var beacon: Node3D
var _journal_fallback: Control
var _journal_layer: CanvasLayer
var _hud: Node
var _waypoint_pos = null

func _ready() -> void:
	name = "Quests"
	add_to_group("quests")
	db = QuestDB.new()
	db.load_all()
	_ensure_state()
	_ensure_action()
	bundles = QuestBundles.new()
	bundles.quests = self
	add_child(bundles)
	bundles.bundles_changed.connect(_refresh_bundle_objectives)
	Events.item_gained.connect(_on_item_gained)
	Events.xp_gained.connect(_on_xp_gained)
	Events.level_up.connect(_on_level_up)
	Events.inventory_changed.connect(_on_inventory_changed)
	Events.new_day.connect(func(_d): _refresh_availability())
	Events.player_spawned.connect(_on_player_spawned)
	if Events.has_signal("plot_claimed"): Events.plot_claimed.connect(_sig_plot_claimed)
	Events.player_despawned.connect(func(pid):
		if coop.erase(pid): coop_changed.emit())
	Events.ui_panel_toggled.connect(_on_panel_toggled)
	Events.build_mode_changed.connect(func(a): if tracker: tracker.visible = not a)
	_inv_counts = _count_bag()
	_build_counts = _count_my_buildings()
	beacon = QuestBeacon.new()
	beacon.name = "Waypoint"
	add_child(beacon)
	_start.call_deferred()

## Reload quest data (e.g. a test forcing QuestDB.SAMPLE). Clears this character's quest progress.
func reload_data(force := "", clear_progress := true) -> void:
	db.load_all(force)
	if clear_progress:
		GameState.profile["quests"] = {}
		GameState.profile["bundles"] = {}
	_ensure_state()
	if bundles: bundles.profile_changed()
	_npc_marks.clear()
	_refresh_availability()
	_update_waypoint()
	changed.emit()

func _start() -> void:
	_hook_teams()
	_setup_ui()
	_spawn_ledger()
	_refresh_availability()
	_sweep_objectives.call_deferred()
	_update_waypoint()
	get_tree().create_timer(2.0).timeout.connect(func(): if is_instance_valid(self): _apply_story_world())
	_started = true
	changed.emit()

# ================================================================== state
func state() -> Dictionary:
	return _ensure_state()

func _ensure_state() -> Dictionary:
	if not GameState.profile.has("quests") or not (GameState.profile.quests is Dictionary):
		GameState.profile["quests"] = {}
	var s: Dictionary = GameState.profile.quests
	if not s.has("active") or not (s.active is Dictionary): s["active"] = {}
	if not s.has("done") or not (s.done is Dictionary): s["done"] = {}
	if not s.has("tracked"): s["tracked"] = ""
	if not s.has("secrets") or not (s.secrets is Dictionary): s["secrets"] = {}
	if not s.has("owed") or not (s.owed is Dictionary): s["owed"] = {}
	s["v"] = 1
	# JSON round-trips ints as floats; drop quests that no longer exist in data
	for qid in s.active.keys():
		if db and not db.quests.has(qid):
			s.active.erase(qid)
			continue
		var a: Dictionary = s.active[qid]
		var p: Array = a.get("p", [])
		for i in p.size(): p[i] = int(p[i])
		if db:
			while p.size() < db.quests[qid].objectives.size(): p.append(0)
		a["p"] = p
	if not GameState.profile.has("unlocks") or not (GameState.profile.unlocks is Dictionary):
		GameState.profile["unlocks"] = {}
	for k in ["recipes", "blueprints"]:
		if not GameState.profile.unlocks.has(k): GameState.profile.unlocks[k] = []
	return s

func is_active(qid: String) -> bool: return state().active.has(qid)
func is_done(qid: String) -> bool: return state().done.has(qid)
func get_quest(qid: String) -> Dictionary: return db.get_quest(qid)
func active_ids() -> Array: return db.order.filter(func(id): return is_active(id))
func done_ids() -> Array: return db.order.filter(func(id): return is_done(id))

func progress_of(qid: String) -> Array:
	if is_done(qid):
		return db.quests[qid].objectives.map(func(o): return int(o.count))
	if not is_active(qid): return []
	return state().active[qid].p

func objective_done(qid: String, i: int) -> bool:
	var p := progress_of(qid)
	return i < p.size() and int(p[i]) >= int(db.quests[qid].objectives[i].count)

## Objectives that are "hand-ins" (talk_to/deliver) only open once every earlier objective is done.
func objective_open(qid: String, i: int) -> bool:
	var o: Dictionary = db.quests[qid].objectives[i]
	if not o.type in ["talk_to", "deliver"]: return true
	for j in i:
		if not objective_done(qid, j): return false
	return true

func all_objectives_done(qid: String) -> bool:
	if not is_active(qid): return is_done(qid)
	for i in db.quests[qid].objectives.size():
		if not objective_done(qid, i): return false
	return true

func current_objective(qid: String) -> int:
	for i in db.quests[qid].objectives.size():
		if not objective_done(qid, i) and objective_open(qid, i): return i
	return -1

# ------------------------------------------------------------------ chapters
func chapter_unlocked(n: int) -> bool:
	for c in db.chapter_numbers():
		if int(c) >= n: break
		for id in db.main_quests_in(int(c)):
			if not is_done(id): return false
	return true

func chapter_done(n: int) -> bool:
	var ids := db.main_quests_in(n)
	if ids.is_empty(): return false
	for id in ids:
		if not is_done(id): return false
	return true

## The chapter the player is on (first unlocked, unfinished chapter; last chapter when all done).
func current_chapter() -> int:
	var nums := db.chapter_numbers()
	for c in nums:
		if not chapter_done(int(c)) and not db.main_quests_in(int(c)).is_empty(): return int(c)
	return int(nums.back()) if not nums.is_empty() else 1

func chapter_progress(n: int) -> Vector2i:
	var ids := db.main_quests_in(n)
	var d := 0
	for id in ids: if is_done(id): d += 1
	return Vector2i(d, ids.size())

# ------------------------------------------------------------------ availability
func is_available(qid: String) -> bool:
	var q := get_quest(qid)
	if q.is_empty() or is_active(qid) or is_done(qid): return false
	if q.kind == "main" and not chapter_unlocked(q.chapter): return false
	for r in q.requires:
		if not is_done(r): return false
	# SPEC v17: no quest waits on how many in-game days have passed (min_day in data is ignored)
	for sk in q.min_level:
		if Skills.level(sk) < int(q.min_level[sk]): return false
	var npcs := _team("NPCs")
	if npcs and npcs.has_method("friendship_level"):
		for n in q.min_friendship:
			if int(npcs.friendship_level(n)) < int(q.min_friendship[n]): return false
	return true

func available_from(npc_id: String) -> Array:
	return db.order.filter(func(id): return db.quests[id].giver == npc_id and is_available(id))

func _refresh_availability() -> void:
	for id in db.order:
		if db.quests[id].giver == "" and is_available(id):
			accept(id)
	_ensure_tracked()
	_push_npc_markers()
	changed.emit()

# ================================================================== quest flow
## via_npc: the villager who offered it — leading "talk to <them>" objectives count as done.
func accept(qid: String, silent := false, via_npc := "") -> bool:
	if not is_available(qid): return false
	var q := get_quest(qid)
	var p: Array = []
	for o in q.objectives: p.append(0)
	state().active[qid] = {"p": p, "at": int(Time.get_unix_time_from_system())}
	for i in q.objectives.size():
		_init_objective(qid, i)
	if via_npc != "":
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			if o.type == "talk_to" and o.target == via_npc and objective_open(qid, i):
				p[i] = o.count
			elif o.type != "talk_to":
				break
	if not silent:
		_show_new_quest(q, via_npc)
	if state().tracked == "" or (q.kind == "main" and not is_active(state().tracked)):
		set_tracked(qid)
	quest_accepted.emit(qid)
	_after_change(qid)
	return true

func _init_objective(qid: String, i: int) -> void:
	var o: Dictionary = db.quests[qid].objectives[i]
	if o.type == "reach_skill_level":
		state().active[qid].p[i] = mini(Skills.level(o.target), o.count)
	elif o.type == "find_secret" and state().secrets.has(o.target):
		state().active[qid].p[i] = o.count   # already discovered earlier
	elif o.type == "go_home" and _has_home_plot():
		state().active[qid].p[i] = o.count        # this character already has a home plot
	elif o.type == "complete_bundle" and bundles:
		state().active[qid].p[i] = mini(bundles.objective_value(o.target), o.count)   # bundles filled earlier count
	elif o.type == "plant":
		# P37: seeds already in the ground on your home plot count (planting before talking to the giver)
		state().active[qid].p[i] = mini(planted_on_my_plot(String(o.target)), int(o.count))
	else:
		# P55: no main-line step may be soft-locked by doing the work early. Whatever the world or your bag already shows
		# counts the moment the step starts (soil placed, room built, crops harvested and kept, ore gathered, dish cooked...).
		var pre := already_done(o)
		if pre > 0: state().active[qid].p[i] = mini(pre, int(o.count))
		# a one-of-a-kind quest item you no longer have (sold, binned, stored) is handed back so the turn-in can happen
		if o.type == "deliver": _restore_key_item(o)

## P55: how much of objective `o` the character has ALREADY done (read from the world / bag). 0 when it can't be told.
func already_done(o: Dictionary) -> int:
	var t := String(o.get("target", ""))
	match String(o.type):
		"build":
			if t == "room": return maxi(0, _my_room_count() - 1)       # the starter room doesn't count
			if t == "any" or t == "": 
				var n := 0
				for k in _count_my_buildings(): n += int(_count_my_buildings()[k])
				return n
			return int(_count_my_buildings().get(t, 0))
		"harvest":
			if t == "any" or t == "": return _bag_category("crop")
			return Inventory.count(t.trim_prefix("seed_"))
		"gather", "craft", "catch_bug":
			if t == "any" or t == "" or t == "pool": return 0
			if t.begins_with("cat:"): return _bag_category(t.substr(4))
			return Inventory.count(t)
		"catch_fish":
			if t == "pool": return 0
			if t == "any" or t == "": return _bag_category("fish")
			return Inventory.count(t)
	return 0

func _bag_category(cat: String) -> int:
	var n := 0
	var bag := _count_bag()
	for id in bag:
		if String(ItemDB.get_item(String(id)).get("category", "")) == cat: n += int(bag[id])
	return n

func _my_room_count() -> int:
	var hs := _team("Housing")
	var hm := _home()
	if hs == null or not hs.has_method("house_data"): return 0
	var pid := int(hm.plot_of(_my_name())) if hm and hm.has_method("plot_of") else -1
	if pid < 0: return 0
	return (hs.house_data(pid).get("rooms", {}) as Dictionary).size()

## P55: key items (category "quest", e.g. Orrin's Hearthspark) can't be bought or crafted again; if a deliver step needs one
## the character no longer carries, it is given back (quietly owed if the bag is full).
func _restore_key_item(o: Dictionary) -> void:
	var id := String(o.get("target", ""))
	if String(ItemDB.get_item(id).get("category", "")) != "quest": return
	var missing := int(o.get("count", 1)) - Inventory.count(id)
	if missing > 0:
		give_item(id, missing)
		Events.toast.emit("You find %s tucked in your pocket after all." % ItemDB.display_name(id), "info")

## P37: how many crops matching `target` (crop or seed id, "any") are growing on the local character's home plot.
## Used when a plant objective starts, and polled as a safety net so planting inside the plot instance can never be missed.
func planted_on_my_plot(target: String) -> int:
	var f := _team("Farm")
	if f == null or not f.has_method("plot_data"): return 0
	var pid := -1
	var hm := _home()
	if hm and hm.has_method("plot_of"): pid = int(hm.plot_of(_my_name()))
	if pid < 0 and f.has_method("my_plot_id"): pid = int(f.my_plot_id())
	if pid < 0: return 0
	var want := target.trim_prefix("seed_")
	var n := 0
	var tiles: Dictionary = f.plot_data(pid).get("tiles", {})
	for k in tiles:
		var c := String((tiles[k] as Dictionary).get("crop", "")) if tiles[k] is Dictionary else ""
		if c != "" and (want == "any" or want == "" or c == want): n += 1
	return n

## P37: objective progress that can be read from the world (crops in the ground) is re-synced, and any active quest
## whose objectives are all done (e.g. an older save, or a missed event) is completed / marked ready.
func _sweep_objectives() -> void:
	for qid in active_ids():
		var q: Dictionary = db.quests[qid]
		var touched := false
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			if o.type != "plant" or objective_done(qid, i) or not objective_open(qid, i): continue
			var v := mini(planted_on_my_plot(String(o.target)), int(o.count))
			if v > int(state().active[qid].p[i]):
				state().active[qid].p[i] = v
				touched = true
		if touched:
			quest_progressed.emit(qid)
			_after_change(qid)
		elif is_active(qid) and all_objectives_done(qid):
			if q.turn_in == "" or not state().active[qid].get("ready", false):
				_check_ready(qid)

## complete_bundle objectives follow the character's bundle state (recomputed on every bundles_changed).
func _refresh_bundle_objectives() -> void:
	if bundles == null: return
	for qid in active_ids():
		var q: Dictionary = db.quests[qid]
		var touched := false
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			if o.type != "complete_bundle" or objective_done(qid, i): continue
			var v := mini(bundles.objective_value(o.target), int(o.count))
			if v != int(state().active[qid].p[i]):
				state().active[qid].p[i] = v
				touched = true
		if touched:
			quest_progressed.emit(qid)
			_after_change(qid)

## Grants rewards and moves the quest to done. Called automatically (turn_in == "") or by npc_interact.
func complete(qid: String) -> void:
	if not is_active(qid): return
	var q := get_quest(qid)
	state().active.erase(qid)
	state().done[qid] = int(Time.get_unix_time_from_system())     # SPEC v17: real timestamp (old saves: small day numbers)
	var granted := _grant_rewards(q)
	if state().tracked == qid: state().tracked = ""
	quest_completed.emit(qid)
	_show_fanfare(q, granted)
	_apply_story_world()
	var ch_before: int = q.chapter
	_refresh_availability()
	if q.kind == "main" and chapter_done(ch_before):
		var next := _next_chapter(ch_before)
		if next > 0:
			chapter_started.emit(next)
			var info := db.chapter_info(next)
			get_tree().create_timer(4.6).timeout.connect(func():
				if is_instance_valid(self): _show_chapter_banner(next, info.title))
	_ensure_tracked()
	_save()
	_broadcast_coop()
	changed.emit()
	_update_waypoint()
	var ns := next_step()
	if q.kind == "main" and not ns.is_empty():
		get_tree().create_timer(3.0).timeout.connect(func():
			if is_instance_valid(self) and not next_step().is_empty():
				Events.toast.emit("%s  (%s)" % [String(ns.text), String(ns.sub)], "good"))

## Story progress shown in the world (host only; World saves/syncs it): the Great Hearth brightens
## as the main quest advances, and waystones light up (mapping from Narrative).
const HEARTH_STEPS := [["mq1_5", 0.2], ["mq2_5", 0.35], ["mq3_5", 0.5], ["mq4_6", 0.7], ["mq5_6", 1.0]]
const WAYSTONES := {"mq4_3": ["waystone_forest", "waystone_meadow"], "mq4_4": ["waystone_quarry", "waystone_lake"]}
func _apply_story_world() -> void:
	if not Net.is_host(): return
	var w := _team("World")
	if w == null: return
	var sc = w.get("scenery")   # World builds its village lazily; skip until it exists
	if sc == null or (sc is Object and sc.get("village") == null): return
	if w.has_method("set_hearth_level"):
		var lvl := 0.08
		for st in HEARTH_STEPS:
			if is_done(String(st[0])): lvl = maxf(lvl, float(st[1]))
		w.set_hearth_level(lvl)
	if w.has_method("set_waystone_lit"):
		for qid in WAYSTONES:
			if is_done(qid) or (is_active(qid) and objective_done(qid, 0)):
				for stone in WAYSTONES[qid]: w.set_waystone_lit(stone, true)

func _next_chapter(n: int) -> int:
	for c in db.chapter_numbers():
		if int(c) > n and not db.main_quests_in(int(c)).is_empty(): return int(c)
	return -1

func _grant_rewards(q: Dictionary) -> Dictionary:
	var r: Dictionary = q.rewards
	var out := {"coins": 0, "items": {}, "xp": {}, "recipes": [], "blueprints": [], "friendship": {}}
	if r.coins > 0:
		Inventory.add_coins(r.coins)
		out.coins = r.coins
	for id in r.items:
		if ItemDB.has(id):
			give_item(id, int(r.items[id]))      # a full bag never loses a reward: the rest is owed
			out.items[id] = int(r.items[id])
	for sk in r.xp:
		if Skills.SKILLS.has(sk):
			Skills.add_xp(sk, int(r.xp[sk]))
			out.xp[sk] = int(r.xp[sk])
	var un: Dictionary = GameState.profile.unlocks
	for rid in r.recipes:
		if not rid in un.recipes: un.recipes.append(rid)
		out.recipes.append(rid)
	for bp in r.blueprints:
		if not bp in un.blueprints: un.blueprints.append(bp)
		if ItemDB.has(bp): give_item(bp, 1)
		out.blueprints.append(bp)
	var npcs := _team("NPCs")
	for n in r.friendship:
		if npcs and npcs.has_method("add_friendship"):
			npcs.add_friendship(n, int(r.friendship[n]))
			out.friendship[n] = int(r.friendship[n])
	return out

## Reward items (quests + bundles). What doesn't fit in the bag is remembered per character in
## profile.quests.owed {id: qty} and handed over as soon as there is room (checked on every inventory change).
func give_item(id: String, qty: int) -> void:
	if qty <= 0 or not ItemDB.has(id): return
	var left := Inventory.add(id, qty)
	if left > 0:
		var owed: Dictionary = state().owed
		owed[id] = int(owed.get(id, 0)) + left
		Events.toast.emit("Your bag is full. %d %s will be kept for you until there's room." % [left, ItemDB.display_name(id)], "info")

func owed_items() -> Dictionary:
	return state().owed

var _paying := false
func _pay_owed() -> void:
	if _paying or state().owed.is_empty(): return
	_paying = true
	var owed: Dictionary = state().owed
	for id in owed.keys():
		var want := int(owed[id])
		var room := _room_for(String(id))
		if want <= 0 or not ItemDB.has(id):
			owed.erase(id)
		elif room > 0:
			var n := mini(want, room)
			var left := Inventory.add(id, n)
			var got := n - left
			if got >= want: owed.erase(id)
			else: owed[id] = want - got
			if got > 0: Events.toast.emit("Kept for you: %d %s" % [got, ItemDB.display_name(id)], "good")
	_paying = false

## How many of `id` fit in the bag right now (without the "bag is full" toast Inventory.add would show).
func _room_for(id: String) -> int:
	var max_stack := int(ItemDB.get_item(id).get("stack", 99))
	var room := 0
	for sl in Inventory.slots:
		if sl.is_empty(): room += max_stack
		elif sl.get("id", "") == id: room += max_stack - int(sl.qty)
	return room

func abandon(qid: String) -> void:
	# Side quests only; main quests can't be dropped.
	if not is_active(qid) or get_quest(qid).kind == "main": return
	state().active.erase(qid)
	if state().tracked == qid: state().tracked = ""
	_ensure_tracked()
	_after_change("")

# ------------------------------------------------------------------ progress
## Generic entry point: any team (or test) can report an action. extra: {from_pool, room, category}
func report(type: String, target: String = "any", qty: int = 1, extra: Dictionary = {}) -> void:
	if qty <= 0: return
	for qid in active_ids():
		var q: Dictionary = db.quests[qid]
		var touched := false
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			if o.type != type or objective_done(qid, i) or not objective_open(qid, i): continue
			if not _matches(o, target, extra): continue
			var p: Array = state().active[qid].p
			p[i] = mini(int(p[i]) + qty, int(o.count))
			touched = true
			if p[i] >= o.count: _audio("notify", "pickup")   # objective ticked (tracker pulses + checkmark pops)
		if touched:
			quest_progressed.emit(qid)
			_after_change(qid)

func _matches(o: Dictionary, target: String, extra: Dictionary) -> bool:
	var want: String = o.target
	if want == "any" or want == "": return true
	if want == "pool": return bool(extra.get("from_pool", false))
	if want == "room": return bool(extra.get("room", false))
	if want.begins_with("cat:"):
		return String(ItemDB.get_item(target).get("category", extra.get("category", ""))) == want.substr(4)
	if target == want: return true
	# seeds / crops are interchangeable for plant + harvest
	if o.type in ["plant", "harvest"]:
		return target.trim_prefix("seed_") == want.trim_prefix("seed_")
	return false

func _after_change(qid: String) -> void:
	if qid != "" and is_active(qid):
		_check_ready(qid)
	if WAYSTONES.has(qid): _apply_story_world()
	_push_npc_markers()
	_update_waypoint()
	_broadcast_coop()
	changed.emit()

func _check_ready(qid: String) -> void:
	if not all_objectives_done(qid): return
	var q := get_quest(qid)
	if q.turn_in == "":
		complete(qid)
	elif not state().active[qid].get("ready", false):
		state().active[qid]["ready"] = true
		Events.toast.emit("Return to %s" % npc_name(q.turn_in), "good")
		quest_ready.emit(qid)

# ------------------------------------------------------------------ NPC conversation
## The NPC team calls this when the local player talks to a villager. Side effects happen here
## (accept / deliver / talk_to / turn in). Returns {} or {lines, quest_id, action, speaker}.
func npc_interact(npc_id: String, auto_accept := true) -> Dictionary:
	_last_npc_call[npc_id] = Time.get_ticks_msec()
	var spk := npc_name(npc_id)
	# 1) talk_to / deliver objectives
	var delivered_lines: Array = []
	var touched_q := ""
	for qid in active_ids():
		var q: Dictionary = db.quests[qid]
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			if objective_done(qid, i) or not objective_open(qid, i): continue
			if o.type == "talk_to" and o.target == npc_id:
				state().active[qid].p[i] = o.count
				touched_q = qid
			elif o.type == "deliver" and o.npc == npc_id:
				var need: int = o.count - int(state().active[qid].p[i])
				var have := Inventory.count(o.target)
				if have <= 0: continue
				var give := mini(need, have)
				Inventory.remove(o.target, give)
				state().active[qid].p[i] = int(state().active[qid].p[i]) + give
				touched_q = qid
				delivered_lines.append("(You hand over %d %s.)" % [give, ItemDB.display_name(o.target)])
		if touched_q == qid:
			quest_progressed.emit(qid)
	# 2) turn-ins (including quests just finished by step 1)
	for qid in active_ids():
		var q: Dictionary = db.quests[qid]
		if (q.turn_in == npc_id or (q.turn_in == "" and qid == touched_q)) and all_objectives_done(qid):
			var lines: Array = delivered_lines + (q.dialogue.get("complete", []) if not q.dialogue.get("complete", []).is_empty() else ["Thank you! That's everything."])
			complete(qid)
			return {"lines": lines, "quest_id": qid, "action": "turn_in", "speaker": spk}
	if touched_q != "":
		_after_change(touched_q)
		var tq: Dictionary = db.quests[touched_q]
		var pl: Array = tq.dialogue.get("progress", [])
		return {"lines": delivered_lines + (pl if not pl.is_empty() else []), "quest_id": touched_q,
			"action": "deliver" if not delivered_lines.is_empty() else "progress", "speaker": spk}
	# 3) offers
	var offers := available_from(npc_id)
	if not offers.is_empty():
		var qid: String = offers[0]
		var q := get_quest(qid)
		var lines: Array = q.dialogue.get("offer", [])
		if lines.is_empty(): lines = [q.summary]
		if auto_accept: accept(qid, false, npc_id)
		return {"lines": lines, "quest_id": qid, "action": "offer", "speaker": spk, "main": q.kind == "main"}
	# 4) progress chatter for quests waiting on this NPC
	for qid in active_ids():
		var q: Dictionary = db.quests[qid]
		if q.turn_in == npc_id or q.giver == npc_id:
			var pl: Array = q.dialogue.get("progress", [])
			if not pl.is_empty():
				return {"lines": pl, "quest_id": qid, "action": "progress", "speaker": spk}
	return {}

## Peek without side effects (for NPC UIs that want to show an icon or a "Quest" option).
func get_dialogue(npc_id: String) -> Dictionary:
	for qid in active_ids():
		var q: Dictionary = db.quests[qid]
		if q.turn_in == npc_id and all_objectives_done(qid):
			return {"lines": q.dialogue.get("complete", []), "quest_id": qid, "action": "turn_in"}
	var offers := available_from(npc_id)
	if not offers.is_empty():
		return {"lines": get_quest(offers[0]).dialogue.get("offer", []), "quest_id": offers[0], "action": "offer"}
	return {}

## Two-step variant: NPC shows get_dialogue() lines, then calls this.
func dialogue_finished(npc_id: String, quest_id: String = "", action: String = "") -> void:
	if action == "offer" and quest_id != "": accept(quest_id, false, npc_id)
	else: npc_interact(npc_id)

func npc_marker_state(npc_id: String) -> String:
	for qid in active_ids():
		var q: Dictionary = db.quests[qid]
		if q.turn_in == npc_id and all_objectives_done(qid): return "turn_in"
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			if objective_done(qid, i) or not objective_open(qid, i): continue
			if (o.type == "talk_to" and o.target == npc_id) or (o.type == "deliver" and o.npc == npc_id and Inventory.count(o.target) > 0):
				return "turn_in"
	var av := available_from(npc_id)
	if not av.is_empty():
		for id in av:
			if db.quests[id].kind == "main": return "main"
		return "available"
	for qid in active_ids():
		if db.quests[qid].turn_in == npc_id: return "progress"
	return ""

func _push_npc_markers() -> void:
	var npcs := _team("NPCs")
	var ids := {}
	for id in db.order:
		var q: Dictionary = db.quests[id]
		if q.giver != "": ids[q.giver] = true
		if q.turn_in != "": ids[q.turn_in] = true
		for o in q.objectives:
			if o.type == "talk_to": ids[o.target] = true
			if o.npc != "": ids[o.npc] = true
	for n in ids:
		var st := npc_marker_state(n)
		if _npc_marks.get(n, null) == st: continue
		_npc_marks[n] = st
		if npcs and npcs.has_method("set_quest_marker"):
			npcs.set_quest_marker(n, st)

func npc_name(npc_id: String) -> String:
	var npcs := _team("NPCs")
	if npcs and npcs.has_method("npc_data"):
		var d = npcs.npc_data(npc_id)
		if d is Dictionary and String(d.get("name", "")) != "": return String(d.name)
	return String(db.npc_names.get(npc_id, npc_id.replace("_", " ").capitalize()))

# ================================================================== tracking + waypoint
func tracked_id() -> String:
	return String(state().tracked)

func set_tracked(qid: String) -> void:
	if qid != "" and not is_active(qid): return
	state().tracked = qid
	tracked_changed.emit(qid)
	_update_waypoint()
	changed.emit()

func _ensure_tracked() -> void:
	if is_active(tracked_id()): return
	var ids := active_ids()
	var pick := ""
	for id in ids:
		if db.quests[id].kind == "main":
			pick = id
			break
	if pick == "" and not ids.is_empty(): pick = ids[0]
	if pick != tracked_id():
		state().tracked = pick
		tracked_changed.emit(pick)

## The story's next step while NO main quest is active (playtest P10: a new player must never be left with nothing to do).
## {} when a main quest is running or the story is finished, else
## {kind: "offer" (talk to `npc` to start `quest`) | "wait" (blocked: `text` says what is needed), quest, npc, title, text, sub}.
func next_step() -> Dictionary:
	if db == null: return {}
	for id in db.order:
		if db.quests[id].kind == "main" and is_active(id): return {}
	for id in db.order:
		var q: Dictionary = db.quests[id]
		if q.kind != "main" or is_done(id): continue
		if is_available(id):
			if q.giver == "": return {}      # starts by itself on the next refresh
			return {"kind": "offer", "quest": id, "npc": q.giver, "title": q.title,
				"text": "Talk to %s" % npc_name(q.giver), "sub": "New story quest: %s" % q.title}
		return {"kind": "wait", "quest": id, "npc": q.giver, "title": q.title, "text": _blocked_reason(id),
			"sub": "Next story quest: %s" % q.title}
	return {}

func _blocked_reason(qid: String) -> String:
	var q := get_quest(qid)
	for r in q.requires:
		if not is_done(r): return "Finish \"%s\" first" % String(get_quest(r).get("title", r))
	for sk in q.min_level:
		if Skills.level(sk) < int(q.min_level[sk]): return "Reach %s level %d" % [String(sk).capitalize(), int(q.min_level[sk])]
	var npcs := _team("NPCs")
	if npcs and npcs.has_method("friendship_level"):
		for n in q.min_friendship:
			if int(npcs.friendship_level(n)) < int(q.min_friendship[n]): return "Become better friends with %s" % npc_name(n)
	return "Keep exploring the valley"

## World position the tracked quest points at right now (null = nowhere specific).
func waypoint_position():
	var qid := tracked_id()
	if qid == "" or not is_active(qid):
		var ns := next_step()
		return npc_position(String(ns.npc)) if ns.get("kind", "") == "offer" else null
	var q := get_quest(qid)
	if all_objectives_done(qid):
		return npc_position(q.turn_in) if q.turn_in != "" else null
	var i := current_objective(qid)
	if i < 0: return null
	var o: Dictionary = q.objectives[i]
	if o.marker != "": return marker_position(o.marker)
	match o.type:
		"visit": return marker_position(o.target)
		"talk_to": return npc_position(o.target)
		"deliver":
			if Inventory.count(o.target) >= o.count - int(state().active[qid].p[i]): return npc_position(o.npc)
		"plant", "harvest", "build", "go_home": return marker_position("my_plot")
	return null

func _update_waypoint() -> void:
	var p = _route(waypoint_position())
	_waypoint_pos = p
	if beacon: beacon.set_target(p)
	var mm = _minimap()
	if mm:
		if p == null:
			if mm.has_method("clear_waypoint"): mm.clear_waypoint("quest")
		elif mm.has_method("set_waypoint"):
			mm.set_waypoint("quest", p, UiStyle.GOLD)

## AD r97: with the staged world load the HUD is added after Quests, so the tracker started in a fallback holder pinned
## at y = 300 (under the clock, i.e. behind the minimap). As soon as the HUD exists the tracker moves into its
## "right_quest" slot (laid out under the minimap, never overlapping it).
func _adopt_hud_slot() -> void:
	if tracker == null or not tracker.follow_minimap: return
	var h := _team("HUD")
	if h == null or not h.has_method("add_widget"): return
	_hud = h
	var holder := tracker.get_parent()
	if holder: holder.remove_child(tracker)
	tracker.follow_minimap = false
	tracker.position = Vector2.ZERO
	h.add_widget("right_quest", tracker)
	if holder and holder.name == "TrackerHolder": holder.queue_free()

func _minimap() -> Object:
	if _hud == null or not is_instance_valid(_hud): _hud = _team("HUD")      # staged load: HUD may come after us
	if _hud and is_instance_valid(_hud) and "minimap" in _hud and _hud.minimap and is_instance_valid(_hud.minimap):
		return _hud.minimap
	return null

func waypoint_distance() -> float:
	if _waypoint_pos == null: return -1.0
	var me := Net.local_player()
	if me == null: return -1.0
	var a: Vector3 = me.global_position
	var b: Vector3 = _waypoint_pos
	return Vector2(a.x - b.x, a.z - b.z).length()

var _markers_cache: Dictionary = {}
var _markers_t := -100.0
func marker_position(m: String):
	if m == "home_gate":       # SPEC v34: the garden gate beside the road, not the archway
		var hm := _home()
		if hm and hm.has_method("valley_gate_position"):
			var gp: Vector3 = hm.valley_gate_position()
			if gp != Vector3.INF: return gp
	var w := _team("World")
	if w:
		if w.has_method("markers"):
			var now := Time.get_ticks_msec() / 1000.0
			if now - _markers_t > 5.0:
				_markers_t = now
				var all = w.markers()
				_markers_cache = all if all is Dictionary else {}
			if _markers_cache.has(m): return _markers_cache[m]
		elif w.has_method("get_marker"):
			var v = w.get_marker(m)
			if v is Vector3 and v != Vector3.INF and not is_nan(v.x): return v
	return _fallback_marker(m)

func _fallback_marker(m: String):
	match m:
		"hearth_ledger":
			var h = marker_position("hearth_shrine") if m != "hearth_shrine" else null
			return (h + Vector3(3.0, 0, 2.0)) if h is Vector3 else Layout.VILLAGE + Vector3(3.0, 0, 2.0)
		"plaza_centre", "plaza": return Layout.VILLAGE
		"notice_board": return Layout.NOTICE_BOARD
		"market_stall", "shop": return Layout.SHOP
		"workbench": return Layout.WORKBENCH
		"cooking_station", "cooking": return Layout.COOKING
		"wardrobe": return Layout.WARDROBE
		"forest_gate": return Layout.VILLAGE.lerp(Layout.FOREST.center, 0.42)
		"quarry_entrance": return Layout.VILLAGE.lerp(Layout.QUARRY.center, 0.55)
		"meadow_hill": return Layout.MEADOW.center
		"lake_shore_west", "lake": return Layout.LAKE.center + Vector3(-Layout.LAKE.radius, 0, 0)
		"pier_end", "pier": return Layout.LAKE.center.lerp(Layout.VILLAGE, 0.28)
		"my_plot":
			# DESIGN v12: the plot is an instance behind the Home Gate. In the valley, point at the gate.
			var hm := _home()
			if hm:
				var hp := int(hm.plot_of(_my_name())) if hm.has_method("plot_of") else -1
				if int(hm.current_pid()) == hp and hp >= 0:
					return hm.center(hp) if hm.has_method("center") else null
				return marker_position("home_gate")
			var f := _team("Farm")
			if f and f.has_method("my_plot_id"):
				var pid := int(f.my_plot_id())
				if pid >= 0 and pid < Layout.PLOTS.size(): return Layout.PLOTS[pid]
			return marker_position("home_gate")
		"home_gate":
			return marker_position("plots_path")      # until World adds the gate marker
	return null

# ------------------------------------------------------------------ home plots (DESIGN v12)
func _home() -> Node:
	var h := get_tree().get_first_node_in_group("home_plots") if is_inside_tree() else null
	return h if h and h.has_method("current_pid") else null

func _my_name() -> String:
	var n := String(Net.players.get(Net.my_id(), {}).get("name", ""))
	return n if n != "" else String(GameState.profile.get("name", ""))

func _has_home_plot() -> bool:
	var hm := _home()
	if hm and hm.has_method("plot_of"): return int(hm.plot_of(_my_name())) >= 0
	var f := _team("Farm")
	return f != null and f.has_method("my_plot_id") and int(f.my_plot_id()) >= 0

## Am I standing on my own plot right now?
func _on_my_plot() -> bool:
	var hm := _home()
	if hm and hm.has_method("plot_of"):
		var hp := int(hm.plot_of(_my_name()))
		return hp >= 0 and int(hm.current_pid()) == hp
	var f := _team("Farm")
	var me := Net.local_player()
	if f == null or me == null or not f.has_method("my_plot_id"): return false
	var pid := int(f.my_plot_id())
	return pid >= 0 and Layout.plot_at(me.global_position) == pid

func _sig_plot_claimed(pid: int, owner_name: String) -> void:
	if owner_name == _my_name(): report("go_home", "any", 1)

func _sig_travel_finished(pid: int) -> void:
	var hm := _home()
	if hm and hm.has_method("plot_of") and int(hm.plot_of(_my_name())) == pid and pid >= 0:
		report("go_home", "any", 1)
	_update_waypoint()

## While you are inside a home plot, anything in the valley is reached through the return gate: point there instead.
func _route(p):
	if not (p is Vector3): return p
	var hm := _home()
	if hm == null or int(hm.current_pid()) < 0 or not hm.has_method("center"): return p
	var c: Vector3 = hm.center(int(hm.current_pid()))
	if Vector2(p.x - c.x, p.z - c.z).length() < 60.0: return p
	if hm.has_method("return_gate_position"): return hm.return_gate_position(int(hm.current_pid()))
	return c + Vector3(0, 0, 16.0)       # the return gate is on the plot's south edge

func npc_position(npc_id: String):
	if npc_id == "": return null
	var npcs := _team("NPCs")
	if npcs and npcs.has_method("get_npc"):
		var n = npcs.get_npc(npc_id)
		if n is Node3D and is_instance_valid(n): return n.global_position
	for n in get_tree().get_nodes_in_group("npc"):
		if "npc_id" in n and String(n.npc_id) == npc_id and n is Node3D:
			return n.global_position
	return null

# ================================================================== listeners
func _frame() -> int: return Engine.get_process_frames()

func _on_item_gained(id: String, qty: int) -> void:
	if _recent_frame != _frame():
		_recent_frame = _frame()
		_recent_gains.clear()
		_recent_removed.clear()
	_recent_gains.append({"id": id, "qty": qty})
	report("gather", id, qty, {"category": ItemDB.get_item(id).get("category", "")})
	var cat := String(ItemDB.get_item(id).get("category", ""))
	if cat == "fish" and not _exact.has("catch_fish"): report("catch_fish", id, qty)
	elif cat == "bug" and not _exact.has("catch_bug"): report("catch_bug", id, qty)

func _on_inventory_changed() -> void:
	var now := _count_bag()
	if _recent_frame != _frame():
		_recent_frame = _frame()
		_recent_gains.clear()
		_recent_removed.clear()
	for id in _inv_counts:
		var d := int(_inv_counts[id]) - int(now.get(id, 0))
		if d > 0: _recent_removed[id] = int(_recent_removed.get(id, 0)) + d
	_inv_counts = now
	if _started: _update_waypoint.call_deferred()
	if not _paying and not state().owed.is_empty(): _pay_owed.call_deferred()

func _on_xp_gained(skill: String, _amount: int, _total: int) -> void:
	if _recent_frame != _frame(): return
	if skill == "farming" and not _exact.has("plant"):
		for id in _recent_removed:
			if String(id).begins_with("seed_"):
				report("plant", String(id).trim_prefix("seed_"), int(_recent_removed[id]))
		_recent_removed.clear()
	for g in _recent_gains:
		var it := ItemDB.get_item(g.id)
		if skill == "farming" and it.get("category", "") == "crop" and not _exact.has("harvest"):
			report("harvest", g.id, g.qty)
		elif skill in ["cooking", "building"] and not _exact.has("craft"):
			for r in Recipes.all():
				if r.output.item == g.id and r.skill == skill:
					report("craft", g.id, g.qty)
					break
	_recent_gains.clear()

func _on_level_up(skill: String, level: int) -> void:
	for qid in active_ids():
		var q: Dictionary = db.quests[qid]
		var touched := false
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			if o.type == "reach_skill_level" and o.target == skill and not objective_done(qid, i):
				state().active[qid].p[i] = mini(level, o.count)
				touched = true
		if touched:
			quest_progressed.emit(qid)
			_after_change(qid)
	_refresh_availability()

# --- team signals (variadic so a slightly different signature never breaks the connection)
func _sig_talked_to(...args: Array) -> void:
	var npc := String(args[0]) if args.size() > 0 else ""
	if npc == "": return
	if _talk_hooked: return   # the NPC dialogue box asks us through talk_hook instead
	if Time.get_ticks_msec() - int(_last_npc_call.get(npc, -10000)) < 1500: return  # NPC already called npc_interact
	var res := npc_interact(npc)
	if not res.is_empty() and not (res.lines as Array).is_empty():
		Events.toast.emit("%s: \"%s\"" % [res.speaker, String(res.lines[0])], "info")

func _sig_fish_caught(...args: Array) -> void:
	if args.is_empty(): return
	var from_pool := bool(args[1]) if args.size() > 1 else false
	report("catch_fish", String(args[0]), 1, {"from_pool": from_pool})

func _sig_fish_landed(...args: Array) -> void:
	if args.is_empty() or not (args[0] is Dictionary): return
	var info: Dictionary = args[0]
	report("catch_fish", String(info.get("id", "")), 1, {"from_pool": bool(info.get("in_pool", info.get("pool", false)))})

func _sig_bug_caught(...args: Array) -> void:
	if not args.is_empty(): report("catch_bug", String(args[0]), 1)

func _sig_crafted(...args: Array) -> void:
	if args.size() < 2: return
	report("craft", String(args[1]), int(args[2]) if args.size() > 2 else 1)

func _sig_crop_planted(...args: Array) -> void:
	if not args.is_empty(): report("plant", String(args[0]), 1)

func _sig_crop_harvested(...args: Array) -> void:
	if not args.is_empty(): report("harvest", String(args[0]), int(args[1]) if args.size() > 1 else 1)

func _sig_building_placed(...args: Array) -> void:
	if args.is_empty(): return
	report("build", String(args[0]), 1)
	_build_counts = _count_my_buildings()

func _sig_room_built(...args: Array) -> void:
	if args.is_empty(): return
	if args.size() > 1 and String(args[1]) != "" and String(args[1]) != String(GameState.profile.get("name", "")): return
	report("build", String(args[0]), 1, {"room": true})

func _sig_event_participated(...args: Array) -> void:
	report("attend_event", String(args[0]) if not args.is_empty() else "any", 1)

func _sig_secret_found(...args: Array) -> void:
	if not args.is_empty(): discover_secret(String(args[0]))

## Remembers a discovered secret (so later quests about it tick at once) and reports it.
func discover_secret(secret_id: String) -> void:
	if not state().secrets.has(secret_id):
		state().secrets[secret_id] = int(Time.get_unix_time_from_system())
	report("find_secret", secret_id, 1)

func has_found_secret(secret_id: String) -> bool:
	return state().secrets.has(secret_id)

func _hook_teams() -> void:
	var root := get_parent()
	if root == null: return
	for h in TEAM_HOOKS:
		var key := "%s.%s" % [h[0], h[1]]
		if _hooked.has(key): continue
		if _exact.has(String(h[3])): continue   # one real source per objective kind
		var n := root.get_node_or_null(String(h[0]))
		if n and n.has_signal(String(h[1])):
			n.connect(String(h[1]), Callable(self, String(h[2])))
			_hooked[key] = true
			_exact[String(h[3])] = true
	_hook_npcs()

## NPC dialogue integration: NpcManager.talk_hook(npc_id) -> dialogue id. We build a tiny dialogue from the
## quest lines (offer ends in an accept / later choice), register it in the NPC data and return its id.
func _hook_npcs() -> void:
	if _talk_hooked: return
	var npcs := _team("NPCs")
	if npcs == null or not ("data" in npcs) or npcs.data == null: return
	var scr: Script = npcs.get_script()
	if scr == null: return
	scr.set("talk_hook", Callable(self, "_talk_hook"))
	var cb = scr.get("talk_hook")
	if cb is Callable and cb.is_valid():
		_talk_hooked = true
		if npcs.has_signal("dialogue_choice"):
			npcs.connect("dialogue_choice", _on_dialogue_choice)

func _talk_hook(npc_id: String) -> String:
	var res := npc_interact(npc_id, false)
	if res.is_empty() or (res.lines as Array).is_empty(): return ""
	var npcs := _team("NPCs")
	if npcs == null: return ""
	var nodes := {}
	var lines: Array = res.lines
	for i in lines.size():
		var n := {"text": String(lines[i])}
		if i < lines.size() - 1: n["next"] = str(i + 1)
		nodes[str(i)] = n
	if res.action == "offer":
		var last: Dictionary = nodes[str(lines.size() - 1)]
		var yes := "Of course, I'll help!" if res.get("main", false) else "Sure, I'll do it!"
		last["choices"] = [{"text": yes, "quest_accept": res.quest_id}, {"text": "Maybe later.", "quest_later": res.quest_id}]
	var did := "quest__%s" % npc_id
	npcs.data.dialogues[did] = {"start": "0", "nodes": nodes}
	return did

func _on_dialogue_choice(npc_id: String, _did: String, _node: String, _idx: int, choice: Dictionary) -> void:
	if choice.has("quest_accept"): accept(String(choice.quest_accept), false, npc_id)
	elif choice.has("quest"): accept(String(choice.quest), false, npc_id)   # Narrative-authored dialogues

func _team(n: String) -> Node:
	var p := get_parent()
	return p.get_node_or_null(n) if p else null

# ================================================================== polling
func _process(delta: float) -> void:
	_poll += delta
	if _poll < POLL_SECS: return
	_poll = 0.0
	_adopt_hud_slot()
	_hook_retry += POLL_SECS
	if _hook_retry > 3.0:
		_hook_retry = 0.0
		_hook_teams()
		_push_npc_markers()
	var me := Net.local_player()
	if me:
		var pos: Vector3 = me.global_position
		for qid in active_ids():
			var q: Dictionary = db.quests[qid]
			for i in q.objectives.size():
				var o: Dictionary = q.objectives[i]
				if objective_done(qid, i): continue
				if o.type == "visit":
					var m = marker_position(o.target)
					if m is Vector3 and Vector2(pos.x - m.x, pos.z - m.z).length() <= o.radius:
						report(o.type, o.target, 1)
		if not _exact.has("find_secret"):
			for sid in _secret_markers():
				if state().secrets.has(sid): continue
				var m = marker_position(sid)
				if m is Vector3 and Vector2(pos.x - m.x, pos.z - m.z).length() <= 5.0:
					discover_secret(sid)
	if _on_my_plot():
		for qid in active_ids():
			var gq: Dictionary = db.quests[qid]
			for i in gq.objectives.size():
				if gq.objectives[i].type == "go_home" and not objective_done(qid, i):
					report("go_home", "any", 1)
	_sweep_objectives()
	if not _exact.has("build"):
		var now := _count_my_buildings()
		for id in now:
			var d := int(now[id]) - int(_build_counts.get(id, 0))
			if d > 0: report("build", String(id), d)
		_build_counts = now
	if _waypoint_pos != null or tracked_id() != "" or not next_step().is_empty():
		_update_waypoint()

var _secret_list: Array = []
var _secret_list_t := -100.0
func _secret_markers() -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _secret_list_t < 10.0: return _secret_list
	_secret_list_t = now
	_secret_list.clear()
	var w := _team("World")
	if w and w.has_method("markers"):
		var all = w.markers()
		if all is Dictionary:
			for k in all:
				if String(k).begins_with("secret_"): _secret_list.append(String(k))
	# secrets that quests mention but World doesn't list yet are still polled via get_marker
	for id in db.order:
		for o in db.quests[id].objectives:
			if o.type == "find_secret" and not o.target in _secret_list: _secret_list.append(o.target)
	return _secret_list

func _count_bag() -> Dictionary:
	var d := {}
	for s in Inventory.slots:
		if not s.is_empty(): d[s.id] = int(d.get(s.id, 0)) + int(s.qty)
	return d

func _count_my_buildings() -> Dictionary:
	var d := {}
	var me := String(GameState.profile.get("name", ""))
	var plots = GameState.world.get("plots", {})
	if not (plots is Dictionary): return d
	for pid in plots:
		var b = plots[pid].get("buildings", {}) if plots[pid] is Dictionary else {}
		for uid in b:
			if b[uid] is Dictionary and String(b[uid].get("owner", "")) == me:
				var id := String(b[uid].get("id", ""))
				d[id] = int(d.get(id, 0)) + 1
	return d

# ================================================================== co-op (chapter progress only)
func my_coop_summary() -> Dictionary:
	var ch := current_chapter()
	var cp := chapter_progress(ch)
	var title := ""
	for id in db.main_quests_in(ch):
		if is_active(id):
			title = db.quests[id].title
			break
	return {"name": String(GameState.profile.get("name", "")), "chapter": ch,
		"chapter_title": db.chapter_info(ch).title, "done": cp.x, "total": cp.y,
		"quest_title": title, "finished": chapter_done(ch)}

func _broadcast_coop() -> void:
	if not _coop_online(): return
	var d := my_coop_summary()
	for pid in Net.player_nodes:
		if int(pid) != Net.my_id():
			_rx_coop.rpc_id(int(pid), d)

func _on_player_spawned(pid: int, _p: Node3D) -> void:
	if pid == Net.my_id() or not _coop_online(): return
	# their world (and Quests node) exists once their player is spawned on our side
	get_tree().create_timer(1.0).timeout.connect(func():
		if is_instance_valid(self) and _coop_online() and Net.player_nodes.has(pid):
			_rx_coop.rpc_id(pid, my_coop_summary()))

func _coop_online() -> bool:
	var mp := multiplayer
	return mp.has_multiplayer_peer() and not (mp.multiplayer_peer is OfflineMultiplayerPeer) \
		and mp.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

@rpc("any_peer", "call_remote", "reliable")
func _rx_coop(d: Dictionary) -> void:
	var from := multiplayer.get_remote_sender_id()
	if from == 0: return
	coop[from] = {"name": String(d.get("name", Net.player_name(from))), "chapter": int(d.get("chapter", 1)),
		"chapter_title": String(d.get("chapter_title", "")), "done": int(d.get("done", 0)),
		"total": int(d.get("total", 0)), "quest_title": String(d.get("quest_title", "")),
		"finished": bool(d.get("finished", false))}
	coop_changed.emit()

# ================================================================== UI
func _ensure_action() -> void:
	if not InputMap.has_action("journal"):
		InputMap.add_action("journal")
		var e := InputEventKey.new()
		e.physical_keycode = KEY_J
		InputMap.action_add_event("journal", e)

func _setup_ui() -> void:
	_hud = _team("HUD")
	ui_layer = CanvasLayer.new()
	ui_layer.name = "QuestHud"
	ui_layer.layer = 10
	add_child(ui_layer)
	fx_layer = CanvasLayer.new()
	fx_layer.name = "QuestFx"
	fx_layer.layer = 12
	add_child(fx_layer)
	var theme_res = load("res://src/ui/theme/hearthvale_theme.tres") if ResourceLoader.exists("res://src/ui/theme/hearthvale_theme.tres") else null
	tracker = QuestTracker.new()
	tracker.manager = self
	if _hud and _hud.has_method("add_widget"):
		_hud.add_widget("right_quest", tracker)
	elif _hud and _hud.has_method("get_slot"):
		_hud.get_slot("right_quest").add_child(tracker)
	else:
		var holder := Control.new()
		holder.name = "TrackerHolder"
		holder.set_anchors_preset(Control.PRESET_FULL_RECT)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.theme = theme_res
		ui_layer.add_child(holder)
		holder.add_child(tracker)
		tracker.follow_minimap = true
	if _hud and _hud.has_method("register_panel"):
		_hud.register_panel("journal", JOURNAL_SCRIPT, "J")
		_hud.register_panel("ledger", LEDGER_SCRIPT)
	else:
		# fallback: our own panel host, parented under HUD so our input runs before the HUD's
		_journal_layer = CanvasLayer.new()
		_journal_layer.name = "QuestJournalLayer"
		_journal_layer.layer = 11
		if _hud: _hud.add_child(_journal_layer)
		else: add_child(_journal_layer)
		var r := Control.new()
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.theme = theme_res
		r.name = "Root"
		_journal_layer.add_child(r)
	var input := QuestJournalInput.new()
	input.manager = self
	if _journal_layer: _journal_layer.add_child(input)
	else: ui_layer.add_child(input)

## J key / API: open or close the journal.
func toggle_journal() -> void:
	if is_journal_open(): close_journal()
	else: open_journal()

var ledger_spot: QuestLedgerSpot
func _spawn_ledger() -> void:
	var p = marker_position("hearth_ledger")
	if not (p is Vector3): return
	ledger_spot = QuestLedgerSpot.new()
	ledger_spot.name = "HearthlightLedger"
	ledger_spot.quests = self
	add_child(ledger_spot)
	var w := _team("World")
	var y: float = p.y
	if w and w.has_method("height_at"): y = maxf(y, float(w.height_at(p.x, p.z)))
	ledger_spot.global_position = Vector3(p.x, y, p.z)
	if w and w.has_method("get_marker_yaw"):
		ledger_spot.rotation.y = float(w.get_marker_yaw("hearth_ledger"))

## The Hearthlight Ledger (bundles) panel.
func open_ledger(data: Dictionary = {}) -> void:
	if _hud and _hud.has_method("register_panel"):
		_hud.open_panel("ledger", data)

func _show_bundle_fanfare(d: Dictionary, granted: Dictionary, is_group: bool) -> void:
	if fx_layer == null:
		Events.toast.emit(("%s restored!" if is_group else "Bundle complete: %s") % String(d.get("name", "")), "good")
		return
	var f := QuestFanfare.new()
	f.setup_bundle(d, granted, self, is_group)
	fx_layer.add_child(f)
	_audio("quest_complete", "level", true)

func open_journal(data: Dictionary = {}) -> void:
	if _hud and _hud.has_method("register_panel"):
		_hud.open_panel("journal", data)
		return
	if _journal_layer == null: return
	if _hud and _hud.has_method("is_panel_open") and _hud.is_panel_open(): _hud.close_panel()
	if _journal_fallback == null:
		_journal_fallback = load(JOURNAL_SCRIPT).new()
		_journal_fallback.panel_name = "journal"
		_journal_fallback.close_requested.connect(close_journal)
	if _journal_fallback.get_parent() == null:
		_journal_layer.get_node("Root").add_child(_journal_fallback)
	_journal_fallback.visible = true
	_journal_fallback.open(data)
	_set_lock(true)
	Events.ui_panel_toggled.emit("journal", true)

func close_journal() -> void:
	if _hud and _hud.has_method("register_panel"):
		if is_journal_open(): _hud.close_panel()
		return
	if _journal_fallback and _journal_fallback.get_parent():
		_journal_fallback.get_parent().remove_child(_journal_fallback)
		_set_lock(false)
		Events.ui_panel_toggled.emit("journal", false)

func is_journal_open() -> bool:
	if _hud and _hud.has_method("register_panel"):
		return "current_panel" in _hud and _hud.current_panel == "journal"
	return _journal_fallback != null and _journal_fallback.get_parent() != null

var _prev_mouse := Input.MOUSE_MODE_VISIBLE
func _set_lock(on: bool) -> void:
	if on:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE: _prev_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		if _prev_mouse != Input.MOUSE_MODE_VISIBLE: Input.mouse_mode = _prev_mouse
		_prev_mouse = Input.MOUSE_MODE_VISIBLE
	var me := Net.local_player()
	if me and me.has_method("set_input_locked"): me.set_input_locked(on)
	if tracker and tracker.follow_minimap: tracker.set_dimmed(on)

var external_open: Dictionary = {}   # e.g. NPC "dialogue" — the J key waits until it closes
func _on_panel_toggled(panel: String, open: bool) -> void:
	if panel == "journal": return
	if panel in ["dialogue", "chat"]:
		if open: external_open[panel] = true
		else: external_open.erase(panel)
	if tracker and tracker.follow_minimap and _hud and _hud.has_method("is_panel_open"):
		tracker.set_dimmed(open or _hud.is_panel_open())
	if open and panel != "chat" and is_journal_open() and not (_hud and _hud.has_method("register_panel")):
		close_journal()

func _show_fanfare(q: Dictionary, granted: Dictionary) -> void:
	if fx_layer == null: return
	var f := QuestFanfare.new()
	f.setup(q, granted, self)
	fx_layer.add_child(f)
	_audio("quest_complete", "level", true)

func _show_new_quest(q: Dictionary, via_npc: String) -> void:
	_audio("quest_accept", "pickup")
	if fx_layer == null:
		Events.toast.emit("New quest: %s" % q.title, "good")
		return
	var f := QuestFanfare.new()
	var line := ""
	if via_npc == "":
		var offer: Array = q.dialogue.get("offer", [])
		line = String(offer[0]) if not offer.is_empty() else String(q.summary)
	f.setup_new(q, fmt(line), self)
	fx_layer.add_child(f)

func _show_chapter_banner(n: int, title: String) -> void:
	if fx_layer == null: return
	var f := QuestFanfare.new()
	f.setup_chapter(n, title, db.chapter_info(n).blurb)
	fx_layer.add_child(f)
	_audio("quest_complete", "level", true)

## Audio team's sounds (Audio.play_ui / Audio.stinger) when present, else gameplay Sfx.
const AUDIO_SCRIPT := "res://src/audio/audio.gd"
static var _audio_script: Script = null
func _audio(sound: String, fallback: String, stinger := false) -> void:
	if _audio_script == null and ResourceLoader.exists(AUDIO_SCRIPT):
		_audio_script = load(AUDIO_SCRIPT)
	if _audio_script:
		var ok := true
		if _audio_script.has_method("has_sound"): ok = bool(_audio_script.call("has_sound", sound))
		if ok:
			_audio_script.call("stinger" if stinger else "play_ui", sound)
			return
	_sfx(fallback)

func _sfx(n: String) -> void:
	if ResourceLoader.exists("res://src/gameplay/sfx.gd"):
		var s = load("res://src/gameplay/sfx.gd")
		if s: s.play(n)

func _save() -> void:
	if GameState.in_game and String(GameState.profile.get("name", "")) != "":
		GameState.save_character()

## Replaces {player} with the character's name (Narrative lines may contain it).
static func fmt(t: String) -> String:
	return t.replace("{player}", String(GameState.profile.get("name", "friend")))

## Human-readable reward names (for UI)
func recipe_name(rid: String) -> String:
	var r := Recipes.get_recipe(rid)
	if not r.is_empty(): return String(r.get("name", rid))
	return ItemDB.display_name(rid) if ItemDB.has(rid) else rid.replace("_", " ").capitalize()

func blueprint_name(bp: String) -> String:
	if ItemDB.has(bp): return ItemDB.display_name(bp)
	return bp.trim_prefix("blueprint_").replace("_", " ").capitalize()
