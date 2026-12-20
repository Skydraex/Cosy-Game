extends Node
## Headless Hearthlight Bundles test (SPEC v9 + v9.1 per-character bundles).
##   tools/godot.sh --headless res://tests/quests_bundles_test.tscn
## Unlock by story, partial + "any of" donations, badge (is_item_needed) flipping off, "any N of M" bundles,
## rewards, group completion, complete_bundle objectives, two characters with different progress, save/load.

var fails := 0
var checks := 0
var q: QuestManager
var b: QuestBundles

func ok(cond: bool, what: String) -> void:
	checks += 1
	if cond: print("  ok   ", what)
	else:
		fails += 1
		print("  FAIL ", what)

func _ready() -> void:
	_run.call_deferred()

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _fill(bid: String) -> void:
	var bd := b.get_bundle(bid)
	for i in bd.slots.size():
		if b.is_bundle_complete(bid): return
		var it: String = bd.slots[i].accept[0]
		if ItemDB.has(it): Inventory.add(it, int(bd.slots[i].qty))
		else: print("  ! bundle item not in ItemDB: ", it)
		b.donate(bid, i, it)

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.profile = {"name": "LedgerA", "appearance": {}}
	load("res://src/gameplay/starting_kit.gd").give()
	main.start_host(false, "LedgerTest", false)
	await wait(2.0)
	q = get_tree().get_first_node_in_group("quests")
	b = get_tree().get_first_node_in_group("bundles")
	ok(q != null and b != null, "Quests + Bundles nodes exist")
	if b == null: return _finish()
	print("[bundles-test] groups: ", b.groups.size(), "  bundles: ", b._bundles_by_id.size())
	var events := {"slot": 0, "bundle": [], "group": [], "changed": 0}
	b.slot_filled.connect(func(_b, _s): events.slot += 1)
	b.bundle_completed.connect(func(id): events.bundle.append(id))
	b.group_completed.connect(func(id): events.group.append(id))
	b.bundles_changed.connect(func(): events.changed += 1)

	# ------------------------------------------------ unlock by story
	ok(not b.is_group_unlocked("g1"), "g1 locked before mq1_1")
	ok(not b.is_item_needed("carrot"), "no badge while locked")
	var bag_carrots := Inventory.count("carrot")
	Inventory.add("carrot", 3)
	ok(b.donate("b1_furrows", 0, "carrot") == 0 and Inventory.count("carrot") == bag_carrots + 3, "can't donate to a locked page")
	q.report("visit", "hearth_shrine")
	q.npc_interact("orrin")
	ok(q.is_done("mq1_1"), "mq1_1 done")
	await get_tree().process_frame
	ok(b.is_group_unlocked("g1") and b.state().unlocked.has("g1"), "g1 unlocked after mq1_1")
	ok(not b.is_group_unlocked("g2"), "g2 still locked")
	ok(b.is_item_needed("carrot"), "carrot badge on")
	ok(not b.is_item_needed("oak_log"), "oak_log (g2 only) no badge yet")

	# ------------------------------------------------ partial donation, slot fill, badge flips off
	ok(b.donate("b1_furrows", 0, "carrot") == 3, "partial donation of 3 carrots")
	ok(b.is_item_needed("carrot"), "badge stays while slot unfilled")
	Inventory.add("carrot", 6)
	ok(b.donate("b1_furrows", 0, "carrot") == 2, "only the 2 still needed are taken")
	ok(b.is_slot_filled("b1_furrows", 0) and Inventory.count("carrot") == bag_carrots + 4, "slot filled, rest stays in bag")
	ok(not b.is_item_needed("carrot"), "carrot badge OFF once its slot is filled")
	ok(b.donate("b1_furrows", 0, "carrot") == 0, "filled slot takes nothing more")
	# "any of" slot (onion / wheat)
	ok(b.is_item_needed("onion") and b.is_item_needed("wheat"), "both choices badged")
	Inventory.add("wheat", 5)
	ok(b.donate("b1_furrows", 2, "wheat") == 5, "wheat fills the onion-or-wheat basket")
	ok(not b.is_item_needed("onion"), "onion badge off after wheat filled that basket")
	ok(b.donate("b1_furrows", 1, "carrot") == 0, "wrong item rejected")
	# finish bundle -> reward
	var tomato0 := Inventory.count("seed_tomato")
	_fill("b1_furrows")
	ok(b.is_bundle_complete("b1_furrows"), "b1_furrows complete")
	ok(events.bundle.has("b1_furrows"), "bundle_completed emitted")
	ok(Inventory.count("seed_tomato") == tomato0 + 6, "bundle reward items granted")
	ok(int(b.state().tokens) == 5 or Inventory.count("hearth_token") == 5, "hearth tokens granted")
	ok(b.objective_value("any:g1") == 1 and b.objective_value("b1_furrows") == 1, "complete_bundle counters")

	# ------------------------------------------------ "any N of M" bundle (b1_basics: 4 of 5)
	var bd := b.get_bundle("b1_basics")
	ok(int(bd.required) == 4 and bd.slots.size() == 5, "b1_basics needs 4 of 5")
	for i in 4:
		Inventory.add(bd.slots[i].accept[0], int(bd.slots[i].qty))
		b.donate("b1_basics", i, bd.slots[i].accept[0])
	ok(b.is_bundle_complete("b1_basics"), "4 of 5 baskets complete the bundle")
	ok(not b.is_item_needed("garnet") or not b.slots_needing("garnet").any(func(s): return s.bundle == "b1_basics"),
		"garnet no longer wanted by a completed bundle")

	# ------------------------------------------------ complete_bundle objective (mq1_6 needs any:g1 x2)
	for qid in ["mq1_2", "mq1_3", "mq1_4", "mq1_5"]:
		if not q.is_done(qid):
			q.state().done[qid] = 1
	q.state().active.clear()
	q._refresh_availability()
	var giver: String = q.get_quest("mq1_6").giver
	if not q.is_active("mq1_6") and giver != "": q.npc_interact(giver)
	ok(q.is_active("mq1_6") or q.is_done("mq1_6"), "mq1_6 accepted")
	if q.is_active("mq1_6"):
		var idx := -1
		for i in q.get_quest("mq1_6").objectives.size():
			if q.get_quest("mq1_6").objectives[i].type == "complete_bundle": idx = i
		ok(idx >= 0 and q.objective_done("mq1_6", idx), "bundles filled BEFORE accepting count for complete_bundle")

	# ------------------------------------------------ whole group -> restoration + group reward
	for bb in b.get_group("g1").bundles: _fill(bb.id)
	await get_tree().process_frame
	ok(b.is_group_complete("g1"), "g1 group complete")
	ok(events.group.has("g1"), "group_completed emitted")
	ok(b.objective_value("group:g1") == 1, "group:g1 objective value")
	var profile_a: Dictionary = GameState.profile.duplicate(true)
	ok(not GameState.world.has("bundles"), "nothing stored in the shared world (per character)")

	# ------------------------------------------------ second character with different progress
	GameState.profile = {"name": "LedgerB", "appearance": {}}
	q._ensure_state()
	b.profile_changed()
	ok(not b.is_group_unlocked("g1"), "B: g1 locked (B hasn't done mq1_1)")
	ok(not b.is_bundle_complete("b1_furrows") and not b.is_group_complete("g1"), "B: A's bundles don't count for B")
	q.state().done["mq1_1"] = 1
	b.profile_changed()
	ok(b.is_item_needed("carrot"), "B: carrot still needed for B")
	_fill("b1_ripples")
	ok(b.is_bundle_complete("b1_ripples"), "B completes b1_ripples")
	var b_ripples := b.is_bundle_complete("b1_ripples")
	var profile_b: Dictionary = GameState.profile.duplicate(true)
	GameState.profile = profile_a
	q._ensure_state()
	b.profile_changed()
	ok(b.is_group_complete("g1") and b.is_bundle_complete("b1_furrows"), "A: progress intact after B played")
	ok(profile_b.bundles.done.size() == 1 and b_ripples, "B: only B's own bundle done")

	# ------------------------------------------------ save / load (late join = load your character)
	GameState.save_character()
	var d = JSON.parse_string(FileAccess.get_file_as_string("user://characters/LedgerA.json"))
	ok(d is Dictionary and d.profile.has("bundles"), "bundles saved with the character")
	GameState.profile = {"name": "LedgerA", "appearance": {}}
	b.profile_changed()
	ok(not b.is_group_complete("g1"), "fresh profile is empty")
	GameState.load_character("LedgerA")
	q._ensure_state()
	b.profile_changed()
	ok(b.is_group_complete("g1") and b.is_bundle_complete("b1_basics"), "bundle progress restored from save")
	ok(int(b._slot_qty("b1_furrows", 0)) == 5, "slot quantities restored as numbers")

	# ------------------------------------------------ Ledger panel + world interactable
	q.open_ledger({"group": "g1"})
	await get_tree().process_frame
	var hud: Node = q._hud
	ok(hud != null and String(hud.get("current_panel")) == "ledger", "Ledger panel opens via HUD")
	if hud and hud.has_method("close_panel"): hud.close_panel()
	ok(q.ledger_spot != null and q.ledger_spot.is_in_group("interactable"), "Ledger lectern interactable placed")
	DirAccess.remove_absolute("user://characters/LedgerA.json")
	DirAccess.remove_absolute("user://worlds/LedgerTest.json")
	_finish()

func _finish() -> void:
	print("[bundles-test] %d checks, %d failures" % [checks, fails])
	print("[bundles-test] ", "PASS" if fails == 0 else "FAIL")
	get_tree().quit(0 if fails == 0 else 1)
