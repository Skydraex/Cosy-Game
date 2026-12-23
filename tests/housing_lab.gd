extends Node
## Lightweight housing lab (no full world): real HousingManager + autoloads, a lawn, sun, sky.
## tools/godot.sh --path . res://tests/housing_lab.tscn  (needs a display: run via xvfb-run like --shot)
## Saves /tmp/hl_*.png and quits.

var housing: Node
var cam: Camera3D
var stand_in: Node3D

func _ready() -> void:
	GameState.profile = {"name": "Tester", "appearance": {}}
	GameState.in_game = false
	var main := Node.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	var wr := Node3D.new()
	wr.name = "WorldRoot"
	main.add_child(wr)
	_env(wr)
	housing = load("res://src/housing/housing_manager.gd").new()
	housing.name = "Housing"
	wr.add_child(housing)
	cam = Camera3D.new()
	cam.fov = 50
	wr.add_child(cam)
	cam.current = true
	# a KayKit adventurer for scale, standing in as the local player
	stand_in = load("res://assets/kaykit/characters/Knight.glb").instantiate()
	stand_in.add_to_group("local_player")
	wr.add_child(stand_in)
	for n in ["Knight_Helmet", "1H_Sword", "Badge_Shield", "Rectangle_Shield", "Round_Shield", "Spike_Shield", "1H_Sword_Offhand", "2H_Sword", "Knight_Cape"]:
		var c := stand_in.find_child(n, true, false)
		if c: c.visible = false
	var ap := stand_in.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap and ap.has_animation("Idle"): ap.play("Idle")
	await run()
	get_tree().quit()

func _env(wr: Node3D) -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.45, 0.65, 0.95)
	sm.sky_horizon_color = Color(0.95, 0.85, 0.75)
	sm.ground_horizon_color = Color(0.7, 0.75, 0.6)
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.glow_enabled = true
	we.environment = e
	var ld_path := "res://src/lookdev/lookdev.gd"
	if ResourceLoader.exists(ld_path):
		var ld: Script = load(ld_path)
		if ld.get_script_method_list().any(func(m): return m.name == "environment"):
			we.environment = ld.call("environment")
	wr.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.9, 0.75)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-42, -35, 0)
	wr.add_child(sun)
	if ResourceLoader.exists("res://src/lookdev/lookdev.gd"):
		var ld2: Script = load("res://src/lookdev/lookdev.gd")
		if ld2.get_script_method_list().any(func(m): return m.name == "setup_sun"):
			ld2.call("setup_sun", sun)
			sun.rotation_degrees = Vector3(-38, -35, 0)
	var g := MeshInstance3D.new()
	g.name = "Lawn"
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.66, 0.3)
	g.material_override = gm
	wr.add_child(g)

func snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[lab] saved ", path)

func look(from: Vector3, to: Vector3) -> void:
	cam.global_position = from
	cam.look_at(to, Vector3.UP)

func wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout

