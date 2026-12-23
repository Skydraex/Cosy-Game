extends Node
## SPEC v24 Housing: individually placed starter props, unlimited Decor Storage, wallpaper/floors, showcases.
## Light harness (Farm + Housing + HUD on the Layout plots, no World / Home): headless logic test
##   tools/godot.sh --headless res://tests/housing_v24_test.tscn
## Forward+ review shots (/tmp/hv24_*.png):
##   xvfb-run -a tools/godot.sh --rendering-driver vulkan --rendering-method forward_plus --resolution 1600x900 \
##       res://tests/housing_v24_test.tscn -- --shots
## Prints "[hv24] PASS/FAIL ..." and "[hv24] RESULT pass=N fail=N".

var passes := 0
var fails := 0
var farm: Node
var housing: Node
var hud: Node
var me: Node3D
var cam: Camera3D
var shots := false

func check(cond: bool, what: String) -> bool:
	if cond: passes += 1
	else: fails += 1
	print("[hv24] %s %s" % ["PASS" if cond else "FAIL", what])
	return cond

func wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout

func frames(n := 2) -> void:
	for i in n: await get_tree().process_frame

func _ready() -> void:
	shots = "--shots" in OS.get_cmdline_user_args()
	get_tree().create_timer(900.0).timeout.connect(func():   # watchdog: never hold an engine slot if something hangs
		print("[hv24] RESULT pass=%d fail=%d (watchdog)" % [passes, fails + 1])
		get_tree().quit(2))
	GameState.profile = {"name": "Tester", "appearance": {}}
	GameState.new_world("HousingV24")
	Net.host(false)
	Inventory.clear()
	var main := Node.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	var wr := Node3D.new()
	wr.name = "WorldRoot"
	main.add_child(wr)
	_env(wr)
	farm = load("res://src/farm/farm_manager.gd").new()
	farm.name = "Farm"
	wr.add_child(farm)
	housing = load("res://src/housing/housing_manager.gd").new()
	housing.name = "Housing"
	wr.add_child(housing)
	if shots:
		hud = load("res://src/ui/hud.gd").new()
		wr.add_child(hud)
	cam = Camera3D.new()
	cam.fov = 55
	wr.add_child(cam)
	cam.current = true
	# the real v2 player body (never the KayKit knight in review shots: AD r77) standing in as the local player
	me = Node3D.new()
	me.name = "Hero"
	me.add_to_group("local_player")
	wr.add_child(me)
	var cm := CharacterModel.new()
	cm.rotation.y = PI
	me.add_child(cm)
	cm.play("Idle", true)
	GameState.in_game = true
	await frames(3)
	Net.notify_world_ready()
	await frames(5)
	for it in [{"id": "plank", "name": "Plank"}, {"id": "log", "name": "Log"}, {"id": "fiber", "name": "Fiber"}, {"id": "crystal", "name": "Crystal"}]:
		if not ItemDB.has(it.id): ItemDB.register(it)
	Skills.add_xp("building", 300000)
	await run()
	print("[hv24] RESULT pass=%d fail=%d" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)

func _env(wr: Node3D) -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.45, 0.65, 0.95)
	sm.sky_horizon_color = Color(0.95, 0.85, 0.75)
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	e.glow_enabled = true
	we.environment = e
	if ResourceLoader.exists("res://src/lookdev/lookdev.gd"):
		var ld: Script = load("res://src/lookdev/lookdev.gd")
		if ld.get_script_method_list().any(func(m): return m.name == "environment"):
			we.environment = ld.call("environment")
	wr.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42, -35, 0)
	wr.add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.66, 0.3)
	g.material_override = gm
	g.position = Vector3(Layout.plot_center(0).x, -0.01, Layout.plot_center(0).z)
	wr.add_child(g)

# ------------------------------------------------------------------ helpers
func bldgs(pid: int) -> Dictionary:
	return farm.plot_data(pid).buildings

func uids_of(pid: int, id: String) -> Array:
	var out := []
	for u in bldgs(pid):
		if String(bldgs(pid)[u].id) == id: out.append(u)
	return out

func node_of(pid: int, uid: String) -> Node3D:
	return farm.plot_nodes[pid].buildings.get(uid, null)

func showcase_of(pid: int, uid: String) -> HousingShowcase:
	var b := node_of(pid, uid)
	if b == null: return null
	for c in b.find_children("*", "Node3D", true, false):
		if c is HousingShowcase: return c
	return null

