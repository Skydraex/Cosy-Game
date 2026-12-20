extends Node
## Headless quest-flow test: boots a solo world and plays the whole of Chapter 1 by simulating
## the signals other systems emit, then checks rewards, chapter unlock, save/load and co-op summary.
##   tools/godot.sh --headless res://tests/quests_flow_test.tscn

var fails := 0
var checks := 0
var q: Node

func ok(cond: bool, what: String) -> void:
	checks += 1
	if cond: print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _ready() -> void:
	_run.call_deferred()

func wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout

func frames(n := 2) -> void:
	for i in n: await get_tree().process_frame

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames()
	GameState.profile = {"name": "QuestTester", "appearance": {}}
	var kit = load("res://src/gameplay/starting_kit.gd")
	kit.give()
	main.start_host(false, "QuestFlowTest", false)
	await wait(2.0)
	q = get_tree().get_first_node_in_group("quests")
	ok(q != null, "Quests node exists")
	if q == null: return _finish()
	print("[quests-test] live data source: ", q.db.source, "  quests: ", q.db.order.size())
	print("[quests-test] hooked signals: ", q._hooked.keys(), "  npc talk_hook: ", q._talk_hooked)
	await _story_chapter_one()
	print("[quests-test] ---- sample-data engine checks")
	q.reload_data(QuestDB.SAMPLE)
	var chapter_started := []
	q.chapter_started.connect(func(c): chapter_started.append(c))
	var completed := []
	q.quest_completed.connect(func(id): completed.append(id))

	# ---------------------------------------------------------------- ch1_arrival (auto)
	ok(q.is_active("ch1_arrival"), "ch1_arrival auto-started")
	ok(q.tracked_id() == "ch1_arrival", "ch1_arrival tracked")
	ok(q.npc_marker_state("mayor") == "", "mayor no marker before visit (talk_to locked until visit)")
	var me := Net.local_player()
	ok(me != null, "local player spawned")
	var wp = q.waypoint_position()
	ok(wp is Vector3, "waypoint points somewhere (notice board)")
	var coins0 := Inventory.coins
	# walk to the notice board
	var nb = q.marker_position("notice_board")
	if me: me.global_position = nb + Vector3(1, 0.5, 0)
	await wait(1.0)
	ok(q.objective_done("ch1_arrival", 0), "visit notice_board done by polling")
	ok(q.npc_marker_state("mayor") == "turn_in", "mayor shows turn-in marker for talk_to")
	var res: Dictionary = q.npc_interact("mayor")
	ok(res.get("action", "") == "turn_in", "talking to mayor finishes arrival (action=%s)" % res.get("action", ""))
	ok(q.is_done("ch1_arrival"), "ch1_arrival done")
	ok(Inventory.coins == coins0 + 50, "coins reward granted")
	ok(q.npc_marker_state("mayor") == "main", "mayor offers next (main) quest")
	ok(q.npc_marker_state("fisher") == "main", "fisher offers a main quest")

	# ---------------------------------------------------------------- ch1_roots
	res = q.npc_interact("mayor")
	ok(res.get("action", "") == "offer" and res.get("quest_id", "") == "ch1_roots", "mayor offers + accepts ch1_roots")
	ok(q.is_active("ch1_roots"), "ch1_roots active")
	Inventory.add("log", 3)
	ok(q.progress_of("ch1_roots")[0] == 3, "gather log 3/5")
	Inventory.add("log", 4)
	ok(q.objective_done("ch1_roots", 0), "gather logs done (capped)")
	# plant fallback: seed removed + farming XP in the same frame
	Inventory.add("seed_carrot", 3)
	await frames()
	for i in 3:
		if q._exact.has("plant"):
			_team("Farm").crop_planted.emit("carrot")
		else:
			Inventory.remove("seed_carrot", 1)
			Skills.add_xp("farming", 2)
		await frames()
	ok(q.objective_done("ch1_roots", 1), "plant 3 via fallback (progress %s)" % str(q.progress_of("ch1_roots")))
	ok(q.npc_marker_state("mayor") == "turn_in", "mayor turn-in marker for ch1_roots")
	var carrots0 := Inventory.count("seed_carrot")
	res = q.npc_interact("mayor")
	ok(q.is_done("ch1_roots"), "ch1_roots turned in")
	ok(Inventory.count("seed_carrot") == carrots0 + 6, "item reward granted (seeds)")

	# ---------------------------------------------------------------- ch1_fishy
	res = q.npc_interact("fisher")
	ok(q.is_active("ch1_fishy"), "fisher gives ch1_fishy")
	me.global_position = q.marker_position("pier_end") + Vector3(0, 0.5, 0)
	await wait(1.0)
	ok(q.objective_done("ch1_fishy", 0), "visited pier_end")
	for f in ["minnow", "trout", "trout"]: _catch_fish(f, false)
	ok(q.objective_done("ch1_fishy", 1), "caught 3 fish")
	res = q.npc_interact("fisher")
	ok(q.is_done("ch1_fishy"), "ch1_fishy done")
	ok("grilled_fish" in GameState.profile.unlocks.recipes, "recipe unlock recorded")

	# ---------------------------------------------------------------- ch1_supper (craft + deliver)
	res = q.npc_interact("baker")
	ok(q.is_active("ch1_supper"), "baker gives ch1_supper")
	# delivering before crafting must not work (deliver waits for earlier objectives)
	Inventory.add("grilled_fish", 1)   # not a craft: no XP this frame
	await frames()
	res = q.npc_interact("baker")
	ok(not q.objective_done("ch1_supper", 1), "deliver locked until craft done")
	ok(Inventory.count("grilled_fish") == 1, "nothing taken while locked")
	_craft("grilled_fish")
	await frames()
	ok(q.objective_done("ch1_supper", 0), "craft grilled_fish")
	res = q.npc_interact("baker")
	ok(q.is_done("ch1_supper"), "delivered + completed ch1_supper (action=%s)" % res.get("action", ""))
	ok(Inventory.count("grilled_fish") == 1, "one grilled fish removed")

	# ---------------------------------------------------------------- ch1_lanterns
	res = q.npc_interact("mayor")
	ok(q.is_active("ch1_lanterns"), "mayor gives ch1_lanterns")
	Inventory.add("butterfly", 1)
	q._sig_bug_caught("ladybug")   # team signal path (variadic handler)
	ok(q.objective_done("ch1_lanterns", 0) or q._exact.has("catch_bug"), "caught 2 bugs (fallback + signal handler)")
	if not q.objective_done("ch1_lanterns", 0): q._sig_bug_caught("butterfly")
	Skills.add_xp("woodcutting", Skills.xp_for_level(2) + 5)
	ok(q.objective_done("ch1_lanterns", 1), "woodcutting level 2 reached")
	res = q.npc_interact("mayor")
	ok(q.is_done("ch1_lanterns"), "ch1_lanterns done via report-back talk")
	ok("blueprint_room_3x3" in GameState.profile.unlocks.blueprints, "blueprint unlock recorded")

	# ---------------------------------------------------------------- chapter 2
	ok(q.chapter_done(1), "chapter 1 complete")
	ok(q.chapter_unlocked(2), "chapter 2 unlocked")
	ok(chapter_started.has(2), "chapter_started(2) emitted")
	ok(q.current_chapter() == 2, "current chapter is 2")
	ok(completed.size() == 5, "5 completions emitted (%d)" % completed.size())
	res = q.npc_interact("fisher")
	ok(q.is_active("ch2_whispers"), "fisher gives ch2_whispers")
	res = q.npc_interact("fisher")
	ok(q.is_active("side_bubbles"), "fisher then offers side_bubbles")
	q._sig_fish_landed({"id": "trout", "in_pool": false})
	ok(not q.objective_done("side_bubbles", 0), "non-pool fish doesn't count for pool objective")
	q._sig_fish_landed({"id": "koi", "in_pool": true})
	ok(q.all_objectives_done("side_bubbles"), "pool fish counts")
	q._sig_secret_found("secret_waterfall_cave")
	ok(q.all_objectives_done("ch2_whispers"), "secret found via signal")
	q.report("attend_event", "harvest_festival")
	ok(not q.is_active("ch2_gathering"), "attend_event ignored for quests not yet accepted")

	# ---------------------------------------------------------------- tracking + abandon
	q.set_tracked("side_bubbles")
	ok(q.tracked_id() == "side_bubbles", "set_tracked works")
	q.abandon("ch2_whispers")
	ok(q.is_active("ch2_whispers"), "main quests can't be abandoned")

	# ---------------------------------------------------------------- save / load round-trip
	GameState.save_character()
	var f := FileAccess.open("user://characters/QuestTester.json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	ok(d is Dictionary and d.profile.has("quests"), "quests saved in character file")
	var saved: Dictionary = d.profile.quests
	ok(saved.done.size() == 5 and saved.done.has("ch1_lanterns"), "5 done quests saved")
	ok(saved.active.has("side_bubbles"), "active side quest saved")
	GameState.profile = d.profile
	q._ensure_state()
	ok(typeof(q.progress_of("side_bubbles")[0]) == TYPE_INT, "progress restored as ints")
	ok(q.all_objectives_done("side_bubbles"), "restored progress intact")
	ok(q.is_done("ch1_arrival") and q.chapter_unlocked(2), "restored chapter state")

	# ---------------------------------------------------------------- co-op summary
	var s: Dictionary = q.my_coop_summary()
	ok(s.chapter == 2 and s.total == 2 and s.chapter_title != "", "co-op summary %s" % str(s))
	q._ensure_action()
	ok(InputMap.has_action("journal"), "journal input action exists")
	q.open_journal()
	await frames(3)
	ok(q.is_journal_open(), "journal opens")
	q.close_journal()
	await frames(2)
	ok(not q.is_journal_open(), "journal closes")
	DirAccess.remove_absolute("user://characters/QuestTester.json")
	DirAccess.remove_absolute("user://worlds/QuestFlowTest.json")
	_finish()

func _team(n: String) -> Node:
	return q.get_parent().get_node_or_null(n)

func _catch_fish(id: String, pool: bool) -> void:
	var f := _team("Fishing")
	if q._exact.has("catch_fish") and f and f.has_signal("fish_landed"):
		f.fish_landed.emit({"id": id, "in_pool": pool, "size": 20.0})
	elif q._exact.has("catch_fish") and f and f.has_signal("fish_caught"):
		f.fish_caught.emit(id, 20.0)
	else:
		Inventory.add(id, 1)

func _craft(id: String) -> void:
	var r := {}
	for rr in Recipes.all():
		if rr.output.item == id:
			r = rr
			break
	var res := _team("Resources")
	if q._exact.has("craft") and res and res.has_signal("crafted"):
		if ItemDB.has(id): Inventory.add(id, 1)
		res.crafted.emit(String(r.get("id", id)), id, 1)
	else:
		if ItemDB.has(id): Inventory.add(id, 1)
		else: q.report("craft", id, 1)
		Skills.add_xp(String(r.get("skill", "cooking")), 5)

## Plays the real Narrative Chapter 1 (whatever it contains) by simulating every objective.
func _story_chapter_one() -> void:
	print("[quests-test] ---- live story: chapter 1")
	var me := Net.local_player()
	var guard := 0
	var missing_markers := {}
	while not q.chapter_done(1) and guard < 40:
		guard += 1
		var cur := ""
		for id in q.active_ids():
			if q.db.quests[id].kind == "main" and q.db.quests[id].chapter == 1:
				cur = id
				break
		if cur == "":
			# take the next main quest from its giver
			var offered := false
			for id in q.db.main_quests_in(1):
				if q.is_available(id):
					var g: String = q.db.quests[id].giver
					var r: Dictionary = q.npc_interact(g) if g != "" else {}
					print("  · %s offers %s -> %s" % [g, id, r.get("action", "")])
					offered = true
					break
			ok(offered, "a chapter 1 quest is available (iteration %d)" % guard)
			if not offered: break
			continue
		var qd: Dictionary = q.db.quests[cur]
		print("  · playing %s \"%s\"" % [cur, qd.title])
		for i in qd.objectives.size():
			if q.objective_done(cur, i): continue
			var o: Dictionary = qd.objectives[i]
			var need: int = o.count - int(q.progress_of(cur)[i])
			match String(o.type):
				"visit", "find_secret":
					var m = q.marker_position(o.target)
					if m is Vector3 and me:
						me.global_position = m + Vector3(0.5, 0.5, 0.5)
						await wait(0.9)
					if not q.objective_done(cur, i):
						missing_markers[o.target] = true
						q.report(o.type, o.target, 1)
				"talk_to": q.npc_interact(o.target)
				"gather": Inventory.add(o.target, need) if ItemDB.has(o.target) else q.report("gather", o.target, need)
				"deliver":
					if ItemDB.has(o.target): Inventory.add(o.target, need)
					q.npc_interact(o.npc)
					if not ItemDB.has(o.target): print("  ! deliver item not in ItemDB: ", o.target)
				"catch_fish":
					for k in need: _catch_fish("minnow" if o.target in ["any", "pool"] else o.target, o.target == "pool")
				"catch_bug":
					for k in need:
						if q._exact.has("catch_bug"): q._sig_bug_caught("butterfly" if o.target == "any" else o.target)
						else: Inventory.add("butterfly" if o.target == "any" else o.target, 1)
				"craft":
					for k in need: _craft(o.target)
				"build":
					for k in need:
						if o.target == "room": q._sig_room_built("blueprint_room_3x3", GameState.profile.name)
						elif q._exact.has("build"): _team("Farm").building_placed.emit(o.target)
						else: q.report("build", o.target, 1)
				"plant":
					for k in need:
						if q._exact.has("plant"): _team("Farm").crop_planted.emit(o.target)
						else: q.report("plant", o.target, 1)
				"harvest":
					if q._exact.has("harvest"): _team("Farm").crop_harvested.emit(o.target, need)
					else:
						Inventory.add(o.target, need)
						Skills.add_xp("farming", 3)
				"reach_skill_level":
					var x := Skills.xp_for_level(o.count) - int(Skills.xp.get(o.target, 0))
					if x > 0: Skills.add_xp(o.target, x + 1)
				"complete_bundle":
					_fill_bundles(String(o.target), int(o.count))
				"go_home":
					Events.plot_claimed.emit(0, String(GameState.profile.name))     # what the Home Gate's first trip fires
				"attend_event":
					var ev := _team("Events")
					if ev and ev.has_signal("event_attended"): ev.event_attended.emit(o.target)
					else: q.report("attend_event", o.target)
			await frames()
			if not q.is_active(cur): break
			ok(q.objective_done(cur, i), "%s objective %d (%s %s) done" % [cur, i, o.type, o.target])
		if q.is_active(cur) and qd.turn_in != "":
			var r: Dictionary = q.npc_interact(qd.turn_in)
			print("  · turn in to %s -> %s" % [qd.turn_in, r.get("action", "")])
		ok(q.is_done(cur), "%s completed" % cur)
		if not q.is_done(cur): break
	ok(q.chapter_done(1), "live chapter 1 complete")
	ok(q.chapter_unlocked(2), "live chapter 2 unlocked")
	if not missing_markers.is_empty():
		print("  ! markers not provided by World yet (reported directly): ", missing_markers.keys())
	await wait(0.5)

## Donates real items at the Ledger (through QuestBundles.donate) until a complete_bundle objective is met.
func _fill_bundles(target: String, count: int) -> void:
	var b: QuestBundles = get_tree().get_first_node_in_group("bundles")
	if b == null: return
	var ids: Array = []
	if target.begins_with("any:") or target.begins_with("group:"):
		for bd in b.get_group(target.get_slice(":", 1)).get("bundles", []): ids.append(String(bd.id))
	elif target == "any" or target == "":
		ids = b._bundles_by_id.keys()
	else:
		ids = [target]
	for bid in ids:
		if b.objective_value(target) >= count: break
		var bd := b.get_bundle(bid)
		for i in bd.get("slots", []).size():
			if b.is_bundle_complete(bid): break
			var it: String = bd.slots[i].accept[0]
			if ItemDB.has(it): Inventory.add(it, int(bd.slots[i].qty))
			else: print("  ! bundle item not in ItemDB: ", it)
			b.donate(bid, i, it)

func _finish() -> void:
	print("[quests-test] %d checks, %d failures" % [checks, fails])
	print("[quests-test] ", "PASS" if fails == 0 else "FAIL")
	get_tree().quit(0 if fails == 0 else 1)
