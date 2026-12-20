extends RefCounted
## Visual test: claims a plot, farms a field over several days, builds a little homestead and
## snaps screenshots from a few angles.
##   tools/godot.sh --shot /tmp/farm_end.png 5 --script=res://tests/farm_steps.gd
## Extra shots: /tmp/farm_overview.png, /tmp/farm_field.png, /tmp/farm_house.png, /tmp/farm_ghost.png, /tmp/farm_sign.png

static func run(tree: SceneTree) -> void:
	var farm: FarmManager = load("res://tests/farm_logic.gd").ensure_farm(tree)
	var smoke = tree.root.get_node("SmokeTest")
	for it in [{"id": "hoe", "name": "Hoe", "category": "tool", "tool": "hoe"},
			{"id": "watering_can", "name": "Watering Can", "category": "tool", "tool": "watering_can"},
			{"id": "log", "name": "Log"}, {"id": "plank", "name": "Plank"}, {"id": "stone", "name": "Stone"},
			{"id": "fiber", "name": "Fiber"}, {"id": "copper_bar", "name": "Copper Bar"}, {"id": "iron_bar", "name": "Iron Bar"},
			{"id": "crystal", "name": "Crystal"}]:
		if not ItemDB.has(it.id): ItemDB.register(it)
	for k in ["log", "plank", "stone", "fiber", "copper_bar", "iron_bar", "crystal"]:
		Inventory.add(k, 400)
	Skills.add_xp("building", 200000)
	Skills.add_xp("farming", 200000)
	Inventory.add("garden_bed", 6)
	Inventory.add("quality_bed", 3)
	Inventory.add("garden_plot", 6)
	var crops := ["carrot", "potato", "onion", "wheat", "tomato", "strawberry", "corn", "pumpkin"]
	for c in crops: Inventory.add("seed_" + c, 40)
	GameState.set_time(GameState.day(), 10 * 60)

	var pid := 0
	var cam := Camera3D.new()
	cam.fov = 50
	tree.root.add_child(cam)
	cam.make_current()
	var c: Vector3 = Layout.plot_center(pid)
	var r := Layout.plot_rect(pid)

	# unclaimed sign shot
	var sign_pos: Vector3 = farm.plot_nodes[pid].sign_node.global_position
	var out := (sign_pos - c) * Vector3(1, 0, 1)
	cam.look_at_from_position(sign_pos + out.normalized() * 5.0 + Vector3(-1.5, 2.2, 0), sign_pos + Vector3(0, 1.2, 0))
	await tree.create_timer(0.5).timeout
	await smoke.snap("/tmp/farm_sign_unclaimed.png")

	farm.claim_plot(pid)
	await tree.process_frame

	# soil: 4 garden beds (rows 2..7) + 2 quality beds (rows 8..10), single garden plots on row 12
	for bc in [Vector2i(10, 3), Vector2i(13, 3), Vector2i(10, 6), Vector2i(13, 6)]:
		farm.place_building(pid, "garden_bed", Layout.tile_center(pid, bc.x, bc.y), 0, true)
	for bc in [Vector2i(10, 9), Vector2i(13, 9)]:
		farm.place_building(pid, "quality_bed", Layout.tile_center(pid, bc.x, bc.y), 0, true)
	for x in 4:
		farm.place_building(pid, "garden_plot", Layout.tile_center(pid, 9 + x, 12), 0, true)
	await tree.process_frame
	# field: 8 rows (one per crop) x 6 tiles, planted on staggered days so we see every stage
	for row in 8:
		for col in 6:
			farm.till(pid, 9 + col % 6, 2 + row)
	await tree.process_frame
	# column col gets round(col * N / 5) days of growth: col 0 = just planted ... col 5 = ripe
	var plant_day := func(crop: String, col: int) -> int:
		return 6 - int(round(col * CropData.get_crop(crop).days / 5.0))
	for day in 7:
		for row in 8:
			for col in 6:
				if plant_day.call(crops[row], col) == day:
					farm.plant(pid, 9 + col, 2 + row, crops[row])
		await tree.process_frame
		if day == 6: break
		for row in 8:
			for col in 6:
				farm.water(pid, 9 + col, 2 + row)
		await tree.process_frame
		GameState.set_time(GameState.day() + 1, 9 * 60)
		await tree.process_frame
	# water half today so both soil looks show
	for row in 8:
		for col in 3:
			farm.water(pid, 9 + col, 2 + row)
	# two of the single plots tilled, two left raw
	for col in 2:
		farm.till(pid, 9 + col, 12)
	await tree.process_frame

	# homestead
	var P := func(dx: float, dz: float) -> Vector3: return c + Vector3(dx, 0, dz)
	farm.place_building(pid, "well", P.call(-8.0, -12.0), 0, false)
	farm.place_building(pid, "windmill", P.call(-10.0, 10.0), 90, false)
	farm.place_building(pid, "chest", P.call(-4.0, -5.5), 0, true)
	farm.place_building(pid, "workbench", P.call(-1.5, -5.5), 0, false)
	farm.place_building(pid, "cooking_station", P.call(-12.0, -2.0), 90, false)
	farm.place_building(pid, "scarecrow", P.call(8.0, -6.5), 0, false)
	farm.place_building(pid, "lamp_post", P.call(-5.5, -3.0), 0, false)
	farm.place_building(pid, "rug", P.call(-3.0, 2.0), 0, false)
	farm.place_building(pid, "table", P.call(-3.0, 2.0), 0, false)
	farm.place_building(pid, "chair", P.call(-4.5, 2.0), 90, false)
	farm.place_building(pid, "chair", P.call(-1.5, 2.0), 270, false)
	farm.place_building(pid, "potted_plant", P.call(-3.0, 2.0), 0, false)
	farm.place_building(pid, "barrel", P.call(-6.5, -5.5), 0, false)
	farm.place_building(pid, "crate", P.call(-6.5, -4.0), 0, false)
	farm.place_building(pid, "wheelbarrow", P.call(1.5, 7.0), 30, false)
	farm.place_building(pid, "flag", P.call(-14.0, -14.0), 0, false)
	await tree.process_frame
	# fence around the field (rows z: tile 2..11 -> world), along the north edge and both sides
	var fx0 := r.position.x + 9 * 2.0 - 0.6
	var fx1 := r.position.x + 15 * 2.0 + 0.6
	var fz0 := r.position.y + 2 * 2.0 - 0.6
	var x := fx0 + 0.99
	while x < fx1:
		farm.place_building(pid, "fence" if absf(x - (fx0 + fx1) * 0.5) > 1.2 else "fence_gate", Vector3(x, 0, fz0), 0, false)
		x += 1.98
	var z := fz0 + 0.99
	while z < r.position.y + 13.5 * 2.0:
		farm.place_building(pid, "fence", Vector3(fx0, 0, z), 90, false)
		farm.place_building(pid, "fence", Vector3(fx1, 0, z), 90, false)
		z += 1.98
	await tree.create_timer(1.0).timeout

	# overview from the village side, high
	cam.look_at_from_position(c + Vector3(26, 22, 20), c + Vector3(0, 0, 0))
	await tree.create_timer(0.6).timeout
	await smoke.snap("/tmp/farm_overview.png")
	# field close-up
	var field_c := Layout.tile_center(pid, 12, 6)
	cam.look_at_from_position(field_c + Vector3(9, 6.5, 9), field_c + Vector3(0, 0, 0))
	await tree.create_timer(0.3).timeout
	await smoke.snap("/tmp/farm_field.png")
	# house + props
	cam.look_at_from_position(c + Vector3(4, 6, 8), c + Vector3(-6, 1.5, -6))
	await tree.create_timer(0.3).timeout
	await smoke.snap("/tmp/farm_house.png")
	# sign of an owned plot
	cam.look_at_from_position(sign_pos + out.normalized() * 5.0 + Vector3(-1.5, 2.2, 0), sign_pos + Vector3(0, 1.2, 0))
	await tree.create_timer(0.3).timeout
	await smoke.snap("/tmp/farm_sign.png")

	# build mode ghost (valid + invalid) + tile cursor
	farm.enter_build_mode("house_farmhouse")
	farm.build_mode.cursor_override = c + Vector3(10.5, 0, 12)
	farm.build_mode.rot = 90
	await tree.create_timer(0.4).timeout
	cam.look_at_from_position(c + Vector3(26, 14, 24), c + Vector3(6, 0, 6))
	await tree.create_timer(0.3).timeout
	await smoke.snap("/tmp/farm_ghost.png")
	farm.build_mode.cursor_override = c + Vector3(-6, 0, -6)
	await tree.create_timer(0.4).timeout
	await smoke.snap("/tmp/farm_ghost_bad.png")
	farm.exit_build_mode()
	# night: lamps
	GameState.set_time(GameState.day(), 21 * 60)
	for p in farm.plot_nodes: p.update_lights()
	cam.look_at_from_position(c + Vector3(4, 6, 8), c + Vector3(-6, 1.5, -6))
	await tree.create_timer(0.5).timeout
