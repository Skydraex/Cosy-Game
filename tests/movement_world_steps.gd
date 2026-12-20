extends RefCounted
## Movement specialist, in the REAL world: camera before/after frames next to village buildings (ENV_BRIEF 2.1) and the
## deep-water rescue at the lake (playtest P23).
##   tools/godot.sh --shot /tmp/mvw_end.png 5 --script=res://tests/movement_world_steps.gd
static func run(tree: SceneTree) -> void:
	var smoke = tree.root.get_node("SmokeTest")
	var p = Net.local_player()
	if p == null:
		print("[mvw] NO LOCAL PLAYER")
		return
	var cam = p.camera
	# stand a few metres in front of the nearest building-like thing north of the spawn, looking at it
	p.teleport_to(p.nearest_standable(Vector3(6, 0, 4)))
	await tree.create_timer(0.5).timeout
	for view in [["before", -18.0, 7.5], ["after", -9.0, 5.5]]:
		for yaw_deg in [0.0, 70.0]:
			cam.yaw = deg_to_rad(yaw_deg)
			p._yaw = cam.yaw
			p._target_yaw = cam.yaw
			cam.pitch = deg_to_rad(view[1])
			cam._zoom_target = view[2]
			cam.zoom = view[2]
			cam._arm_len = view[2]
			await tree.create_timer(0.8).timeout
			print("[mvw] camera %s yaw %d: height above feet %.2f m, distance %.2f m" % [view[0], int(yaw_deg), cam.cam.global_position.y - p.global_position.y, cam.cam.global_position.distance_to(p.global_position)])
			await smoke.snap("/tmp/mvw_cam_%s_%d.png" % [view[0], int(yaw_deg)])
	# lake: drop the player into the middle, as in the playtest
	var reasons: Array = []
	p.rescued.connect(func(r): reasons.append(r))
	var lake: Vector3 = Layout.LAKE.center
	var world = p._world
	print("[mvw] lake centre bed %.2f, water %.2f, is_water=%s" % [world.height_at(lake.x, lake.z), Layout.WATER_Y, str(world.is_water(lake.x, lake.z))])
	p.teleport_to(Vector3(lake.x, Layout.WATER_Y - 0.6, lake.z))
	await tree.create_timer(2.5).timeout
	var q: Vector3 = p.global_position
	print("[mvw] after falling in the lake: rescued=", reasons, " at ", q, " moved ", q.distance_to(lake), " m, is_water=", world.is_water(q.x, q.z), " on_floor=", p.is_on_floor())
	print("[mvw] %s lake rescue" % ("PASS" if ("water" in reasons and not world.is_water(q.x, q.z)) else "FAIL"))
	cam.yaw = atan2(-(lake.x - q.x), -(lake.z - q.z))
	await tree.create_timer(0.6).timeout
	await smoke.snap("/tmp/mvw_lake_shore.png")
	# walk into the lake by real input: must stop / wade, never get trapped
	reasons.clear()
	Input.action_press("move_forward")
	await tree.create_timer(6.0).timeout
	Input.action_release("move_forward")
	await tree.create_timer(1.0).timeout
	q = p.global_position
	print("[mvw] after walking at the lake 6 s: at ", q, " rescued=", reasons, " wading=", p._is_wading(q), " deep=", p._in_deep_water(q))
	# and back out by real input
	cam.yaw += PI
	Input.action_press("move_forward")
	await tree.create_timer(4.0).timeout
	Input.action_release("move_forward")
	var q2: Vector3 = p.global_position
	print("[mvw] %s walk back out of the shallows (now at %s, is_water=%s)" % ["PASS" if not world.is_water(q2.x, q2.z) else "FAIL", str(q2), str(world.is_water(q2.x, q2.z))])
	# Unstuck from the Esc menu path
	var at: Vector3 = p.global_position
	p.unstuck()
	await tree.create_timer(1.2).timeout
	print("[mvw] %s unstuck moved %.1f m to %s" % ["PASS" if p.global_position.distance_to(at) > 1.5 and p.is_on_floor() else "FAIL", p.global_position.distance_to(at), str(p.global_position)])
