extends RefCounted
## UI team, owner P57: build mode CTRL aim reticle, with real key and mouse events.
##   tools/godot.sh --headless res://tests/farm_iso.tscn -- --script=res://tests/ui_build_aim_test.gd
## A dresser is placed on the home plot, a test camera looks at it, build mode (move) is entered, then:
## CTRL tap shows the reticle; pointing at the dresser outlines it and names it; LMB picks it up; LMB on open ground
## drops it there (move request applied); CTRL tap hides the reticle; CTRL hold shows it only while held; Esc leaves.

static var fails := 0
static var passes := 0

static func check(cond: bool, what: String) -> void:
	if cond:
		passes += 1
		print("[ui_aim] PASS ", what)
	else:
		fails += 1
		print("[ui_aim] FAIL ", what)

static func key(root: Window, code: int, down: bool) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.physical_keycode = code
	k.pressed = down
	root.push_input(k, true)

static func move_to(root: Window, pos: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = pos
	root.push_input(m, true)

static func click(root: Window, pos: Vector2) -> void:
	move_to(root, pos)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = pos
		b.global_position = pos
		b.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(b, true)

static func frames(tree: SceneTree, n: int) -> void:
	for i in n: await tree.process_frame

static func run(tree: SceneTree) -> void:
	var root := tree.root
	var farm: FarmManager = load("res://tests/farm_logic.gd").ensure_farm(tree)
	var pid := farm.my_plot_id()
	if pid < 0 and farm.has_method("ensure_home_plot"): pid = farm.ensure_home_plot()
	if pid < 0:
		farm.claim_plot(1)
		pid = 1
	await frames(tree, 5)
	for k in ["log", "plank", "stone", "fiber", "copper_bar"]: Inventory.add(k, 99)
	for i in 4: Skills.add_xp("building", 400)
	var c: Vector3 = FarmManager.plot_center(pid)
	var at := c + Vector3(2, 0, -3)
	var err := farm.check_place(pid, "dresser", at, 0, farm.my_name())
	farm.place_building(pid, "dresser", at, 0, false)
	await frames(tree, 6)
	var uid := ""
	for u in farm.plot_data(pid).buildings:
		if String(farm.plot_data(pid).buildings[u].id) == "dresser": uid = u
	check(uid != "", "dresser placed for the test (check_place: '%s')" % err)
	if uid == "":
		print("[ui_aim] pass=%d fail=%d" % [passes, fails])
		return
	var node: FarmBuilding = farm.plot_nodes[pid].buildings.get(uid)
	# our own camera, looking at the dresser from the front-above
	var cam := Camera3D.new()
	root.get_node("Main/WorldRoot").add_child(cam)
	var centre3 := node.global_transform * node._aabb.get_center()
	cam.global_position = centre3 + Vector3(0, 2.5, 4.5)
	cam.look_at(centre3)          # the dresser sits at the screen centre (works for mouse and captured aiming)
	cam.make_current()
	var me := farm.local_player()
	if me: me.global_position = at + Vector3(0, 0, 3.0)
	await frames(tree, 3)
	var bm: BuildMode = farm.build_mode
	check(farm.enter_build_mode(""), "B menu > Move / remove things enters build mode")
	await frames(tree, 2)
	var aim_px := cam.unproject_position(node.global_transform * node._aabb.get_center())
	move_to(root, aim_px)
	bm.aim_point_override = aim_px     # headless has no real mouse position; clicks and keys below are real events
	# tap CTRL
	key(root, KEY_CTRL, true)
	await frames(tree, 1)
	key(root, KEY_CTRL, false)
	await frames(tree, 4)
	check(bm.aim_on, "CTRL tap turns the aim reticle on")
	var ret: CanvasLayer = bm._reticle
	check(ret != null and ret.visible, "reticle is on screen")
	print("[ui_aim] info aim_px=%s aim_pt=%s view=%s cam=%s aabb=%s hover=%s found=%s mouse_mode=%d" % [str(aim_px), str(bm.aim_screen_point()),
		str(root.get_visible_rect().size), str(root.get_camera_3d() == cam), str(node._aabb), str(bm.hover), str(bm._find_aimed()), Input.mouse_mode])
	check(bm.hover == node, "the object under the reticle is targeted by a 3D ray")
	var outlined := false
	for g in node.model.find_children("*", "GeometryInstance3D", true, false):
		if (g as GeometryInstance3D).material_overlay == bm._outline_mat: outlined = true
	check(outlined, "targeted object gets an outline")
	check(ret != null and ret.target_name() == String(node.entry.get("name", "")), "name card shows '%s'" % (ret.target_name() if ret else ""))
	# pick up with a real click, drop on open ground with a real click
	click(root, aim_px)
	await frames(tree, 3)
	check(bm.carry_uid == uid, "LMB picks the targeted object up")
	check(ret.visible and ret.target_name().begins_with("Moving"), "card says what you are moving")
	var dest := c + Vector3(-3, 0, -3)
	var dest_px := cam.unproject_position(dest)
	move_to(root, dest_px)
	bm.aim_point_override = dest_px
	await frames(tree, 4)
	check(bm.valid, "placement ghost is valid on open ground (%s)" % bm.reason)
	click(root, dest_px)
	await tree.create_timer(1.5).timeout
	var b: Dictionary = farm.plot_data(pid).buildings.get(uid, {})
	check(not b.is_empty() and Vector2(float(b.x), float(b.z)).distance_to(Vector2(dest.x, dest.z)) < 1.0, "LMB drops it where the reticle points (moved to %s)" % str(Vector2(float(b.get("x", 0)), float(b.get("z", 0)))))
	check(bm.carry_uid == "", "carry ends after the drop")
	# tap again: off
	key(root, KEY_CTRL, true)
	await frames(tree, 1)
	key(root, KEY_CTRL, false)
	await frames(tree, 2)
	check(not bm.aim_on and not ret.visible, "CTRL tap again hides the reticle")
	# hold: on while held, off on release
	key(root, KEY_CTRL, true)
	await frames(tree, 2)
	check(bm.aim_on and ret.visible, "holding CTRL shows the reticle")
	await tree.create_timer(0.45).timeout
	key(root, KEY_CTRL, false)
	await frames(tree, 2)
	check(not bm.aim_on and not ret.visible, "releasing a held CTRL hides it")
	var hint: Dictionary = bm._hint_text()
	check("[Ctrl] Aim" in String(hint.get("keys", "")), "build hint lists [Ctrl] Aim")
	key(root, KEY_CTRL, true)
	await frames(tree, 1)
	key(root, KEY_CTRL, false)
	await frames(tree, 1)
	key(root, KEY_ESCAPE, true)
	await frames(tree, 1)
	key(root, KEY_ESCAPE, false)
	await frames(tree, 3)
	check(not bm.active and not ret.visible, "Esc leaves build mode and the reticle goes with it")
	cam.queue_free()
	print("[ui_aim] pass=%d fail=%d" % [passes, fails])
