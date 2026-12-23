extends RefCounted
## P71 review frames in the REAL game (World sky cycle, RenderDirector night grading, Rendering's interior GI): the starter
## room at 21:30 with every lamp on, then with every lamp off, same camera.
##   xvfb-run -a -s "-screen 0 1600x900x24" tools/godot.sh --audio-driver Dummy --rendering-driver vulkan \
##     --rendering-method forward_plus --resolution 1600x900 res://tests/smoke_test.tscn -- --autostart --secs=4 \
##     --shot=/tmp/hv_night_end.png --script=res://tests/housing_night_steps.gd
## -> /tmp/hv_night_lamps_on.png, /tmp/hv_night_lamps_off.png (+ /tmp/hv_night_outside.png: the house from the garden)

static func run(tree: SceneTree) -> void:
	var home: Node = null
	var farm: Node = null
	var housing: Node = null
	var me: Node3D = null
	for i in 240:   # the world may still be building
		home = tree.root.get_node_or_null("Main/WorldRoot/Home")
		farm = tree.root.get_node_or_null("Main/WorldRoot/Farm")
		housing = tree.root.get_node_or_null("Main/WorldRoot/Housing")
		me = Net.local_player()
		if home and farm and housing and me: break
		await tree.create_timer(0.5).timeout
	if home == null or farm == null or housing == null or me == null:
		print("[night] missing parts home=%s farm=%s housing=%s me=%s" % [home, farm, housing, me])
		return
	home.go_home()
	var t := 0.0
	while (home.current_pid() < 0 or home.is_travelling()) and t < 20.0:
		await tree.create_timer(0.25).timeout
		t += 0.25
	var pid: int = home.current_pid()
	print("[night] pid=%d" % pid)
	if pid < 0: return
	GameState.set_time(GameState.day(), 21 * 60 + 30)
	var centre: Vector3 = HouseView.origin_of(pid) + Vector3(2.25, 0, 2.25)
	# stand inside (the room counts as indoors for the grading), facing the bed
	me.global_position = centre + Vector3(-0.9, HouseKit.FLOOR_Y + 0.05, 1.3)
	me.set("_yaw", PI * 0.25)
	me.set("_target_yaw", PI * 0.25)
	me.rotation.y = PI * 0.25
	var cam := Camera3D.new()
	cam.fov = 55
	tree.root.get_node("Main/WorldRoot").add_child(cam)
	cam.global_position = centre + Vector3(1.7, 1.65, 1.75)
	cam.look_at(centre + Vector3(-0.6, 0.8, -1.0), Vector3.UP)
	cam.current = true
	# every lamp on
	for b in farm.plot_nodes[pid].buildings.values():
		if b.get_node_or_null("LampLight") and not b.is_lit(): housing.toggle_light(pid, b.uid)
	housing._update_night(true)
	for b in farm.plot_nodes[pid].buildings.values(): b.update_light()
	await tree.create_timer(6.0).timeout       # sky, exposure and the indoor grade settle
	await _snap(tree, "/tmp/hv_night_lamps_on.png")
	for b in farm.plot_nodes[pid].buildings.values():
		if b.get_node_or_null("LampLight") and b.is_lit(): housing.toggle_light(pid, b.uid)
	await tree.create_timer(2.0).timeout
	await _snap(tree, "/tmp/hv_night_lamps_off.png")
	for b in farm.plot_nodes[pid].buildings.values():
		if b.get_node_or_null("LampLight") and not b.is_lit(): housing.toggle_light(pid, b.uid)
	# from the garden: warm windows at night
	me.global_position = centre + Vector3(0.0, 0.05, 6.5)
	cam.global_position = centre + Vector3(3.5, 2.2, 9.0)
	cam.look_at(centre + Vector3(0, 1.6, 0), Vector3.UP)
	await tree.create_timer(3.0).timeout
	await _snap(tree, "/tmp/hv_night_outside.png")
	var rd := tree.root.get_node_or_null("RenderDirector")
	if rd: print("[night] exposure=%.3f indoors=%.2f" % [float(rd.get("exposure")), float(rd.get("indoors"))])

static func _snap(tree: SceneTree, path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := tree.root.get_viewport().get_texture().get_image()
	if img: img.save_png(path)
	print("[night] saved ", path)
