extends SceneTree
## Forward+ evidence shots for the QA sweep report (World-only boot + the 1.86 m CharacterModel as a scale figure).
##   xvfb-run -a -s "-screen 0 1280x720x24" /home/claude/tools/godot.bin --audio-driver Dummy --path <repo> \
##     --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 \
##     -s res://tests/qa_shots.gd -- --qa-shots=/tmp/qa_shots.json --qa-shot-dir=/tmp/qa_shots
## qa_shots.json: [{"name": "f01_tree_crown", "at": [x, y, z], "dist": 6.0, "up": 2.0, "yaw": 0.0, "fig": true, "hour": 12.5}]
## World-only: resource nodes, NPCs and pets are not in these frames (the sweep JSON carries those positions).

var w: Node3D
var cam: Camera3D
var fig: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var src := "/tmp/qa_shots.json"
	var out := "/tmp/qa_shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--qa-shots="): src = a.substr(11)
		if a.begins_with("--qa-shot-dir="): out = a.substr(14)
	DirAccess.make_dir_recursive_absolute(out)
	var list = JSON.parse_string(FileAccess.get_file_as_string(src))
	if not (list is Array):
		print("[qa_shots] no shot list at ", src)
		quit(1)
		return
	w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	cam = Camera3D.new()
	cam.far = 1500.0
	cam.fov = 55.0
	root.add_child(cam)
	cam.current = true
	fig = load("res://src/player/character_model.gd").new()
	root.add_child(fig)
	if fig.has_method("play"): fig.play("idle")
	await process_frame
	for s in list:
		var at := Vector3(s.at[0], s.at[1], s.at[2])
		if bool(s.get("ground", false)): at.y = w.height_at(at.x, at.z) + float(s.at[1])     # at[1] = height above the terrain
		var yaw := float(s.get("yaw", 0.6))
		var dist := float(s.get("dist", 6.0))
		var up := float(s.get("up", 1.8))
		var dir := Vector3(sin(yaw), 0, cos(yaw))
		var cp := at + dir * dist
		cp.y = maxf(w.height_at(cp.x, cp.z) + 0.6, at.y + up)
		cam.global_position = cp
		cam.look_at(at + Vector3(0, float(s.get("look_up", 0.3)), 0), Vector3.UP)
		fig.visible = bool(s.get("fig", true))
		var side := dir.cross(Vector3.UP).normalized()
		var fp := at + side * float(s.get("fig_off", 1.6))
		fp.y = w.height_at(fp.x, fp.z)
		fig.global_position = fp
		fig.rotation.y = yaw
		w.sky.force_hour(float(s.get("hour", 12.5)))
		if w.scenery.get("grass") and w.scenery.grass: w.scenery.grass.fill_now(cam.global_position)
		for i in 10: await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.resize(800, 450, Image.INTERPOLATE_BILINEAR)
		var path := out.path_join(String(s.name) + ".jpg")
		img.save_jpg(path, 0.82)
		print("[qa_shots] saved ", path)
	quit(0)
