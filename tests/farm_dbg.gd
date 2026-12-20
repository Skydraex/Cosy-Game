extends RefCounted
static func run(tree: SceneTree) -> void:
	var farm = load("res://tests/farm_logic.gd").ensure_farm(tree)
	farm.claim_plot(1)
	await tree.process_frame
	var c: Vector3 = Layout.plot_center(1)
	print("check: ", farm.check_place(1, "house_cottage", c + Vector3(-9,0,-9), 0, farm.my_name()))
	print("fp: ", FarmModels.footprint_m("house_cottage"), " rect ", farm.building_rect("house_cottage", c + Vector3(-9,0,-9), 0), " plot ", Layout.plot_rect(1))
	for id in ["house_cottage","house_farmhouse","windmill","well","fence","fence_gate","chest","workbench","cooking_station","scarecrow","lamp_post","bed","chair","table","couch","rug","shelf","lamp","potted_plant","barrel","crate","flag","tent","wheelbarrow"]:
		print(id, " fp=", FarmModels.footprint_m(id), " aabb=", FarmModels.building_aabb(id))
	GameState.set_time(GameState.day(), 22 * 60)
	print("bed ", farm.is_bedtime(), " players ", Net.players)
	farm._rq_sleep()
	await tree.create_timer(2.5).timeout
	print("time ", GameState.world.time)
