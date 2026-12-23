extends Node
## Home plots (DESIGN v12), solo: enter through the Home Gate, farm, build, leave, save, reload, carry the plot to
## another world, old-save migration. Headless:
##   tools/godot.sh --headless res://tests/home_solo_test.tscn
## Prints "[home] PASS/FAIL ..." and "[home] RESULT pass=N fail=N".

const WORLD := "HomeSoloTest"
const WORLD2 := "HomeSoloTest2"
const CHAR := "Homer"

var passes := 0
var fails := 0
var main: Node
var panels: Array = []

func check(cond: bool, what: String) -> bool:
	if cond: passes += 1
	else: fails += 1
	print("[home] %s %s" % ["PASS" if cond else "FAIL", what])
	return cond

func wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout

func part(n: String) -> Node:
	return get_tree().root.get_node_or_null("Main/WorldRoot/" + n)

func _ready() -> void:
	_run.call_deferred()

func _start(world: String, load_existing: bool) -> Node3D:
	main.start_host(false, world, load_existing)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	await wait(1.5)
	return Net.local_player()

func _leave_session() -> void:
	main.leave_to_menu()
	var t := 0.0
	while part("Home") != null and t < 10.0:
		await wait(0.2)
		t += 0.2
	await wait(0.5)

## Waits until the local player has arrived somewhere (travel_finished) or the time is up.
func _arrive(home: Node, secs := 8.0) -> bool:
	var st := {"done": false}
	var cb := func(_pid): st.done = true
	home.travel_finished.connect(cb)
	var t := 0.0
	while not st.done and t < secs:
		await get_tree().process_frame
		t += get_process_delta_time()
	home.travel_finished.disconnect(cb)
	return st.done

