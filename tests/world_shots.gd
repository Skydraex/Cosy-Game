extends SceneTree
## Lightweight World-only screenshot tour (no players/NPCs/UI) — keeps memory low on shared machines.
## xvfb-run ... godot --path . -s res://tests/world_shots.gd -- --views=village,lake  -> /tmp/w_<view>.png
const STEPS := preload("res://tests/world_steps.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--views="):
			only = a.substr(8).split(",")
	var cam := Camera3D.new()
	cam.far = 2000.0
	cam.fov = 60.0
	root.add_child(cam)
	for key in STEPS.VIEWS:
		if only.size() > 0 and not only.has(key):
			continue
		var v: Array = STEPS.VIEWS[key]
		cam.current = true
		cam.global_position = v[0]
		cam.look_at(v[1], Vector3.UP)
		w.sky.force_hour(v[2])
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/w_%s.png" % key)
		print("[world_shots] saved ", key)
	quit()
