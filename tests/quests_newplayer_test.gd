extends Node
## New-player walk through Chapter 1 with REAL interactions (playtest P10: "after placing the farm no more quests load").
##   tools/godot.sh --headless res://tests/quests_newplayer_test.tscn
## Fresh character. Villagers are talked to through the player's own [E] interaction and the dialogue box (choices
## included), soil goes through Farm's placement request, tilling / planting / watering / harvesting are real clicks
## with the real tools (helpers shared with tests/farm_toolpath_test.gd), cooking uses Crafting, bundles use the Ledger.
## Only two things are stand-ins: walking (the player is put next to things) and foraging (mushrooms / herb are added).
## After EVERY step the test asserts the P10 rule: the HUD tracker is visible and shows either an active quest
## objective or a "NEXT STEP: Talk to X" pointer with a waypoint.

const TP = preload("res://tests/farm_toolpath_test.gd")

var fails := 0
var checks := 0
var me: Node3D
var q: QuestManager
var npcs: Node
var farm: Node
var stalls: Array = []

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[newplayer] %s %s" % ["PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func part(n: String) -> Node:
	return get_tree().root.get_node_or_null("Main/WorldRoot/" + n)

func _ready() -> void:
	_run.call_deferred()

## The P10 rule. Returns a short description of what the player sees.
func visible_step(where: String) -> String:
	var tracked := q.tracked_id()
	var ns: Dictionary = q.next_step()
	var seen := ""
	if tracked != "" and q.is_active(tracked):
		var i := q.current_objective(tracked)
		var qd := q.get_quest(tracked)
		seen = "%s: %s" % [qd.title, (QuestManager.fmt(qd.objectives[i].text) if i >= 0 else "Return to " + q.npc_name(qd.turn_in))]
	elif not ns.is_empty():
		seen = "NEXT STEP %s (%s)" % [ns.text, ns.sub]
	var tracker_ok: bool = q.tracker != null and q.tracker.visible
	var good := seen != "" and tracker_ok
	if good and tracked == "" and ns.get("kind", "") == "offer":
		good = q.waypoint_position() is Vector3
	if not good: stalls.append(where)
	ok(good, "always a visible next step %s -> %s" % [where, seen if seen != "" else "NOTHING (tracker visible=%s)" % tracker_ok])
	return seen

func stand_by(pos: Vector3, look_at := Vector3.INF) -> void:
	var w := part("World")
	var p := pos
	if w and w.has_method("height_at"): p.y = maxf(p.y, w.height_at(p.x, p.z))
	me.global_position = p + Vector3(0, 0.3, 0)
	if "velocity" in me: me.velocity = Vector3.ZERO
	if look_at != Vector3.INF and me.has_method("face_towards"): me.face_towards(look_at)

## Walk up to a villager, press [E], click through the dialogue; pick choice `choice` when one is offered.
func talk(npc_id: String, choice := 0) -> void:
	var v: Node3D = npcs.get_npc(npc_id)
	if v == null:
		ok(false, "villager %s exists" % npc_id)
		return
	for attempt in 3:
		stand_by(v.global_position + Vector3(1.2, 0, 0.2), v.global_position)
		await wait(0.6)
		me._scan_interactables()
		if me.get_focus() == v: break
	if me.get_focus() != v:
		ok(false, "[E] prompt reaches %s (focus is %s)" % [npc_id, me.get_focus()])
		return
	me._do_interact(false)
	await wait(0.8)
	var guard := 0
	while npcs.is_dialogue_open() and guard < 40:
		guard += 1
		var has_choices: bool = npcs._box != null and int(npcs._box._choice_count) > 0
		npcs._box_result.emit(choice if has_choices else -1)
		await wait(0.25)
	if npcs.is_dialogue_open(): npcs._box_result.emit(-2)
	await wait(0.5)

## DESIGN v12 travel (no-ops before the Home part exists). Waits for the fade + teleport to finish completely.
func travel(home: Node, to_home: bool) -> void:
	if home == null or not home.has_method("go_home"): return
	var inside: bool = int(home.current_pid()) >= 0
	if inside == to_home: return
	if to_home: home.go_home()
	elif home.has_method("leave"): home.leave()
	for i in 60:
		await wait(0.25)
		var now_inside: bool = int(home.current_pid()) >= 0
		if now_inside == to_home and not (home.has_method("is_travelling") and home.is_travelling()): break
	await wait(1.0)
	if "velocity" in me: me.velocity = Vector3.ZERO

