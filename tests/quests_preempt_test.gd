extends Node
## P55 (owner v0.2.2): main-line steps must never be soft-locked by doing the work EARLY (e.g. planting, placing soil,
## harvesting, gathering, cooking before the quest asks). For EVERY main quest this test:
##  - marks everything before it done, then does each objective's work in advance (bag items, placed buildings, rooms,
##    crops in the ground) and accepts the quest: every such step must already be credited;
##  - takes away any one-of-a-kind quest item a deliver step needs: accepting must hand it back;
##  - fails on any objective type that is neither credited from the world nor repeatable (so new types get audited).
##   tools/godot.sh --headless res://tests/quests_preempt_test.tscn

const REPEATABLE := ["talk_to", "visit", "deliver", "attend_event"]          # can always be done after accepting
const REPEATABLE_TARGETS := ["pool"]     # catch_fish pool: bubbling pools keep respawning
const FROM_STATE := ["go_home", "reach_skill_level", "find_secret", "complete_bundle"]   # credited from saved state
const PRE_DONE := ["build", "plant", "harvest", "gather", "craft", "catch_fish", "catch_bug"]   # P55: credited from world/bag

var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[preempt] %s %s" % ["PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "EarlyBird", "appearance": {}}
	Inventory.clear()
	main.start_host(false, "PreemptTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	var q: QuestManager = get_tree().get_first_node_in_group("quests")
	var farm: Node = get_tree().root.get_node_or_null("Main/WorldRoot/Farm")
	var home: Node = get_tree().get_first_node_in_group("home_plots")
	ok(q != null and farm != null, "world booted")
	if q == null or farm == null: return _finish()
	await wait(1.0)
	var pid := -1
	if home and home.has_method("debug_make_plot"): pid = int(home.debug_make_plot(q._my_name()))
	elif farm.has_method("ensure_home_plot"): pid = int(farm.ensure_home_plot(q._my_name()))
	ok(pid >= 0, "the character has a home plot (%d)" % pid)
	var mains: Array = q.db.order.filter(func(id): return q.db.quests[id].kind == "main")
	ok(mains.size() >= 20, "%d main-line quests to audit" % mains.size())
	for qid in mains:
		var quest: Dictionary = q.db.quests[qid]
		var st: Dictionary = q.state()
		st.active.clear()
		st.done.clear()
		for other in mains:
			if other == qid: break
			st.done[other] = 1
		for r in quest.requires: st.done[r] = 1
		Inventory.clear()
		_clear_early(pid)
		var unsafe: Array = []
		for o in quest.objectives:
			var ty := String(o.type)
			if not (ty in REPEATABLE or ty in FROM_STATE or ty in PRE_DONE): unsafe.append(ty)
			if ty in PRE_DONE: _do_early(o, pid, farm, q)
		ok(unsafe.is_empty(), "%s: every step type is credited or repeatable %s" % [qid, unsafe])
		var keys: Array = []
		for o in quest.objectives:
			if String(o.type) == "deliver" and String(ItemDB.get_item(String(o.target)).get("category", "")) == "quest":
				keys.append(String(o.target))
				Inventory.remove(String(o.target), Inventory.count(String(o.target)))
		var accepted: bool = q.accept(qid, true)
		ok(accepted, "%s can be accepted" % qid)
		if not accepted: continue
		var missed: Array = []
		var done_now: bool = q.is_done(qid)
		for i in quest.objectives.size():
			var o: Dictionary = quest.objectives[i]
			if String(o.type) in PRE_DONE and not done_now and not q.objective_done(qid, i) and not String(o.target) in REPEATABLE_TARGETS:
				missed.append("%s %s %s" % [o.type, o.target, q.progress_of(qid)])
		ok(missed.is_empty(), "%s: work done early is credited %s" % [qid, missed])
		for k in keys:
			ok(Inventory.count(k) > 0 or q.owed_items().has(k), "%s: lost key item %s is handed back" % [qid, k])
	_finish()

## Do objective `o` before the quest exists: bag items, placed buildings, an extra room, crops in the ground.
func _do_early(o: Dictionary, pid: int, farm: Node, q: QuestManager) -> void:
	var t := String(o.target)
	var n := int(o.get("count", 1))
	match String(o.type):
		"build":
			if t == "room":
				var p: Dictionary = GameState.world.plots[str(pid)]
				if not (p.get("house", null) is Dictionary) or (p.house as Dictionary).is_empty(): p["house"] = {"rooms": {"r1": {}}}
				if not p.house.has("rooms"): p.house["rooms"] = {"r1": {}}
				for i in n: p.house.rooms["early_%d" % i] = {"size": 3, "gx": 40 + i * 6, "gz": 40, "rot": 0, "style": 0}
			else:
				var b: Dictionary = farm.plot_data(pid).buildings
				for i in n: b["early_%s_%d" % [t, i]] = {"id": t if t != "any" else "chair", "x": 0.0, "z": 0.0, "rot": 0.0, "owner": q._my_name()}
		"plant":
			var tiles: Dictionary = farm.plot_data(pid).tiles
			for i in n: tiles["%d,15" % i] = {"tilled": true, "crop": t.trim_prefix("seed_"), "days": 0.0, "watered": false}
		"harvest":
			Inventory.add(t if t != "any" else "carrot", n)
		"gather", "craft", "catch_bug":
			if ItemDB.has(t): Inventory.add(t, n)
		"catch_fish":
			if t == "any": Inventory.add("perch" if ItemDB.has("perch") else "carp", n)
			elif t != "pool" and ItemDB.has(t): Inventory.add(t, n)

func _clear_early(pid: int) -> void:
	var p: Dictionary = GameState.world.get("plots", {}).get(str(pid), {})
	var b: Dictionary = p.get("buildings", {})
	for k in b.keys(): if String(k).begins_with("early_"): b.erase(k)
	var tiles: Dictionary = p.get("tiles", {})
	for k in tiles.keys(): if String(k).ends_with(",15"): tiles.erase(k)
	var h = p.get("house", {})
	if h is Dictionary and h.has("rooms"):
		for k in (h.rooms as Dictionary).keys(): if String(k).begins_with("early_"): h.rooms.erase(k)

func _finish() -> void:
	print("[preempt] %d checks, %d failures  RESULT: %s" % [checks, fails, "PASS" if fails == 0 else "FAIL"])
	DirAccess.remove_absolute("user://characters/EarlyBird.json")
	DirAccess.remove_absolute("user://worlds/PreemptTest.json")
	get_tree().quit(1 if fails else 0)
