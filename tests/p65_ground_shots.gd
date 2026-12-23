extends RefCounted
## P65 / AD r83: two gameplay-camera frames on the real map (Forward+): a cliff foot with rock/ore nodes and a meadow,
## with the player for scale.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1600x900x24" /home/claude/tools/godot.bin --audio-driver Dummy \
##     --path <copy> --rendering-driver vulkan --rendering-method forward_plus --resolution 1600x900 res://tests/smoke_test.tscn -- \
##     --autostart --secs=1 --shot=/tmp/p65_x.png --script=res://tests/p65_ground_shots.gd --out=/tmp/p65

static func run(tree: SceneTree) -> void:
	var out := "/tmp/p65"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var res = null
	var w = null
	var me: Node3D = null
	for i in 240:     # the world builds in stages: wait up to ~2 min
		res = tree.root.get_node_or_null("Main/WorldRoot/Resources")
		w = tree.root.get_node_or_null("Main/WorldRoot/World")
		me = Net.local_player()
		if res and w and me and "nodes" in res and not res.nodes.is_empty():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(3.0).timeout
	var hud = tree.root.get_node_or_null("Main/WorldRoot/HUD")
	if hud:
		hud.visible = false
	if res == null or w == null or me == null:
		print("[p65] world not ready")
		return
	# cliff foot: the rock node with the most rock/ore neighbours within 25 m that has climbable rock within 15 m
	var best = null
	var best_score := -1
	var rocks: Array = []
	for id in res.nodes:
		var n = res.nodes[id]
		if String(n.kind).begins_with("rock_"):
			rocks.append(n)
	for n in rocks:
		var p: Vector3 = n.global_position
		var cliff := false
		for r in [6.0, 10.0, 15.0]:
			for i in 8:
				var a := i * TAU / 8.0
				if w.gen.climbable_at(p.x + cos(a) * r, p.z + sin(a) * r):
					cliff = true
		if not cliff:
			continue
		var c := 0
		for o in rocks:
			if o != n and o.global_position.distance_to(p) < 25.0:
				c += 1
		if c > best_score:
			best_score = c
			best = n
	if best:
		await _frame(tree, me, best.global_position, out + "/p65_cliff_foot.png", "P65 cliff foot: %s + %d rock/ore within 25 m" % [best.kind, best_score])
	# meadow: a wildflower patch with no rock within 40 m
	for id in res.nodes:
		var n = res.nodes[id]
		if String(n.kind) != "flower":
			continue
		var clear := true
		for o in rocks:
			if o.global_position.distance_to(n.global_position) < 40.0:
				clear = false
				break
		if clear:
			await _frame(tree, me, n.global_position, out + "/p65_meadow.png", "P65 meadow: wildflowers, no rock within 40 m")
			break
	print("[p65] done")

static func _frame(tree: SceneTree, me: Node3D, target: Vector3, path: String, caption: String) -> void:
	var w = tree.root.get_node_or_null("Main/WorldRoot/World")
	# stand 3.5 m from the target on the side facing the open ground, then a gameplay-like camera 6 m behind
	var best_dir := Vector3(1, 0, 0)
	var best_h := INF
	for i in 12:
		var a := i * TAU / 12.0
		var d := Vector3(cos(a), 0, sin(a))
		var q := target + d * 3.5
		if w.is_water(q.x, q.z):
			continue
		var h := absf(float(w.height_at(q.x, q.z)) - target.y)
		if h < best_h:
			best_h = h
			best_dir = d
	var stand := target + best_dir * 2.6
	stand.y = float(w.height_at(stand.x, stand.z)) + 0.05
	me.global_position = stand
	if me.has_method("face_towards"):
		me.face_towards(target)
	# camera off to the side (90 deg from the player-target line), 6.5 m out and 2.2 m up, so both are in frame
	var side := best_dir.cross(Vector3.UP).normalized()
	var mid := (target + stand) * 0.5
	var cam := Camera3D.new()
	tree.root.add_child(cam)
	var back := mid + side * 6.5 + best_dir * 2.0
	back.y = maxf(float(w.height_at(back.x, back.z)), mid.y) + 2.2
	cam.global_position = back
	cam.look_at(mid + Vector3(0, 0.6, 0))
	cam.fov = 58.0
	cam.make_current()
	var cl := CanvasLayer.new()
	cl.layer = 120
	var l := Label.new()
	l.text = caption
	l.position = Vector2(14, 10)
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04))
	l.add_theme_constant_override("outline_size", 8)
	cl.add_child(l)
	tree.root.add_child(cl)
	for i in 90:
		await tree.process_frame
	await RenderingServer.frame_post_draw
	tree.root.get_viewport().get_texture().get_image().save_png(path)
	print("[p65] saved ", path)
	cl.queue_free()
	cam.queue_free()
