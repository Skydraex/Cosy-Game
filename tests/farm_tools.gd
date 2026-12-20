extends RefCounted
## Exercises the player-facing tool path (use_item → animation → host request) with a stand-in
## player when the real one is missing, and snaps mid-action shots.
##   tools/godot.sh --shot /tmp/farm_tools_end.png 4 --script=res://tests/farm_tools.gd

static func run(tree: SceneTree) -> void:
	var farm: FarmManager = load("res://tests/farm_logic.gd").ensure_farm(tree)
	var smoke = tree.root.get_node("SmokeTest")
	for it in [{"id": "hoe", "name": "Hoe", "category": "tool", "tool": "hoe"},
			{"id": "watering_can", "name": "Watering Can", "category": "tool", "tool": "watering_can"}]:
		if not ItemDB.has(it.id): ItemDB.register(it)
	var me: Node3D = farm.local_player()
	var mock := false
	if me == null:
		mock = true
		me = load("res://tests/farm_mock_player.gd").new()
		tree.root.get_node("Main/WorldRoot").add_child(me)
	GameState.set_time(GameState.day(), 11 * 60)
	var pid := 3
	farm.claim_plot(pid)
	await tree.process_frame
	# stand facing a tile row
	var start := Layout.tile_center(pid, 4, 8) + Vector3(0, 0, 1.6)
	me.global_position = start
	me.face_towards(start + Vector3(0, 0, -5))
	var cam := Camera3D.new()
	cam.fov = 45
	tree.root.add_child(cam)
	cam.make_current()
	cam.look_at_from_position(start + Vector3(4.5, 3.2, 3.5), start + Vector3(0, 0.8, -1.4))
	# hoe via the same signal the Player uses on left click
	Inventory.add("hoe", 1)
	Inventory.add("watering_can", 1)
	Inventory.add("seed_pumpkin", 5)
	var sel := func(id: String):
		for i in Inventory.HOTBAR:
			if Inventory.slots[i].get("id", "") == id:
				Inventory.select(i)
				return
		Inventory.slots[0] = {"id": id, "qty": 1}
		Inventory.select(0)
	sel.call("hoe")
	await tree.create_timer(0.3).timeout
	await smoke.snap("/tmp/farm_tools_cursor.png")
	Events.use_item.emit("hoe", me)
	await tree.create_timer(0.62).timeout
	await smoke.snap("/tmp/farm_tools_till.png")
	await tree.create_timer(1.2).timeout
	print("[farm_tools] tilled: ", not farm.get_tile(pid, 4, 8).is_empty())
	sel.call("seed_pumpkin")
	Events.use_item.emit("seed_pumpkin", me)
	await tree.create_timer(0.5).timeout
	await smoke.snap("/tmp/farm_tools_plant.png")
	await tree.create_timer(1.5).timeout
	print("[farm_tools] planted: ", farm.get_tile(pid, 4, 8).get("crop", ""))
	sel.call("watering_can")
	Events.use_item.emit("watering_can", me)
	await tree.create_timer(0.55).timeout
	await smoke.snap("/tmp/farm_tools_water.png")
	await tree.create_timer(1.5).timeout
	print("[farm_tools] watered: ", farm.get_tile(pid, 4, 8).get("watered", false))
	# hold-to-work: simulate by calling the repeat path while walking along the row
	sel.call("hoe")
	for i in 3:
		me.global_position += Vector3(2, 0, 0)
		await farm.use_tool_with(me, "hoe", true)
	print("[farm_tools] row tilled: ", farm.plot_data(pid).tiles.size())
	cam.look_at_from_position(me.global_position + Vector3(2, 4, 5), me.global_position + Vector3(-3, 0, -1.5))
	await tree.create_timer(0.3).timeout
