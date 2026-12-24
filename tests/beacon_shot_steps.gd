extends RefCounted
## AD r99 quest beacon check: day (13:00) and night (21:30) frames of the waypoint at the Great Hearth, then walk onto the
## marker and confirm the beacon leaves the hearth (step done) and hides when nothing is tracked.
##   HV_HEAVY=1 tools/godot.sh --shot /tmp/beacon_end.png 4 --script=res://tests/beacon_shot_steps.gd
static func run(tree: SceneTree) -> void:
	var smoke = tree.root.get_node("SmokeTest")
	var hud = null
	for i in 360:
		hud = tree.root.get_node_or_null("Main/WorldRoot/HUD")
		if hud != null and Net.local_player() != null: break
		await tree.create_timer(0.5).timeout
	if hud == null:
		print("[beacon] FAIL no hud"); return
	var q = _find(tree.root.get_node("Main"))
	if q == null:
		print("[beacon] FAIL no quest manager"); return
	var me = Net.local_player()
	await tree.create_timer(3.0).timeout
	var wp = q.waypoint_position()
	print("[beacon] tracked=", q.tracked_id(), " wp=", wp)
	if not (wp is Vector3):
		print("[beacon] FAIL no waypoint"); return
	# stand 7 m off the marker, to the side of the hearth (not through the fountain at the plaza centre), and look at it
	var inward := Vector3(-wp.x, 0, -wp.z).normalized()
	var side := Vector3(-inward.z, 0, inward.x)
	var stand: Vector3 = Vector3(wp.x, 0, wp.z) + side * 6.5 + inward * 2.5
	me.global_position = Vector3(stand.x, wp.y + 0.5, stand.z)
	var d: Vector3 = wp - stand
	if me.has_method("face_now"): me.face_now(wp)
	if "camera" in me and me.camera: me.camera.yaw = atan2(-d.x, -d.z) - 0.22      # marker right of the player's head, not behind it
	for t in [[13 * 60, "/tmp/beacon_day.png"], [21 * 60 + 30, "/tmp/beacon_night.png"]]:
		GameState.set_time(GameState.day(), t[0])
		await tree.create_timer(3.0).timeout
		var b = q.beacon
		print("[beacon] t=", t[0], " visible=", b.visible, " gem_y=", b._gem.position.y, " at=", b.global_position,
			" pillar_alpha=%.2f ring_alpha=%.2f" % [float(b._pillar_mat.get_shader_parameter("alpha")), float(b._ring_mat.get_shader_parameter("alpha"))])
		await smoke.snap(t[1])
	# walk onto the marker: the visit step completes and the beacon moves on to Orrin
	me.global_position = Vector3(wp.x, wp.y + 0.5, wp.z)
	await tree.create_timer(2.0).timeout
	var qid: String = q.tracked_id()
	var nxt = q.waypoint_position()
	var moved: bool = nxt == null or Vector2(nxt.x - wp.x, nxt.z - wp.z).length() > 3.0
	print("[beacon] after visit: obj0_done=", q.objective_done(qid, 0) if qid != "" else "-", " next_wp=", nxt,
		" ", "OK moved off hearth" if moved else "FAIL still at hearth")
	# no target -> a beacon fades out (fresh instance so the manager's poll can't retarget it)
	var b2 = load("res://src/quests/quest_beacon.gd").new()
	tree.root.add_child(b2)
	b2.set_target(wp)
	await tree.create_timer(1.5).timeout
	var was: bool = b2.visible
	# AD r101: the beam fades out inside ~5 m of the player
	var mp: Vector3 = me.global_position
	b2.set_target(Vector3(mp.x + 1.6, mp.y, mp.z))
	await tree.create_timer(1.0).timeout
	var pa := float(b2._pillar_mat.get_shader_parameter("alpha"))
	print("[beacon] near 1.6 m: pillar_alpha=%.2f %s" % [pa, "OK faded" if pa < 0.05 else "FAIL beam still on"])
	b2.set_target(null)
	await tree.create_timer(1.5).timeout
	print("[beacon] fade: shown_before=", was, " hidden_after=", not b2.visible, " ", "OK" if was and not b2.visible else "FAIL")
	b2.queue_free()

static func _find(n: Node):
	if "beacon" in n and n.has_method("waypoint_position"): return n
	for c in n.get_children():
		var r = _find(c)
		if r != null: return r
	return null
