extends SceneTree
## Village Square review frames (SPEC v35 / P84): a lean scene with the World, the notice board (Stations), the Help and
## Community Boards (Social site) and the Hearthlight Ledger, then a top-down orthographic plan + 4 eye-level views.
## Forward+ on the software Vulkan driver (the Windows build's renderer):
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" tools/godot.sh --audio-driver Dummy \
##     --rendering-driver vulkan --rendering-method forward_plus --resolution 1280x720 -s res://tests/village_shots.gd \
##     -- --vout=/tmp/vsq --vprefix=before_ --vhours=13 [--vviews=top,south]
## Output: <vout>/<prefix><view>_<hour>.png
const VIEWS := {
	# eye level (1.7 m) from the ring walk round the fountain dais, framing the square's wedges
	"south": [Vector3(-1.8, 1.75, 22.8), Vector3(0.0, 2.6, 0.0)],     # (AD r92: past the end of the dirt road, onto the paving edge)    # arrival street -> fountain + library tower (AD r87: nothing in front)
	"bakery": [Vector3(-8.3, 1.7, 4.8), Vector3(7.0, 1.2, 13.5)],    # SE: notice board, bakery door, community board
	"hearth": [Vector3(4.8, 1.7, -8.3), Vector3(-5.0, 1.0, -12.4)],  # NW: Great Hearth, Ledger, Help Board (N)
	"well": [Vector3(0.0, 1.7, 9.6), Vector3(-11.1, 1.0, 6.7)],      # SW: the well nook, florist, west benches
	"east": [Vector3(1.65, 1.7, 9.36), Vector3(12.0, 1.5, -2.0)],    # E: blossom tree, conversation nooks, tailor
}

static func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.substr(key.length() + 3)
	return def

func _initialize() -> void:
	_run.call_deferred()

func _snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("[village_shots] saved ", path)

