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
	var frames := 10
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--views="):
			only = a.substr(8).split(",")
		if a.begins_with("--frames="):
			frames = int(a.substr(9))
	# owner's PC renders with MSAA 2x (project setting); --no-ssao / --no-msaa for A/B
	root.msaa_3d = Viewport.MSAA_DISABLED if OS.get_cmdline_user_args().has("--no-msaa") else Viewport.MSAA_2X
	if OS.get_cmdline_user_args().has("--no-ssao") and w.sky and w.sky.env:
		w.sky.env.ssao_enabled = false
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
	# the real player model (default appearance) as the scale figure
	var fig2: Node3D = load("res://src/player/character_model.gd").new()
	root.add_child(fig2)
	if fig2.has_method("play"):
		fig2.play("idle")
	var M: Dictionary = w.markers()
	var gate: Vector3 = M.get("home_gate", Vector3(-47, 0, 7))
	var arrive: Vector3 = M.get("home_gate_arrive", gate + Vector3(3, 0, 0))
	var bdoor: Vector3 = M.get("bakery_door", Vector3(-10, 0, 24))
	var tdoor: Vector3 = M.get("tavern_door", Vector3(-19, 0, 16))
	var GP := {
		"gp_plaza": [Vector3(3.0, 0, 10.0), Vector3(0, 0, 0), 17.3],
		"gp_plaza_night": [Vector3(3.0, 0, 10.0), Vector3(0, 0, 0), 21.5],
		"gp_street": [Vector3(-2.6, 0, 36.0), Vector3(0, 0, 6.0), 16.8],
		"gp_dais": [Vector3(9.0, 0, -5.5), Vector3(0, 0, 0), 15.5],
		"gp_steps": [Vector3(-5.2, 0, 43.0), Vector3(-7.2, 0, 56.0), 16.8],
		"gp_gate": [gate + (arrive - gate).normalized() * 9.0, gate, 17.6],
		"gp_gate_night": [gate + (arrive - gate).normalized() * 9.0, gate, 21.5],
		"gp_bakery": [bdoor + (Vector3.ZERO - bdoor).normalized() * 5.0, bdoor, 14.0],
		"gp_tavern": [tdoor + (Vector3.ZERO - tdoor).normalized() * 6.0, tdoor, 10.5],
		"gp_meadow": [Vector3(162.7, 0, 125.5), Vector3(196.7, 0, 177.5), 12.0],
		"gp_lake": [Vector3(-208.1, 0, 199.2), Vector3(-243.1, 0, 228.2), 16.5],
		"gp_orchard": [Vector3(-61.0, 0, 42.0), Vector3(-71.0, 0, 28.0), 15.0],
		"gp_green": [Vector3(6, 0, 52), Vector3(15, 0, 70), 11.0],
		"gp_south": [Vector3(-6.5, 0, 44), Vector3(0, 0, 0), 16.0],
		# P4 repro (owner: black lines/streaks from the sun, "sketches around everything"): low sun, toward and away from it
		"gp_meadow_lane": [Vector3(34.0, 0, 10.0), Vector3(60.0, 0, 21.0), 15.5],
		"gp_quarry_lane": [Vector3(22.0, 0, -24.0), Vector3(42.0, 0, -44.0), 10.5],
		"gp_path_out": [Vector3(-60.0, 0, 7.5), Vector3(-92.0, 0, 12.0), 11.0],
		"p4_dawn_sun": [Vector3(72, 0, 22), Vector3(150, 0, 12), 6.4],
		"p4_dawn_away": [Vector3(60, 0, 30), Vector3(-20, 0, 40), 6.4],
		"p4_village_dawn": [Vector3(-2.6, 0, 36.0), Vector3(0, 0, 6.0), 6.7],
		"p4_quarry_eve": [Vector3(172.5, 0, -143.5), Vector3(214.5, 0, -186.5), 18.9],
		# P78: fisher pier access (from the bank at the foot of the new steps, looking along the pier)
		"v33_pier": [M.get("pier_landing", Vector3(-196, 0, 172)) + (M.get("pier_landing", Vector3(-196, 0, 172)) - M.get("pier_end", Vector3(-205, 0, 186))).normalized() * 3.0,
			M.get("pier_end", Vector3(-205, 0, 186)), 11.0],
		# SPEC v32 landforms: perches that look back over the village, and a cliff band seen from the valley
		"v32_folly_perch": [Vector3(40, 0, -321), Vector3(0, 0, 0), 16.0],
		"v32_escarpment": [Vector3(349, 0, 60), Vector3(0, 0, 0), 17.0],
		"v32_north_cliff": [Vector3(40, 0, -215), Vector3(40, 0, -330), 10.5],
		# AD r86: the rebuilt waterfall hill from the north shore of the lake
		"r86_waterfall": [Vector3(-284, 0, 190), Vector3(-295, 0, 221), 15.0],
		# AD r84: the kit-skinned north cliff from the gameplay camera at ~30 m and at its foot
		"r84_cliff_30m": [Vector3(40, 0, -268), Vector3(40, 0, -330), 10.5],
		"r84_cliff_foot": [Vector3(28, 0, -293), Vector3(48, 0, -330), 10.5],
		"r84_cliff_30m_b": [Vector3(88, 0, -268), Vector3(88, 0, -330), 10.5],
		# SPEC v33/v35 points of interest
		"poi_watchtower": [Vector3(246, 0, -112), Vector3(265, 0, -125), 15.0],
		"poi_shrine": [Vector3(106, 0, -82), Vector3(117, 0, -93), 16.0],
		"poi_mill": [Vector3(30, 0, -228), Vector3(8, 0, -240), 11.0],
		"poi_stables": [Vector3(48, 0, 40), Vector3(65, 0, 58), 15.0],
		"poi_folly": [Vector3(52, 0, -326), Vector3(40, 0, -322), 17.5],      # on the crest beside the folly
		"poi_overlook": [Vector3(-19, 0, 261), Vector3(-22, 0, 275), 16.5],     # behind the bench, looking over the rail to the river
		"poi_observatory": [Vector3(8, 0, -12), Vector3(-5, 0, -27), 16.0],      # from the plaza
		"poi_obs_deck": [Vector3(-5, 0, -27.5), Vector3(0, 0, 10), 17.0, 8.6],    # from the deck over the village
		"r99_cliff_meadow": [Vector3(88, 0, -262), Vector3(80, 0, -330), 10.5],
		"r99_cliff_path": [Vector3(14, 0, -236), Vector3(34, 0, -318), 11.0],
	}
	for key in GP:
		if only.size() > 0 and not only.has(key):
			continue
		var gv: Array = GP[key]
		var fpos: Vector3 = gv[0]
		fpos.y = float(gv[3]) if gv.size() > 3 else w.height_at(fpos.x, fpos.z)      # optional 4th: stand height (decks)
		var fwd: Vector3 = (gv[1] as Vector3) - fpos
		fwd.y = 0.0
		fwd = fwd.normalized()
		fig2.position = fpos
		fig2.rotation.y = atan2(fwd.x, fwd.z)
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
	if only.has("home_plot"):
		await _home_plot_shot(cam, fig2, frames)
	if OS.get_cmdline_user_args().has("--fps"):
		await _fps_test(w, cam, frames)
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

