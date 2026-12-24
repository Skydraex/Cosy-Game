extends SceneTree
## AD r99 first-play walkthrough capture: a new player walks the village square from spawn with the HUD on, villagers on
## their schedules, the dog and Wildlife's birds, one JPEG per second of game time.
## Path: spawn -> south arrival (turn to the square) -> fountain -> the Great Hearth (quest step "Find the Great Hearth")
##   -> bakery door -> notice board -> well -> blossom tree bench (E Sit, seated a few seconds) -> east (meadow) road.
## The session is the real one (WorldRoot builds the parts, Net hosts offline, Players spawns the local player, HUD,
## Quests ...) minus the parts the square never sees, so a Forward+ lavapipe render fits the box's 6 GB:
##   HV_HEAVY=1 LP_NUM_THREADS=1 VK_ICD_FILENAMES=... xvfb-run -a -s "-screen 0 1280x720x24" tools/godot.sh --audio-driver Dummy \
##     --rendering-driver vulkan --rendering-method forward_plus --resolution 1280x720 --fixed-fps 15 \
##     -s res://tests/village_walkthrough.gd -- --wout=/tmp/walk --wprefix=walk_13 --whour=13 --wnpcs=juniper,pip,biscuit --wtrim=140
## Segments (memory: lavapipe keeps every pipeline it has compiled, so one boot cannot draw the whole walk):
##   --wfrom=A --wto=B draws frames A..B-1 only; the walk is deterministic (--fixed-fps 15), and outside the segment the
##   root viewport's 3D is off (no pipelines compiled), so each boot only pays for what its frames see.
## Options: --wparts=a,b (extra WorldRoot parts, e.g. Home,Weather), --wwild=0 (no birds), --wsecs=N (stop after N s),
##   --wevery=1.0 (seconds between frames), --wjpg=0 (PNG), --wsnapdir=... ; headless dry run: --headless (no frames).
## Output: <wout>/<wprefix>_NNN.jpg + <wout>/<wprefix>_log.txt (position, step and quest state per frame).

const KEEP := ["World", "Wildlife", "NPCs", "Quests", "Social", "Players", "HUD"]

static func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.substr(key.length() + 3)
	return def

var out := ""
var prefix := ""
var headless := false
var every := 1.0
var log_lines: PackedStringArray = []
var frame_i := 0
var clock := 0.0          # game seconds since the walk started
var next_shot := 0.0
var step_name := "spawn"
var me: Node3D = null
var pcam = null
var world = null
var wr: Node3D = null
var seg_from := 0
var seg_to := 100000

func _initialize() -> void:
	_run.call_deferred()

func _g(n: String) -> Node:
	return root.get_node_or_null(n)

func _log(s: String) -> void:
	print("[walk] ", s)
	log_lines.append(s)