func _run() -> void:
	var out := _arg("vout", "/tmp/vsq")
	DirAccess.make_dir_recursive_absolute(out)
	var prefix := _arg("vprefix", "")
	var only := _arg("vviews", "").split(",", false)
	var hours := _arg("vhours", "13").split(",", false)
	print("[village_shots] renderer=", RenderingServer.get_current_rendering_method())
	var w = load("res://src/world/world_builder.gd").new()
	w.name = "World"
	root.add_child(w)
	# memory (Forward+ on lavapipe compiles a pipeline per visible material): --vtrim=R frees scenery, water and effects
	# farther than R metres from the square before the first frame is drawn (the terrain and the sky stay)
	var trim := float(_arg("vtrim", "0"))
	if trim > 0.0:
		var freed := 0
		for n in w.find_children("*", "GeometryInstance3D", true, false):
			var gi := n as GeometryInstance3D
			if gi is GPUParticles3D or gi is CPUParticles3D: continue     # (WorldFx keeps references to its particles)
			if gi is MeshInstance3D and String(gi.get_parent().name).begins_with("Terrain"): continue
			var keep_far := false
			var anc: Node = gi
			while anc and anc != w:
				var an := String(anc.name)
				if an.begins_with("DistantRange") or an.begins_with("FarRange") or an == "WorldBackdrop" or an == "Clouds" or an.begins_with("Terrain"):
					keep_far = true
					break
				anc = anc.get_parent()
			if keep_far: continue
			var a: AABB = gi.get_aabb()
			var c: Vector3 = gi.global_transform * a.get_center()
			var reach := a.size.length() * 0.5
			if Vector2(c.x, c.z).length() - reach > trim:
				gi.queue_free()
				freed += 1
		print("[village_shots] trimmed %d far pieces beyond %.0f m" % [freed, trim])
	await process_frame
	var st = load("res://src/gameplay/stations.gd").new()
	st.name = "Stations"
	root.add_child(st)
	var soc = load("res://src/social/social_manager.gd").new()
	root.add_child(soc)
	var m: Dictionary = w.markers()
	if m.has("hearth_ledger"):
		var led: Node3D = load("res://src/quests/ledger_spot.gd").new()
		root.add_child(led)
		var p: Vector3 = m["hearth_ledger"]
		led.global_position = Vector3(p.x, maxf(p.y, w.height_at(p.x, p.z)), p.z)
		led.rotation.y = float(w.get_marker_yaw("hearth_ledger"))
	# life (AD r87): villagers on their schedules + the village dog, and Wildlife's birds (--vlife=1; needs more than 6 GB under lavapipe)
	var npcs = null
	if _arg("vlife", "0") == "1":     # villagers + wildlife push a Forward+ render past the box's 6 GB: opt-in
		npcs = load("res://src/npc/npc_manager.gd").new()
		root.add_child(npcs)
		# memory: each villager is ~80 MB (rig + meshes, more on lavapipe). Spawn only the ones whose schedules bring them
		# into the square at the shot hours (--vnpcs=a,b,...); the staged spawn hasn't run yet, so trim its queue.
		var keep := _arg("vnpcs", "").split(",", false)
		if not keep.is_empty():
			npcs._spawn_queue = npcs._spawn_queue.filter(func(e): return keep.has(String(e[0].id)))
			npcs._order = npcs._order.filter(func(id): return keep.has(String(id)))
		for i in 20:
			await process_frame
		if _arg("vwild", "1") == "1":
			var wl = load("res://src/wildlife/wildlife_manager.gd").new()
			root.add_child(wl)
	var hp = load("res://src/home/home_plots.gd")
	if hp and _arg("vhome", "0") == "1":
		var h = hp.new()
		h.name = "Home"
		root.add_child(h)
	await create_timer(2.0).timeout
	root.msaa_3d = Viewport.MSAA_2X if _arg("vmsaa", "1") == "1" else Viewport.MSAA_DISABLED
	var cam := Camera3D.new()
	cam.far = 1200.0
	cam.fov = 60.0
	root.add_child(cam)
	cam.current = true
	for hs in hours:
		print("[mem] video %d MB, textures %d MB, buffers %d MB, static %d MB" % [Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576,
			OS.get_static_memory_usage() / 1048576])
		var hour := float(hs)
		w.sky.force_hour(hour)
		var gs = root.get_node_or_null("GameState")
		if gs: gs.world.time.minute = int(hour * 60.0)
		if npcs and npcs.has_method("resync"):
			npcs.resync()
			await create_timer(4.0).timeout
			for id in npcs.npc_ids():
				var nv = npcs.get_npc(id)
				print("[life] %s %s at %s do=%s hidden=%s" % [hs, id, nv.global_position.snapped(Vector3.ONE * 0.1), nv.activity(), nv.net_hidden])
		if only.is_empty() or only.has("top"):
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = float(_arg("vtopsize", "46"))
			cam.global_position = Vector3(0, 90, 1.0)
			cam.look_at(Vector3(0, 0, 1.0), Vector3(0, 0, -1))
			for i in 8:
				await process_frame
			await _snap("%s/%stop_%s.png" % [out, prefix, hs])
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		for key in VIEWS:
			if only.size() > 0 and not only.has(key):
				continue
			var v: Array = VIEWS[key]
			var eye: Vector3 = v[0]
			eye.y += w.height_at(eye.x, eye.z)
			var tgt: Vector3 = v[1]
			tgt.y += w.height_at(tgt.x, tgt.z)
			cam.global_position = eye
			cam.look_at(tgt, Vector3.UP)
			if w.scenery.grass and _arg("vgrass", "1") == "1":
				w.scenery.grass.fill_now(cam.global_position)
			for i in 8:
				await process_frame
			await _snap("%s/%s%s_%s.png" % [out, prefix, key, hs])
	print("[village_shots] done")
	# lavapipe teardown can hang for many minutes while holding the box's HV_HEAVY slots: the frames are saved, so exit hard
	# (--vclean-exit to quit normally)
	if _arg("vclean-exit", "0") == "1":
		quit(0)
		return
	await create_timer(0.5).timeout
	OS.kill(OS.get_process_id())