# ------------------------------------------------------------------ the test
func run() -> void:
	var pid := 0
	var o: Vector3 = HouseView.origin_of(pid)
	var centre := o + Vector3(2.25, 0, 2.25)
	farm.claim_plot(pid)
	await wait(0.6)
	var h: Dictionary = housing.house_data(pid)
	check(not h.is_empty(), "starter house created on claim")
	check(not (h.rooms.r1 as Dictionary).has("furn"), "starter room carries no baked furniture")
	var starter := []
	for u in bldgs(pid):
		if bool(bldgs(pid)[u].get("starter", false)): starter.append(u)
	check(starter.size() == 23, "23 starter props are placed objects (got %d)" % starter.size())
	var ids := {}
	for u in starter: ids[String(bldgs(pid)[u].id)] = true
	for want in ["bed", "chest", "dresser", "table", "chair", "rug_pattern", "lamp", "wall_shelf_books", "curtains", "bedside_table", "armchair"]:
		check(ids.has(want), "starter has a placed " + want)
	for u in starter:
		var b: Dictionary = bldgs(pid)[u]
		check(String(b.owner) == "Tester", "%s owned by the plot owner" % b.id)
	# floor heights: indoor furniture on the house floor, porch flowers on the ground
	var ok_y := true
	for u in starter:
		var n := node_of(pid, u)
		var e := BuildCatalogue.get_entry(String(bldgs(pid)[u].id))
		var want_y := HouseKit.FLOOR_Y if String(e.category) == "furniture" else 0.0
		if n == null or absf(n.position.y - want_y) > 0.01:
			ok_y = false
			print("[hv24]   y of %s = %s (want %s)" % [bldgs(pid)[u].id, n.position.y if n else -1.0, want_y])
	check(ok_y, "indoor props stand on the house floor, porch flowers on the ground")
	# same spots as the old baked set (room-local -> world)
	var bed_u: String = uids_of(pid, "bed")[0]
	check(Vector2(float(bldgs(pid)[bed_u].x), float(bldgs(pid)[bed_u].z)).distance_to(Vector2(centre.x - 1.28, centre.z - 0.68)) < 0.01, "bed in its old spot")
	var bed: Node3D = node_of(pid, bed_u)
	check(bed != null and bed.has_method("bed_side_point") and bed.is_in_group("interactable"), "bed is interactable with a lie-down anchor")
	check(bed.get_interact_text(me) in ["Lie down", "Get up"], "bed offers Lie down")
	var chair_u: String = uids_of(pid, "chair")[0]
	check(node_of(pid, chair_u).get_interact_text(me) == "Sit", "chair offers Sit")
	var chest_u: String = uids_of(pid, "chest")[0]
	check(farm.storage_capacity("Tester") == 40, "starter chest gives 40 storage slots")
	# P71: lamps are cosy pools you can switch off with E (saved in the building data)
	var lamp_u: String = uids_of(pid, "lamp")[0]
	var lamp_n := node_of(pid, lamp_u)
	var ll := lamp_n.get_node_or_null("LampLight") as OmniLight3D
	check(ll != null and ll.omni_range <= 5.0 and ll.light_energy <= 3.0, "lamp light is ambient (range %.1f m, energy %.2f)" % [ll.omni_range if ll else -1.0, ll.light_energy if ll else -1.0])
	check(lamp_n.is_in_group("interactable") and lamp_n.get_interact_text(me).begins_with("Turn off"), "the lamp offers Turn off")
	housing.toggle_light(pid, lamp_u)
	await frames(2)
	check(bool(bldgs(pid)[lamp_u].get("lit", true)) == false and not node_of(pid, lamp_u).is_lit(), "E switches the lamp off (saved as lit=false)")
	housing.toggle_light(pid, lamp_u)
	await frames(2)
	check(bool(bldgs(pid)[lamp_u].get("lit", false)) == true, "and on again")

	# ---- move every starter prop out onto the lawn (rotated), then back into its spot
	var spots := []
	var moved_ok := 0
	var back_ok := 0
	var i := 0
	var orig := {}
	for u in starter:
		var b: Dictionary = bldgs(pid)[u]
		orig[u] = [float(b.x), float(b.z), float(b.rot)]
		var spot := Layout.plot_center(pid) + Vector3(-12.0 + (i % 6) * 3.0, 0, 2.0 + (i / 6) * 3.0)
		farm.move_building(pid, u, spot, fposmod(float(b.rot) + 90.0, 360.0))
		await frames(1)
		var nb: Dictionary = bldgs(pid)[u]
		if absf(float(nb.x) - spot.x) < 0.01 and absf(float(nb.z) - spot.z) < 0.01 and absf(float(nb.rot) - fposmod(float(b.rot) + 90.0, 360.0)) < 0.01: moved_ok += 1
		else: print("[hv24]   could not move ", b.id)
		i += 1
	check(moved_ok == starter.size(), "every starter prop moves + rotates (%d/%d)" % [moved_ok, starter.size()])
	# the sit anchor follows the chair, the lie-down anchor follows the bed
	var chair_n := node_of(pid, chair_u)
	check(chair_n.seat_front_point().distance_to(chair_n.global_position) < 1.0 and chair_n.global_position.distance_to(centre) > 5.0, "sit anchor follows the moved chair")
	var bed_n := node_of(pid, bed_u)
	check(bed_n.bed_side_point().distance_to(bed_n.global_position) < 1.6 and bed_n.global_position.distance_to(centre) > 5.0, "lie-down anchor follows the moved bed")
	for u in starter:
		farm.move_building(pid, u, Vector3(orig[u][0], 0, orig[u][1]), orig[u][2])
		await frames(1)
		var nb2: Dictionary = bldgs(pid)[u]
		if absf(float(nb2.x) - orig[u][0]) < 0.01 and absf(float(nb2.z) - orig[u][1]) < 0.01: back_ok += 1
		else: print("[hv24]   could not move back %s: %s  rect %s" % [nb2.id, farm.check_place(pid, String(nb2.id), Vector3(orig[u][0], 0, orig[u][1]), orig[u][2], "Tester", u, "move"),
			farm.building_rect(String(nb2.id), Vector3(orig[u][0], 0, orig[u][1]), orig[u][2])])
	check(back_ok == starter.size(), "every starter prop moves back into the house (%d/%d)" % [back_ok, starter.size()])
	check(absf(node_of(pid, bed_u).position.y - HouseKit.FLOOR_Y) < 0.01, "bed back on the house floor after the move")

	if shots:
		await _shots_edit(pid, centre)

	# ---- pick every starter prop up: it lands in Decor Storage, never the bag or chest capacity
	var bag_before := Inventory.slots.duplicate(true)
	var used_before: int = farm.storage_used("Tester")
	var expect := {}
	for u in starter:
		var bid := String(bldgs(pid)[u].id)
		expect[bid] = int(expect.get(bid, 0)) + 1
		farm.remove_building(pid, u)
		await frames(1)
	var all_in := true
	for bid in expect:
		if HousingDecor.count(bid) != int(expect[bid]):
			all_in = false
			print("[hv24]   decor %s = %d want %d" % [bid, HousingDecor.count(bid), expect[bid]])
	check(all_in, "every picked-up starter prop is in Decor Storage")
	check(Inventory.slots == bag_before, "the bag is untouched by pick-ups")
	check(farm.storage_used("Tester") == used_before, "chest storage untouched by pick-ups")
	check(bldgs(pid).is_empty(), "plot is empty after picking everything up")

	# ---- unlimited: 100 of every wallpaper + 40 kinds of furniture, nothing else changes
	for wid in HousingCatalogue.FINISHES:
		HousingDecor.add(String(wid), 100)
	var kinds_before := HousingDecor.kinds()
	var n_big := 0
	for e in BuildCatalogue.all():
		if HousingDecor.is_decor(String(e.id)):
			HousingDecor.add(String(e.id), 3)
			n_big += 1
	check(HousingDecor.count("wallpaper_rose_floral") == 100, "100 of one wallpaper stored")
	check(HousingDecor.kinds() >= 40 and HousingDecor.total() > 600, "Decor Storage holds %d kinds / %d items (no limit)" % [HousingDecor.kinds(), HousingDecor.total()])
	check(Inventory.slots == bag_before and farm.storage_used("Tester") == used_before, "still no bag or chest space used")
	# bought / crafted decor that lands in the bag is swept in; materials stay in the bag
	Inventory.add("chair", 2)
	Inventory.add("plank", 30)
	await frames(3)
	check(Inventory.count("chair") == 0 and HousingDecor.count("chair") >= 5, "decor landing in the bag moves to Decor Storage")
	check(Inventory.count("plank") == 30, "materials stay in the bag")
	var found_rose := HousingDecor.entries("rose", "all").map(func(x): return x.id)
	check("wallpaper_rose_floral" in found_rose and not "bed" in found_rose, "search finds the rose wallpaper %s" % [found_rose])
	var n_wp := 0
	for wid in HousingCatalogue.FINISHES:
		if String(HousingCatalogue.FINISHES[wid].kind) == "wallpaper": n_wp += 1
	check(HousingDecor.entries("", "wallpaper").size() == n_wp and HousingDecor.entries("", "seating").size() >= 2, "category filters")
	check(HousingDecor.category_of("aquarium_large") == "showcase" and HousingDecor.category_of("curtains") == "wall" and HousingDecor.category_of("bed") == "beds", "categories")

	# ---- place from Decor Storage
	var had := HousingDecor.count("bed")
	check(farm.enter_build_mode("bed") and farm.build_mode.from_item, "build mode places a bed from Decor Storage")
	farm.exit_build_mode()
	farm.place_building(pid, "bed", Vector3(centre.x - 1.28, 0, centre.z - 0.68), 0.0, true)
	await frames(2)
	check(HousingDecor.count("bed") == had - 1 and uids_of(pid, "bed").size() == 1, "placing takes one bed out of Decor Storage")
	check(absf(node_of(pid, uids_of(pid, "bed")[0]).position.y - HouseKit.FLOOR_Y) < 0.01, "re-placed bed stands on the floor")
	farm.place_building(pid, "chest", Vector3(centre.x + 1.0, 0, centre.z + 1.62), 180.0, true)
	await frames(2)

	# ---- per-visitor permissions still apply to props
	farm._test_names = {2: "Bea", 3: "Cal"}
	farm.apply_preset(pid, "Bea", "friend")
	await frames(1)
	var bu: String = uids_of(pid, "bed")[0]
	var bx := float(bldgs(pid)[bu].x)
	farm.as_peer(3, "_rq_move", [pid, bu, bx + 0.5, float(bldgs(pid)[bu].z), 0.0])
	check(absf(float(bldgs(pid)[bu].x) - bx) < 0.01, "a Helper visitor can't move the owner's bed")
	farm.as_peer(2, "_rq_remove", [pid, bu])
	check(bldgs(pid).has(bu), "a Friend can't pick up the owner's bed (no remove flag)")
	farm.apply_preset(pid, "Bea", "coowner")
	await frames(1)
	var decor_bed := HousingDecor.count("bed")
	farm.as_peer(2, "_rq_remove", [pid, bu])
	check(not bldgs(pid).has(bu) and int(farm.returned_items("Tester").get("bed", 0)) >= 1 and HousingDecor.count("bed") == decor_bed,
		"a Co-owner's pick-up goes to the owner's Returned Items, not anyone's Decor Storage")
	check(housing.can_edit_showcase(pid, chest_u, "Bea") == false, "visitors can't edit someone else's showcase")

	# ---- save migration: an old save's baked furniture becomes placed props in the same spots (incl. a turned room)
	var pid2 := 2
	farm._test_names[4] = "Oldie"
	farm.as_peer(4, "_rq_claim", [pid2])
	await wait(0.4)
	# wipe what the claim made, then write an OLD house record (baked furn, no chest) on a room turned 90 degrees
	for u in bldgs(pid2).keys(): bldgs(pid2).erase(u)
	farm.plot_nodes[pid2].rebuild()
	var old_room := {"size": 3, "gx": 0, "gz": 0, "rot": 1, "style": 0, "furn": [
		{"m": "bed", "x": -1.28, "z": -0.68, "r": 0.0}, {"m": "chair", "x": 1.2, "z": 0.4, "r": 180.0},
		{"m": "frame_a", "x": -1.28, "z": -1.95, "r": 180.0}, {"m": "rug_pattern", "x": 0.25, "z": 0.45, "r": 0.0},
		{"m": "hydrangea_blue", "x": -1.4, "z": 2.75, "r": 20.0}, {"m": "books", "x": 0.0, "z": 0.0, "r": 0.0}]}
	var old_house := {"rooms": {"r1": old_room}, "doors": [], "front": HouseRoom.segment_edge(old_room, "S", 1).key, "next": 2}
	housing._apply_house(pid2, old_house.duplicate(true), "")   # what a loaded save / imported plot looks like
	await wait(0.3)
	var made := []
	for u in bldgs(pid2): made.append(String(bldgs(pid2)[u].id))
	check(made.size() == 6 and "bed" in made and "painting_meadow" in made and "book_stack" in made, "old save: 6 baked pieces became placed props (%s)" % [made])
	check(not (housing.house_data(pid2).rooms.r1 as Dictionary).has("furn"), "old save: furn list removed")
	var o2: Vector3 = HouseView.origin_of(pid2) + Vector3(2.25, 0, 2.25)
	var yaw := -PI * 0.5
	var want_bed: Vector3 = o2 + Basis(Vector3.UP, yaw) * Vector3(-1.28, 0, -0.68)
	var b2: Dictionary = bldgs(pid2)[uids_of(pid2, "bed")[0]]
	check(Vector2(float(b2.x), float(b2.z)).distance_to(Vector2(want_bed.x, want_bed.z)) < 0.01 and absf(float(b2.rot) - 270.0) < 0.01,
		"old save: bed keeps its spot and turn in a rotated room")
	check(String(b2.owner) == "Oldie", "old save: props belong to the plot owner")
	var bn2 := node_of(pid2, uids_of(pid2, "bed")[0])
	check(bn2 != null and absf(bn2.position.y - HouseKit.FLOOR_Y) < 0.01, "old save: migrated bed on the floor")
	var nb_count := bldgs(pid2).size()
	housing.migrate_props(pid2, true)
	check(bldgs(pid2).size() == nb_count, "migration runs once (idempotent)")

	# ---- wallpaper + floor
	me.global_position = centre + Vector3(0.3, HouseKit.FLOOR_Y, 0.4)
	check(housing.local_room() == [pid, "r1"], "standing in the starter room")
	housing.apply_finish(pid, "r1", "wall", "wallpaper_rose_floral")
	housing.apply_finish(pid, "r1", "floor", "floor_honey_planks")
	await frames(2)
	var fin: Dictionary = housing.room_finish(pid, "r1")
	check(fin.wall == "wallpaper_rose_floral" and fin.floor == "floor_honey_planks", "wallpaper and floor applied to the room")
	var room_node: Node3D = housing.view(pid).rooms["r1"]
	check(room_node.find_child("Wallpaper*", true, false) != null and room_node.find_child("Flooring", true, false) != null, "wallpaper panels and floor covering built")
	check(HousingDecor.count("wallpaper_rose_floral") == 100, "applying never uses the wallpaper up")

	# ---- showcases: aquarium + bug house render the chosen species
	HousingDecor.add("aquarium_large", 1)
	HousingDecor.add("bug_house", 1)
	HousingDecor.add("aquarium_tabletop", 1)
	HousingDecor.add("terrarium_small", 1)
	HousingDecor.add("aquarium_grand", 1)
	var pc := Layout.plot_center(pid)
	farm.place_building(pid, "aquarium_large", centre + Vector3(-0.6, 0, 1.55), 180.0, true)
	farm.place_building(pid, "bug_house", pc + Vector3(-6.0, 0, 6.0), 0.0, true)
	farm.place_building(pid, "aquarium_grand", pc + Vector3(4.0, 0, 6.0), 0.0, true)
	farm.place_building(pid, "aquarium_tabletop", pc + Vector3(4.0, 0, 10.0), 0.0, true)
	farm.place_building(pid, "terrarium_small", pc + Vector3(6.0, 0, 10.0), 0.0, true)
	await frames(3)
	check(uids_of(pid, "aquarium_large").size() == 1 and uids_of(pid, "bug_house").size() == 1 and uids_of(pid, "aquarium_grand").size() == 1, "showcases placed from Decor Storage")
	var aq_u: String = uids_of(pid, "aquarium_large")[0]
	var bh_u: String = uids_of(pid, "bug_house")[0]
	var gr_u: String = uids_of(pid, "aquarium_grand")[0]
	housing.set_showcase(pid, aq_u, ["koi", "minnow", "salmon"])
	housing.set_showcase(pid, bh_u, ["butterfly", "beetle", "dragonfly"])
	housing.set_showcase(pid, gr_u, ["koi", "sturgeon", "catfish", "moonfish", "bass", "trout", "perch", "minnow"])
	housing.set_showcase(pid, uids_of(pid, "aquarium_tabletop")[0], ["minnow", "perch", "carp", "koi"])   # 4 > 3 slots: refused
	housing.set_showcase(pid, uids_of(pid, "terrarium_small")[0], ["ladybug", "moth"])
	await frames(3)
	check(housing.showcase_species(pid, uids_of(pid, "aquarium_tabletop")[0]).is_empty(), "slot limit enforced (tabletop holds 3)")
	var aq := showcase_of(pid, aq_u)
	check(aq != null and aq.creatures.size() == 3, "aquarium shows 3 species")
	if aq:
		var minnows := 0
		var ok_mesh := true
		for c in aq.creatures:
			var mm: MultiMesh = (c.mm as MultiMeshInstance3D).multimesh
			if mm.mesh == null or mm.mesh.get_surface_count() == 0 or mm.instance_count < 1: ok_mesh = false
			if c.id == "minnow": minnows = mm.instance_count
		check(ok_mesh, "every fish has a real merged mesh in a MultiMesh")
		check(minnows == 3, "minnows swim as a little school of 3")
		var mmi: MultiMeshInstance3D = aq.creatures[0].mm
		var before := aq.creature_transform(0, 0)
		aq.always_animate = true
		await wait(0.6)
		var after := aq.creature_transform(0, 0)
		check(before.origin.distance_to(after.origin) > 0.001, "fish swim when animated")
		check(aq.inner.has_point(after.origin), "fish stay inside the tank")
		aq.always_animate = false
		me.global_position = pc + Vector3(60, 0, 60)
		await wait(0.5)
		var t1 := aq.creature_transform(0, 0)
		await wait(0.4)
		check(t1 == aq.creature_transform(0, 0) and not aq.is_active(), "fish rest when nobody is near / looking")
		check(mmi.visibility_range_end > 0.0, "creatures have a visibility range (LOD)")
		check(aq.is_in_group("interactable") and aq.get_interact_text(me).begins_with("Arrange"), "owner can arrange the aquarium")
	var bh := showcase_of(pid, bh_u)
	check(bh != null and bh.creatures.size() == 3, "bug house shows 3 species")
	if bh:
		var bf: Dictionary = {}
		for c in bh.creatures:
			if c.id == "butterfly": bf = c
		check(not bf.is_empty() and bf.wings.size() >= 1, "butterflies have flapping wing MultiMeshes")
		check(bh.find_child("Walls", false, false) is StaticBody3D, "bug house has walls you can walk between")
	var gr := showcase_of(pid, gr_u)
	check(gr != null and gr.creatures.size() == 8 and gr.plaques != null and gr.plaques.get_child_count() == 8, "grand aquarium: 8 species with name plaques")
	# pick up an aquarium -> back to Decor Storage
	var aq_before := HousingDecor.count("aquarium_large")
	farm.remove_building(pid, aq_u)
	await frames(2)
	check(HousingDecor.count("aquarium_large") == aq_before + 1, "picked-up aquarium returns to Decor Storage")

	# ---- wall snapping + table tops (build mode helpers)
	var ws: Dictionary = housing.wall_snap(centre + Vector3(1.4, 0, 0.3))
	check(bool(ws.get("ok", false)) and absf(float(ws.rot) - 90.0) < 0.1 and absf(ws.pos.x - (centre.x + 1.92)) < 0.02, "wall decor snaps to the east wall, facing in (%s)" % [ws])
	var ws2: Dictionary = housing.wall_snap(centre + Vector3(0.0, 0, 1.6))
	check(not bool(ws2.get("ok", false)) or absf(ws2.pos.x - centre.x) > 0.5, "never snaps into the front doorway")
	HousingDecor.add("table", 1)
	HousingDecor.add("book_stack", 1)
	farm.place_building(pid, "table", centre + Vector3(1.2, 0, -0.35), 0.0, true)
	await frames(3)
	farm.place_building(pid, "book_stack", centre + Vector3(1.2, 0, -0.35), 30.0, true)
	await frames(3)
	var bk := uids_of(pid, "book_stack")
	check(bk.size() == 1 and absf(node_of(pid, bk[0]).position.y - (HouseKit.FLOOR_Y + 0.78)) < 0.01, "a stack of books stands on the table top")
	# the books ride along when the table moves and turns, and come off with it when it's picked up
	var tb: String = uids_of(pid, "table")[0]
	var to := centre + Vector3(-0.2, 0, 0.6)
	farm.move_building(pid, tb, to, 90.0)
	await frames(3)
	var bkd: Dictionary = bldgs(pid).get(bk[0], {})
	var want := to + Vector3(0, 0, 0).rotated(Vector3.UP, deg_to_rad(90.0))
	check(not bkd.is_empty() and Vector2(float(bkd.x), float(bkd.z)).distance_to(Vector2(want.x, want.z)) < 0.02 and absf(float(bkd.rot) - 120.0) < 0.1,
		"books moved and turned with the table")
	check(absf(node_of(pid, bk[0]).position.y - (HouseKit.FLOOR_Y + 0.78)) < 0.01, "books still on the table top after the move")
	var books_before := HousingDecor.count("book_stack")
	var tables_before := HousingDecor.count("table")
	farm.remove_building(pid, tb)
	await frames(3)
	check(not bldgs(pid).has(bk[0]) and HousingDecor.count("book_stack") == books_before + 1 and HousingDecor.count("table") == tables_before + 1,
		"picking up the table takes the books with it (both to Decor Storage)")
	# P71: lamp shadows follow a quality preset change live
	var rd := get_tree().root.get_node_or_null("RenderDirector")
	if uids_of(pid, "lamp").is_empty():
		HousingDecor.add("lamp", 1)
		farm.place_building(pid, "lamp", centre + Vector3(1.62, 0, -1.62), 0.0, true)
		await frames(3)
	var lamp_now := node_of(pid, uids_of(pid, "lamp")[0]) if not uids_of(pid, "lamp").is_empty() else null
	if rd and rd.has_signal("preset_changed") and lamp_now:
		rd.preset_changed.emit(0)
		var off_ok := not (lamp_now.get_node("LampLight") as OmniLight3D).shadow_enabled
		rd.preset_changed.emit(3)
		check(off_ok and (lamp_now.get_node("LampLight") as OmniLight3D).shadow_enabled, "lamp shadows switch with the quality preset, live")
	else:
		check(lamp_now == null, "(no lamp placed at this point: preset check skipped)")

	# ---- SPEC v27 M4: rooms are pay-first; a doorway cut through a wall sends its curtains to Decor Storage
	HousingDecor.add("curtains", 1)
	farm.place_building(pid, "curtains", centre + Vector3(1.92, 0, 0.0), 90.0, true)
	await frames(3)
	var curt_before := HousingDecor.count("curtains")
	check(uids_of(pid, "curtains").size() == 1, "curtains hung on the east window wall")
	for it in [{"id": "plank", "name": "Plank"}, {"id": "stone", "name": "Stone"}]:
		if not ItemDB.has(it.id): ItemDB.register(it)
	Inventory.add("blueprint_room_3x3", 1)
	Inventory.add("stone", 15)
	var planks_before := Inventory.count("plank")
	Inventory.add("plank", 20)
	var rooms0: int = housing.house_data(pid).rooms.size()
	housing.enter_attach_mode("blueprint_room_3x3")
	housing.attach.cursor_override = HouseView.origin_of(pid) + Vector3(7.5, 0, 2.2)
	housing.attach._update(1.0)
	var cand: Dictionary = housing.attach.cand.duplicate()
	housing.exit_attach_mode()
	check(bool(cand.get("valid", false)), "east attach spot is valid (%s)" % cand.get("reason", ""))
	housing.request_attach(cand.pid, "blueprint_room_3x3", cand.gx, cand.gz, cand.rot, cand.style, cand.door)
	housing.request_attach(cand.pid, "blueprint_room_3x3", cand.gx, cand.gz, cand.rot, cand.style, cand.door)   # double click
	await wait(1.0)
	check(housing.house_data(pid).rooms.size() == rooms0 + 1, "pay-first attach built exactly one room (double click)")
	check(Inventory.count("blueprint_room_3x3") == 0 and Inventory.count("plank") == planks_before and Inventory.count("stone") == 0, "blueprint + materials charged exactly once")
	check(uids_of(pid, "curtains").is_empty() and HousingDecor.count("curtains") == curt_before + 1, "curtains in the new doorway went back to Decor Storage")
	# refused attach (same spot again) refunds everything
	Inventory.add("blueprint_room_3x3", 1)
	Inventory.add("plank", 20)
	Inventory.add("stone", 15)
	housing.request_attach(cand.pid, "blueprint_room_3x3", cand.gx, cand.gz, cand.rot, cand.style, cand.door)
	await wait(2.0)
	check(Inventory.count("blueprint_room_3x3") == 1 and Inventory.count("stone") == 15, "a refused attach gives the blueprint and materials back")

	if shots:
		await _shots_showcase(pid, pc, gr_u, bh_u)

