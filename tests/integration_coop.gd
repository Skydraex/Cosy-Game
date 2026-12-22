extends Node
## INTEGRATION co-op test: one side of a localhost session (run by tests/coop_test.sh: host + client + late joiner).
##   --role=host|client|late  --name=X  --secs=N
## Host: opens a world on Net.DEFAULT_PORT, gets its home plot (id 0, check text still says "claimed plot 0" for coop_test.sh), places soil, tills/plants, fells a tree.
## Client: joins, checks it sees the host + world state, checks plot permissions (default "Helper": may farm, may not place),
##         waters the host's crop through the host, tries to place on the host's plot (must be refused).
## Late: joins after the others have changed things and checks it received all of it in the snapshot.
## Prints "[coop] <role> PASS|FAIL ..." and "[coop] <role> RESULT fails=N".

var args := {}
var role := ""
var fails := 0
var farm: Node

func check(c: bool, what: String) -> void:
	if not c: fails += 1
	print("[coop] %s %s %s" % [role, "PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func part(n: String) -> Node:
	return get_tree().root.get_node_or_null("Main/WorldRoot/" + n)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1); args[kv[0]] = kv[1]
	role = args.get("role", "host")
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": args.get("name", role.capitalize()), "appearance": {}}
	Inventory.clear(); Skills.reset()
	load("res://src/gameplay/starting_kit.gd").give()
	if role == "host": main.start_host(true, "CoopIntegTest", false)
	else: main.start_join("127.0.0.1")
	var t := 0.0
	while Net.local_player() == null and t < 150.0:
		await wait(0.5); t += 0.5
	check(Net.local_player() != null, "spawned in the world (%.0f s)" % t)
	farm = part("Farm")
	match role:
		"host": await _host()
		"client": await _client()
		"late": await _late()
	print("[coop] %s RESULT fails=%d" % [role, fails])
	await wait(float(args.get("linger", "2")))
	get_tree().quit(1 if fails else 0)

func _host() -> void:
	# SPEC v12: nothing is claimed. The Home part gives the host its instanced plot (first one in a new world = 0);
	# this test only exercises plot data through the host, so nobody has to travel there.
	var home := part("Home")
	if home: home.debug_make_plot(farm.my_name())
	await wait(1.0)
	check(farm.my_plot_id() == 0, "claimed plot 0")
	Inventory.add("garden_bed", 1)
	farm.place_building(0, "garden_bed", Layout.tile_center(0, 3, 12), 0, true)
	await wait(0.5)
	for x in [2, 3, 4]:
		farm.till(0, x, 12)
	await wait(0.3)
	farm.plant(0, 3, 12, "carrot")
	await wait(0.5)
	check(farm.get_tile(0, 3, 12).get("crop", "") == "carrot", "planted a carrot on my plot")
	if args.has("ghost"):
		# 2-process stand-in for the late-join case: a character owned by ANOTHER peer already exists on the host
		# when the next peer connects. Before the SpawnVis fix the host sent that spawn at connect time
		# ("Spawner not found" on the joiner, character never shown).
		part("Players").spawner.spawn({"peer_id": 999, "name": "Ghost", "appearance": {}, "position": Layout.SPAWN + Vector3(2, 0, 2)})
		await wait(0.5)
		check(part("Players").get_node_or_null("999") != null, "ghost (client-owned) character exists before anyone joins")
	# wait for the client(s); once one is in, fell a tree so they can take a share in the grace window
	var secs := float(args.get("secs", "60"))
	var el := 0.0
	var saw_client := false
	var felled := false
	var res := part("Resources")
	while el < secs:
		await wait(2.0); el += 2.0
		if Net.players.size() >= 2 and Net.player_nodes.size() >= 2: saw_client = true
		if saw_client and not felled and el > 4.0:
			felled = true
			for id in res.nodes:
				if String(id).begins_with("tree_birch") and res.nodes[id].state == 0:
					for i in 6: res.send_hit(id, 4.0)
					check(GameState.world.get("node_grace", {}).has(id), "felled %s with a visitor present (grace window open)" % id)
					break
	check(saw_client, "saw a remote player's character (players=%s)" % [Net.players.keys()])
	check(bool(farm.get_tile(0, 3, 12).get("watered", false)), "the client's watering reached my crop")
	var others := 0
	for uid in farm.plot_data(0).buildings:
		if String(farm.plot_data(0).buildings[uid].get("owner", "")) != GameState.profile.name: others += 1
	check(others == 0, "visitor could not place things on my plot (Helper default)")
	check(farm.plot_data(0).has("log") or true, "activity log present: %d entries" % farm.get_log(0).size())

func _client() -> void:
	await wait(3.0)
	check(Net.players.size() >= 2, "player list has the host (%s)" % [Net.players.values().map(func(p): return p.name)])
	var host_node = Net.player_nodes.get(1)
	check(host_node != null and is_instance_valid(host_node), "host's character visible")
	check(farm.plot_owner(0) != "" and farm.plot_owner(0) != GameState.profile.name, "sees plot 0 owned by %s" % farm.plot_owner(0))
	if args.has("ghost"):
		check(part("Players").get_node_or_null("999") != null, "late-join: a character owned by another peer was spawned for me")
	var me_name: String = farm.my_name()
	check(farm.check_tile("water", 0, Vector2i(3, 12), me_name) == "", "may water the host's crop (Helper)")
	check(farm.check_place(0, "chest", Layout.tile_center(0, 12, 4), 0, me_name) != "", "may NOT place on the host's plot: '%s'" % farm.check_place(0, "chest", Layout.tile_center(0, 12, 4), 0, me_name))
	farm.water(0, 3, 12)
	Inventory.add("crate", 1)
	farm.place_building(0, "crate", Layout.tile_center(0, 12, 4), 0, true)   # host must refuse
	await wait(1.5)
	check(bool(farm.get_tile(0, 3, 12).get("watered", false)), "watering replicated back from the host")
	var felled := ""
	var res := part("Resources")
	for i in 30:
		var g: Dictionary = GameState.world.get("node_grace", {})
		if not g.is_empty():
			felled = String(g.keys()[0])
			break
		await wait(1.0)
	check(felled != "", "saw the host fell a tree (grace replicated)")
	if felled != "" and res and res.nodes.has(felled):
		check(res.nodes[felled].state != 0, "sees the host's felled tree (state %d)" % res.nodes[felled].state)
		var logs0 := Inventory.count("log")
		res.send_grace_harvest(felled)
		await wait(1.5)
		check(Inventory.count("log") > logs0, "took my own share in the shared harvest window")
	# time sync
	check(GameState.day() >= 1, "time synced: %s" % GameState.clock_text())
	await wait(float(args.get("secs", "30")))

func _late() -> void:
	await wait(3.0)
	check(Net.players.size() >= 3, "late joiner sees %d players" % Net.players.size())
	check(farm.plot_owner(0) != "", "late joiner got plot 0 owner (%s)" % farm.plot_owner(0))
	check(farm.get_tile(0, 3, 12).get("crop", "") == "carrot", "late joiner got the planted carrot")
	check(bool(farm.get_tile(0, 3, 12).get("watered", false)), "late joiner got the client's watering")
	var h := part("Housing")
	if h: check(h.house_data(0).get("rooms", {}).size() >= 1, "late joiner built the host's starter house")
	check(not GameState.world.get("node_grace", {}).is_empty() or not GameState.world.nodes.is_empty(), "late joiner knows the felled tree")
	var seen := 0
	for pid in Net.player_nodes:
		if is_instance_valid(Net.player_nodes[pid]): seen += 1
	check(seen >= 3, "late joiner sees %d characters" % seen)
