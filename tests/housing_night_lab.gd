extends Node
## P71 night interior with the GAME's lighting stack but without booting the whole valley (a full Forward+ world is
## OOM-killed on the studio box): World's real SkyCycle (sky, sun/moon, ambient, fog) + the RenderDirector autoload's
## grading + Farm + Housing on the Layout plots, the v2 player body standing in the starter room.
##   xvfb-run -a -s "-screen 0 1600x900x24" tools/godot.sh --audio-driver Dummy --rendering-driver vulkan \
##     --rendering-method forward_plus --resolution 1600x900 res://tests/housing_night_lab.tscn
## -> /tmp/hv_night_lamps_on.png, /tmp/hv_night_lamps_off.png (same camera, 21:30) and /tmp/hv_night_outside.png

var farm: Node
var housing: Node
var me: Node3D
var cam: Camera3D

func _ready() -> void:
	get_tree().create_timer(600.0).timeout.connect(func(): get_tree().quit(2))   # watchdog
	GameState.profile = {"name": "Tester", "appearance": {}}
	GameState.new_world("HousingNight")
	Net.host(false)
	Inventory.clear()
	var main := Node.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	var wr := Node3D.new()
	wr.name = "WorldRoot"
	main.add_child(wr)
	var sky := SkyCycle.new()
	wr.add_child(sky)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.55, 0.27)
	g.material_override = gm
	g.position = Layout.plot_center(0) + Vector3(0, -0.01, 0)
	wr.add_child(g)
	farm = load("res://src/farm/farm_manager.gd").new()
	farm.name = "Farm"
	wr.add_child(farm)
	housing = load("res://src/housing/housing_manager.gd").new()
	housing.name = "Housing"
	wr.add_child(housing)
	me = Node3D.new()
	me.name = "Hero"
	me.add_to_group("local_player")
	wr.add_child(me)
	var cm := CharacterModel.new()
	cm.rotation.y = PI
	me.add_child(cm)
	cm.play("Idle", true)
	cam = Camera3D.new()
	cam.fov = 55
	wr.add_child(cam)
	cam.current = true
	GameState.in_game = true
	await get_tree().process_frame
	Net.notify_world_ready()
	for i in 10: await get_tree().process_frame
	await run()
	get_tree().quit()

func snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[night] saved ", path)

