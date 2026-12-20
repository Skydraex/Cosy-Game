extends Node
## Home plots (DESIGN v12), 2-process co-op on localhost. Host "Hosty" and client "Visitor":
##   both start in the valley and see each other → the host goes home → the client no longer sees or syncs the host →
##   the client goes to its OWN plot (different instance) → visits the host's plot (sees the host again) →
##   v7 permissions are enforced by the host on the visited plot (may plant, may not place) →
##   the owner closes the plot and sends the visitor back to the valley → a new visit is refused.
##   <godot> --headless res://tests/home_coop_test.tscn -- --role=host --name=Hosty
##   <godot> --headless res://tests/home_coop_test.tscn -- --role=client --name=Visitor      (after "host listening")
## Prints "[homecoop] <role> PASS/FAIL ..." and "[homecoop] <role> RESULT fails=N".

const PARK_Y := -100.0

var args := {}
var role := "host"
var fails := 0
var home: Node
var farm: Node
var done_msg := ""
var peer_ready_seen := false

func check(cond: bool, what: String) -> bool:
	if not cond: fails += 1
	print("[homecoop] %s %s %s" % [role, "PASS" if cond else "FAIL", what])
	return cond

func wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout

func part(n: String) -> Node:
	return get_tree().root.get_node_or_null("Main/WorldRoot/" + n)

## Polls `cond` until it is true or `secs` passed.
func until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call(): return true
		await wait(0.2)
		t += 0.2
	return bool(cond.call())

func other_peer() -> int:
	for id in Net.players:
		if int(id) != Net.my_id(): return int(id)
	return 0

func player_of(peer: int) -> Node3D:
	var pm := part("Players")
	return pm.get_player(peer) if pm else null

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1]
	role = args.get("role", "host")
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": args.get("name", role.capitalize()), "appearance": {}}
	GameState.last_position = Vector3.ZERO
	Inventory.clear()
	Skills.reset()
	load("res://src/gameplay/starting_kit.gd").give()
	Events.chat_message.connect(func(_from, text):
		if String(text).begins_with("homecoop-done"): done_msg = text
		if String(text) == "homecoop-ready": peer_ready_seen = true)
	if role == "host":
		var wp := "user://worlds/HomeCoopTest.json"
		if FileAccess.file_exists(wp): DirAccess.remove_absolute(wp)
		main.start_host(true, "HomeCoopTest", false)
	else:
		main.start_join("127.0.0.1")
	await until(func(): return Net.local_player() != null, 120.0)
	if not check(Net.local_player() != null, "spawned in the world"):
		return _finish()
	home = part("Home")
	farm = part("Farm")
	if not check(home != null and farm != null, "Home and Farm parts exist"):
		return _finish()
	if role == "host":
		print("[homecoop] host listening")
		await _host()
	else:
		await _client()
	_finish()

func _finish() -> void:
	print("[homecoop] %s RESULT fails=%d" % [role, fails])
	await wait(1.0)
	get_tree().quit(1 if fails else 0)

# ------------------------------------------------------------------ host
func _host() -> void:
	check(await until(func(): return other_peer() != 0 and player_of(other_peer()) != null, 120.0), "the visitor joined and spawned")
	var cp := other_peer()
	await wait(2.0)
	var them := player_of(cp)
	check(them != null and them.visible and home.same_instance(1, cp), "both in the valley: the host sees the visitor")
	check(await until(func(): return peer_ready_seen, 30.0), "the visitor saw the host in the valley")
	# go home
	home.go_home()
	check(await until(func(): return home.current_pid() >= 0 and not home.is_travelling(), 10.0), "host went through the Home Gate")
	var pid: int = home.current_pid()
	check(home.plot_owner(pid) == "Hosty" and farm.my_plot_id() == pid, "host's plot is %d" % pid)
	await wait(0.5)
	check(them != null and not them.visible, "host no longer sees the visitor (other instance)")
	check(not Layout.in_home_space(them.global_position.x, them.global_position.z), "host still knows the visitor's real position (valley)")
	Inventory.add("garden_bed", 1)
	farm.place_building(pid, "garden_bed", Layout.tile_center(pid, 3, 12), 0, true)
	await wait(0.4)
	for x in [2, 3, 4]:
		farm.till(pid, x, 12)
	await wait(0.4)
	check(bool(farm.get_tile(pid, 3, 12).get("tilled", false)), "host tilled a bed on its plot")
	# the visitor first goes to its own plot (another instance), then visits ours
	check(await until(func(): return home.plot_of("Visitor") >= 0, 40.0), "the visitor got its own plot (%d)" % home.plot_of("Visitor"))
	check(home.plot_of("Visitor") != pid, "two characters, two plots")
	check(await until(func(): return home.pid_of_peer(cp) == pid, 40.0), "the visitor arrived on the host's plot")
	check(await until(func(): return them.visible and them.global_position.distance_to(Layout.plot_center(pid)) < 60.0, 6.0),
		"host sees the visitor on the plot at %s" % them.global_position)
	check(home.loaded_pids().size() == 1, "the visitor's empty plot is unloaded on the host (loaded: %s)" % [home.loaded_pids()])
	# permissions: default Helper → may farm, may not place
	check(await until(func(): return farm.get_tile(pid, 3, 12).get("crop", "") == "carrot", 20.0), "visitor (Helper) planted on the host's plot")
	await wait(1.5)
	var foreign := 0
	for uid in farm.plot_data(pid).buildings:
		if String(farm.plot_data(pid).buildings[uid].get("owner", "")) == "Visitor": foreign += 1
	check(foreign == 0, "host refused the visitor's building (no 'place' permission)")
	# close the plot and send the visitor home
	home.set_visit_policy("nobody")
	farm.push_visitor(pid, "Visitor")
	check(await until(func(): return home.pid_of_peer(cp) == -1, 10.0), "owner sent the visitor back to the valley")
	await wait(0.5)
	check(not them.visible, "host no longer sees the visitor")
	check(await until(func(): return done_msg != "", 40.0), "visitor finished (%s)" % done_msg)
	check(home.pid_of_peer(cp) == -1, "the refused second visit left the visitor in the valley")