# ------------------------------------------------------------------ Forward+ review shots
func snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[hv24] saved ", path)

func look(from: Vector3, to: Vector3) -> void:
	cam.global_position = from
	cam.look_at(to, Vector3.UP)

func _shots_edit(pid: int, centre: Vector3) -> void:
	GameState.set_time(GameState.day(), 16 * 60)
	housing._update_night(true)
	me.global_position = centre + Vector3(1.1, HouseKit.FLOOR_Y, 1.0)
	me.rotation.y = PI * 0.8
	await wait(0.5)
	# build mode: carrying the armchair, ghost shown in a new spot
	farm.enter_build_mode("")
	var arm_u: String = uids_of(pid, "armchair")[0]
	farm.build_mode.start_carry(node_of(pid, arm_u))
	farm.build_mode.cursor_override = centre + Vector3(-0.5, 0, 0.5)
	farm.build_mode.rot = 200.0
	await wait(0.4)
	look(centre + Vector3(2.6, 4.2, 3.6), centre + Vector3(-0.3, 0.6, -0.2))
	await wait(1.2)
	await snap("/tmp/hv24_edit.png")
	farm.build_mode._end_carry(false)
	farm.exit_build_mode()
	# P71 night interior: lamps on, then every lamp off (moonlight fill only)
	GameState.set_time(GameState.day(), 21 * 60 + 30)
	housing._update_night(true)
	for b in farm.plot_nodes[pid].buildings.values(): b.update_light()
	var sun := get_tree().root.get_node_or_null("Main/WorldRoot/Sun") as DirectionalLight3D
	if sun:
		sun.light_energy = 0.12
		sun.light_color = Color(0.55, 0.62, 0.9)
		sun.rotation_degrees = Vector3(-30, 60, 0)
	# a real night (the lab has no SkyCycle): dark blue sky, low cool ambient
	var envs: Array = []
	for w in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		var e: Environment = (w as WorldEnvironment).environment
		envs.append([e, e.duplicate()])
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0.05, 0.07, 0.16)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(0.3, 0.36, 0.55)
		e.ambient_light_energy = 0.18
		e.tonemap_exposure = 1.0
	me.global_position = centre + Vector3(-0.9, HouseKit.FLOOR_Y, 1.3)
	me.rotation.y = PI * 0.25
	look(centre + Vector3(1.7, 1.65, 1.75), centre + Vector3(-0.6, 0.8, -1.0))
	await wait(1.0)
	await snap("/tmp/hv24_night_lamps_on.png")
	for u in bldgs(pid):
		var n := node_of(pid, u)
		if n and n.get_node_or_null("LampLight") and n.is_lit(): housing.toggle_light(pid, u)
	await wait(1.0)
	await snap("/tmp/hv24_night_lamps_off.png")
	for u in bldgs(pid):
		var n2 := node_of(pid, u)
		if n2 and n2.get_node_or_null("LampLight") and not n2.is_lit(): housing.toggle_light(pid, u)
	for pair in envs:
		var e2: Environment = pair[0]
		var o: Environment = pair[1]
		e2.background_mode = o.background_mode
		e2.background_color = o.background_color
		e2.ambient_light_source = o.ambient_light_source
		e2.ambient_light_color = o.ambient_light_color
		e2.ambient_light_energy = o.ambient_light_energy
		e2.tonemap_exposure = o.tonemap_exposure
	if sun:
		sun.light_energy = 1.3
		sun.light_color = Color(1.0, 0.9, 0.75)
		sun.rotation_degrees = Vector3(-42, -35, 0)
	GameState.set_time(GameState.day(), 16 * 60)
	housing._update_night(true)
	# decor storage panel over the room
	HousingDecor.add("wallpaper_rose_floral", 1)
	HousingDecor.add("floor_honey_planks", 1)
	HousingDecor.add("aquarium_large", 1)
	HousingDecor.add("bug_house", 1)
	HousingDecor.add("curtains", 2)
	hud.open_panel("decor", {"from": "chest", "chest_uid": ""})
	await wait(1.0)
	await snap("/tmp/hv24_decor.png")
	hud.close_panel()
	for k in [["wallpaper_rose_floral", 1], ["floor_honey_planks", 1], ["aquarium_large", 1], ["bug_house", 1], ["curtains", 2]]:
		HousingDecor.take(String(k[0]), int(k[1]))   # shot props only: keep the storage counts the checks expect
	await wait(0.3)