func run() -> void:
	var pid := 0
	farm.claim_plot(pid)
	await get_tree().create_timer(1.0).timeout
	var centre: Vector3 = HouseView.origin_of(pid) + Vector3(2.25, 0, 2.25)
	me.global_position = centre + Vector3(-0.9, HouseKit.FLOOR_Y, 1.3)
	me.rotation.y = PI * 0.25
	# AD r90: the old spot (0.25 m off the east wall) caught the east window's pane edge-on as a dark slab at the
	# right edge of every frame; 0.55 m in from both walls, the same view
	cam.global_position = centre + Vector3(1.4, 1.65, 1.4)
	cam.look_at(centre + Vector3(-0.6, 0.8, -1.0), Vector3.UP)
	# AD r90: "a dark rectangle clips into the right edge": list what is right next to the camera
	for b in farm.plot_nodes[pid].buildings.values():
		var d: float = (b.global_position - cam.global_position).length()
		if d < 1.4: print("[night] near cam %.2f m: %s at %s rot %.0f" % [d, b.bid, b.global_position - centre, rad_to_deg(b.rotation.y)])
	# the same room by day (afternoon), to check the shadow shell + mood don't make days gloomy
	GameState.set_time(GameState.day(), 15 * 60)
	housing._update_night(true)
	await get_tree().create_timer(5.0).timeout
	await snap("/tmp/hv_day_room.png")
	GameState.set_time(GameState.day(), 21 * 60 + 30)
	housing._update_night(true)
	for b in farm.plot_nodes[pid].buildings.values(): b.update_light()
	await get_tree().create_timer(6.0).timeout   # sky, exposure, house mood settle
	var rd := get_tree().root.get_node_or_null("RenderDirector")
	print("[night] exposure=%s ambient=%s" % [rd.get("exposure") if rd else "?", (get_tree().root.find_children("*", "SkyCycle", true, false)[0].get("env") as Environment).ambient_light_energy])
	await snap("/tmp/hv_night_lamps_on.png")
	for b in farm.plot_nodes[pid].buildings.values():
		if b.get_node_or_null("LampLight") and b.is_lit(): housing.toggle_light(pid, b.uid)
	await get_tree().create_timer(1.5).timeout
	await snap("/tmp/hv_night_lamps_off.png")
	if "--diag" in OS.get_cmdline_user_args():
		# AD r90 "dark rectangle on the right edge": look straight at the east wall's window from inside
		var keep := cam.global_transform
		cam.global_position = centre + Vector3(-0.4, 1.6, 0.9)
		cam.look_at(centre + Vector3(1.95, 1.5, 0.0), Vector3.UP)
		await get_tree().create_timer(0.5).timeout
		await snap("/tmp/hv_diag_eastwin.png")
		# the old camera spot, turned to look along the east wall at the window edge-on
		cam.global_position = centre + Vector3(1.7, 1.65, 1.75)
		cam.look_at(centre + Vector3(1.95, 1.9, 0.0), Vector3.UP)
		await get_tree().create_timer(0.5).timeout
		await snap("/tmp/hv_diag_edgeon.png")
		cam.global_transform = keep
		# which light keeps a lamps-off room bright? switch them off one by one
		var view: HouseView = housing.view(pid)
		for r in view.rooms.values():
			if r.interior_light: r.interior_light.visible = false
		await get_tree().create_timer(0.5).timeout
		await snap("/tmp/hv_diag_nofill.png")
		var skyc = get_tree().root.find_children("*", "SkyCycle", true, false)[0]
		skyc.sun.visible = false
		await get_tree().create_timer(0.5).timeout
		await snap("/tmp/hv_diag_nomoon.png")
		var env: Environment = skyc.env
		env.ambient_light_energy = 0.0
		await get_tree().create_timer(0.5).timeout
		await snap("/tmp/hv_diag_noamb.png")
		print("[night] sdfgi=%s ssil=%s probes=%d vgi=%d omni=%d" % [env.sdfgi_enabled, env.ssil_enabled,
			get_tree().root.find_children("*", "ReflectionProbe", true, false).size(), get_tree().root.find_children("*", "VoxelGI", true, false).size(),
			get_tree().root.find_children("*", "OmniLight3D", true, false).filter(func(l): return l.visible).size()])
		for l in get_tree().root.find_children("*", "OmniLight3D", true, false):
			if l.visible: print("[night] omni ", l.get_path(), " e=", l.light_energy, " r=", l.omni_range)
		skyc.sun.visible = true
		for r in view.rooms.values():
			if r.interior_light: r.interior_light.visible = true
	for b in farm.plot_nodes[pid].buildings.values():
		if b.get_node_or_null("LampLight") and not b.is_lit(): housing.toggle_light(pid, b.uid)
	me.global_position = centre + Vector3(0.0, 0.0, 7.0)
	# three-quarter view: the front door and the east wall's window (lamps on -> warm panes)
	cam.global_position = centre + Vector3(7.5, 2.2, 7.0)
	cam.look_at(centre + Vector3(0, 1.4, 0), Vector3.UP)
	await get_tree().create_timer(3.0).timeout
	await snap("/tmp/hv_night_outside.png")
	for b in farm.plot_nodes[pid].buildings.values():
		if b.get_node_or_null("LampLight") and b.is_lit(): housing.toggle_light(pid, b.uid)
	await get_tree().create_timer(1.5).timeout
	await snap("/tmp/hv_night_outside_off.png")