func _run() -> void:
	out = _arg("wout", "/tmp/walk")
	prefix = _arg("wprefix", "walk")
	every = float(_arg("wevery", "1.0"))
	headless = DisplayServer.get_name() == "headless"
	seg_from = int(_arg("wfrom", "0"))
	seg_to = int(_arg("wto", "100000"))
	root.disable_3d = seg_from > 0
	DirAccess.make_dir_recursive_absolute(out)
	var hour := float(_arg("whour", "13"))
	var gs := _g("GameState")
	var net := _g("Net")
	gs.profile = {"name": "Wren", "appearance": {}}
	var kit = load("res://src/gameplay/starting_kit.gd") if ResourceLoader.exists("res://src/gameplay/starting_kit.gd") else null
	if kit and kit.has_method("give"): kit.give()
	gs.new_world("Walkthrough")
	gs.world.time.minute = int(hour * 60.0)
	# a stand-in for /root/Main (no menu, no session flow): WorldRoot with the square's parts only
	var main := Node.new()
	main.name = "Main"
	root.add_child(main)
	net.host(false)
	var src: String = (load("res://scenes/world_root.gd") as GDScript).source_code
	var a := src.find("const PARTS := [")
	var b := src.find("]\n", src.find("[\"Emotes\"", a)) + 2
	var keep: Array = KEEP.duplicate()
	for p in _arg("wparts", "").split(",", false): keep.append(p)
	if _arg("wwild", "1") == "0": keep.erase("Wildlife")
	var parts := "const PARTS := [\n"
	for line in src.substr(a, b - a).split("\n"):
		var l := line.strip_edges()
		if l.begins_with("[\""):
			var nm := l.substr(2, l.find("\"", 2) - 2)
			if keep.has(nm): parts += "\t" + l.trim_suffix(",").split("]")[0] + "],\n"
	parts += "]\n"
	var gd := GDScript.new()
	gd.source_code = src.substr(0, a) + parts + src.substr(b)
	if gd.reload() != OK:
		_log("FAIL: WorldRoot script did not compile")
		quit(1)
		return
	wr = Node3D.new()
	wr.name = "WorldRoot"
	wr.set_script(gd)
	main.add_child(wr)
	# as soon as each heavy part exists: trim far scenery (World), keep only the villagers asked for (NPCs)
	var trim := float(_arg("wtrim", "140"))
	var keep_npcs := _arg("wnpcs", "").split(",", false)
	var trimmed := false
	var npc_done := false
	var t0 := Time.get_ticks_msec()
	while not bool(wr.get("is_built")):
		await process_frame
		world = wr.get_node_or_null("World")
		if world and not trimmed and bool(world.get("is_built")):
			trimmed = true
			if trim > 0.0:
				_trim(world, trim)
				await process_frame
				var lamps = world.scenery.get("_lamps")      # lamp lights under trimmed far lamp posts
				if lamps is Array:
					for i in range(lamps.size() - 1, -1, -1):
						if not is_instance_valid(lamps[i]): lamps.remove_at(i)
			var st = load("res://src/gameplay/stations.gd").new()      # the notice board (Resources owns it in-game)
			st.name = "Stations"
			wr.add_child(st)
		var npcs = wr.get_node_or_null("NPCs")
		if npcs and not npc_done:
			npc_done = true
			if not keep_npcs.is_empty():
				npcs._spawn_queue = npcs._spawn_queue.filter(func(e): return keep_npcs.has(String(e[0].id)))
				npcs._order = npcs._order.filter(func(id): return keep_npcs.has(String(id)))
		if Time.get_ticks_msec() - t0 > 600000:
			_log("FAIL: build timed out")
			break
	_log("built in %d ms" % (Time.get_ticks_msec() - t0))
	# the ledger stand is Quests' in-game; add it if nothing did
	var m: Dictionary = world.markers()
	if m.has("hearth_ledger") and root.find_children("*", "", true, false).filter(func(n): return n.get_script() and String(n.get_script().resource_path).ends_with("ledger_spot.gd")).is_empty():
		var led: Node3D = load("res://src/quests/ledger_spot.gd").new()
		wr.add_child(led)
		var lp: Vector3 = m["hearth_ledger"]
		led.global_position = Vector3(lp.x, maxf(lp.y, world.height_at(lp.x, lp.z)), lp.z)
		led.rotation.y = float(world.get_marker_yaw("hearth_ledger"))
	gs.in_game = true
	gs.world_loaded.emit()
	for i in 60:
		await process_frame
		me = net.local_player()
		if me: break
	if me == null:
		_log("FAIL: no local player")
		_finish(1)
		return
	pcam = me.get("camera")
	root.msaa_3d = Viewport.MSAA_DISABLED
	for i in 30:            # settle: villagers to their spots, birds, grass
		await process_frame
	_log("start at %s hour %.2f" % [me.global_position.snapped(Vector3.ONE * 0.01), float(gs.world.time.minute) / 60.0])
	await _walk(m)
	_finish(0)

func _trim(w: Node, r: float) -> void:
	var freed := 0
	for n in w.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi is GPUParticles3D or gi is CPUParticles3D: continue
		var anc: Node = gi
		var keep_far := false
		while anc and anc != w:
			var an := String(anc.name)
			if an.begins_with("DistantRange") or an.begins_with("FarRange") or an == "WorldBackdrop" or an == "Clouds" or an.begins_with("Terrain"):
				keep_far = true
				break
			anc = anc.get_parent()
		if keep_far: continue
		var aabb: AABB = gi.get_aabb()
		var c: Vector3 = gi.global_transform * aabb.get_center()
		if Vector2(c.x, c.z).length() - aabb.size.length() * 0.5 > r:
			gi.queue_free()
			freed += 1
	_log("trimmed %d far pieces beyond %.0f m" % [freed, r])

# ------------------------------------------------------------------------------------------------ driving
var _hold_move := false