func _run() -> void:
	for p in ["user://worlds/%s.json" % WORLD, "user://worlds/%s.json" % WORLD2, "user://characters/%s.json" % CHAR]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	main = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": CHAR, "appearance": {}}
	GameState.last_position = Vector3.ZERO
	Inventory.clear()
	Skills.reset()
	load("res://src/gameplay/starting_kit.gd").give()
	Events.open_panel.connect(func(n, _d): panels.append(n))
	var me := await _start(WORLD, false)
	if not check(me != null, "spawned in a new world"):
		return _finish()
	var home := part("Home")
	var farm := part("Farm")
	var housing := part("Housing")
	if not check(home != null and farm != null, "Home and Farm parts exist"):
		return _finish()

	# ---- the valley has no plots; the Home Gate is there
	check(Layout.PLOTS.is_empty() and farm.plot_count() == 0, "no plots on the shared map (count %d)" % farm.plot_count())
	check(home.current_pid() == -1 and farm.my_plot_id() == -1, "starts in the valley without a plot")
	var gate: Node3D = home.get_node_or_null("HomeGate")
	check(gate != null and gate.get_interact_text(me) == "Go home", "valley Home Gate offers 'Go home'")
	var valley_pos := me.global_position

	# ---- go home (first trip creates the plot, no claim)
	gate.interact(me)
	await wait(0.6)       # v34: the garden gate swings open first
	check(home.is_travelling(), "travel started (fade)")
	check(await _arrive(home), "arrived")
	var pid: int = home.current_pid()
	check(pid >= 0 and home.plot_owner(pid) == CHAR and farm.my_plot_id() == pid, "own plot created on the first trip (pid %d)" % pid)
	var c: Vector3 = Layout.plot_center(pid)
	check(me.global_position.distance_to(c + Layout.HOME_ARRIVE) < 3.0, "standing at the plot entrance %s" % me.global_position)
	check(home.is_loaded(pid) and home.get_node_or_null("HomePlot%d" % pid) != null, "instance scene loaded")
	check(not home.is_travelling() and not me.is_input_locked(), "travel finished, input unlocked")
	if housing:
		check(not housing.house_data(pid).is_empty(), "starter house is there")
	await wait(1.0)
	check(absf(me.global_position.y) < 0.5, "standing on the plot ground (y %.2f)" % me.global_position.y)
	check(home.current_plot_owner() == CHAR and home.can_visit(CHAR), "current_plot_owner / can_visit(self)")

	# ---- farm and build on it
	Inventory.add("garden_bed", 1)
	_stand_near(me, Layout.tile_center(pid, 3, 12))   # Authority (SPEC v27) range-checks farm actions
	farm.place_building(pid, "garden_bed", Layout.tile_center(pid, 3, 12), 0, true)
	await wait(0.3)
	farm.till(pid, 3, 12)
	await wait(0.2)
	farm.plant(pid, 3, 12, "carrot")
	await wait(0.3)
	check(farm.get_tile(pid, 3, 12).get("crop", "") == "carrot", "planted a carrot in a bed on the instanced plot")
	Inventory.add("crate", 1)
	var crate_pos: Vector3 = Layout.tile_center(pid, 12, 12)
	_stand_near(me, crate_pos)
	farm.place_building(pid, "crate", crate_pos, 0, true)
	await wait(0.3)
	var crate_uid := ""
	for uid in farm.plot_data(pid).buildings:
		if String(farm.plot_data(pid).buildings[uid].id) == "crate": crate_uid = uid
	check(crate_uid != "", "placed a crate")
	check(farm.check_place(pid, "crate", c + Vector3(30, 0, 0), 0, CHAR) != "", "cannot build outside the 32 m area")

	# ---- visiting board + policy
	var board: Node = home.get_node_or_null("HomePlot%d/VisitingBoard" % pid)
	check(board != null and board.get_interact_text(me) != "", "Visiting Board stands in the plot")
	if board:
		board.interact(me)
		check("visiting_board" in panels, "board opens the visiting_board panel")
		var hud := part("HUD")
		if hud and hud.has_method("close_panel"): hud.close_panel()
	home.set_visit_policy("friends")
	await wait(0.2)
	check(home.visit_policy(pid) == "friends", "visit policy set to friends")
	check(home.visit_block_reason(CHAR, "Stranger") != "" , "a stranger is refused (%s)" % home.visit_block_reason(CHAR, "Stranger"))
	GameState.profile["friends"] = ["Bea"]
	await wait(3.6)
	check(home.visit_block_reason(CHAR, "Bea") == "", "a friend is allowed once the friends list reached the host")
	home.set_visit_policy("everyone")
	check(home.visit_block_reason("Nobody Here") != "", "unknown offline name cannot be visited")

	# ---- leave through the return gate (SPEC v34: [E] only - walking into it does nothing)
	var rgate: Node3D = home.get_node_or_null("HomePlot%d/ReturnGate" % pid)
	check(rgate != null and rgate.get_interact_text(me) == "Return to village", "return gate offers 'Return to village'")
	await wait(1.3)
	me.global_position = c + Layout.HOME_RETURN_GATE + Vector3(0, 0.1, 0)
	await wait(1.5)
	check(home.current_pid() == pid, "walking into the return gate does NOT travel (v34)")
	rgate.interact(me)
	check(await _arrive(home), "[E] at the return gate travels")
	check(home.current_pid() == -1 and not Layout.in_home_space(me.global_position.x, me.global_position.z),
		"back in the valley at %s" % me.global_position)
	check(not home.is_loaded(pid), "instance unloaded when nobody is in it")
	var w := part("World")
	if home.has_method("valley_gate_position") and home.valley_gate_position() != Vector3.INF:
		check(me.global_position.distance_to(home.valley_gate_position()) < 3.5, "arrived in front of the garden Home Gate (v34)")
	await wait(1.5)
	check(home.current_pid() == -1, "did not bounce straight back through the gate")

	# ---- save: world copy + per-character copy (relative positions)
	GameState.save_character()
	GameState.save_world()
	var blob: Dictionary = GameState.profile.get("home", {})
	var bl: Dictionary = blob.get("plot", {}).get("buildings", {})
	check(bl.has(crate_uid) and absf(float(bl[crate_uid].x) - (crate_pos.x - c.x)) < 0.01 and absf(float(bl[crate_uid].x)) <= 16.0,
		"character file holds the plot with positions relative to its centre")

	# ---- reload the same world
	await _leave_session()
	check(GameState.load_character(CHAR), "character reloads")
	me = await _start(WORLD, true)
	home = part("Home")
	farm = part("Farm")
	check(me != null and home != null and home.plot_of(CHAR) == pid, "plot still mine after reload")
	check(home.current_pid() == -1, "login starts in the valley")
	check(farm.get_tile(pid, 3, 12).get("crop", "") == "carrot", "carrot survived the reload")
	check(farm.plot_data(pid).buildings.has(crate_uid), "crate survived the reload")
	home.go_home()
	check(await _arrive(home), "home again after reload")
	check(home.current_pid() == pid, "in my instance")
	home.leave()
	await _arrive(home)

	# ---- single-player first: the plot travels with the character into another world
	GameState.save_character()
	await _leave_session()
	check(GameState.load_character(CHAR), "character reloads (2)")
	me = await _start(WORLD2, false)
	home = part("Home")
	farm = part("Farm")
	var pid2: int = home.plot_of(CHAR) if home else -1
	check(pid2 >= 0, "a different world takes the character's own plot (pid %d)" % pid2)
	if pid2 >= 0:
		var b2: Dictionary = farm.plot_data(pid2).buildings.get(crate_uid, {})
		var want: Vector3 = Layout.plot_center(pid2) + (crate_pos - c)
		check(not b2.is_empty() and absf(float(b2.x) - want.x) < 0.01 and absf(float(b2.z) - want.z) < 0.01, "crate is at the same spot of the plot")
		check(farm.get_tile(pid2, 3, 12).get("crop", "") == "carrot", "carrot came along")
		var housing2 := part("Housing")
		if housing2: check(not housing2.house_data(pid2).is_empty(), "house came along")

	# ---- old saves: a plot claimed on the shared map moves to its instance
	GameState.world["plots"]["2"] = {"owner": "Oldie", "tiles": {"1,1": {"soil": "garden_plot"}}, "buildings": {
		"u1": {"id": "crate", "x": Layout.LEGACY_PLOTS[2].x + 3.0, "z": Layout.LEGACY_PLOTS[2].z - 4.0, "rot": 0.0, "owner": "Oldie"}}}
	GameState.world["plots"]["3"] = {"owner": "", "tiles": {}, "buildings": {}}
	GameState.world["flags"]["plots_v12"] = false
	home._migrate_world()
	var ob: Dictionary = GameState.world.plots["2"].buildings.u1
	check(absf(float(ob.x) - (Layout.plot_center(2).x + 3.0)) < 0.01 and absf(float(ob.z) - (Layout.plot_center(2).z - 4.0)) < 0.01,
		"old shared-map plot moved to its instance position")
	check(home.plot_of("Oldie") == 2 and home.plot_count() >= 3 and not GameState.world.plots.has("3"), "old owner keeps the plot; unowned old plots dropped")
	_finish()

## Stand 1.5 m south of a spot on the plot (the host's Authority refuses farm actions from more than ~11 m).
func _stand_near(me: Node3D, p: Vector3) -> void:
	me.global_position = Vector3(p.x, me.global_position.y, p.z + 1.5)
	if "velocity" in me: me.velocity = Vector3.ZERO

func _finish() -> void:
	print("[home] RESULT pass=%d fail=%d" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)
