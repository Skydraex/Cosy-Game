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

	# ------------------------------------------------ full bag: rewards are owed, never lost
	GameState.profile = {"name": "LedgerC", "appearance": {}}
	Inventory.clear()
	q._ensure_state()
	q.state().done["mq1_1"] = 1
	b.profile_changed()
	var c_bd := b.get_bundle("b1_furrows")
	for i in c_bd.slots.size():      # one more than needed, so donating never empties a slot
		Inventory.add(c_bd.slots[i].accept[0], int(c_bd.slots[i].qty) + 1)
	for j in Inventory.SIZE:
		if Inventory.slots[j].is_empty(): Inventory.slots[j] = {"id": "stone", "qty": 99}
	for i in c_bd.slots.size():
		b.donate("b1_furrows", i, c_bd.slots[i].accept[0])
	ok(b.is_bundle_complete("b1_furrows"), "C: bundle completed with a full bag")
	var owed_n := int(q.owed_items().get("seed_tomato", 0))
	ok(owed_n + Inventory.count("seed_tomato") == 6 and owed_n > 0, "C: reward that didn't fit is owed, not lost (%d owed)" % owed_n)
	Inventory.remove("stone", 99)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(Inventory.count("seed_tomato") == 6 and not q.owed_items().has("seed_tomato"), "C: owed reward handed over once there is room")
	GameState.profile = profile_a
	Inventory.clear()
	q._ensure_state()
	b.profile_changed()

	# ------------------------------------------------ every Ledger page with the live data: unlock chain, completability, API
	GameState.profile = {"name": "LedgerD", "appearance": {}}
	q._ensure_state()
	b.profile_changed()
	var so: Node = get_tree().get_first_node_in_group("social")
	var tokens0: int = so.tokens() if so else 0
	var token_sum := 0
	var restored := {}
	var bad_items := []
	var prev_unlocked := true
	for g in b.groups:
		Inventory.clear()
		ok(not b.is_group_unlocked(g.id), "D: %s locked before its story quest" % g.id)
		var after := String(g.get("unlock", {}).get("after_quest", ""))
		ok(after != "" and q.db.quests.has(after), "D: %s unlock quest exists (%s)" % [g.id, after])
		q.state().done[after] = 1
		b._check_unlocks()
		ok(b.is_group_unlocked(g.id), "D: %s unlocks after %s" % [g.id, after])
		for bd2 in g.bundles:
			for i in bd2.slots.size():
				if not bd2.slots[i].accept.any(func(a): return ItemDB.has(a)): bad_items.append("%s[%d]" % [bd2.id, i])
			for id in bd2.reward.get("items", {}):
				if not ItemDB.has(id): bad_items.append("reward " + id)
			token_sum += int(bd2.reward.get("hearth_tokens", 0))
			Inventory.clear()
			_fill(bd2.id)
			if not b.is_bundle_complete(bd2.id): bad_items.append("incomplete " + bd2.id)
		for id in g.reward.get("items", {}):
			if not ItemDB.has(id): bad_items.append("group reward " + id)
		token_sum += int(g.reward.get("hearth_tokens", 0))
		ok(b.is_group_complete(g.id), "D: %s complete (%d bundles)" % [g.id, g.bundles.size()])
		restored[String(g.restores.get("id", ""))] = true
	ok(bad_items.is_empty(), "D: every bundle is completable and every reward item exists (%s)" % [bad_items])
	ok(b.groups.size() == 5 and b.objective_value("any") == b._bundles_by_id.size(), "D: all %d bundles of 5 pages done" % b._bundles_by_id.size())
	await get_tree().create_timer(0.3).timeout
	if so:
		ok(so.tokens() - tokens0 == token_sum and int(b.state().get("owed", 0)) == 0,
			"D: every Hearth Token reward reached the Social wallet (%d of %d)" % [so.tokens() - tokens0, token_sum])
	# Ledger panel data API
	var snap: Array = b.get_bundles()
	var shape_ok := snap.size() == 5
	for go in snap:
		for k in ["id", "name", "order", "chapter", "unlocked", "complete", "flavour", "keeper", "reward", "restores", "unlock_quest", "progress", "bundles"]:
			if not go.has(k): shape_ok = false
		if not (go.progress is Vector2i) or go.progress.x != go.progress.y or not go.complete: shape_ok = false
		for bo in go.bundles:
			for k in ["id", "name", "villager", "flavour", "required", "complete", "reward", "filled", "slots"]:
				if not bo.has(k): shape_ok = false
			for so2 in bo.slots:
				for k in ["accept", "qty", "have", "item", "filled"]:
					if not so2.has(k): shape_ok = false
	ok(shape_ok, "D: get_bundles() snapshot has the Ledger panel's fields for all pages")
	var w: Node = get_tree().root.get_node_or_null("Main/WorldRoot/World")
	if w and w.has_method("is_restored"):
		ok(restored.keys().all(func(r): return w.is_restored(r)), "D: all restorations applied for this character")
	# back to A: D's restorations must not leak
	GameState.profile = profile_a
	Inventory.clear()
	q._ensure_state()
	b.profile_changed()
	ok(b.is_group_complete("g1") and not b.is_group_complete("g2"), "A: unchanged after D finished everything")

	# ------------------------------------------------ Ledger panel + world interactable
	q.open_ledger({"group": "g1"})
	await get_tree().process_frame
	var hud: Node = q._hud
	ok(hud != null and String(hud.get("current_panel")) == "ledger", "Ledger panel opens via HUD")
	if hud and hud.has_method("close_panel"): hud.close_panel()
	ok(q.ledger_spot != null and q.ledger_spot.is_in_group("interactable"), "Ledger lectern interactable placed")
	for n in ["LedgerA", "LedgerB", "LedgerC", "LedgerD"]: DirAccess.remove_absolute("user://characters/%s.json" % n)
	DirAccess.remove_absolute("user://worlds/LedgerTest.json")
	_finish()

func _finish() -> void:
	print("[bundles-test] %d checks, %d failures" % [checks, fails])
	print("[bundles-test] ", "PASS" if fails == 0 else "FAIL")
	get_tree().quit(0 if fails == 0 else 1)