func goto_marker(m: String) -> void:
	var p = q.marker_position(m)
	if p is Vector3:
		stand_by(p + Vector3(0.6, 0, 0.6))
		await wait(1.0)      # the quest engine polls positions every 0.4 s

func _run() -> void:
	ProjectSettings.set_setting("hearthvale/playtest", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "Newcomer", "appearance": {}}
	Inventory.clear()
	Skills.reset()
	load("res://src/gameplay/starting_kit.gd").give()
	main.start_host(false, "NewPlayerTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	me = Net.local_player()
	q = get_tree().get_first_node_in_group("quests")
	npcs = part("NPCs")
	farm = part("Farm")
	ok(me != null and q != null and npcs != null and farm != null, "world booted (player, Quests, NPCs, Farm)")
	if me == null or q == null or npcs == null or farm == null: return _finish()
	# random world events (incl. a newcomer's welcome event, SPEC v17) can park interactables next to villagers and
	# steal the [E] focus: this test is about the quest chain, so keep the valley quiet
	var evm: Node = part("Events")
	if evm:
		var est: Dictionary = GameState.world.get("events", {})
		if est is Dictionary:
			est["welcomed"] = {"Newcomer": 1}
			est["plan"] = []
			for u in (est.get("active", {}) as Dictionary).keys(): evm.end_event(u)
		var quiet := Timer.new()
		quiet.wait_time = 1.0
		quiet.autostart = true
		quiet.timeout.connect(func():
			var st2 = GameState.world.get("events", {})
			if st2 is Dictionary:
				st2["plan"] = []
				for u2 in (st2.get("active", {}) as Dictionary).keys(): evm.end_event(u2))
		add_child(quiet)
	GameState.set_time(GameState.day(), 10 * 60)      # mid-morning: villagers are out
	npcs.resync()
	await wait(2.5)

	# ------------------------------------------------------------ mq1_1  To Whoever Finds This Letter
	ok(q.is_active("mq1_1") and q.tracked_id() == "mq1_1", "mq1_1 starts and is tracked by itself")
	visible_step("at spawn")
	await goto_marker("hearth_shrine")
	ok(q.objective_done("mq1_1", 0), "walking to the Great Hearth ticks the visit step")
	visible_step("after the hearth")
	await talk("orrin")
	ok(q.is_done("mq1_1"), "talking to Orrin (real [E] + dialogue) finishes mq1_1")
	var s1 := visible_step("after mq1_1 (nothing active)")
	ok(s1.contains("Orrin"), "pointer names Orrin for the next quest")
	await talk("orrin", 0)
	ok(q.is_active("mq1_2"), "Orrin offers mq1_2 and 'I'll help!' accepts it")
	ok(q.tracked_id() == "mq1_2", "mq1_2 is auto-tracked")
	visible_step("after accepting mq1_2")

	# ------------------------------------------------------------ mq1_2  A Plot to Call Home
	var home: Node = get_tree().get_first_node_in_group("home_plots")
	var pid := -1
	if home and home.has_method("go_home") and home.has_method("plot_of"):
		await travel(home, true)                       # DESIGN v12: through the Home Gate
		pid = int(home.plot_of(q._my_name()))
	if pid < 0:                                        # shared-map plots (before v12 Stage 2): claim the first free one
		pid = int(farm.my_plot_id())
		if pid < 0:
			for i in FarmManager.plot_count():
				if farm.plot_owner(i) == "":
					pid = i
					break
			farm.claim_plot(pid)
			await wait(0.5)
		stand_by(farm.plot_center(pid))
		await wait(1.0)
	ok(pid >= 0 and q.objective_done("mq1_2", 0), "arriving on my home plot ticks 'Go through the Home Gate' (plot %d)" % pid)
	visible_step("on the plot")
	ok(Inventory.count("garden_plot") >= 4, "Orrin's soil plots are in the bag (%d)" % Inventory.count("garden_plot"))
	var spots: Array = []
	for cand in [Vector2i(9, 12), Vector2i(11, 12), Vector2i(7, 12), Vector2i(5, 12), Vector2i(12, 9), Vector2i(9, 9), Vector2i(4, 9), Vector2i(11, 5)]:
		if spots.size() >= 4: break
		var c := Layout.tile_center(pid, cand.x, cand.y)
		if farm.check_place(pid, "garden_plot", c, 0, farm.my_name()) == "":
			farm.place_building(pid, "garden_plot", c, 0, true)      # the request build mode sends on confirm
			await wait(0.4)
			spots.append(cand)
	ok(spots.size() == 4, "placed the 4 soil plots through Farm's placement request")
	print("[newplayer] NOTE soil at ", spots)
	await wait(0.8)
	ok(q.is_done("mq1_2"), "placing the soil completes mq1_2 by itself")

	# ------------------------------------------------------------ THE STALL the owner hit: farm placed, no quest
	var s2 := visible_step("after placing the farm (owner's stall point)")
	ok(s2.begins_with("NEXT STEP") and s2.contains("Maple"), "tracker says: talk to Maple for 'First Seeds'")
	ok(q.npc_marker_state("maple") == "main", "Maple carries the story marker")
	var wp = q.waypoint_position()
	ok(wp is Vector3 and (wp as Vector3).distance_to(npcs.get_npc("maple").global_position) < 3.0, "waypoint points at Maple")

	# ------------------------------------------------------------ mq1_3  First Seeds  (P37: both orders, more than 4, home plot)
	# Order "talk": talk to Maple first, then plant 4 on the home plot (the intended path).
	# Order "plant_first" (user arg): plant 6 carrots on the home plot BEFORE talking to Maple, then talk to her.
	var plant_first := OS.get_cmdline_user_args().has("plant_first")
	print("[newplayer] NOTE First Seeds order: %s" % ("plant 6 first, then Maple" if plant_first else "Maple first, then plant 4 (+2 extra)"))
	var coins0 := Inventory.coins
	var potato0 := Inventory.count("seed_potato")
	var fr0: int = int(npcs.friendship("maple")) if npcs.has_method("friendship") else 0
	if not plant_first:
		await travel(home, false)
		await talk("maple", 0)
		ok(q.is_active("mq1_3") and q.tracked_id() == "mq1_3", "Maple offers mq1_3; accepted and tracked")
		ok(q.objective_done("mq1_3", 0), "'Say hello to Maple' is already ticked (she gave the quest)")
		visible_step("after accepting mq1_3")
		await travel(home, true)
	# two extra soil plots so "more than 4 carrots" can be planted (the quest only hands out 4)
	Inventory.add("garden_plot", 2)
	var extra := 0
	for cand in [Vector2i(9, 9), Vector2i(4, 9), Vector2i(12, 9), Vector2i(11, 5), Vector2i(7, 5), Vector2i(3, 5)]:
		if extra >= 2: break
		var c2 := Layout.tile_center(pid, cand.x, cand.y)
		if farm.check_place(pid, "garden_plot", c2, 0, farm.my_name()) == "":
			farm.place_building(pid, "garden_plot", c2, 0, true)
			await wait(0.4)
			spots.append(cand)
			extra += 1
	var tiles: Array = []
	for sp in spots:
		var c := Layout.tile_center(pid, sp.x, sp.y)
		for k in farm.soil_tile_keys(pid, "garden_plot", c.x, c.z):
			var xz := String(k).split(",")
			tiles.append(Vector2i(int(xz[0]), int(xz[1])))
	ok(tiles.size() >= 4, "the quest's own soil plots give %d tiles (4 needed: nothing extra to buy)" % tiles.size())
	var n_plant := mini(6, tiles.size())
	if Inventory.count("seed_carrot") < n_plant: Inventory.add("seed_carrot", n_plant - Inventory.count("seed_carrot"))
	ok(int(home.current_pid()) == pid, "planting happens inside the home plot instance (current %d, mine %d)" % [int(home.current_pid()), pid])
	var planted := 0
	for tl in tiles.slice(0, n_plant):
		TP.select("hoe")
		await TP.aim_at(get_tree(), farm, me, pid, tl)
		TP.click(me)
		await TP.until(get_tree(), func(): return bool(farm.get_tile(pid, tl.x, tl.y).get("tilled", false)))
		await TP.idle(get_tree(), farm, me)
		TP.select("seed_carrot")
		await TP.aim_at(get_tree(), farm, me, pid, tl)
		TP.click(me)
		await TP.until(get_tree(), func(): return String(farm.get_tile(pid, tl.x, tl.y).get("crop", "")) == "carrot")
		await TP.idle(get_tree(), farm, me)
		if String(farm.get_tile(pid, tl.x, tl.y).get("crop", "")) == "carrot": planted += 1
		else: print("[newplayer] NOTE tile %s not planted: %s  aim=%s  sel=%s seeds=%d" % [tl, farm.get_tile(pid, tl.x, tl.y), farm.target_tile(me), Inventory.selected_id(), Inventory.count("seed_carrot")])
		if planted == 4 and not plant_first:
			await wait(0.6)
			ok(q.is_done("mq1_3"), "the 4th carrot completes mq1_3 at once")
	ok(planted == n_plant, "tilled and planted %d carrots with real hoe + seed clicks (%d)" % [n_plant, planted])
	if plant_first:
		ok(not q.is_active("mq1_3") and not q.is_done("mq1_3"), "before Maple, First Seeds is not active yet")
		await travel(home, false)
		await talk("maple", 0)
		await wait(0.6)
		ok(q.objective_done("mq1_3", 0) and q.objective_done("mq1_3", 1), "both steps ticked after talking to Maple (%s)" % [q.progress_of("mq1_3")])
	await wait(0.6)
	ok(q.is_done("mq1_3") and not q.is_active("mq1_3"), "First Seeds is completed (not left tracking)")
	ok(q.tracked_id() != "mq1_3", "the journal is no longer tracking First Seeds (tracked '%s')" % q.tracked_id())
	ok(Inventory.coins - coins0 >= 60, "reward: +60 coins (got %+d)" % (Inventory.coins - coins0))
	ok(Inventory.count("seed_potato") - potato0 >= 6, "reward: 6 potato seeds (got %+d)" % (Inventory.count("seed_potato") - potato0))
	if npcs.has_method("friendship"):
		ok(int(npcs.friendship("maple")) > fr0, "reward: Maple friendship up (%d -> %d)" % [fr0, int(npcs.friendship("maple"))])
	if plant_first: await travel(home, true)
	var s3 := visible_step("after mq1_3")
	ok(s3.contains("Maple"), "pointer: back to Maple for 'Something Worth Sharing'")

	# ------------------------------------------------------------ mq1_4  Something Worth Sharing
	# water now, then go and take the quest while they grow
	if farm.water_level() < 4 and farm.has_method("_set_water"): farm._set_water(farm.water_capacity())
	for tl in tiles.slice(0, 4):
		TP.select("watering_can")
		await TP.aim_at(get_tree(), farm, me, pid, tl)
		TP.click(me)
		await TP.until(get_tree(), func(): return bool(farm.get_tile(pid, tl.x, tl.y).get("watered", false)), 4.0)
		await TP.idle(get_tree(), farm, me)
	await travel(home, false)
	await talk("maple", 0)
	ok(q.is_active("mq1_4"), "Maple offers mq1_4")
	visible_step("after accepting mq1_4")
	await travel(home, true)
	for step in 4:                                   # the shared clock runs on; re-water when the 6:00 tick dries the soil
		await TP.pass_minutes(get_tree(), 300)
		var ripe := true
		for tl in tiles.slice(0, 4):
			var td: Dictionary = farm.get_tile(pid, tl.x, tl.y)
			if not CropData.is_ripe("carrot", float(td.get("days", 0))): ripe = false
			if not bool(td.get("watered", false)) and not CropData.is_ripe("carrot", float(td.get("days", 0))):
				if farm.water_level() < 1 and farm.has_method("_set_water"): farm._set_water(farm.water_capacity())
				TP.select("watering_can")
				await TP.aim_at(get_tree(), farm, me, pid, tl)
				TP.click(me)
				await TP.until(get_tree(), func(): return bool(farm.get_tile(pid, tl.x, tl.y).get("watered", false)), 4.0)
				await TP.idle(get_tree(), farm, me)
		if ripe: break
	var carrots0 := Inventory.count("carrot")
	for tl in tiles.slice(0, 4):
		TP.select("hoe")
		await TP.aim_at(get_tree(), farm, me, pid, tl)
		for f in 15: await get_tree().physics_frame
		var before := Inventory.count("carrot")
		me._scan_interactables()
		TP.click(me)
		await TP.until(get_tree(), func(): return Inventory.count("carrot") > before, 4.0)
		await TP.idle(get_tree(), farm, me)
	ok(Inventory.count("carrot") - carrots0 >= 5, "harvested the carrots by clicking the ripe crops (+%d)" % (Inventory.count("carrot") - carrots0))
	ok(q.objective_done("mq1_4", 0), "harvest step ticked")
	visible_step("after the harvest")
	await travel(home, false)
	GameState.set_time(GameState.day(), 10 * 60)
	npcs.resync()
	await wait(2.0)
	await talk("maple", 0)
	ok(q.is_done("mq1_4"), "handing Maple 3 carrots finishes mq1_4")
	var s4 := visible_step("after mq1_4")
	ok(s4.contains("Marigold"), "pointer: find Marigold for 'Supper at the Snug Lantern'")

	# ------------------------------------------------------------ mq1_5  Supper at the Snug Lantern
	await talk("marigold", 0)
	ok(q.is_active("mq1_5"), "Marigold offers mq1_5")
	visible_step("after accepting mq1_5")
	Inventory.add("mushroom", 3)          # stand-in for foraging near Whisperwood
	Inventory.add("sweet_herb", 1)
	await wait(0.3)
	ok(q.objective_done("mq1_5", 1) and q.objective_done("mq1_5", 2), "foraged mushrooms and herb counted")
	visible_step("after foraging")
	ok(Crafting.craft("mushroom_soup"), "cooked Mushroom Soup (Crafting, as the cooking panel does)")
	await wait(0.4)
	ok(q.objective_done("mq1_5", 3), "cooking step ticked")
	await goto_marker("hearth_shrine")
	visible_step("at the hearth with the soup")
	await talk("orrin")
	ok(q.is_done("mq1_5"), "Orrin takes the turn-in: mq1_5 done")
	visible_step("after mq1_5")

	# ------------------------------------------------------------ mq1_6  The Hearthlight Ledger
	await talk("orrin", 0)
	ok(q.is_active("mq1_6"), "Orrin offers mq1_6")
	await goto_marker("hearth_ledger")
	ok(q.objective_done("mq1_6", 0), "walking to the Ledger ticks the visit step")
	ok(q.ledger_spot != null and q.ledger_spot.get_node_or_null("Collider") != null, "the Ledger lectern is solid (P14)")
	visible_step("at the Ledger")
	var b: QuestBundles = q.bundles
	var filled := 0
	for bd in b.get_group("g1").bundles:
		if filled >= 2: break
		Inventory.clear()
		for i in bd.slots.size():
			Inventory.add(bd.slots[i].accept[0], int(bd.slots[i].qty))
		b.donate_all(bd.id)                          # the Ledger panel's "Donate what I have"
		if b.is_bundle_complete(bd.id): filled += 1
	ok(filled == 2 and q.objective_done("mq1_6", 1), "filled 2 Hearthside bundles at the Ledger")
	visible_step("after the bundles")
	await talk("orrin")
	ok(q.is_done("mq1_6") and q.chapter_done(1), "Chapter 1 complete through real play")
	var s6 := visible_step("after Chapter 1")
	ok(q.chapter_unlocked(2) and s6.contains("Brann"), "Chapter 2 opens and the pointer names Brann")
	ok(stalls.is_empty(), "no point in Chapter 1 where the player has nothing to do (stalls: %s)" % [stalls])
	_finish()

func _finish() -> void:
	print("[newplayer] %d checks, %d failures  RESULT: %s" % [checks, fails, "PASS" if fails == 0 else "FAIL"])
	DirAccess.remove_absolute("user://characters/Newcomer.json")
	DirAccess.remove_absolute("user://worlds/NewPlayerTest.json")
	get_tree().quit(1 if fails else 0)