func _tick() -> void:
	# one rendered frame: keep the "Click to look around" hint off (no real mouse here), take a frame each `every` s
	await process_frame
	clock += 1.0 / 15.0        # run with --fixed-fps 15: every frame is 1/15 s of game time
	if pcam: pcam.set("_hint_t", -1000.0)
	if clock + 1e-4 >= next_shot:
		next_shot += every
		await _shot()

func _shot() -> void:
	var gs := _g("GameState")
	var q := _g("/root/Main/WorldRoot/Quests")
	var qtxt := ""
	if q and q.has_method("tracked_id") and q.tracked_id() != "":
		var qi: int = q.current_objective(q.tracked_id())
		qtxt = "%s obj%d" % [q.tracked_id(), qi]
	var line := "%03d t=%5.1f %-12s pos=%s yaw=%.2f sit=%s clock=%02d:%02d %s" % [frame_i, clock, step_name,
		me.global_position.snapped(Vector3.ONE * 0.01), me.rotation.y, me.is_sitting(), int(gs.world.time.minute) / 60,
		int(gs.world.time.minute) % 60, qtxt]
	var rss := ""
	var st := FileAccess.open("/proc/self/status", FileAccess.READ)
	if st:
		for l in st.get_as_text().split("\n"):
			if l.begins_with("VmRSS"): rss = l.replace("VmRSS:", "").strip_edges()
	_log(line + " rss=" + rss)
	var drawing := frame_i >= seg_from and frame_i < seg_to
	if frame_i + 1 >= seg_from: root.disable_3d = false      # turn 3D on one second before the segment's first frame
	if frame_i >= seg_to:
		_log("segment end")
		_finish(0)
		await create_timer(30.0).timeout
	if not headless and drawing:
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		if _arg("wjpg", "1") == "1":
			img.save_jpg("%s/%s_%03d.jpg" % [out, prefix, frame_i], 0.88)
		else:
			img.save_png("%s/%s_%03d.png" % [out, prefix, frame_i])
	frame_i += 1

func _yaw_to(d: Vector3) -> float:
	return atan2(-d.x, -d.z)

## turn the camera (as a player's mouse would) toward a yaw, rate rad/s
func _turn_cam(want: float, rate := 2.6) -> void:
	if pcam == null: return
	var y: float = pcam.yaw
	var diff := wrapf(want - y, -PI, PI)
	var stepv := rate / 15.0
	pcam.yaw = y + clampf(diff, -stepv, stepv)

func _go(target: Vector3, label: String, arrive := 0.6, sprint := false) -> void:
	step_name = label
	var last := me.global_position
	var still := 0.0
	var t := 0.0
	Input.action_press("move_forward")
	if sprint: Input.action_press("sprint")
	while true:
		var d := Vector3(target.x - me.global_position.x, 0, target.z - me.global_position.z)
		if d.length() < arrive: break
		_turn_cam(_yaw_to(d), 4.0)
		await _tick()
		t += 1.0 / 15.0
		if me.global_position.distance_to(last) < 0.02:
			still += 1.0 / 15.0
		else:
			still = 0.0
		last = me.global_position
		if still > 1.2:
			_log("STUCK at %s going to %s (%s): nudged" % [me.global_position.snapped(Vector3.ONE * 0.01), label, target])
			me.global_position += d.normalized() * 0.8 + Vector3.UP * 0.2
			still = 0.0
		if t > 40.0:
			_log("GAVE UP reaching %s" % label)
			break
	Input.action_release("move_forward")
	Input.action_release("sprint")

func _look(at: Vector3, secs: float, label: String) -> void:
	step_name = label
	var t := 0.0
	while t < secs:
		var d := Vector3(at.x - me.global_position.x, 0, at.z - me.global_position.z)
		_turn_cam(_yaw_to(d), 2.0)
		await _tick()
		t += 1.0 / 15.0

func _ring(deg: float, r: float) -> Vector3:
	return Vector3(cos(deg_to_rad(deg)), 0, sin(deg_to_rad(deg))) * r

