extends RefCounted
## QA blocker 2 regression: tilling through the REAL tool path (hotbar hoe → left click → Events.use_item →
## Farm.use_tool_with → Player.play_tool_swing → tool_impact → host till), with the real Player.
##   tools/godot.sh --headless res://tests/farm_iso.tscn -- --players=1 --script=res://tests/farm_toolpath_test.gd

static func run(tree: SceneTree) -> void:
	ProjectSettings.set_setting("hearthvale/playtest", false)
	var farm: FarmManager = load("res://tests/farm_logic.gd").ensure_farm(tree)
	var fails := 0
	var me: Node3D = farm.local_player()
	print("[toolpath] real player: ", me != null and me.has_method("play_tool_swing"))
	if me == null:
		me = load("res://tests/farm_mock_player.gd").new()
		tree.root.get_node("Main/WorldRoot").add_child(me)
	var pid := 1
	farm.claim_plot(pid)
	Inventory.add("garden_bed", 1)
	Inventory.add("hoe", 1)
	await tree.process_frame
	farm.place_building(pid, "garden_bed", Layout.tile_center(pid, 11, 11), 0, true)
	await tree.process_frame
	for i in Inventory.HOTBAR:
		if Inventory.slots[i].get("id", "") == "hoe": Inventory.select(i)
	var cases := [Vector2i(11, 11), Vector2i(12, 11), Vector2i(10, 11)]
	for t in cases:
		var c := Layout.tile_center(pid, t.x, t.y)
		me.global_position = c + Vector3(0, 0.05, 1.6)
		me.face_towards(c)
		for f in 20: await tree.physics_frame
		var tt := farm.target_tile(me)
		print("[toolpath] aim ", tt.get("tile"), " want ", t)
		Events.use_item.emit(Inventory.selected_id(), me)     # exactly what the Player does on left click
		var waited := 0.0
		while waited < 5.0 and not bool(farm.get_tile(pid, t.x, t.y).get("tilled", false)):
			await tree.process_frame
			waited += tree.root.get_process_delta_time()
		var ok := bool(farm.get_tile(pid, t.x, t.y).get("tilled", false))
		print("[toolpath] %s tile %s tilled after %.2fs" % ["PASS" if ok else "FAIL", t, waited])
		if not ok: fails += 1
		while farm._working and waited < 8.0:
			await tree.process_frame
			waited += tree.root.get_process_delta_time()
	# watchdog: a stuck action can't block farming forever
	farm._working = true
	farm._working_since = Time.get_ticks_msec() - 6000
	var c2 := Layout.tile_center(pid, 11, 12)
	me.global_position = c2 + Vector3(0, 0.05, 1.6)
	me.face_towards(c2)
	for f in 20: await tree.physics_frame
	await farm.use_tool_with(me, "hoe", false)
	var ok2 := bool(farm.get_tile(pid, 11, 12).get("tilled", false))
	print("[toolpath] %s watchdog releases a stuck action" % ("PASS" if ok2 else "FAIL"))
	if not ok2: fails += 1
	print("[toolpath] SUMMARY fails=%d" % fails)
