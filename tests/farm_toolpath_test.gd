extends RefCounted
## QA blocker 2 regression: farming through the REAL tool path with the real Player:
##   hotbar item selected → left click (Player._do_interact(true)) → Events.use_item → Farm._on_use_item →
##   use_tool_with → swing / action → tool_impact → host _rq_tiles → tile changes.
## Covers hoe, seeds, watering can, growth on the shared clock (playtest pacing: a stage per 5 real minutes), harvest
## via the [E]/click interact focus, beds as decor (SPEC v11: no sleeping) and the stuck-action watchdog. Nothing here calls farm.till()/plant()/water()/harvest().
##   isolated : tools/godot.sh --headless res://tests/farm_iso.tscn -- --players=1 --script=res://tests/farm_toolpath_test.gd
##   full world: tools/godot.sh --headless res://tests/farm_toolpath_full.tscn
## Prints "[toolpath] PASS/FAIL ..." and "[toolpath] SUMMARY passes=N fails=N".

static var passes := 0
static var fails := 0

static func check(cond: bool, what: String) -> bool:
	if cond: passes += 1
	else: fails += 1
	print("[toolpath] %s %s" % ["PASS" if cond else "FAIL", what])
	return cond

static func select(id: String) -> void:
	for i in Inventory.HOTBAR:
		if Inventory.slots[i] is Dictionary and Inventory.slots[i].get("id", "") == id:
			Inventory.select(i)
			return
	# not on the hotbar: swap it into slot 0 like a player dragging it there
	for i in Inventory.slots.size():
		if Inventory.slots[i] is Dictionary and Inventory.slots[i].get("id", "") == id:
			var tmp = Inventory.slots[0]
			Inventory.slots[0] = Inventory.slots[i]
			Inventory.slots[i] = tmp
			Inventory.select(0)
			return

## Exactly what a left click does (falls back to the signal the Player emits when the stand-in player is used).
static func click(me: Node) -> void:
	if me.has_method("_do_interact"): me._do_interact(true)
	else: Events.use_item.emit(Inventory.selected_id(), me)

## Stand south of a tile, face it and wait until the player has really turned (the turn is smoothed in physics).
static func aim_at(tree: SceneTree, farm: FarmManager, me: Node3D, pid: int, t: Vector2i) -> bool:
	var c := Layout.tile_center(pid, t.x, t.y)
	me.global_position = Vector3(c.x, farm.ground_height(c.x, c.z + 1.6) + 0.05, c.z + 1.6)
	if "velocity" in me: me.velocity = Vector3.ZERO
	me.face_towards(c)
	for f in 90:
		await tree.physics_frame
		var tt := farm.target_tile(me)
		if int(tt.get("pid", -1)) == pid and tt.get("tile") == t and f >= 10: return true
	return false

static func idle(tree: SceneTree, farm: FarmManager, me: Node, secs := 6.0) -> void:
	var t := 0.0
	await tree.process_frame
	while t < secs and (farm._working or (me.has_method("is_busy") and me.is_busy())):
		await tree.process_frame
		t += tree.root.get_process_delta_time()

static func until(tree: SceneTree, cond: Callable, secs := 5.0) -> float:
	var t := 0.0
	while t < secs and not cond.call():
		await tree.process_frame
		t += tree.root.get_process_delta_time()
	return t

## Let the shared clock run on by `mins` game minutes (Events.time_changed → host growth tick). Nobody can skip time
## in the game; this is the test's stand-in for waiting.
static func pass_minutes(tree: SceneTree, mins: int) -> void:
	var total := GameState.total_minutes() + mins
	GameState.set_time(total / GameState.MINUTES_PER_DAY, total % GameState.MINUTES_PER_DAY)
	for i in 6: await tree.process_frame

