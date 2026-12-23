extends "res://tests/wall_slide_test.gd"
## Home-plot variant of Systems' P36 wall-slide test (SPEC v24 movable props): boots the full world, goes through the
## Home Gate, then sprints (real input) along
##   - the outside of every house room (all four walls, both directions, 5° and 30° into the wall),
##   - the inside walls of the starter room,
##   - every solid starter prop (bed, chest, dresser, table, chairs, armchair, lamp, bedside table, basket, plants),
##   - the props again after moving each one to a new spot on the lawn (the colliders must follow the prop),
## and asserts the same limits: no 0.1 s window faster than sprint + 5 %, the capsule never inside a collider, no rescues.
##   tools/godot.sh --headless res://tests/home_wall_slide_test.tscn

func _run() -> void:
	get_tree().create_timer(2000.0).timeout.connect(func():   # watchdog: never hold an engine slot if something hangs
		ok(false, "watchdog: test took too long")
		_finish())
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "WallTester", "appearance": {}}
	main.start_host(false, "WallSlideTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	me = Net.local_player()
	world = get_tree().root.get_node_or_null("Main/WorldRoot/World")
	ok(me != null and world != null, "world booted")
	if me == null or world == null: return _finish()
	await wait(2.0)
	var limit: float = float(me.tune.sprint_speed) * 1.05
	var rescues := [0]
	me.rescued.connect(func(_r): rescues[0] += 1)
	var home: Node = get_tree().get_first_node_in_group("home_plots")
	var farm: Node = get_tree().root.get_node_or_null("Main/WorldRoot/Farm")
	var housing: Node = get_tree().root.get_node_or_null("Main/WorldRoot/Housing")
	ok(home != null and farm != null and housing != null, "Home, Farm and Housing exist")
	if home == null or farm == null or housing == null: return _finish()
	home.go_home()
	for i in 80:
		await wait(0.25)
		if int(home.current_pid()) >= 0 and not home.is_travelling(): break
	await wait(2.0)
	var pid := int(home.current_pid())
	ok(pid >= 0, "travelled to the home plot (%d)" % pid)
	if pid < 0: return _finish()
	var view: Node = housing.view(pid)
	ok(view != null and not view.rooms.is_empty(), "starter house built")
	# --- the house, outside
	for rid in view.rooms:
		var rm: Node3D = view.rooms[rid]
		var r: Rect2 = rm.footprint()
		var ax := rm.global_transform.basis.x
		ax.y = 0.0
		await _slide_rect("house_%s_outside" % rid, Vector3(r.get_center().x, 0, r.get_center().y), ax.normalized(), r.size.x * 0.5, r.size.y * 0.5,
			limit, [5.0, 30.0], [1.0, -1.0])
	# --- the starter room, inside: run along each inner wall (0.45 m in from it), turned a little into it
	var rm1: Node3D = view.rooms.values()[0]
	var inner: float = HouseKit.half(int(rm1.size)) - HouseKit.T
	await _slide_inside("house_inside", rm1.global_position, inner, limit)
	# --- every solid prop where it stands, then again after moving it out onto the lawn
	var props := _solid_props(farm, pid)
	ok(props.size() >= 9, "%d solid props on the plot" % props.size())
	for p in props:
		await _slide_prop(farm, pid, p, limit, "in place")
	var c: Vector3 = home.center(pid)
	var i := 0
	for p in props:
		var b: Dictionary = farm.plot_data(pid).buildings.get(p, {})
		if b.is_empty(): continue
		var spot := c + Vector3(-10.0 + (i % 4) * 5.0, 0, 3.0 + (i / 4) * 5.0)
		farm.move_building(pid, p, spot, fposmod(float(b.rot) + 90.0, 360.0))
		i += 1
	await wait(0.5)
	for p in props:
		await _slide_prop(farm, pid, p, limit, "moved")
	ok(rescues[0] == 0, "no rescue / unstuck teleports on the home plot (%d)" % rescues[0])
	ok(worst.speed <= limit, "fastest 0.1 s window on the home plot %.2f m/s (limit %.2f) at %s" % [worst.speed, limit, worst.where])
	_finish()

## Uids of placed objects that have a collider (FarmBuilding child "Body").
func _solid_props(farm: Node, pid: int) -> Array:
	var out := []
	for uid in farm.plot_nodes[pid].buildings:
		var n: Node = farm.plot_nodes[pid].buildings[uid]
		if n.get_node_or_null("Body") is StaticBody3D: out.append(uid)
	return out

func _slide_prop(farm: Node, pid: int, uid: String, limit: float, tag: String) -> void:
	var n: Node3D = farm.plot_nodes[pid].buildings.get(uid, null)
	if n == null: return
	var body := n.get_node_or_null("Body") as StaticBody3D
	var cs: CollisionShape3D = body.get_child(0) if body and body.get_child_count() > 0 else null
	if cs == null or not (cs.shape is BoxShape3D): return
	var g := cs.global_transform
	var sz: Vector3 = (cs.shape as BoxShape3D).size
	var ax := g.basis.x
	ax.y = 0.0
	await _slide_rect("%s(%s)" % [String(n.get("bid")), tag], Vector3(g.origin.x, 0, g.origin.z), ax.normalized(), sz.x * 0.5, sz.z * 0.5,
		limit, [5.0, 30.0], [1.0, -1.0])

## Inside a room: start 0.45 m in from each inner wall and sprint along it, angled 5° / 30° into the wall.
func _slide_inside(label: String, c: Vector3, inner: float, limit: float) -> void:
	var fails_speed := 0
	var fails_in := 0
	for N in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var T := Vector3(-N.z, 0, N.x)
		for sgn in [1.0, -1.0]:
			for ang in [5.0, 30.0]:
				var Tt: Vector3 = T * sgn
				var start: Vector3 = c + N * (inner - 0.45) - Tt * (inner - 0.5)
				var dir: Vector3 = (Tt * cos(deg_to_rad(ang)) + N * sin(deg_to_rad(ang))).normalized()
				var res: Dictionary = await _run_once(start, dir, inner * 2.0 - 1.0)
				var tag := "%s %s %s %d°" % [label, N, "+" if sgn > 0 else "-", int(ang)]
				if res.get("skipped", false):
					print("[wallslide] NOTE %s: start blocked by furniture, skipped" % tag)
					continue
				if res.max_speed > worst.speed:
					worst.speed = res.max_speed
					worst.where = tag
				if res.max_speed > limit:
					fails_speed += 1
					print("[wallslide] NOTE %s: %.2f m/s at %s" % [tag, res.max_speed, res.at])
				if not res.overlaps.is_empty():
					fails_in += 1
					print("[wallslide] NOTE %s: capsule inside %s at %s" % [tag, res.overlaps, res.at_overlap])
	ok(fails_speed == 0, "%s: no speed gain sprinting along the inner walls" % label)
	ok(fails_in == 0, "%s: never inside the walls or furniture" % label)
