extends RefCounted
## Housing screenshot steps: claim a plot, attach a 5x5 and a 10x10, walk inside, snap views.
##   tools/godot.sh --shot /tmp/h.png 5 --script=res://tests/housing_steps.gd
## Extra shots: /tmp/h_ext.png (exterior), /tmp/h_ghost.png, /tmp/h_in.png (interior cut-away),
##              /tmp/h_night.png (night exterior), /tmp/h_night_in.png, /tmp/h_starter.png

static func run(tree: SceneTree) -> void:
	var smoke = tree.root.get_node("SmokeTest")
	var wr := tree.root.get_node_or_null("Main/WorldRoot")
	var housing = wr.get_node_or_null("Housing") if wr else null
	var farm = wr.get_node_or_null("Farm") if wr else null
	if housing == null:
		push_error("[housing_test] no Housing node")
		return
	var pid := 0
	if farm and farm.has_method("claim_plot"):
		farm.claim_plot(pid)
	else:
		GameState.world.plots[str(pid)] = {"owner": GameState.profile.name, "tiles": {}, "buildings": {}}
		Events.plot_claimed.emit(pid, GameState.profile.name)
	await tree.create_timer(1.5).timeout
	print("[housing_test] my plot ", housing.my_plot_id(), " house ", housing.house_data(pid).keys())
	var me: Node3D = housing.local_player()
	var o: Vector3 = HouseView.origin_of(pid)
	# --- starter close-up (free camera)
	var cam := Camera3D.new()
	cam.fov = 55
	wr.add_child(cam)
	if me: me.global_position = o + Vector3(2.25, 0, 9.0)
	_look(cam, o + Vector3(-3.5, 3.2, 12.5), o + Vector3(2.25, 2.0, 2.25))
	cam.current = true
	await tree.create_timer(0.6).timeout
	await smoke.snap("/tmp/h_starter.png")
	# --- materials + blueprints
	for id in ["blueprint_room_5x5", "blueprint_room_10x10"]:
		Inventory.add(id, 1)
	for k in {"plank": 200, "stone": 200, "oak_log": 60, "iron_bar": 20}.keys():
		Inventory.add(k, {"plank": 200, "stone": 200, "oak_log": 60, "iron_bar": 20}[k])
	# --- attach a 5x5 to the east of the starter
	housing.enter_attach_mode("blueprint_room_5x5")
	housing.attach.cursor_override = o + Vector3(8.0, 0, 3.5)
	housing.attach._update(1.0)
	print("[housing_test] 5x5 candidate ", housing.attach.cand)
	_look(cam, o + Vector3(-6, 9, 22), o + Vector3(5, 1.5, 3))
	await tree.create_timer(0.3).timeout
	await smoke.snap("/tmp/h_ghost.png")
	await housing.attach.try_build()
	await tree.create_timer(1.6).timeout
	# --- attach a 10x10 south of the 5x5
	housing.enter_attach_mode("blueprint_room_10x10")
	housing.attach.cursor_override = o + Vector3(3.0, 0, 15.0)
	housing.attach._update(1.0)
	print("[housing_test] 10x10 candidate ", housing.attach.cand)
	await housing.attach.try_build()
	await tree.create_timer(2.0).timeout
	housing.exit_attach_mode()
	var h: Dictionary = housing.house_data(pid)
	print("[housing_test] rooms ", h.rooms.keys(), " doors ", h.doors)
	print("[housing_test] bounds ", housing.get_house_bounds(pid).size(), " door ", housing.get_house_door(pid))
	# --- exterior
	_look(cam, o + Vector3(-14, 13, 40), o + Vector3(4, 1, 12))
	await tree.create_timer(0.5).timeout
	await smoke.snap("/tmp/h_ext.png")
	# --- walk inside the 10x10 and use the player's own camera
	var big: Vector3 = Vector3.ZERO
	for r in housing.view(pid).rooms.values():
		if r.size == 10: big = r.global_position
	if me:
		me.global_position = big + Vector3(-2, 0.3, 2)
		var pc = me.get("camera")
		if pc:
			pc.yaw = 0.35
			pc.pitch = deg_to_rad(-38)
			pc._zoom_target = 9.0
			pc.zoom = 9.0
			pc.snap()
			pc.get_camera().current = true
	await tree.create_timer(1.5).timeout
	print("[housing_test] inside? ", housing.is_inside(me.global_position) if me else false)
	await smoke.snap("/tmp/h_in.png")
	# starter interior
	if me:
		me.global_position = o + Vector3(2.25, 0.3, 2.6)
		var pc = me.get("camera")
		if pc:
			pc.yaw = 0.2
			pc.pitch = deg_to_rad(-45)
			pc._zoom_target = 7.0
			pc.snap()
	await tree.create_timer(1.5).timeout
	await smoke.snap("/tmp/h_in_starter.png")
	# --- night
	GameState.set_time(GameState.day(), 22 * 60)
	await tree.create_timer(2.0).timeout
	await smoke.snap("/tmp/h_night_in.png")
	if me: me.global_position = o + Vector3(2.25, 0, 30)
	_look(cam, o + Vector3(-10, 6, 30), o + Vector3(3, 2, 8))
	cam.current = true
	await tree.create_timer(1.5).timeout
	await smoke.snap("/tmp/h_night.png")

static func _look(cam: Camera3D, from: Vector3, to: Vector3) -> void:
	cam.global_position = from
	cam.look_at(to, Vector3.UP)
