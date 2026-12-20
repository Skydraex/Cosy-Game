extends RefCounted
## Screenshot steps for the home plot (DESIGN v12):
##   tools/godot.sh --shot /tmp/home_arrive.png 6 --script=res://tests/home_steps.gd
## Shots: /tmp/home_arrive.png (just through the gate, looking at the house), /tmp/home_gate.png (from the plot, looking
## back at the return gate and the Visiting Board), /tmp/home_wide.png (from the house side over the build area).
static func run(tree: SceneTree) -> void:
	var home := tree.root.get_node_or_null("Main/WorldRoot/Home")
	var me := Net.local_player()
	if home == null or me == null:
		print("[home_steps] no Home part or no player")
		return
	GameState.set_time(GameState.day(), 10 * 60)
	home.go_home()
	var t := 0.0
	while (home.current_pid() < 0 or home.is_travelling()) and t < 15.0:
		await tree.create_timer(0.25).timeout
		t += 0.25
	var pid: int = home.current_pid()
	print("[home_steps] pid=%d pos=%s" % [pid, me.global_position])
	if pid < 0: return
	var c: Vector3 = Layout.plot_center(pid)
	var farm := tree.root.get_node_or_null("Main/WorldRoot/Farm")
	if farm:
		Inventory.add("garden_bed", 2)
		farm.place_building(pid, "garden_bed", Layout.tile_center(pid, 4, 11), 0, true)
		farm.place_building(pid, "garden_bed", Layout.tile_center(pid, 11, 11), 0, true)
	await tree.create_timer(2.0).timeout
	await _look(tree, me, c + Vector3(0, 0, 21.0), 0.0)
	await _snap(tree, "/tmp/home_far.png")
	await _look(tree, me, c + Vector3(-2.0, 0, 11.0), PI)
	await _snap(tree, "/tmp/home_gate.png")
	await _look(tree, me, c + Vector3(9.0, 0, -4.0), PI * 0.75)
	await _snap(tree, "/tmp/home_wide.png")
	await _look(tree, me, c + Vector3(0, 0, 19.5), 0.0)

static func _look(tree: SceneTree, me: Node3D, pos: Vector3, yaw: float) -> void:
	me.global_position = pos + Vector3(0, 0.05, 0)
	me.rotation.y = yaw
	me.set("_yaw", yaw)
	me.set("_target_yaw", yaw)
	var cam = me.get("camera")
	if cam:
		cam.yaw = yaw
		cam.snap()
	await tree.create_timer(1.2).timeout

static func _snap(tree: SceneTree, path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := tree.root.get_viewport().get_texture().get_image()
	if img: img.save_png(path)
	print("[home_steps] saved ", path)
