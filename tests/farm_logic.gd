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
	ProjectSettings.set_setting("hearthvale/playtest", false)   # real crop timings for these tests
	if "playtest" in GameState: GameState.set("playtest", false)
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
	check(not BuildCatalogue.has("house_cottage"), "houses moved to Housing")
	for want in ["garden_plot", "garden_bed", "quality_bed", "windmill", "well", "fence", "fence_gate", "chest", "workbench",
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
	GameState.world.plots["0"].perms["_default"] = FarmPerms.preset("visitor")
	check(farm.check_tile("water", 0, Vector2i(1, 1), me) != "", "help flag off blocks watering")
	GameState.world.plots["0"] = {"owner": "", "tiles": {}, "buildings": {}}
	# ---- soil beds
	Skills.add_xp("farming", 5000)
	Skills.add_xp("building", 200000)
	check(farm.check_tile("till", 1, Vector2i(3, 3), me) != "", "can't till bare ground")
	Inventory.add("garden_bed", 2)
	Inventory.add("garden_plot", 3)
	Inventory.add("quality_bed", 1)
	farm.place_building(1, "garden_bed", Layout.tile_center(1, 3, 3), 0, true)
	await tree.process_frame
	check(farm.plot_data(1).tiles.size() == 9 and not farm.get_tile(1, 2, 2).is_empty(), "garden bed makes 9 soil tiles")
	check(farm.check_place(1, "garden_plot", Layout.tile_center(1, 4, 4), 0, me) != "", "soil can't overlap soil")
	check(farm.check_place(1, "chest", Layout.tile_center(1, 3, 3), 0, me) != "", "can't build on soil")
	check(farm.check_place(1, "garden_plot", Layout.tile_center(1, 7, 0), 0, me) != "", "house area at north-centre kept free")
	check(farm.check_place(1, "garden_bed", Layout.tile_center(1, 10, 10), 0, me) == "", "second bed spot valid")
	farm.place_building(1, "quality_bed", Layout.tile_center(1, 12, 12), 0, true)
	await tree.process_frame
	check(float(farm.get_tile(1, 12, 12).get("q", 0)) > 0.2, "quality bed tiles carry the bonus")
	# ---- farming
	Inventory.add("seed_carrot", 5)
	var seeds0 := Inventory.count("seed_carrot")
	Inventory.add("seed_tomato", 5)
	farm.till(1, 2, 2)
	farm.till(1, 3, 2)
	await tree.process_frame
	check(farm.get_tile(1, 2, 2).tilled == true, "tilled tile")
	check(farm.check_tile("till", 1, Vector2i(2, 2), me) != "", "can't till twice")
	check(farm.check_tile("plant", 1, Vector2i(4, 4), me, "carrot") != "", "can't plant on untilled")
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
	check(farm.get_tile(1, 2, 2).crop == "" and farm.get_tile(1, 2, 2).tilled == false, "harvest clears crop and needs re-till")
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
	# quality bed: 25% faster (pumpkin 6 days -> ripe after 5 watered days)
	Inventory.add("seed_pumpkin", 2)
	farm.till(1, 12, 12)
	await tree.process_frame
	farm.plant(1, 12, 12, "pumpkin")
	await tree.process_frame
	for d in 5:
		farm.water(1, 12, 12)
		await tree.process_frame
		GameState.set_time(GameState.day() + 1, 360)
		await tree.process_frame
	check(CropData.is_ripe("pumpkin", float(farm.get_tile(1, 12, 12).days)), "quality bed pumpkin ripe in 5 days")
	farm.remove_building(1, farm.get_tile(1, 12, 12).soil)
	await tree.process_frame
	check(not farm.get_tile(1, 12, 12).is_empty(), "bed with crops can't be picked up")
	# rain + blessing
	farm.till(1, 4, 4)
	await tree.process_frame
	farm.water_all_outdoor_soil()
	check(farm.get_tile(1, 4, 4).watered == true, "rain waters tilled soil")
	check(farm.get_tile(1, 4, 3).get("watered", false) == false, "rain skips untilled soil")
	farm.plant(1, 4, 4, "carrot")
	await tree.process_frame
	check(farm.bless_crops(1.0) >= 1 and float(farm.get_tile(1, 4, 4).days) >= 1.0, "bless_crops grows crops")
	# tool patterns
	check(CropData.pattern_offsets("sq5").size() == 25 and CropData.pattern_offsets("row3").size() == 3, "tool patterns")
	# ---- building
	for k in ["log", "plank", "stone", "fiber", "copper_bar"]: Inventory.add(k, 99)
	var c: Vector3 = Layout.PLOTS[1]
	var hp := c + Vector3(-9, 0, 9)
	check(farm.check_place(1, "windmill", hp, 0, me) == "", "windmill placement valid")
	check(farm.check_place(1, "windmill", c + Vector3(-16, 0, 0), 0, me) != "", "outside plot invalid")
	check(farm.check_place(0, "chest", Layout.PLOTS[0], 0, me) != "", "can't build on another plot")
	var planks := Inventory.count("plank")
	var nb: int = farm.plot_data(1).buildings.size()
	farm.place_building(1, "windmill", hp, 0, false)
	await tree.process_frame
	check(Inventory.count("plank") == planks - 60, "materials consumed")
	check(farm.plot_data(1).buildings.size() == nb + 1, "windmill placed")
	check(farm.check_place(1, "chest", hp, 0, me) != "", "overlap invalid")
	check(farm.check_place(1, "rug", c + Vector3(6, 0, -6), 0, me) == "", "rug valid")
	farm.place_building(1, "rug", c + Vector3(6, 0, -6), 0, false)
	await tree.process_frame
	check(farm.check_place(1, "table", c + Vector3(6, 0, -6), 0, me) == "", "table may stand on a rug")
	# chest storage
	Inventory.add("chest", 1)   # chests are crafted-then-placed (item_only)
	farm.place_building(1, "chest", c + Vector3(10, 0, -10), 0, true)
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
	farm.chest_take(chest_uid, 0, 4)
	await tree.process_frame
	check(farm.get_chest(chest_uid)[0].get("qty", 0) == 6 and Inventory.count("stone") == stones - 6, "chest_take")
	farm.remove_building(1, chest_uid)
	await tree.process_frame
	check(not farm.plot_data(1).buildings.has(chest_uid) and Inventory.count("chest") == 1, "chest picked up into bag")
	check(farm.storage_used(me) == 1, "picking up a chest keeps the stored stone in the pool")
	# fences + gate
	var fence_n := Inventory.count("plank")
	farm.place_building(1, "fence", c + Vector3(-14, 0, 6), 0, false)
	await tree.process_frame
	check(Inventory.count("plank") == fence_n - 2, "fence placed")
	# ---- save/load round trip (JSON makes ints floats)
	GameState.set_time(GameState.day() + 1, 360)   # clears today's rain
	await tree.process_frame
	GameState.save_world()
	var saved := JSON.stringify(GameState.world)
	GameState.load_world(GameState.world_name)
	for p in farm.plot_nodes: p.rebuild()
	check(farm.my_plot_id() == 1, "plot owner survives save/load")
	check(farm.plot_nodes[1].tiles.has("3,2") and farm.plot_nodes[1].buildings.size() >= 5, "tiles + buildings rebuilt after load")
	var jerr := farm.check_tile("water", 1, Vector2i(3, 2), me)
	check(jerr == "", "tile logic works on JSON-loaded data " + jerr + " " + str(farm.get_tile(1, 3, 2)))
	farm.water(1, 3, 2)
	await tree.process_frame
	GameState.set_time(GameState.day() + 1, 360)
	await tree.process_frame
	check(int(float(farm.get_tile(1, 3, 2).days)) == 4, "growth continues after load")
	check(saved.length() > 100, "world serialises")
	# ---- sleep
	GameState.set_time(GameState.day(), 22 * 60)
	var d0 := GameState.day()
	farm._rq_sleep()
	await tree.create_timer(2.0).timeout
	check(GameState.day() == d0 + 1 and GameState.minute() >= 360 and GameState.minute() < 380, "host sleep skips to 6:00 next day")
	# v0.1 playtest pacing
	ProjectSettings.set_setting("hearthvale/playtest", true)
	if "playtest" in GameState: GameState.set("playtest", true)
	check(CropData.grow_days("pumpkin") == 2 and CropData.grow_days("carrot") == 2, "playtest: crops ripen in at most 2 watered days")
	check(CropData.stage_for("pumpkin", 1.0) == 2 and CropData.is_ripe("pumpkin", 2.0), "playtest: one stage per day")
	GameState.set_time(GameState.day(), 11 * 60)
	check(farm.is_bedtime(), "playtest: sleep any time")
	ProjectSettings.set_setting("hearthvale/playtest", false)
	if "playtest" in GameState: GameState.set("playtest", false)
	print("[farm_test] SUMMARY passes=%d fails=%d" % [passes, fails])