func _walk(m: Dictionary) -> void:
	var secs_cap := float(_arg("wsecs", "0"))
	var fountain := Vector3(0, 2.5, 0)
	# 1. spawn -> south arrival, turn round to the square
	await _look(Vector3(0, 0, 30), 1.0, "spawn")
	await _go(Vector3(-0.4, 0, 21.0), "to_south")
	await _look(fountain, 2.5, "south_arrival")
	# 2. fountain
	await _go(Vector3(0, 0, 9.2), "to_fountain")
	await _look(fountain, 2.0, "fountain")
	# 3. the Great Hearth, round the west side of the dais (quest step "Find the Great Hearth")
	var hs: Vector3 = m.get("great_hearth", m.get("hearth_shrine", _ring(248.0, 10.0)))
	for a: float in [150.0, 195.0, 228.0]:
		await _go(_ring(a, 9.6), "to_hearth", 0.9)
	await _go(hs, "to_hearth", 0.5)
	var hearth: Vector3 = world.scenery.village.hearth_centre() if world.scenery.village.has_method("hearth_centre") else _ring(248.0, 13.4)
	await _look(hearth, 3.0, "great_hearth")
	# 4. bakery door, round the north side
	for a: float in [290.0, 335.0, 15.0, 40.0]:
		await _go(_ring(a, 9.6), "to_bakery", 0.9)
	await _go(_ring(52.75, 12.4), "to_bakery", 0.7)
	await _look(_ring(52.75, 18.0), 2.0, "bakery")
	# 5. notice board
	var nb: Vector3 = m.get("notice_board", Vector3(3.4, 0, 11.1))
	await _go(nb, "to_notice", 0.5)
	await _look(Vector3(3.92, 1.5, 12.81), 2.5, "notice_board")
	# 6. the well
	var wl: Vector3 = m.get("well", Vector3(-8.5, 0, 5.2))
	await _go(_ring(100.0, 9.6), "to_well", 0.9)
	await _go(_ring(135.0, 9.0), "to_well", 0.9)
	await _go(wl, "to_well", 0.6)
	await _look(world.scenery.village.well_centre() if world.scenery.village.has_method("well_centre") else Vector3(-11.14, 0, 6.7), 2.0, "well")
	if secs_cap > 0.0 and clock > secs_cap: return
	# 7. the blossom tree's ring bench: E Sit, seated, look at the sitter, stand
	var tb: Vector3 = m.get("tree_bench_b", m.get("tree_bench", Vector3(9.57, 0, 5.13)))
	for a: float in [100.0, 60.0]:
		await _go(_ring(a, 9.0), "to_bench", 0.9)
	await _go(tb + (tb - Vector3(10.57, 0, 6.86)).normalized() * 0.7, "to_bench", 0.35)
	var seat := _seat_near(tb)
	step_name = "sit"
	if seat:
		seat.interact(me)
		_log("sit: interact %s -> sitting=%s" % [seat.name, me.is_sitting()])
	else:
		_log("sit: no seat spot near %s" % tb)
	# swing the camera round to the front so the seat landing is visible
	var t := 0.0
	var fwd: Vector3 = seat.global_transform.basis.z if seat else Vector3(-0.5, 0, -0.866)
	while t < 5.0:
		_turn_cam(_yaw_to(-fwd), 1.6)
		await _tick()
		t += 1.0 / 15.0
	_log("seated at %s hips? sitting=%s" % [me.global_position.snapped(Vector3.ONE * 0.01), me.is_sitting()])
	# 8. stand up and take the east (meadow) road
	await _go(_ring(13.5, 13.0), "to_east", 0.9)
	await _go(_ring(13.5, 24.0), "east_road", 0.9)
	await _look(_ring(13.5, 60.0), 2.0, "east_road")

func _seat_near(p: Vector3) -> Node3D:
	var best: Node3D = null
	for n in get_nodes_in_group("interactable"):
		if n is Node3D and String(n.name).begins_with("Seat_") and (n as Node3D).global_position.distance_to(Vector3(p.x, (n as Node3D).global_position.y, p.z)) < 0.6:
			best = n
	return best

func _finish(code: int) -> void:
	var f := FileAccess.open("%s/%s_log.txt" % [out, prefix], FileAccess.WRITE)
	if f:
		f.store_string("\n".join(log_lines) + "\n")
		f.close()
	print("[walk] done frames=%d" % frame_i)
	# lavapipe teardown can hang holding HV_HEAVY: exit hard once the log is written
	await create_timer(0.3).timeout
	if code == 0:
		OS.kill(OS.get_process_id())
	quit(code)
