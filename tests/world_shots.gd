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
	var frames := 10
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--views="):
			only = a.substr(8).split(",")
		if a.begins_with("--frames="):
			frames = int(a.substr(9))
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
		if w.scenery.grass:
			w.scenery.grass.fill_now(cam.global_position)
		for i in frames:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/w_%s.png" % key)
		print("[world_shots] saved ", key)
	# gameplay-camera frames (ENV_BRIEF checklist): camera close behind a 1.86 m figure, about shoulder height, near level
	var fig2 := MeshInstance3D.new()
	var cap2 := CapsuleMesh.new()
	cap2.radius = 0.23
	cap2.height = 1.86
	var fm2 := StandardMaterial3D.new()
	fm2.albedo_color = Color(0.25, 0.45, 0.85)
	cap2.material = fm2
	fig2.mesh = cap2
	root.add_child(fig2)
	var M: Dictionary = w.markers()
	var gate: Vector3 = M.get("home_gate", Vector3(-47, 0, 7))
	var arrive: Vector3 = M.get("home_gate_arrive", gate + Vector3(3, 0, 0))
	var bdoor: Vector3 = M.get("bakery_door", Vector3(-10, 0, 24))
	var tdoor: Vector3 = M.get("tavern_door", Vector3(-19, 0, 16))
	var GP := {
		"gp_plaza": [Vector3(1.0, 0, 13.5), Vector3(0, 0, 0), 17.3],
		"gp_plaza_night": [Vector3(1.0, 0, 13.5), Vector3(0, 0, 0), 21.5],
		"gp_gate": [gate + (arrive - gate).normalized() * 9.0, gate, 17.6],
		"gp_gate_night": [gate + (arrive - gate).normalized() * 9.0, gate, 21.5],
		"gp_bakery": [bdoor + (Vector3.ZERO - bdoor).normalized() * 5.0, bdoor, 14.0],
		"gp_tavern": [tdoor + (Vector3.ZERO - tdoor).normalized() * 6.0, tdoor, 10.5],
		"gp_meadow": [Vector3(66, 0, 38), Vector3(100, 0, 90), 12.0],
		"gp_lake": [Vector3(-90, 0, 86), Vector3(-125, 0, 115), 16.5],
		"gp_orchard": [Vector3(-52, 0, 14), Vector3(-70, 0, 30), 15.0],
		"gp_green": [Vector3(6, 0, 52), Vector3(15, 0, 70), 11.0],
		"gp_south": [Vector3(-6.5, 0, 44), Vector3(0, 0, 0), 16.0],
	}
	for key in GP:
		if only.size() > 0 and not only.has(key):
			continue
		var gv: Array = GP[key]
		var fpos: Vector3 = gv[0]
		fpos.y = w.height_at(fpos.x, fpos.z)
		var fwd: Vector3 = (gv[1] as Vector3) - fpos
		fwd.y = 0.0
		fwd = fwd.normalized()
		fig2.position = fpos + Vector3(0, 0.93, 0)
		var right := fwd.cross(Vector3.UP)
		var cpos := fpos - fwd * 5.2 + right * 1.1
		cam.global_position = Vector3(cpos.x, maxf(w.height_at(cpos.x, cpos.z), fpos.y) + 2.1, cpos.z)
		cam.look_at(fpos + fwd * 9.0 + Vector3(0, 3.0, 0), Vector3.UP)
		w.sky.force_hour(gv[2])
		if w.scenery.grass:
			w.scenery.grass.fill_now(cam.global_position)
		for i in frames:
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