## Review shots of the furnished starter room from inside at eye height, evening light, no stand-in character:
##   ... res://tests/housing_lab.tscn -- --interior   -> /tmp/hl_v4_a.png, /tmp/hl_v4_b.png
func run_interior(pid: int, o: Vector3) -> void:
	stand_in.visible = false
	stand_in.global_position = o + Vector3(2.25, HouseKit.FLOOR_Y, 2.6)
	cam.fov = 60
	GameState.set_time(GameState.day(), 19 * 60 + 30)
	var sun := get_tree().root.get_node("Main/WorldRoot/Sun") as DirectionalLight3D
	sun.light_energy = 0.4
	sun.light_color = Color(1.0, 0.72, 0.5)
	sun.rotation_degrees = Vector3(-18, -120, 0)
	var we := get_tree().root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we:
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_energy = 0.5
		we.environment.ambient_light_color = Color(0.7, 0.68, 0.9)   # lavender shadow against the warm lamp/candle pools
		we.environment.tonemap_exposure = 0.82
	housing._update_night(true)
	# the real player body (v2 humanoid), back to the camera; also used to check the sit / lie anchors
	var hero := Node3D.new()
	hero.name = "Hero"
	get_tree().root.get_node("Main/WorldRoot").add_child(hero)
	var cm := CharacterModel.new()
	cm.rotation.y = PI
	hero.add_child(cm)
	var c := o + Vector3(2.25, HouseKit.FLOOR_Y, 2.25)     # room centre on the floor
	var place := func(local: Vector3, face: Vector3, anim: String):
		hero.global_position = c + local
		hero.rotation.y = atan2(-face.x, -face.z)
		cm.play(anim, true)
	# [file, camera (room-local, eye height), look-at, hero position, hero facing, clip]
	var bed := Vector3(-1.28, 0, -0.68)                    # starter bed centre (room-local)
	var shots := [
		["/tmp/hl_v7_a.png", Vector3(-1.75, 1.7, 1.75), Vector3(0.95, 0.95, -1.25), Vector3(0.35, 0, 0.75), Vector3(0.6, 0, -1), "Idle"],
		["/tmp/hl_v7_ceiling.png", Vector3(1.6, 1.45, 1.75), Vector3(-0.9, 2.3, -1.5), Vector3(-0.2, 0, 0.3), Vector3(-0.7, 0, -1), "Idle"],
		# sit: FarmBuilding.seat_front_point() of the chair at (1.2, 0.4) r=180 -> 0.28 m in front (-Z), facing away from the seat
		["/tmp/hl_v7_sit.png", Vector3(0.45, 1.45, 1.65), Vector3(1.2, 0.85, -0.3), Vector3(1.2, 0, 0.12), Vector3(0, 0, -1), "hv/sit_bench_idle"],
		# lie: HouseBed.bed_side_point() -> +0.875 on X from the bed centre, facing away from the bed
		["/tmp/hl_v7_lie.png", Vector3(0.9, 1.9, 1.1), Vector3(-1.2, 0.6, -0.7), bed + Vector3(0.875, 0, -0.22), Vector3(1, 0, 0), "hv/bed_sleep"],
		["/tmp/hl_v7_lie_top.png", bed + Vector3(0.02, 3.2, 0.3), bed + Vector3(0, 0.5, 0.0), bed + Vector3(0.875, 0, -0.22), Vector3(1, 0, 0), "hv/bed_sleep"],
	]
	for sh in shots:
		look(c + sh[1] - Vector3(0, HouseKit.FLOOR_Y, 0), c + sh[2] - Vector3(0, HouseKit.FLOOR_Y, 0))
		place.call(sh[3], sh[4], sh[5])
		await wait(2.5)
		housing.view(pid).set_night(0.85)
		await wait(0.2)
		await snap(sh[0])
	# measure the lying pose on every body build: where the hips/head end up relative to the bed, and which way the chest faces
	var sk: Skeleton3D = cm.skeleton
	var builds: Array = []
	for cat in CharacterModel.get_options().categories:
		if String(cat.id) == "body":
			for op in cat.options: builds.append(String(op.id))
	for b in builds:
		var ap: Dictionary = cm.get_appearance()
		ap["body"] = b
		cm.set_appearance(ap)
		place.call(bed + Vector3(0.875, 0, -0.22), Vector3(1, 0, 0), "hv/bed_sleep")
		look(c + bed + Vector3(0.02, 3.0, 0.3), c + bed + Vector3(0, 0.3, 0.0))
		await wait(2.0)
		await snap("/tmp/hl_v7_lie_%s.png" % b)
		sk = cm.skeleton
		var out := "[lab] lie build=%s" % b
		for bn in ["Hips", "Chest", "Head", "LeftFoot"]:
			var bi := sk.find_bone(bn)
			if bi < 0: continue
			var gt: Transform3D = sk.global_transform * sk.get_bone_global_pose(bi)
			var lp: Vector3 = gt.origin - (c + bed)
			out += " %s=(%.2f,%.2f,%.2f)" % [bn, lp.x, lp.y, lp.z]
			if bn == "Chest":
				out += " chest_x=%s chest_y=%s chest_z=%s" % [gt.basis.x.normalized().snapped(Vector3.ONE * 0.01), gt.basis.y.normalized().snapped(Vector3.ONE * 0.01), gt.basis.z.normalized().snapped(Vector3.ONE * 0.01)]
		print(out)
	# reference: the same bones standing (to tell which chest axis is "front")
	place.call(Vector3(0.3, 0, 0.8), Vector3(0, 0, -1), "Idle")
	await wait(1.0)
	var ci := sk.find_bone("Chest")
	if ci >= 0:
		var g2: Transform3D = sk.global_transform * sk.get_bone_global_pose(ci)
		print("[lab] standing facing -Z: chest_x=%s chest_y=%s chest_z=%s" % [g2.basis.x.normalized().snapped(Vector3.ONE * 0.01), g2.basis.y.normalized().snapped(Vector3.ONE * 0.01), g2.basis.z.normalized().snapped(Vector3.ONE * 0.01)])

