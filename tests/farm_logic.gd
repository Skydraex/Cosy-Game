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
	# ---- SPEC v11: no sleeping, growth only on the shared clock
	check(not farm.has_method("_rq_sleep") and not farm.has_method("skip_night") and not farm.has_method("sleep_with") and not farm.has_method("is_bedtime"),
		"no sleep API left on Farm")
	check(farm.has_method("lie_down_with") and farm.has_method("get_up"), "beds: lie down / get up API")
	farm.till(1, 2, 2)
	await tree.process_frame
	Inventory.add("seed_potato", 2)
	farm.plant(1, 2, 2, "potato")
	farm.water(1, 2, 2)
	await tree.process_frame
	var pd0 := float(farm.get_tile(1, 2, 2).days)
	GameState.set_time(GameState.day(), 23 * 60)
	GameState.set_time(GameState.day() + 1, 5 * 60 + 59)     # past midnight, not yet 6:00
	await tree.process_frame
	check(is_equal_approx(float(farm.get_tile(1, 2, 2).days), pd0) and farm.get_tile(1, 2, 2).watered == true, "midnight alone does not tick crops")
	GameState.set_time(GameState.day(), 6 * 60)
	await tree.process_frame
	check(is_equal_approx(float(farm.get_tile(1, 2, 2).days), pd0 + 1.0) and farm.get_tile(1, 2, 2).watered == false, "crops tick when the clock passes 6:00")
	GameState.set_time(GameState.day(), 6 * 60 + 30)
	await tree.process_frame
	check(is_equal_approx(float(farm.get_tile(1, 2, 2).days), pd0 + 1.0), "only one tick per morning")
	# v0.1 playtest pacing: one stage per 5 real minutes (300 game minutes) while watered
	ProjectSettings.set_setting("hearthvale/playtest", true)
	if "playtest" in GameState: GameState.set("playtest", true)
	check(CropData.grow_days("pumpkin") == 2 and CropData.grow_days("carrot") == 2, "playtest: every crop has 2 growth steps")
	check(CropData.stage_for("pumpkin", 1.0) == 2 and CropData.is_ripe("pumpkin", 2.0), "playtest: one stage per step")
	check(CropData.PLAYTEST_STAGE_MINUTES == 300, "playtest: a step is 300 game minutes = 5 real minutes")
	var ft := {"a": {"crop": "pumpkin", "days": 0.0, "watered": true, "gt": 1000}, "b": {"crop": "pumpkin", "days": 0.0, "watered": false},
		"c": {"crop": "corn", "days": 0.0, "watered": true}}
	check(not FarmManager.grow_tiles_fast(ft, 1299) and float(ft.a.days) == 0.0, "playtest: no stage before 5 minutes")
	check(FarmManager.grow_tiles_fast(ft, 1300) and float(ft.a.days) == 1.0 and float(ft.b.days) == 0.0, "playtest: watered crop +1 stage at 5 minutes, dry crop waits")
	check(int(ft.c.gt) == 1299, "playtest: a watered crop without a timer starts one")
	FarmManager.grow_tiles_fast(ft, 1600)
	check(CropData.is_ripe("pumpkin", float(ft.a.days)) and float(ft.c.days) == 1.0, "playtest: ripe after two steps (10 real minutes)")
	ProjectSettings.set_setting("hearthvale/playtest", false)
	if "playtest" in GameState: GameState.set("playtest", false)
	# ---- SPEC v12 seam: plot geometry goes through FarmManager, home plots need no claim step
	check(FarmManager.plot_count() == Layout.PLOTS.size() and FarmManager.plot_center(2) == Layout.PLOTS[2]
		and FarmManager.tile_center(1, 5, 7) == Layout.tile_center(1, 5, 7) and FarmManager.plot_at(Layout.tile_center(3, 4, 4)) == 3
		and FarmManager.tile_at(1, Layout.tile_center(1, 5, 7)) == Vector2i(5, 7), "geometry seam matches Layout by default")
	check(farm.ensure_home_plot(me) == 1, "ensure_home_plot returns the plot you already have")
	var free_before := -1
	for i in FarmManager.plot_count():
		if farm.plot_owner(i) == "" and free_before < 0: free_before = i
	var np := farm.ensure_home_plot("Newcomer")
	check(np >= 0 and np == free_before and farm.plot_owner(np) == "Newcomer" and farm.ensure_home_plot("Newcomer") == np, "ensure_home_plot gives a newcomer a plot with no claim step")
	var prov := Node3D.new()
	prov.set_script(load("res://tests/farm_plot_provider_stub.gd"))
	FarmManager.plot_provider = prov
	farm.sync_plot_nodes()
	check(FarmManager.plot_count() == 6 and farm.plot_nodes.size() == 6 and FarmManager.plot_center(5) == Vector3(5000, 0, 2000)
		and FarmManager.plot_at(Vector3(5003, 0, 1999)) == 5, "a plot provider can add instanced plots (count, centre, plot_at)")
	var home_pid := farm.ensure_home_plot("Instanced")
	farm.as_peer(77, "_rq_place", [home_pid, "garden_plot", FarmManager.tile_center(home_pid, 4, 4).x, FarmManager.tile_center(home_pid, 4, 4).z, 0.0, true]) if false else null
	check(home_pid >= 0 and farm.plot_owner(home_pid) == "Instanced", "owner-keyed plot on a provider plot (%d)" % home_pid)
	FarmManager.plot_provider = null
	prov.free()
	print("[farm_test] SUMMARY passes=%d fails=%d" % [passes, fails])
