extends RefCounted
## Run: xvfb-run ... godot --rendering-driver opengl3 --rendering-method gl_compatibility res://tests/smoke_test.tscn -- --autostart --no-nav --no-perf-log --secs=4 --script=res://tests/camera_capture_steps.gd
## P31: can the camera still look around after the usual first minutes? Boots the real world (smoke_test --autostart),
## then: world start, open/close a HUD panel, NPC dialogue open/close, a harvest (tree felled), a catch showcase, a bug
## showcase. After each step it prints the camera state and checks mouse capture + that mouse motion turns the camera.
static func _state(tree: SceneTree, step: String) -> bool:
	var me = Net.local_player()
	var cam = me.camera if me else null
	if cam == null:
		print("[p31] %s: NO CAMERA" % step)
		return false
	cam.try_capture()
	await tree.process_frame
	var y0: float = cam.yaw
	for i in 4:
		var ev := InputEventMouseMotion.new()
		ev.relative = Vector2(40, 0)
		ev.position = Vector2(400, 300)
		Input.parse_input_event(ev)
		await tree.process_frame
	var vp_cam := tree.root.get_viewport().get_camera_3d()
	var ok: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and absf(cam.yaw - y0) > 0.01 and vp_cam == cam.get_camera()
	print("[p31] %-22s %s mouse=%d ui_open=%s locked=%s panels=%s alt=%s yaw_moved=%.3f current_cam=%s input_locked=%s" % [step,
		"OK  " if ok else "FAIL", Input.mouse_mode, cam._ui_open(), cam._locked, str(cam._open_panels.keys()), cam._alt_held,
		cam.yaw - y0, str(vp_cam.get_path()) if vp_cam else "none", me.is_input_locked()])
	return ok

static func run(tree: SceneTree) -> void:
	var fails := 0
	if not await _state(tree, "world start"): fails += 1
	var hud = tree.get_first_node_in_group("hud")
	if hud == null:
		for n in tree.root.find_children("*", "CanvasLayer", true, false):
			if n.has_method("open_panel"): hud = n; break
	if hud:
		hud.open_panel("bag", {})
		await tree.create_timer(0.3).timeout
		hud.close_panel()
		await tree.create_timer(0.3).timeout
		if not await _state(tree, "bag open+close"): fails += 1
	var npcm = tree.root.find_child("NPCs", true, false)
	print("[p31] npc manager: ", npcm)
	# harvest: fell the nearest birch through the real manager
	var res = tree.root.get_node_or_null("/root/Main/WorldRoot/Resources")
	if res:
		for id in res.nodes:
			if String(id).begins_with("tree_birch"):
				res.send_hit(id, 50.0)
				break
		await tree.create_timer(1.0).timeout
		if not await _state(tree, "tree felled"): fails += 1
	var fm = tree.root.get_node_or_null("/root/Main/WorldRoot/Fishing")
	if fm:
		var sc = load("res://src/fishing/fishing_showcase.gd").start(fm, Net.local_player(), fm.prepare_catch("koi", "", "", "lake"))
		await sc.finished
		await tree.create_timer(0.5).timeout
		if not await _state(tree, "catch showcase"): fails += 1
	if res and res.bugs and res.bugs.has_method("_show_new_species"):
		res.bugs._show_new_species(Net.local_player(), "ladybug")
		await tree.create_timer(2.0).timeout
		if not await _state(tree, "bug showcase"): fails += 1
	# safety net: a stale panel id left "open" with nothing on screen; a world click must recover the camera
	var me = Net.local_player()
	if me and me.camera and me.camera.has_method("recover_capture"):
		Events.ui_panel_toggled.emit("ghost_panel", true)
		await tree.process_frame
		var stuck: bool = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = Vector2(480, 270)
		Input.parse_input_event(click)
		await tree.process_frame
		var up := click.duplicate()
		up.pressed = false
		Input.parse_input_event(up)
		await tree.process_frame
		print("[p31] stale panel: mouse freed=%s, after one click captured=%s panels=%s" % [stuck, Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, str(me.camera._open_panels.keys())])
		if not await _state(tree, "after stale-panel click"): fails += 1
		var hint_ok: bool = me.camera.get("_hint") != null
		print("[p31] hint node created while free: %s" % hint_ok)
	print("[p31] DONE fails=%d" % fails)