static func run(tree: SceneTree) -> int:
	passes = 0
	fails = 0
	var had_setting := ProjectSettings.has_setting("hearthvale/playtest")
	var old_setting = ProjectSettings.get_setting("hearthvale/playtest", true)
	ProjectSettings.set_setting("hearthvale/playtest", true)      # the v0.1 default
	if "playtest" in GameState: GameState.set("playtest", true)
	var farm: FarmManager = load("res://tests/farm_logic.gd").ensure_farm(tree)
	GameState.set_time(GameState.day(), 9 * 60)      # mid-morning, well away from the 6:00 tick
	var me: Node3D = farm.local_player()
	var real := me != null and me.has_method("play_tool_swing")
	print("[toolpath] real player: ", real, "   click handler: ", me != null and me.has_method("_do_interact"))
	if me == null:
		me = load("res://tests/farm_mock_player.gd").new()
		tree.root.get_node("Main/WorldRoot").add_child(me)
	# --- a plot with one 3x3 bed, like a new player after the first shop visit
	var pid := farm.my_plot_id()
	var home: Node = tree.root.get_node_or_null("Main/WorldRoot/Home")
	if pid < 0 and home:
		# full world (SPEC v12): the Home part gives the character its instanced plot, nothing is claimed
		pid = int(home.debug_make_plot(farm.my_name()))
		await tree.process_frame
	elif pid < 0:
		for i in FarmManager.plot_count():
			if farm.plot_owner(i) == "":
				pid = i
				break
		farm.claim_plot(pid)
		await tree.process_frame
	check(farm.my_plot_id() == pid and pid >= 0, "plot %d claimed" % pid)
	for kit in [["hoe", 1], ["watering_can", 1], ["seed_carrot", 5]]:
		if Inventory.count(kit[0]) < kit[1]: Inventory.add(kit[0], kit[1] - Inventory.count(kit[0]))
	# find a free 3x3 spot for the bed (other tests / the starter house may already use the plot)
	var bed_t := Vector2i(-1, -1)
	for cand in [Vector2i(9, 12), Vector2i(4, 12), Vector2i(12, 9), Vector2i(3, 9), Vector2i(11, 11)]:
		if farm.check_place(pid, "garden_bed", Layout.tile_center(pid, cand.x, cand.y), 0, farm.my_name()) == "":
			bed_t = cand
			break
	check(bed_t.x >= 0, "found room for a garden bed (centre tile %s)" % bed_t)
	if bed_t.x < 0: return _done(had_setting, old_setting)
	Inventory.add("garden_bed", 1)
	await tree.process_frame
	farm.place_building(pid, "garden_bed", Layout.tile_center(pid, bed_t.x, bed_t.y), 0, true)
	await tree.process_frame
	var row := bed_t.y + 1    # the bed's south row: the player stands just outside the bed
	var A := Vector2i(bed_t.x, row)
	check(not farm.get_tile(pid, A.x, A.y).is_empty(), "bed created soil tiles")

	# --- diagnosis of the QA report: 3 process frames after face_towards the player hasn't turned yet
	var cA := Layout.tile_center(pid, A.x, A.y)
	me.global_position = Vector3(cA.x, farm.ground_height(cA.x, cA.z + 1.6) + 0.05, cA.z + 1.6)
	me.face_towards(Vector3(cA.x + 9.0, 0, cA.z + 1.6))    # look east first
	for f in 60: await tree.physics_frame
	me.face_towards(cA)
	for f in 3: await tree.process_frame
	print("[toolpath] NOTE aim 3 frames after face_towards: %s (wanted %s) - the turn is smoothed, tests must wait for it" % [farm.target_tile(me).get("tile"), A])

	# --- HOE: three tiles, each by a real click
	select("hoe")
	check(Inventory.selected_id() == "hoe", "hoe selected on the hotbar")
	for t in [A, Vector2i(A.x + 1, row), Vector2i(A.x - 1, row)]:
		var aimed: bool = await aim_at(tree, farm, me, pid, t)
		if not aimed: print("[toolpath] NOTE aim is ", farm.target_tile(me), " wanted ", t)
		var xp0 := int(Skills.xp.get("farming", 0))
		click(me)
		var w: float = await until(tree, func(): return bool(farm.get_tile(pid, t.x, t.y).get("tilled", false)))
		check(bool(farm.get_tile(pid, t.x, t.y).get("tilled", false)), "hoe: click tills aimed tile %s (%.2fs)" % [t, w])
		await idle(tree, farm, me)
		if t == A: check(int(Skills.xp.get("farming", 0)) > xp0, "hoe: farming XP granted")
	check(not farm._working, "hoe: farm is free again after the swings")
	# clicking an already tilled tile just warns and never locks anything
	await aim_at(tree, farm, me, pid, A)
	click(me)
	for i in 10: await tree.process_frame
	check(not farm._working, "hoe on a tilled tile does not lock farming")
	await idle(tree, farm, me)

	# --- SEEDS
	select("seed_carrot")
	var seeds0 := Inventory.count("seed_carrot")
	await aim_at(tree, farm, me, pid, A)
	click(me)
	var w2: float = await until(tree, func(): return String(farm.get_tile(pid, A.x, A.y).get("crop", "")) == "carrot")
	check(String(farm.get_tile(pid, A.x, A.y).get("crop", "")) == "carrot", "seeds: click plants a carrot (%.2fs)" % w2)
	await idle(tree, farm, me)
	check(Inventory.count("seed_carrot") == seeds0 - 1, "seeds: one seed used (%d -> %d)" % [seeds0, Inventory.count("seed_carrot")])

	# --- WATERING CAN
	select("watering_can")
	check(farm.water_capacity() > 0, "can: capacity %d" % farm.water_capacity())
	if farm.water_level() == 0: farm._set_water(farm.water_capacity())
	var lvl0 := farm.water_level()
	await aim_at(tree, farm, me, pid, A)
	click(me)
	var w3: float = await until(tree, func(): return bool(farm.get_tile(pid, A.x, A.y).get("watered", false)))
	check(bool(farm.get_tile(pid, A.x, A.y).get("watered", false)), "can: click waters the crop (%.2fs)" % w3)
	await idle(tree, farm, me)
	check(farm.water_level() == lvl0 - 1, "can: one water used (%d -> %d)" % [lvl0, farm.water_level()])

	# --- PLAYTEST PACING (SPEC v11): one stage per 5 real minutes (300 game minutes) while watered, no sleeping
	var two := true
	for c in CropData.CROPS: two = two and CropData.grow_days(c) <= 2
	check(two, "pacing: every crop has at most 2 growth steps")
	select("seed_carrot")                            # a second, never-watered carrot next door
	var D := Vector2i(A.x + 1, row)
	await aim_at(tree, farm, me, pid, D)
	click(me)
	await until(tree, func(): return String(farm.get_tile(pid, D.x, D.y).get("crop", "")) == "carrot")
	await idle(tree, farm, me)
	var tile_node = farm.plot_nodes[pid].tiles.get(FarmManager.tile_key(A.x, A.y))
	var st0 := CropData.stage_for("carrot", float(farm.get_tile(pid, A.x, A.y).get("days", 0)))
	await pass_minutes(tree, 4)
	check(is_equal_approx(float(farm.get_tile(pid, A.x, A.y).get("days", 0)), 0.0), "pacing: nothing grows in the first minutes")
	await pass_minutes(tree, 296)
	var d1 := float(farm.get_tile(pid, A.x, A.y).get("days", 0))
	var st1 := CropData.stage_for("carrot", d1)
	check(d1 >= 1.0 and st1 > st0 and not CropData.is_ripe("carrot", d1), "pacing: 5 real minutes watered → one stage (stage %d → %d), not ripe yet" % [st0, st1])
	check(is_equal_approx(float(farm.get_tile(pid, D.x, D.y).get("days", 0)), 0.0), "pacing: an unwatered crop does not grow")
	check(tile_node != null and tile_node.is_ripe() == false, "pacing: crop model is not ripe yet")
	await pass_minutes(tree, 300)
	var d2 := float(farm.get_tile(pid, A.x, A.y).get("days", 0))
	check(CropData.is_ripe("carrot", d2) and CropData.stage_for("carrot", d2) == 3, "pacing: ripe after 10 real minutes watered")
	check(is_equal_approx(float(farm.get_tile(pid, D.x, D.y).get("days", 0)), 0.0), "pacing: the dry crop still waits")

	# --- HARVEST through the interact focus (what [E] / left click do on a ripe crop)
	select("hoe")
	await aim_at(tree, farm, me, pid, A)
	for f in 20: await tree.physics_frame
	var carrots0 := Inventory.count("carrot")
	if me.has_method("_scan_interactables") and me.has_method("get_focus"):
		me._scan_interactables()
		var focus = me.get_focus()
		check(focus != null and focus == tile_node, "harvest: the ripe crop is the interact focus (%s)" % [focus.name if focus else "none"])
		click(me)
	elif tile_node:
		tile_node.interact(me)
	var w4: float = await until(tree, func(): return Inventory.count("carrot") > carrots0)
	check(Inventory.count("carrot") > carrots0, "harvest: carrots in the bag (+%d, %.2fs)" % [Inventory.count("carrot") - carrots0, w4])
	var after := farm.get_tile(pid, A.x, A.y)
	check(String(after.get("crop", "")) == "" and not bool(after.get("tilled", true)), "harvest: tile is empty and needs re-tilling")
	await idle(tree, farm, me)
	# and the loop starts again with a click
	select("hoe")
	await aim_at(tree, farm, me, pid, A)
	click(me)
	await until(tree, func(): return bool(farm.get_tile(pid, A.x, A.y).get("tilled", false)))
	check(bool(farm.get_tile(pid, A.x, A.y).get("tilled", false)), "hoe: re-till after harvest by click")
	await idle(tree, farm, me)

	# --- watchdog: a stuck action can't block farming forever
	farm._working = true
	farm._working_since = Time.get_ticks_msec() - 6000
	var B := Vector2i(A.x, row - 1)
	me.global_position = Vector3(cA.x, me.global_position.y, cA.z - 2.0 + 1.6)
	me.face_towards(Layout.tile_center(pid, B.x, B.y))
	for f in 40: await tree.physics_frame
	click(me)
	await until(tree, func(): return bool(farm.get_tile(pid, B.x, B.y).get("tilled", false)))
	check(bool(farm.get_tile(pid, B.x, B.y).get("tilled", false)), "watchdog releases a stuck action")
	await idle(tree, farm, me)

	# --- SPEC v11: beds are decor. Lying down changes nothing; a second interact gets you up.
	check(not farm.has_method("_rq_sleep") and not farm.has_method("skip_night"), "no sleep / time-skip API on Farm")
	var t_before := GameState.total_minutes()
	var saves := [0]
	var on_save := func(_a = null, _b = null): saves[0] += 1
	if Events.has_signal("world_saved"): Events.connect("world_saved", on_save)
	if real:
		# a real bed on the plot, used through the interact path (playtest P5)
		var bed_node: Node3D = null
		Inventory.add("bed", 1)
		for cand in [Vector2i(4, 5), Vector2i(12, 5), Vector2i(3, 9), Vector2i(13, 9), Vector2i(5, 14)]:
			var bp := Layout.tile_center(pid, cand.x, cand.y)
			if farm.check_place(pid, "bed", bp, 0, farm.my_name()) == "":
				farm.place_building(pid, "bed", bp, 0, true)
				break
		for i in 4: await tree.process_frame
		for b in farm.plot_nodes[pid].buildings.values():
			if b.bid == "bed": bed_node = b
		check(bed_node != null, "bed placed on the plot")
		if bed_node:
			check(bed_node.get_interact_text(me) == "Lie down", "bed prompt is 'Lie down' (no sleeping)")
			bed_node.interact(me)                       # what [E] on the bed calls
			await until(tree, func(): return farm._lie_phase == 2, 8.0)
			check(farm.is_lying() and farm._lie_phase == 2, "bed: interact lies down (looping pose)")
			var lie_pos: Vector3 = me.global_position
			for i in 30: await tree.physics_frame
			var still := ((me.global_position - lie_pos) * Vector3(1, 0, 1)).length()
			check(farm.is_lying() and still < 0.05, "bed: stays put while lying (moved %.3f m)" % still)
			# REAL INPUT: hold a movement key. It must first get the player up; no sliding about in the lying pose.
			Input.action_press("move_forward")
			var max_drift := 0.0
			var t_up := 0.0
			while farm._lie_phase == 2 and t_up < 3.0:
				await tree.physics_frame
				t_up += 1.0 / 60.0
				max_drift = maxf(max_drift, (me.global_position - lie_pos).length())
			check(farm._lie_phase != 2, "bed: movement input ends the lying pose (%.2fs)" % t_up)
			while farm.is_lying() and t_up < 10.0:      # getting out: still no movement
				await tree.physics_frame
				t_up += 1.0 / 60.0
				max_drift = maxf(max_drift, ((me.global_position - lie_pos) * Vector3(1, 0, 1)).length())
			check(not farm.is_lying(), "bed: player is standing again after the get-up clip")
			check(max_drift < 0.2, "bed: no movement until fully up (max drift %.2f m)" % max_drift)
			var up_pos: Vector3 = me.global_position
			for i in 45: await tree.physics_frame
			var walked := ((me.global_position - up_pos) * Vector3(1, 0, 1)).length()
			Input.action_release("move_forward")
			check(walked > 0.3 and not (me.has_method("is_busy") and me.is_busy()), "bed: after getting up the held key walks normally (%.2f m)" % walked)
			for i in 20: await tree.physics_frame
			# second interact = get up, through the real input event
			bed_node.interact(me)
			await until(tree, func(): return farm._lie_phase == 2, 8.0)
			var ev := InputEventAction.new()
			ev.action = "interact"
			ev.pressed = true
			check(farm._lie_phase == 2, "bed: lying again (second time)")
			Input.parse_input_event(ev)
			for i in 3: await tree.process_frame
			var ev2 := InputEventAction.new()
			ev2.action = "interact"
			ev2.pressed = false
			Input.parse_input_event(ev2)
			await until(tree, func(): return not farm.is_lying(), 8.0)
			await idle(tree, farm, me, 8.0)
			check(not farm.is_lying() and not (me.has_method("is_busy") and me.is_busy()), "bed: pressing interact again gets up")
	check(GameState.total_minutes() - t_before <= 90 and saves[0] == 0, "bed: no time skip, no save (clock moved %d min)" % (GameState.total_minutes() - t_before))
	if Events.has_signal("world_saved"): Events.disconnect("world_saved", on_save)

	# --- flag off = SPEC timings: growth only when the shared clock passes 6:00
	ProjectSettings.set_setting("hearthvale/playtest", false)
	if "playtest" in GameState: GameState.set("playtest", false)
	check(CropData.grow_days("pumpkin") == 6 and CropData.grow_days("carrot") == 2, "flag off: SPEC grow times (pumpkin 6 days)")
	select("watering_can")
	await aim_at(tree, farm, me, pid, D)
	click(me)
	await until(tree, func(): return bool(farm.get_tile(pid, D.x, D.y).get("watered", false)))
	await idle(tree, farm, me)
	await pass_minutes(tree, 600)
	var mid := GameState.minute()
	var grew_early := float(farm.get_tile(pid, D.x, D.y).get("days", 0)) > 0.0
	var to_six := (6 * 60 - GameState.minute() + GameState.MINUTES_PER_DAY) % GameState.MINUTES_PER_DAY
	await pass_minutes(tree, to_six if to_six > 0 else GameState.MINUTES_PER_DAY)
	check(not grew_early and is_equal_approx(float(farm.get_tile(pid, D.x, D.y).get("days", 0)), 1.0),
		"flag off: no 5-minute stages (checked at %02d:%02d), one growth day when the clock passes 6:00" % [mid / 60, mid % 60])
	check(not bool(farm.get_tile(pid, D.x, D.y).get("watered", true)), "flag off: soil is dry again after 6:00")
	return _done(had_setting, old_setting)

static func _done(had_setting: bool, old_setting) -> int:
	ProjectSettings.set_setting("hearthvale/playtest", old_setting if had_setting else null)
	if "playtest" in GameState: GameState.set("playtest", true)
	print("[toolpath] SUMMARY passes=%d fails=%d" % [passes, fails])
	return fails
