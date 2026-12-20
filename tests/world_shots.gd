extends SceneTree
## Lightweight World-only screenshot tour (no players/NPCs/UI) — keeps memory low on shared machines.
## xvfb-run ... godot --path . -s res://tests/world_shots.gd -- --views=village,lake  -> /tmp/w_<view>.png
const STEPS := preload("res://tests/world_steps.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	# 1.86 m scale figures (the player's height) so shots show buildings and props against a person
	for spot in [["fountain", Vector3(1.6, 0, 1.2)], ["bakery_door", Vector3.ZERO], ["home_gate", Vector3(1.0, 0, 0.6)], ["lake_cottage_door", Vector3(1.2, 0, 1.5)], ["tavern_door", Vector3.ZERO]]:
		if not w.markers().has(spot[0]):
			continue
		var fig := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.23
		cap.height = 1.86
		var fm := StandardMaterial3D.new()
		fm.albedo_color = Color(0.93, 0.45, 0.4)
		cap.material = fm
		fig.mesh = cap
		var fp: Vector3 = w.get_marker(spot[0]) + spot[1]
		fig.position = Vector3(fp.x, w.height_at(fp.x, fp.z) + 0.93, fp.z)
		root.add_child(fig)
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
	_mem_report()
	quit()

func _mem_report() -> void:
	var hwm := ""
	var out := []
	if OS.execute("grep", ["-E", "VmHWM|VmRSS", "/proc/%d/status" % OS.get_process_id()], out) == 0 and out.size() > 0:
		hwm = String(out[0]).replace("\t", " ").replace("\n", "  ")
	print("[world_shots] mem static=%.0fMB peak=%.0fMB video=%.0fMB tex=%.0fMB buf=%.0fMB | %s" % [
		OS.get_static_memory_usage() / 1048576.0, OS.get_static_memory_peak_usage() / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0, hwm])