func _shots_showcase(pid: int, pc: Vector3, gr_u: String, bh_u: String) -> void:
	# put the starter room back together for the wallpaper / tabletop shot
	var centre := HouseView.origin_of(pid) + Vector3(2.25, 0, 2.25)
	HousingDecor.add("aquarium_large", 1)
	farm.place_building(pid, "aquarium_large", centre + Vector3(-0.6, 0, 1.6), 180.0, true)
	for x in [["table", Vector3(1.2, 0, -0.35), 0.0], ["chair", Vector3(0.42, 0, -0.35), 90.0], ["lamp", Vector3(1.62, 0, -1.62), 0.0],
			["rug_pattern", Vector3(0.25, 0, 0.45), 0.0], ["dresser", Vector3(0.72, 0, -1.66), 0.0], ["curtains", Vector3(0.0, 0, -1.92), 180.0]]:
		HousingDecor.add(String(x[0]), 1)
		farm.place_building(pid, String(x[0]), centre + x[1], float(x[2]), true)
	await frames(3)
	var aq_u: String = uids_of(pid, "aquarium_large")[0]
	housing.set_showcase(pid, aq_u, ["koi", "minnow", "salmon", "moonfish", "bass"])
	await frames(3)
	for s in get_tree().get_nodes_in_group("housing_showcase"): s.always_animate = true
	me.global_position = centre + Vector3(0.9, HouseKit.FLOOR_Y, 0.6)
	me.rotation.y = PI * 0.75
	await wait(1.5)
	look(centre + Vector3(0.4, 1.65, -0.6), centre + Vector3(-0.6, 0.95, 1.6))
	await wait(0.8)
	await snap("/tmp/hv24_aquarium_room.png")
	var g := node_of(pid, gr_u)
	me.global_position = g.global_position + Vector3(1.0, 0, 2.2)
	await wait(1.0)
	look(g.global_position + Vector3(-1.2, 1.7, 4.6), g.global_position + Vector3(0, 1.3, 0))
	await wait(1.0)
	await snap("/tmp/hv24_aquarium_grand.png")
	var b := node_of(pid, bh_u)
	me.global_position = b.global_position + Vector3(0.2, 0, 0.4)
	await wait(1.0)
	look(b.global_position + Vector3(0.0, 1.7, 4.4), b.global_position + Vector3(0, 1.1, 0))
	await wait(1.0)
	await snap("/tmp/hv24_bughouse.png")