## Grass cost (producer, v0.2.1): the same plaza-edge gameplay view rendered with the near grass mat on and off.
## Frame time on this box is the software renderer (llvmpipe/lavapipe) and only comparable within one run; draw calls and
## primitives are what carries over to a real GPU.
func _fps_test(w, cam: Camera3D, frames: int) -> void:
	var spots := [[Vector3(-2.6, 0, 36.0), Vector3(0, 0, 6.0)]]      # south street looking into the plaza
	if OS.get_cmdline_user_args().has("--fps-meadow"):
		spots.append([Vector3(162.7, 0, 125.5), Vector3(196.7, 0, 177.5)])
	for spot in spots:
		var fpos: Vector3 = spot[0]
		fpos.y = w.height_at(fpos.x, fpos.z)
		var fwd: Vector3 = ((spot[1] as Vector3) - fpos)
		fwd.y = 0.0
		fwd = fwd.normalized()
		cam.global_position = fpos - fwd * 5.2 + Vector3(0, 2.1, 0)
		cam.look_at(fpos + fwd * 9.0 + Vector3(0, 3.0, 0), Vector3.UP)
		w.sky.force_hour(12.0)
		var g: Node3D = w.scenery.grass
		var res := {}
		for state in ["on", "off"]:
			if g:
				g.visible = state == "on"
				if state == "on":
					g.fill_now(cam.global_position)
			for i in maxi(frames, 4):
				await process_frame
			var n := 40
			var t0 := Time.get_ticks_usec()
			var dc := 0.0
			var prim := 0.0
			for i in n:
				await RenderingServer.frame_post_draw
				dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				prim += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			var ms := (Time.get_ticks_usec() - t0) / 1000.0 / n
			res[state] = [ms, dc / n, prim / n]
		var inst := 0
		var tiles := 0
		if g:
			for mmi in g.find_children("*", "MultiMeshInstance3D", true, false):
				if mmi is MultiMeshInstance3D:
					inst += (mmi as MultiMeshInstance3D).multimesh.instance_count
					tiles += 1
		print("[world_fps] %s view at %s | grass ON: %.1f ms/frame (%.1f fps), %d draw calls, %.0fk prims | grass OFF: %.1f ms (%.1f fps), %d draw calls, %.0fk prims | near mat: %d tiles, %d clumps" % [
			RenderingServer.get_current_rendering_method(), str(fpos), res.on[0], 1000.0 / res.on[0], int(res.on[1]), res.on[2] / 1000.0,
			res.off[0], 1000.0 / res.off[0], int(res.off[1]), res.off[2] / 1000.0, tiles, inst])

## First look at the instanced home plot's backdrop (HomePlot + World's backdrop pass) without booting the Home system:
## the plot scene is built on its own at plot 0 and shot from the clearing looking back at the gate and from the gate inwards.
func _home_plot_shot(cam: Camera3D, fig: Node3D, frames: int) -> void:
	if not ResourceLoader.exists("res://src/home/home_plot.gd"):
		return
	var plot: Node3D = load("res://src/home/home_plot.gd").new()
	plot.setup(null, 0)
	root.add_child(plot)
	var c: Vector3 = plot.position
	for v in [["home_plot_in", c + Vector3(0, 0, 21.0), c + Vector3(0, 0, -10.0)], ["home_plot_out", c + Vector3(4.0, 0, 4.0), c + Vector3(30.0, 0, 30.0)],
			["home_plot_gate", c + Vector3(-2.0, 0, 10.0), c + Vector3(0, 0, 30.0)]]:
		var fpos: Vector3 = v[1]
		var fwd: Vector3 = ((v[2] as Vector3) - fpos)
		fwd.y = 0.0
		fwd = fwd.normalized()
		fig.position = fpos
		fig.rotation.y = atan2(fwd.x, fwd.z)
		cam.global_position = fpos - fwd * 5.2 + fwd.cross(Vector3.UP) * 1.1 + Vector3(0, 2.1, 0)
		cam.look_at(fpos + fwd * 9.0 + Vector3(0, 3.0, 0), Vector3.UP)
		for i in maxi(frames, 4):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/w_%s.png" % v[0])
		print("[world_shots] saved ", v[0])
