extends RefCounted
## Headless-ish logic checks for the Farm module (run through the smoke harness):
##   tools/godot.sh --shot /tmp/farm_logic.png 3 --script=res://tests/farm_logic.gd
## Prints "[farm_test] PASS ..." / "[farm_test] FAIL ..." lines and a summary.

static var fails := 0
static var passes := 0

static func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("[farm_test] PASS ", what)
	else:
		fails += 1
		print("[farm_test] FAIL ", what)

## Other teams' parts may be broken while they work: make sure a Farm exists anyway.
static func ensure_farm(tree: SceneTree) -> FarmManager:
	var wr := tree.root.get_node_or_null("Main/WorldRoot")
	var f := wr.get_node_or_null("Farm") if wr else null
	if f == null and wr:
		f = load("res://src/farm/farm_manager.gd").new()
		f.name = "Farm"
		wr.add_child(f)
	return f

static func run(tree: SceneTree) -> void:
	var farm: FarmManager = ensure_farm(tree)
	for it in [{"id": "hoe", "name": "Hoe", "category": "tool", "tool": "hoe"},
			{"id": "watering_can", "name": "Watering Can", "category": "tool", "tool": "watering_can"},
			{"id": "hammer", "name": "Hammer", "category": "tool", "tool": "hammer"},
			{"id": "log", "name": "Log"}, {"id": "plank", "name": "Plank"}, {"id": "stone", "name": "Stone"},
			{"id": "fiber", "name": "Fiber"}, {"id": "copper_bar", "name": "Copper Bar"}]:
		if not ItemDB.has(it.id): ItemDB.register(it)
	var me := farm.my_name()
	# ---- catalogue
	var ids := []
	for e in BuildCatalogue.all(): ids.append(e.id)
	for want in ["house_cottage", "house_farmhouse", "windmill", "well", "fence", "fence_gate", "chest", "workbench",
			"cooking_station", "scarecrow", "lamp_post", "bed", "chair", "table", "couch", "rug", "shelf", "lamp",
			"potted_plant", "barrel", "crate", "flag", "tent", "wheelbarrow"]:
		check(want in ids, "catalogue has " + want)
	for e in BuildCatalogue.all():
		check(e.footprint is Vector2i and e.cost is Dictionary and e.level is int, "catalogue fields " + e.id)
	# ---- claiming
	check(farm.my_plot_id() == -1, "no plot at start")
	farm.claim_plot(1)
	await tree.process_frame
	check(farm.my_plot_id() == 1, "claimed plot 1")
	check(GameState.world.plots["1"].owner == me, "owner stored in world")
	farm.claim_plot(2)
	await tree.process_frame
	check(farm.my_plot_id() == 1 and farm.plot_owner(2) == "", "can't claim a second plot")
	# someone else's plot permissions
	GameState.world.plots["0"].owner = "Friend"
	check(farm.check_tile("till", 0, Vector2i(1, 1), me) != "", "can't till a friend's plot")
	GameState.world.plots["0"].tiles["1,1"] = {"crop": "carrot", "days": 0, "watered": false}
	check(farm.check_tile("water", 0, Vector2i(1, 1), me) == "", "friends may water by default")
	GameState.world.plots["0"].help = false
	check(farm.check_tile("water", 0, Vector2i(1, 1), me) != "", "help flag off blocks watering")
	GameState.world.plots["0"] = {"owner": "", "help": true, "tiles": {}, "buildings": {}}
	# ---- farming
	Inventory.add("seed_carrot", 5)
	var seeds0 := Inventory.count("seed_carrot")
	Inventory.add("seed_tomato", 5)
	farm.till(1, 2, 2)
	farm.till(1, 3, 2)
	await tree.process_frame
	check(not farm.get_tile(1, 2, 2).is_empty(), "tilled tile")
	check(farm.check_tile("till", 1, Vector2i(2, 2), me) != "", "can't till twice")
	check(farm.check_tile("plant", 1, Vector2i(5, 5), me, "carrot") != "", "can't plant on untilled")
	farm.plant(1, 2, 2, "carrot")
	farm.plant(1, 3, 2, "tomato")
	await tree.process_frame
	check(farm.get_tile(1, 2, 2).crop == "carrot", "planted carrot")
	check(Inventory.count("seed_carrot") == seeds0 - 1, "seed consumed")
	# day without water: no growth
	GameState.set_time(GameState.day() + 1, 360)
	await tree.process_frame
	check(int(farm.get_tile(1, 2, 2).days) == 0, "no growth without water")
	for d in 2:
		farm.water(1, 2, 2)
		farm.water(1, 3, 2)
		await tree.process_frame
		check(farm.get_tile(1, 2, 2).watered == true, "watered day %d" % d)
		GameState.set_time(GameState.day() + 1, 360)
		await tree.process_frame
		check(farm.get_tile(1, 2, 2).watered == false, "watered resets each morning")
	check(CropData.is_ripe("carrot", int(farm.get_tile(1, 2, 2).days)), "carrot ripe after 2 watered days")
	var ct: CropTile = farm.plot_nodes[1].tiles["2,2"]
	check(ct.is_in_group("interactable") and ct.get_interact_text(null).begins_with("Harvest"), "ripe crop is interactable")
	var before := Inventory.count("carrot")
	farm.harvest(1, 2, 2)
	await tree.process_frame
	check(Inventory.count("carrot") > before, "harvest gives carrots")
	check(farm.get_tile(1, 2, 2).crop == "", "carrot removed after harvest")
	check(Skills.xp.farming > 0, "farming xp gained")
	# tomato regrows
	for d in 2:
		farm.water(1, 3, 2)
		await tree.process_frame
		GameState.set_time(GameState.day() + 1, 360)
		await tree.process_frame
	check(CropData.is_ripe("tomato", int(farm.get_tile(1, 3, 2).days)), "tomato ripe after 4 days")
	farm.harvest(1, 3, 2)
	await tree.process_frame
	check(farm.get_tile(1, 3, 2).crop == "tomato" and int(farm.get_tile(1, 3, 2).days) == 2, "tomato regrows")
	# ---- building
	for k in ["log", "plank", "stone", "fiber", "copper_bar"]: Inventory.add(k, 99)
	var c: Vector3 = Layout.PLOTS[1]
	var hp := c + Vector3(-8, 0, 8)
	check(farm.check_place(1, "house_cottage", hp, 0, me) == "", "cottage placement valid")
	check(farm.check_place(1, "house_cottage", c + Vector3(-16, 0, 0), 0, me) != "", "outside plot invalid")
	check(farm.check_place(1, "chest", Layout.tile_center(1, 2, 2), 0, me) != "", "can't build on tilled soil")
	check(farm.check_place(0, "chest", Layout.PLOTS[0], 0, me) != "", "can't build on another plot")
	var planks := Inventory.count("plank")
	farm.place_building(1, "house_cottage", hp, 0, false)
	await tree.process_frame
	check(Inventory.count("plank") == planks - 40, "materials consumed")
	check(farm.plot_data(1).buildings.size() == 1, "cottage placed")
	check(farm.check_place(1, "chest", hp, 0, me) != "", "overlap invalid")
	check(farm.check_place(1, "rug", c + Vector3(6, 0, 6), 0, me) == "", "rug valid")
	farm.place_building(1, "rug", c + Vector3(6, 0, 6), 0, false)
	await tree.process_frame
	check(farm.check_place(1, "table", c + Vector3(6, 0, 6), 0, me) == "", "table may stand on a rug")
	# chest storage
	farm.place_building(1, "chest", c + Vector3(10, 0, -10), 0, false)
	await tree.process_frame
	var chest_uid := ""
	for u in farm.plot_data(1).buildings:
		if farm.plot_data(1).buildings[u].id == "chest": chest_uid = u
	check(chest_uid != "", "chest placed")
	var slot := -1
	for i in Inventory.SIZE:
		if Inventory.slots[i].get("id", "") == "stone": slot = i
	var stones := Inventory.count("stone")
	farm.chest_put(chest_uid, slot, 10)
	await tree.process_frame
	check(Inventory.count("stone") == stones - 10, "chest_put removes from bag")
	check(farm.get_chest(chest_uid)[0].get("qty", 0) == 10, "chest holds 10 stone")
	farm.remove_building(1, chest_uid)
	await tree.process_frame
	check(farm.plot_data(1).buildings.has(chest_uid), "non-empty chest can't be picked up")
	farm.chest_take(chest_uid, 0, 4)
	await tree.process_frame
	check(farm.get_chest(chest_uid)[0].get("qty", 0) == 6 and Inventory.count("stone") == stones - 6, "chest_take")
	farm.chest_take(chest_uid, 0, -1)
	await tree.process_frame
	farm.remove_building(1, chest_uid)
	await tree.process_frame
	check(not farm.plot_data(1).buildings.has(chest_uid) and Inventory.count("chest") == 1, "chest picked up into bag")
	# fences + gate
	var fence_n := Inventory.count("plank")
	farm.place_building(1, "fence", c + Vector3(-14, 0, 6), 0, false)
	await tree.process_frame
	check(Inventory.count("plank") == fence_n - 2, "fence placed")
	# ---- save/load round trip (JSON makes ints floats)
	GameState.save_world()
	var saved := JSON.stringify(GameState.world)
	GameState.load_world("SmokeTest")
	for p in farm.plot_nodes: p.rebuild()
	check(farm.my_plot_id() == 1, "plot owner survives save/load")
	check(farm.plot_nodes[1].tiles.has("3,2") and farm.plot_nodes[1].buildings.size() >= 3, "tiles + buildings rebuilt after load")
	check(farm.check_tile("water", 1, Vector2i(3, 2), me) == "", "tile logic works on JSON-loaded data")
	farm.water(1, 3, 2)
	await tree.process_frame
	GameState.set_time(GameState.day() + 1, 360)
	await tree.process_frame
	check(int(farm.get_tile(1, 3, 2).days) == 3, "growth continues after load")
	check(saved.length() > 100, "world serialises")
	# ---- sleep
	GameState.set_time(GameState.day(), 22 * 60)
	var d0 := GameState.day()
	farm._rq_sleep()
	await tree.create_timer(2.0).timeout
	check(GameState.day() == d0 + 1 and GameState.minute() >= 360 and GameState.minute() < 380, "host sleep skips to 6:00 next day")
	print("[farm_test] SUMMARY passes=%d fails=%d" % [passes, fails])