func run() -> void:
	var pid := 0
	GameState.world.plots[str(pid)] = {"owner": "Tester", "help": true, "tiles": {}, "buildings": {}}
	Events.plot_claimed.emit(pid, "Tester")
	await wait(1.2)
	var o: Vector3 = HouseView.origin_of(pid)
	# v12 home plots: the house lives in the plot's own instance far from the valley, and since SPEC v24 the host builds the
	# view through Farm's migrate_props (starter furniture becomes Farm buildings). The lab has no Farm, so build the view
	# here from the house data (its baked "furn" list is still there) and move the lawn under the plot.
	var hv: HouseView = housing.view(pid)
	if hv == null or hv.rooms.is_empty():
		housing._view(pid).rebuild(housing.house_data(pid))
		await wait(0.3)
	var lawn := get_tree().root.find_child("Lawn", true, false) as Node3D
	if lawn:
		lawn.global_position = Vector3(o.x, 0.0, o.z)
	print("[lab] house rooms ", housing.view(pid).rooms.keys(), " at ", o)
	if "--interior" in OS.get_cmdline_user_args():
		await run_interior(pid, o)
		return
	print("[lab] house ", housing.house_data(pid).keys(), " my plot ", housing.my_plot_id())
	stand_in.global_position = o + Vector3(3.6, 0, 7.2)
	look(o + Vector3(-3.2, 3.0, 13.0), o + Vector3(2.25, 2.1, 2.5))
	await wait(0.5)
	await snap("/tmp/hl_starter.png")
	for k in {"blueprint_room_5x5": 1, "blueprint_room_10x10": 1, "plank": 300, "stone": 300, "oak_log": 80, "iron_bar": 20}.keys():
		Inventory.add(k, {"blueprint_room_5x5": 1, "blueprint_room_10x10": 1, "plank": 300, "stone": 300, "oak_log": 80, "iron_bar": 20}[k])
	housing.enter_attach_mode("blueprint_room_5x5")
	housing.attach.cursor_override = o + Vector3(8.0, 0, 3.5)
	housing.attach._update(1.0)
	print("[lab] 5x5 cand ", housing.attach.cand)
	look(o + Vector3(-5, 10, 22), o + Vector3(5, 1.5, 3))
	await wait(0.4)
	await snap("/tmp/hl_ghost.png")
	await housing.attach.try_build()
	await wait(0.5)
	await snap("/tmp/hl_building.png")
	await wait(1.5)
	housing.enter_attach_mode("blueprint_room_10x10")
	housing.attach.cursor_override = o + Vector3(3.0, 0, 15.0)
	housing.attach._update(1.0)
	print("[lab] 10x10 cand ", housing.attach.cand)
	await housing.attach.try_build()
	await wait(2.0)
	housing.exit_attach_mode()
	var h: Dictionary = housing.house_data(pid)
	print("[lab] rooms ", h.rooms.keys(), " doors ", h.doors, " bounds ", housing.get_house_bounds(pid).size(), " door ", housing.get_house_door(pid))
	print("[lab] remove r1? '", housing.check_remove(pid, "r1", "Tester"), "' remove r2? '", housing.check_remove(pid, "r2", "Tester"), "' remove r3? '", housing.check_remove(pid, "r3", "Tester"), "'")
	stand_in.global_position = o + Vector3(-6, 0, 30)
	look(o + Vector3(-15, 14, 38), o + Vector3(4, 1, 12))
	await wait(0.6)
	await snap("/tmp/hl_ext.png")
	# inside the 10x10
	var big := Vector3.ZERO
	for r in housing.view(pid).rooms.values():
		if r.size == 10: big = r.global_position
	stand_in.global_position = big + Vector3(-2, HouseKit.FLOOR_Y, 2)
	look(big + Vector3(-3, 11, 13), big + Vector3(-1, 0.5, 0))
	await wait(1.2)
	print("[lab] inside? ", housing.is_inside(stand_in.global_position))
	await snap("/tmp/hl_in.png")
	# inside the 5x5 (fireplace)
	for r in housing.view(pid).rooms.values():
		if r.size == 5:
			stand_in.global_position = r.global_position + Vector3(0.5, HouseKit.FLOOR_Y, 1.0)
			look(r.global_position + Vector3(1.5, 6.5, 7.5), r.global_position + Vector3(0, 0.8, -1.0))
	await wait(1.2)
	await snap("/tmp/hl_in_5.png")
	# inside the starter
	stand_in.global_position = o + Vector3(2.25, HouseKit.FLOOR_Y, 3.4)
	look(o + Vector3(2.0, 7.5, 9.5), o + Vector3(2.25, 0.5, 2.0))
	await wait(1.2)
	await snap("/tmp/hl_in_starter.png")
	# night
	GameState.set_time(GameState.day(), 22 * 60)
	var sun := get_tree().root.get_node("Main/WorldRoot/Sun") as DirectionalLight3D
	sun.light_energy = 0.12
	sun.light_color = Color(0.5, 0.6, 1.0)
	var we := get_tree().root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we:
		we.environment.ambient_light_energy = 0.25
		we.environment.background_energy_multiplier = 0.15
	housing._update_night(true)
	await wait(1.2)
	await snap("/tmp/hl_night_in.png")
	stand_in.global_position = o + Vector3(-6, 0, 28)
	look(o + Vector3(-16, 9, 36), o + Vector3(4, 2, 10))
	await wait(1.2)
	await snap("/tmp/hl_night.png")