# ------------------------------------------------------------------ client
func _client() -> void:
	await wait(2.0)
	var host_p := player_of(1)
	check(host_p != null and host_p.visible, "both in the valley: the visitor sees the host")
	Net.send_chat("homecoop-ready")
	check(farm.plot_count() == 0 or home.plot_of("Visitor") == -1, "no plot yet, nothing was claimed")
	check(await until(func(): return home.pid_of_peer(1) >= 0, 30.0), "the host went home (visitor was told)")
	var hpid: int = home.pid_of_peer(1)
	await wait(1.0)
	check(not host_p.visible, "visitor cannot see the host any more")
	check(host_p.net_pos.y < PARK_Y, "no positions arrive from the other instance (net_pos %s)" % host_p.net_pos)
	check(not home.is_loaded(hpid), "the host's plot is not loaded for a player in the valley")
	# own plot
	home.go_home()
	check(await until(func(): return home.current_pid() >= 0 and not home.is_travelling(), 10.0), "visitor went through the Home Gate")
	var mine: int = home.current_pid()
	check(mine != hpid and home.plot_owner(mine) == "Visitor" and farm.my_plot_id() == mine, "visitor is on its OWN plot %d" % mine)
	await wait(1.5)
	check(not host_p.visible and host_p.net_pos.y < PARK_Y, "still cannot see the host: different instances")
	check(home.loaded_pids() == [mine], "only my instance is loaded (%s)" % [home.loaded_pids()])
	var housing := part("Housing")
	if housing: check(not housing.house_data(mine).is_empty(), "visitor's starter house exists")
	# visit the host
	check(home.can_visit("Hosty"), "visiting board: Hosty can be visited")
	home.visit("Hosty")
	check(await until(func(): return home.current_pid() == hpid and not home.is_travelling(), 10.0), "arrived on the host's plot")
	check(await until(func(): return host_p.visible and host_p.global_position.distance_to(Layout.plot_center(hpid)) < 60.0, 6.0),
		"visitor sees the host on the plot at %s" % host_p.global_position)
	check(home.loaded_pids() == [hpid], "now only the host's instance is loaded (%s)" % [home.loaded_pids()])
	check(bool(farm.get_tile(hpid, 3, 12).get("tilled", false)), "the host's soil is there")
	# permissions on the visited plot
	Inventory.add("crate", 1)
	farm.place_building(hpid, "crate", Layout.tile_center(hpid, 12, 12), 0, true)
	farm.plant(hpid, 3, 12, "carrot")
	check(await until(func(): return farm.get_tile(hpid, 3, 12).get("crop", "") == "carrot", 8.0), "Helper may plant on the host's plot")
	await wait(1.0)
	var mine_there := 0
	for uid in farm.plot_data(hpid).buildings:
		if String(farm.plot_data(hpid).buildings[uid].get("owner", "")) == "Visitor": mine_there += 1
	check(mine_there == 0 and Inventory.count("crate") == 1, "placing was refused by the host, the crate is still in my bag")
	# the owner closes the plot and sends us back
	check(await until(func(): return home.current_pid() == -1 and not home.is_travelling(), 30.0), "sent back to the valley by the owner")
	var me := Net.local_player()
	check(not Layout.in_home_space(me.global_position.x, me.global_position.z), "standing in the valley again %s" % me.global_position)
	await wait(1.0)
	check(not host_p.visible, "cannot see the host again")
	check(not home.can_visit("Hosty"), "visiting is now refused (%s)" % home.visit_block_reason("Hosty"))
	home.visit("Hosty")
	await wait(1.5)
	check(home.current_pid() == -1 and not home.is_travelling(), "still in the valley after the refused visit")
	Net.send_chat("homecoop-done fails=%d" % fails)
	await wait(2.0)
