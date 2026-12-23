extends RefCounted
## Co-op permissions, anti-grief, personal storage, displays, free placement (SPEC v6 / v7 / v7.2 / v7.3).
## Simulates up to four players on the host (Farm._test_names / as_peer):
##   tools/godot.sh --headless res://tests/farm_iso.tscn -- --script=res://tests/farm_perms_test.gd

static var fails := 0
static var passes := 0

static func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("[perm_test] PASS ", what)
	else:
		fails += 1
		print("[perm_test] FAIL ", what)

static func last_grant(farm: FarmManager, peer: int) -> Dictionary:
	var g: Array = farm._test_grants.get(peer, [])
	return g[-1] if not g.is_empty() else {}

static func bldg_of(farm: FarmManager, pid: int, id: String, placer := "") -> String:
	for u in farm.plot_data(pid).buildings:
		var b: Dictionary = farm.plot_data(pid).buildings[u]
		if String(b.id) == id and (placer == "" or String(b.get("owner", "")) == placer): return u
	return ""

static func run(tree: SceneTree) -> void:
	ProjectSettings.set_setting("hearthvale/playtest", false)   # real crop timings for these tests
	if "playtest" in GameState: GameState.set("playtest", false)
	var farm: FarmManager = load("res://tests/farm_logic.gd").ensure_farm(tree)
	for it in [{"id": "log", "name": "Log"}, {"id": "plank", "name": "Plank"}, {"id": "stone", "name": "Stone"},
			{"id": "fiber", "name": "Fiber"}, {"id": "copper_bar", "name": "Copper Bar"}, {"id": "crystal", "name": "Crystal"},
			{"id": "minnow", "name": "Minnow", "category": "fish"}]:
		if not ItemDB.has(it.id): ItemDB.register(it)
	Skills.add_xp("building", 300000)
	Skills.add_xp("farming", 300000)
	for k in ["log", "plank", "stone", "fiber", "copper_bar", "crystal"]: Inventory.add(k, 60)   # (not 500: at 99 per stack that fills all 36 bag slots)
	var me := farm.my_name()
	farm._test_names = {2: "Bea", 3: "Cal", 4: "Dot", 5: "Eve"}
	const BEA := 2
	const CAL := 3
	const DOT := 4
	const EVE := 5
	var pid := 1
	var c: Vector3 = Layout.plot_center(pid)
	farm.claim_plot(pid)
	await tree.process_frame
	check(farm.my_plot_id() == pid, "owner claimed plot")

	# ---------------------------------------------------------------- defaults + presets (4 players)
	check(farm.can(pid, "Bea", "farm") and farm.can(pid, "Bea", "stations"), "default Helper: farm + stations")
	check(not farm.can(pid, "Bea", "place") and not farm.can(pid, "Bea", "move") and not farm.can(pid, "Bea", "remove") and not farm.can(pid, "Bea", "build"), "default Helper: no place/move/remove/build")
	check(farm.can(pid, me, "remove") and farm.can(pid, me, "build"), "owner can do everything")
	check(farm.can(pid, "Bea", "storage"), "storage flag gone: always true (personal storage)")
	farm.apply_preset(pid, "Bea", "friend")
	farm.apply_preset(pid, "Cal", "visitor")
	farm.apply_preset(pid, "Dot", "coowner")
	await tree.process_frame
	check(farm.can(pid, "Bea", "place") and farm.can(pid, "Bea", "move") and not farm.can(pid, "Bea", "remove"), "Friend preset")
	check(not farm.can(pid, "Cal", "farm") and farm.can(pid, "Cal", "stations"), "Visitor preset")
	for f in FarmPerms.FLAGS: check(farm.can(pid, "Dot", f), "Co-owner can " + f)
	check(farm.can(pid, "Eve", "farm") and not farm.can(pid, "Eve", "place"), "unknown player follows default (Helper)")
	check(FarmPerms.preset_of(farm.perms_for(pid, "Bea")) == "friend", "preset_of recognises Friend")
	farm.set_perm(pid, "Cal", "move", true)
	await tree.process_frame
	check(farm.can(pid, "Cal", "move") and not farm.can(pid, "Cal", "place") and not farm.can(pid, "Cal", "farm"), "single flag toggle (Cal: move only)")
	check(FarmPerms.preset_of(farm.perms_for(pid, "Cal")) == "", "custom flags = no preset")
	farm.set_default_preset(pid, "visitor")
	await tree.process_frame
	check(not farm.can(pid, "Eve", "farm"), "owner changed default to Visitor")
	check(farm.can(pid, "Bea", "farm"), "explicit entries unaffected by default change")
	# only the owner may change permissions
	farm.as_peer(BEA, "_rq_set_perms", [pid, "Bea", FarmPerms.preset("coowner")])
	check(not farm.can(pid, "Bea", "remove"), "visitors can't edit permissions (even their own)")
	check(farm.known_visitors(pid).has("Bea") and farm.known_visitors(pid).has("Cal"), "known visitors list")

	# ---------------------------------------------------------------- farming enforcement
	Inventory.add("garden_bed", 3)
	farm.place_building(pid, "garden_bed", Layout.tile_center(pid, 3, 3), 0, true)
	await tree.process_frame
	farm.till(pid, 3, 3)
	await tree.process_frame
	farm.as_peer(CAL, "_rq_tiles", [pid, [2, 3], "till", ""])
	check(not farm.get_tile(pid, 2, 3).tilled and last_grant(farm, CAL).has("fail"), "Visitor can't till (host-enforced)")
	farm.as_peer(BEA, "_rq_tiles", [pid, [2, 3], "till", ""])
	check(farm.get_tile(pid, 2, 3).tilled == true, "Friend can till")
	farm.as_peer(EVE, "_rq_tiles", [pid, [3, 3], "water", ""])
	check(not farm.get_tile(pid, 3, 3).watered, "default Visitor can't water")

	# harvest share: helper harvests, owner gets the share in their Returned box
	Inventory.add("seed_carrot", 5)
	farm.plant(pid, 3, 3, "carrot")
	await tree.process_frame
	farm.bless_crops(5.0)
	farm.set_harvest_share(pid, 1.0)
	await tree.process_frame
	var before := farm.returned_count(me)
	farm.as_peer(BEA, "_rq_tiles", [pid, [3, 3], "harvest", "1"])
	var g := last_grant(farm, BEA)
	check(farm.returned_count(me) > before and int(g.get("add", {}).get("carrot", 0)) == 0, "share 100%: harvest goes to owner's box")
	farm.till(pid, 3, 3)
	await tree.process_frame
	farm.plant(pid, 3, 3, "carrot")
	await tree.process_frame
	farm.bless_crops(5.0)
	farm.set_harvest_share(pid, 0.0)
	await tree.process_frame
	farm.as_peer(BEA, "_rq_tiles", [pid, [3, 3], "harvest", "1"])
	check(int(last_grant(farm, BEA).get("add", {}).get("carrot", 0)) >= 1, "share 0%: helper keeps the harvest")
	check(is_equal_approx(farm.harvest_share(pid), 0.0), "share stored")
	farm.set_harvest_share(pid, 0.5)

	# ---------------------------------------------------------------- place / move / remove + anti-grief
	var spot := c + Vector3(6, 0, -6)
	farm.as_peer(CAL, "_rq_place", [pid, "barrel", spot.x, spot.z, 0.0, true])
	check(bldg_of(farm, pid, "barrel") == "", "Visitor can't place")
	farm.as_peer(BEA, "_rq_place", [pid, "barrel", spot.x, spot.z, 0.0, true])
	var bea_barrel := bldg_of(farm, pid, "barrel", "Bea")
	check(bea_barrel != "" and last_grant(farm, BEA).get("remove", {}).has("barrel"), "Friend places own item (from their bag)")
	farm.place_building(pid, "crate", c + Vector3(9, 0, -6), 0, false)
	await tree.process_frame
	var crate := bldg_of(farm, pid, "crate")
	# move by Bea → logged + restorable by the owner
	farm.as_peer(BEA, "_rq_move", [pid, crate, c.x + 9.0, c.z - 9.0, 45.0])
	var cb: Dictionary = farm.plot_data(pid).buildings[crate]
	check(is_equal_approx(float(cb.z), c.z - 9.0) and is_equal_approx(float(cb.rot), 45.0), "Friend moves an object")
	var rest := farm.restorable(pid)
	check(rest.size() >= 1 and String(rest[-1].undo.kind) == "move", "move by others is restorable")
	farm.restore(pid, int(rest[-1].n))
	await tree.process_frame
	cb = farm.plot_data(pid).buildings[crate]
	check(is_equal_approx(float(cb.z), c.z - 6.0) and is_equal_approx(float(cb.rot), 0.0), "owner undid the move")
	check(farm.restorable(pid).filter(func(e): return int(e.n) == int(rest[-1].n)).is_empty(), "restored entry no longer listed")
	farm.as_peer(CAL, "_rq_move", [pid, crate, c.x + 9.0, c.z - 9.0, 0.0])
	check(is_equal_approx(float(farm.plot_data(pid).buildings[crate].z), c.z - 9.0), "Cal (move flag only) can move")
	farm.as_peer(CAL, "_rq_remove", [pid, crate])
	check(farm.plot_data(pid).buildings.has(crate), "Cal can't remove")
	# co-owner removes the owner's crate → owner's Returned box, never Dot's bag
	var box0 := int(farm.returned_items(me).get("crate", 0))
	farm.as_peer(DOT, "_rq_remove", [pid, crate])
	check(not farm.plot_data(pid).buildings.has(crate), "Co-owner removed the crate")
	check(int(farm.returned_items(me).get("crate", 0)) == box0 + 1, "removed item goes to the owner's Returned box")
	check(not last_grant(farm, DOT).get("add", {}).has("crate"), "remover's bag never gets it")
	rest = farm.restorable(pid)
	check(String(rest[-1].undo.kind) == "remove", "removal by others is restorable")
	farm.restore(pid, int(rest[-1].n))
	await tree.process_frame
	check(bldg_of(farm, pid, "crate") != "" and int(farm.returned_items(me).get("crate", 0)) == box0, "owner restored the crate (taken back from the box)")
	# placer takes back their own item → their bag
	farm.as_peer(BEA, "_rq_remove", [pid, bea_barrel])
	check(not farm.plot_data(pid).buildings.has(bea_barrel) and last_grant(farm, BEA).get("add", {}).has("barrel"), "placer picks up own item into own bag")
	# owner removes a visitor's item → sent back to the placer's box
	farm.as_peer(BEA, "_rq_place", [pid, "barrel", spot.x, spot.z, 0.0, true])
	bea_barrel = bldg_of(farm, pid, "barrel", "Bea")
	farm.remove_building(pid, bea_barrel)
	await tree.process_frame
	check(int(farm.returned_items("Bea").get("barrel", 0)) == 1 and Inventory.count("barrel") == 0, "owner sends a visitor's item back to them")
	farm.as_peer(BEA, "_rq_collect", [])
	check(farm.returned_count("Bea") == 0 and last_grant(farm, BEA).get("add", {}).has("barrel"), "visitor collects returned items")
	# undo window + log cap
	farm.place_building(pid, "crate", c + Vector3(12, 0, -12), 0, false)
	await tree.process_frame
	var crate2 := ""
	for u in farm.plot_data(pid).buildings:
		if farm.plot_data(pid).buildings[u].id == "crate" and u != bldg_of(farm, pid, "crate"): crate2 = u
	if crate2 == "": crate2 = bldg_of(farm, pid, "crate")
	farm.as_peer(DOT, "_rq_move", [pid, crate2, c.x + 12.5, c.z - 12.0, 0.0])
	GameState.set_time(GameState.day() + 2, 360)
	await tree.process_frame
	check(farm.restorable(pid).is_empty(), "restore window is one in-game day")
	for i in 230: farm._log(pid, "Bea", "waved", "")
	await tree.process_frame
	check(farm.get_log(pid).size() == FarmPerms.LOG_MAX, "activity log capped at 200")
	# push: only the owner
	var n0: int = farm.get_log(pid).size()
	var last_n := int(farm.get_log(pid)[-1].n)
	farm.as_peer(BEA, "_rq_push", [pid, "Cal"])
	check(int(farm.get_log(pid)[-1].n) == last_n, "visitors can't push others off")
	farm.push_visitor(pid, "Cal")
	await tree.process_frame
	check(String(farm.get_log(pid)[-1].what) == "asked to leave", "owner push is logged")

	# ---------------------------------------------------------------- personal storage pools (v7.2 / v7.3)
	check(farm.storage_capacity(me) == 0, "no chest → no storage")
	farm.place_building(pid, "chest", c + Vector3(-12, 0, 6), 0, false)
	await tree.process_frame
	check(farm.storage_capacity(me) == 0 and bldg_of(farm, pid, "chest") == "", "chests are crafted-then-placed: no building one straight from materials")
	Inventory.add("chest", 1)          # SPEC v27: placing is pay-first now (the item must really be in the bag)
	Inventory.add("chest_sturdy", 1)
	farm.place_building(pid, "chest", c + Vector3(-12, 0, 6), 0, true)
	await tree.process_frame
	check(farm.storage_capacity(me) == 40, "Small Chest = 40 slots")
	farm.place_building(pid, "chest_sturdy", c + Vector3(-12, 0, 9), 0, true)
	await tree.process_frame
	check(farm.storage_capacity(me) == 120, "capacities add up (40 + 80)")
	farm.as_peer(BEA, "_rq_place", [pid, "chest", c.x - 12.0, c.z + 12.0, 0.0, true])
	check(farm.storage_capacity(me) == 120 and farm.storage_capacity("Bea") == 0, "visitor's chest doesn't count for the owner (or for Bea, not her plot)")
	farm._rq_store_put("stone", 1500, false)
	check(farm.storage_used(me) == 2 and int(farm.get_storage(me)[0].qty) == 999, "one slot holds 999 (1500 stone = 2 slots)")
	farm.as_peer(BEA, "_rq_store_put", ["plank", 5, false])
	check(last_grant(farm, BEA).has("fail") and int(last_grant(farm, BEA).add.plank) == 5, "no own chest → storage refused, items returned")
	farm.as_peer(BEA, "_rq_claim", [2])
	farm.as_peer(BEA, "_rq_place", [2, "chest", Layout.plot_center(2).x + 6.0, Layout.plot_center(2).z + 6.0, 0.0, true])
	check(farm.storage_capacity("Bea") == 40, "Bea's chest on her own plot gives her 40")
	farm.as_peer(BEA, "_rq_store_put", ["plank", 5, false])
	var bea_ids := farm.get_storage("Bea").map(func(e): return e.id)
	check(bea_ids == ["plank"], "any chest shows only your own pool (Bea sees just her planks)")
	check(not farm.get_storage(me).map(func(e): return e.id).has("plank"), "owner's pool doesn't see Bea's planks")
	farm.as_peer(BEA, "_rq_store_take", ["stone", 100])
	check(not last_grant(farm, BEA).get("add", {}).has("stone") and int(farm.get_storage(me)[0].qty) == 999, "Bea can never take the owner's stone")
	# remove chests: items stay; over capacity → take ok, put refused
	var ids := []
	for it in ItemDB.all():
		if String(it.get("category", "")) != "tool" and String(it.id) != "stone": ids.append(String(it.id))
	var added := 0
	for id in ids:
		if farm.storage_used(me) >= 60: break
		farm._rq_store_put(id, 1, false)
		added += 1
	check(farm.storage_used(me) == 60, "pool holds 60 kinds with 120 capacity")
	farm.remove_building(pid, bldg_of(farm, pid, "chest_sturdy"))
	await tree.process_frame
	check(farm.storage_capacity(me) == 40 and farm.storage_used(me) == 60, "removing a chest keeps every item (60 > 40 now)")
	var used := farm.storage_used(me)
	farm._rq_store_put(ids[70], 1, false)
	check(farm.storage_used(me) == used, "over capacity: can't put new kinds in")
	farm._rq_store_take("stone", -1)
	check(farm.storage_used(me) == used - 2 and not farm.get_storage(me).map(func(e): return e.id).has("stone"), "over capacity: taking out still works")
	farm.remove_building(pid, bldg_of(farm, pid, "chest", me))
	await tree.process_frame
	check(farm.storage_capacity(me) == 0 and farm.storage_used(me) == used - 2, "zero chests: items kept, no access")
	farm._rq_store_take(ids[0], -1)
	check(farm.storage_used(me) == used - 2, "zero chests: can't take either")
	check(farm.storage_view("", "", "name", me).size() == used - 2, "storage_view lists everything")
	farm.place_building(pid, "chest", c + Vector3(-12, 0, 6), 0, true)
	await tree.process_frame

	# ---------------------------------------------------------------- collector display (v7.3)
	BuildCatalogue.decor_add("aquarium", 1) or Inventory.add("aquarium", 1)   # SPEC v27 pay-first placing
	farm.place_building(pid, "aquarium", c + Vector3(-6, 0, 12), 0, true)
	await tree.process_frame
	var aq := bldg_of(farm, pid, "aquarium")
	check(aq != "" and farm.display_types(aq) == 24, "aquarium placed (24 kinds)")
	check(farm.display_accepts("aquarium", "minnow") and not farm.display_accepts("aquarium", "stone"), "aquarium only takes fish")
	farm._rq_display_put(aq, "minnow", 3)
	check(farm.get_display(aq).size() == 1 and int(farm.get_display(aq)[0].qty) == 3, "fish stored in the display (outside main storage)")
	var minnow_q := func() -> int:
		var q := 0
		for e in farm.get_storage(me):
			if e.id == "minnow": q += int(e.qty)
		return q
	var minnow0: int = minnow_q.call()
	farm.as_peer(BEA, "_rq_display_put", [aq, "minnow", 2])
	check(int(farm.get_display(aq)[0].qty) == 3 and last_grant(farm, BEA).has("fail"), "only the display's placer can stock it")
	farm.as_peer(BEA, "_rq_display_take", [aq, "minnow", 1])
	check(int(farm.get_display(aq)[0].qty) == 3, "visitors can't take from a display")
	farm.remove_building(pid, aq)
	await tree.process_frame
	check(minnow_q.call() == minnow0 + 3, "removing a display moves its contents into the owner's pool")
	var used_me := farm.storage_used(me)

	# ---------------------------------------------------------------- free placement (v6)
	var fp := c + Vector3(3.37, 0, 4.11)
	BuildMode.free_mode = false
	farm.enter_build_mode("barrel")
	farm.build_mode.cursor_override = fp
	await tree.process_frame
	check(farm.build_mode.cursor.distance_to(Vector3(3.5 + c.x, 0, 4.0 + c.z)) < 0.01, "grid mode snaps to 0.5 m")
	farm.build_mode.toggle_free()
	await tree.process_frame
	check(farm.build_mode.cursor.distance_to(Vector3(fp.x, 0, fp.z)) < 0.001, "Z: free placement follows the cursor exactly")
	check(farm.build_mode._hint_text().mode == "Free placement", "hint shows free placement")
	farm.exit_build_mode()
	farm.enter_build_mode("garden_bed")
	farm.build_mode.cursor_override = fp
	await tree.process_frame
	check(farm.build_mode._hint_text().mode.begins_with("Farm grid"), "soil beds ignore Z (farm grid)")
	farm.exit_build_mode()
	BuildMode.free_mode = false
	Inventory.add("barrel", 1)
	farm.place_building(pid, "barrel", fp, 17.5, true)
	await tree.process_frame
	var fb_uid := ""
	for u in farm.plot_data(pid).buildings:
		var b: Dictionary = farm.plot_data(pid).buildings[u]
		if b.id == "barrel" and is_equal_approx(float(b.rot), 17.5): fb_uid = u
	check(fb_uid != "", "free transform placed (rot 17.5°, off-grid)")

	# ---------------------------------------------------------------- save/load + late join snapshot
	var snap: Dictionary = JSON.parse_string(JSON.stringify(GameState.world))
	GameState.load_world_snapshot(snap)
	farm.migrate_world()
	for p in farm.plot_nodes: p.rebuild()
	var lb: Dictionary = farm.plot_data(pid).buildings.get(fb_uid, {})
	check(not lb.is_empty() and is_equal_approx(float(lb.x), fp.x) and is_equal_approx(float(lb.z), fp.z) and is_equal_approx(float(lb.rot), 17.5), "free transform survives save/load exactly")
	check(farm.can(pid, "Bea", "place") and not farm.can(pid, "Cal", "farm") and not farm.can(pid, "Eve", "farm"), "permissions survive save/load / late join")
	check(farm.storage_used("Bea") == 1 and farm.storage_used(me) == used_me, "storage pools survive save/load")
	check(farm.get_log(pid).size() == FarmPerms.LOG_MAX, "log survives save/load")
	check(is_equal_approx(farm.harvest_share(pid), 0.5), "share survives save/load")
	check(farm.plot_nodes[pid].buildings.has(fb_uid), "late joiner's view rebuilt from snapshot")

	# ---------------------------------------------------------------- migration of an old save
	var old := {"owner": "Old", "help": false, "tiles": {}, "buildings": {"b9000": {"id": "chest", "x": 0.0, "z": 0.0, "rot": 0.0,
		"store": [{"id": "stone", "qty": 7}, {}]}}}
	GameState.world.plots["3"] = old
	var p3 := farm.plot_data(3)
	farm.migrate_world()
	check(not p3.has("help") and not farm.can(3, "Bea", "farm"), "old help=false → default Visitor")
	check(farm.storage_used("Old") == 1 and not p3.buildings.b9000.has("store"), "old chest contents → owner's pool")

	print("[perm_test] SUMMARY passes=%d fails=%d" % [passes, fails])
