extends RefCounted
## AD r97: one road-mouth view (south arrival, the r87 camera spot at z 29 looking north up the road to the fountain),
## Forward+, to check the lamp post base in place. Run through tests/p65_iso.tscn -- --script=res://tests/roadmouth_shot.gd --out=/tmp/x

static func run(tree: SceneTree) -> void:
	var out := "/tmp/roadmouth"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var w = null
	for i in 240:
		w = tree.root.get_node_or_null("Main/WorldRoot/World")
		if w and Net.local_player():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(3.0).timeout
	var me := Net.local_player()
	if me:
		me.global_position = Vector3(40, float(w.height_at(40, 40)) + 0.05, 40)   # out of the way
	var south: Vector2 = TerrainGen.PATHS["south"][0]
	var dir := south.normalized()
	var mouth := Vector3(dir.x, 0, dir.y) * 17.6
	var cams := [[mouth + Vector3(dir.x, 0, dir.y) * 11.0, "roadmouth_south_13.png"], [mouth + Vector3(dir.x, 0, dir.y) * 5.0, "roadmouth_south_close_13.png"]]
	for c in cams:
		var p: Vector3 = c[0]
		p.y = float(w.height_at(p.x, p.z)) + 1.7
		var cam := Camera3D.new()
		tree.root.add_child(cam)
		cam.global_position = p
		cam.look_at(Vector3(0, 1.4, 0))
		cam.fov = 60.0
		cam.make_current()
		for i in 90:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		tree.root.get_viewport().get_texture().get_image().save_png(out + "/" + String(c[1]))
		print("[roadmouth] saved ", out + "/" + String(c[1]))
		cam.queue_free()
