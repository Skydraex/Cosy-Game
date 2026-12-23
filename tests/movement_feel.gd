extends Node3D
## Movement-feel test (Movement specialist, playtest P5/P6/P23). Real input actions drive one local Player on a small
## course: walk -> run (over a step) -> turn -> jump -> land -> stop, then pose locks, swimming in deep water, Unstuck, boxed-in,
## fall-out and remote-player smoothness. Prints "[mv] PASS/FAIL ..." lines; exit code 1 on any FAIL.
##   headless (logic only):  tools/godot.sh --headless --fixed-fps 30 res://tests/movement_feel.tscn
##   with frames (local):    ... --fixed-fps 30 res://tests/movement_feel.tscn -- --out=/tmp/mv   (PNG frames + mv_log.csv)
const WORLD_STUB := "extends Node\nfunc height_at(x: float, _z: float) -> float:\n\treturn 0.0 if x < 20.0 else -3.0\nfunc is_water(x: float, _z: float) -> bool:\n\treturn x > 20.0\n"
var player: Player
var out_dir := ""
var clip_dir := ""           # --clip=<dir>: every frame of the course (gameplay camera) + a side-on walk / run pass
var clip_n := 0
var fails := 0
var t := 0.0
var rows: Array = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
		if a.begins_with("--clip="): clip_dir = a.trim_prefix("--clip=")
	if clip_dir != "":
		DirAccess.make_dir_recursive_absolute(clip_dir + "/course")
		DirAccess.make_dir_recursive_absolute(clip_dir + "/side")
	if out_dir != "": DirAccess.make_dir_recursive_absolute(out_dir)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.72, 0.84, 0.93)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	_box(Vector3(-10, -0.5, 0), Vector3(60, 1, 80), Color(0.55, 0.72, 0.42))      # ground: x -40..20
	_box(Vector3(30, -3.5, 0), Vector3(20, 1, 80), Color(0.3, 0.45, 0.6))         # lake bed at y = -3: x 20..40
	_box(Vector3(0, 0.15, -6), Vector3(6, 0.3, 2), Color(0.7, 0.6, 0.5))          # 0.3 m step across the run
	for i in 12:                                                                    # height reference posts (1 m bands)
		_post(Vector3(-1.6, 0, -float(i) * 2.0))
		_post(Vector3(1.0 + float(i) * 2.0, 0, -16.0))
	# a cottage beside the start, for the camera before / after frames (scale read: ENV_BRIEF 2.1)
	var cpath := "res://assets/custom/environment/buildings/cottage_thatch.glb"
	if ResourceLoader.exists(cpath):
		var cottage: Node3D = (load(cpath) as PackedScene).instantiate()
		cottage.position = Vector3(-9.0, 0.0, -9.0)
		cottage.rotation.y = deg_to_rad(35.0)
		add_child(cottage)
	player = Player.new()
	player.setup({"peer_id": 1, "name": "Mover", "appearance": CharacterModel.default_appearance(), "position": Vector3(0, 0.05, 0)})
	add_child(player)
	await get_tree().create_timer(0.6).timeout
	await _run()
	print("[mv] DONE fails=%d" % fails)
	get_tree().quit(1 if fails > 0 else 0)

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print("[mv] %s %s" % ["PASS" if ok else "FAIL", what])

func _frames(secs: float, shots: Array = [], tag := "") -> void:
	var n := maxi(1, int(round(secs * 30.0)))
	for i in n:
		await get_tree().process_frame
		t += 1.0 / 30.0
		var m := player.model
		var hips := m.skeleton.find_bone("Hips" if m.rig_kind == "humanoid" else "hips")
		var head := m.skeleton.find_bone("Head" if m.rig_kind == "humanoid" else "head")
		var hy: float = (m.skeleton.global_transform * m.skeleton.get_bone_global_pose(hips)).origin.y
		var hdy: float = (m.skeleton.global_transform * m.skeleton.get_bone_global_pose(head)).origin.y
		var vp := player.visual_position()
		rows.append({"t": t, "tag": tag, "x": vp.x, "y": vp.y, "z": vp.z, "body_y": player.global_position.y, "hips": hy - vp.y, "head": hdy - vp.y,
			"speed": player.net_speed, "air": player.net_air, "cam_y": player.camera.global_position.y, "yaw": player._yaw,
			"roll": m._lean.x, "scale_y": m._base.scale.y})
		if clip_dir != "" and tag in ["idle", "walk", "run", "turn", "jump", "stop", "side_walk", "side_run"]:
			await RenderingServer.frame_post_draw
			var sub := "side" if tag.begins_with("side") else "course"
			get_viewport().get_texture().get_image().save_jpg("%s/%s/c_%04d.jpg" % [clip_dir, sub, clip_n], 0.85)
			clip_n += 1
		if out_dir != "":
			for s in shots:
				if absf(float(i) / 30.0 - float(s)) < 0.5 / 30.0:
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/f_%05.2f_%s.png" % [out_dir, t, tag])

func _seg(tag: String, from := 0.0) -> Array:
	var out: Array = []
	var t0 := INF
	for r in rows:
		if r.tag == tag:
			if t0 == INF: t0 = r.t
			if r.t - t0 >= from: out.append(r)
	return out

func _range(rs: Array, key: String) -> float:
	var lo := INF
	var hi := -INF
	for r in rs:
		lo = minf(lo, r[key])
		hi = maxf(hi, r[key])
	return hi - lo if hi >= lo else 0.0

func _run() -> void:
	var p := player
	var tune: Resource = p.tune
	await _sprint_fatigue(p, tune)
	p.camera.yaw = 0.0
	# camera default: before (v0.1: pitch -18, 7.5 m, pivot above the head, FOV 62) and after, beside a cottage
	if out_dir != "":
		var cam: PlayerCamera = p.camera
		var keep := [cam.pitch, cam.zoom, cam.pivot_height, cam.cam.fov, float(tune.cam_tilt_up_deg)]
		p.teleport_to(Vector3(-3.0, 0.05, 2.0))
		for view in ["before", "after"]:
			if view == "before":
				cam.pitch = deg_to_rad(-18.0)
				cam.pivot_height = keep[2] + 0.24
				cam.cam.fov = 62.0
				tune.cam_tilt_up_deg = 0.0
				cam.zoom = 7.5
			else:
				cam.pitch = keep[0]
				cam.pivot_height = keep[2]
				cam.cam.fov = keep[3]
				tune.cam_tilt_up_deg = keep[4]
				cam.zoom = keep[1]
			cam._zoom_target = cam.zoom
			cam._arm_len = cam.zoom
			cam.yaw = deg_to_rad(40.0)
			p._yaw = cam.yaw
			p._target_yaw = cam.yaw
			cam.snap()
			await _frames(0.8, [], "cam")
			print("[mv] camera %s: %.2f m above the feet, %.2f m from the player, pitch %.0f deg" % [view, cam.cam.global_position.y - p.global_position.y, cam.cam.global_position.distance_to(p.global_position + Vector3.UP * 1.3), rad_to_deg(cam.pitch)])
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/cam_%s.png" % [out_dir, view])
		p.teleport_to(Vector3(0, 0.05, 0))
		cam.yaw = 0.0
		p._yaw = 0.0
		p._target_yaw = 0.0
		await _frames(0.5, [], "cam")
	print("[mv] rig=", p.model.rig_kind, " loco clips=", p.model.loco_clips(), " natural=", p.model.loco_speeds())
	for k in CharacterModel.level_report:
		var r: Dictionary = CharacterModel.level_report[k]
		print("[mv] hips travel %-28s %.3f m -> %.3f m" % [k, r.before, r.after])
	# ------------------------------------------------------------ the course
	await _frames(0.6, [0.3], "idle")
	Input.action_press("move_forward", 0.5)
	await _frames(1.5, [0.7, 1.0, 1.3], "walk")
	Input.action_press("move_forward", 1.0)
	await _frames(3.0, [0.5, 0.63, 0.76, 2.4, 2.53, 2.66], "run")
	Input.action_release("move_forward")
	Input.action_press("move_right")
	await _frames(1.2, [0.1, 0.25, 0.45, 0.9], "turn")
	Input.action_press("jump")
	await _frames(0.07, [], "jump")
	Input.action_release("jump")
	await _frames(1.1, [0.1, 0.22, 0.34, 0.46, 0.6, 0.75], "jump")
	var stop_from := p.global_position
	Input.action_release("move_right")
	await _frames(1.0, [0.15, 0.8], "stop")
	var stop_dist := p.global_position.distance_to(stop_from)

	var walk := _seg("walk", 0.7)
	var run_flat := _seg("run", 2.2)            # past the step
	var run_all := _seg("run")
	var jump := _seg("jump")
	var idle := _seg("idle")
	print("[mv] walk speed %.2f  run speed %.2f" % [walk[-1].speed, run_flat[-1].speed])
	print("[mv] hips vertical travel: idle %.3f  walk %.3f  run %.3f m   head: walk %.3f run %.3f" % [_range(idle, "hips"), _range(walk, "hips"), _range(run_flat, "hips"), _range(walk, "head"), _range(run_flat, "head")])
	_check(_range(walk, "hips") < 0.045, "walk: hips stay level (< 4.5 cm travel)")
	_check(_range(run_flat, "hips") < 0.05, "run: hips stay level (< 5 cm travel)")
	_check(_range(idle, "hips") < 0.02, "idle: body holds still (< 2 cm)")
	_check(_range(run_flat, "cam_y") < 0.02, "run: camera height does not bob (%.3f m)" % _range(run_flat, "cam_y"))
	_check(absf(run_flat[-1].speed - float(tune.run_speed)) < 0.15, "run speed is steady at tune.run_speed")
	var max_dy := 0.0
	var max_body_dy := 0.0
	for i in range(1, run_all.size()):
		max_dy = maxf(max_dy, absf(run_all[i].y - run_all[i - 1].y))
		max_body_dy = maxf(max_body_dy, absf(run_all[i].body_y - run_all[i - 1].body_y))
	print("[mv] 0.3 m step: collider moved up to %.3f m in one frame, drawn body at most %.3f m" % [max_body_dy, max_dy])
	_check(max_dy < 0.12, "step up / down is eased for the drawn body")
	var apex := 0.0
	var air_frames := 0
	var min_scale := 1.0
	var y_ground: float = jump[0].y
	for r in jump:
		apex = maxf(apex, r.y - y_ground)
		if r.air == 1: air_frames += 1
		min_scale = minf(min_scale, r.scale_y)
	print("[mv] jump: apex %.2f m, air time %.2f s, deepest landing squash %.1f %%, camera travel %.2f m" % [apex, air_frames / 30.0, (1.0 - min_scale) * 100.0, _range(jump, "cam_y")])
	_check(apex > 0.5 and apex < 1.0, "jump is low and soft (0.5 .. 1.0 m)")
	_check(air_frames / 30.0 < 0.75, "jump settles quickly (< 0.75 s in the air)")
	_check(min_scale > 0.95, "no squash-and-stretch pogo on landing")
	var turn := _seg("turn")
	var max_roll := 0.0
	for r in turn: max_roll = maxf(max_roll, absf(rad_to_deg(r.roll)))
	print("[mv] turn: max lean %.1f deg; stop distance %.2f m" % [max_roll, stop_dist])
	_check(max_roll > 1.0 and max_roll <= float(tune.lean_turn_deg) + 0.5, "body leans into the turn, gently")
	_check(stop_dist > 0.15 and stop_dist < 0.9, "stops with a short glide, no slide")
	if out_dir != "":
		var f := FileAccess.open(out_dir + "/mv_log.csv", FileAccess.WRITE)
		f.store_line("t,tag,x,y,z,body_y,hips,head,speed,air,cam_y,roll_deg")
		for r in rows:
			f.store_line("%.3f,%s,%.3f,%.3f,%.3f,%.3f,%.4f,%.4f,%.2f,%d,%.3f,%.2f" % [r.t, r.tag, r.x, r.y, r.z, r.body_y, r.hips, r.head, r.speed, r.air, r.cam_y, rad_to_deg(r.roll)])
		f.close()

	# ------------------------------------------------------------ poses: no travelling while lying / sitting
	var pinged := [0]
	p.move_intent_while_posed.connect(func(): pinged[0] += 1)
	var lie_clip := "hv/bed_sleep" if CharacterModel.has_animation("hv/bed_sleep") else "Lie_Idle"
	p.play_action(lie_clip, 30.0, "", true)
	await _frames(0.3, [], "lie")
	var at := p.global_position
	Input.action_press("move_forward")
	await _frames(0.8, [], "lie")
	Input.action_press("jump")
	await _frames(0.2, [], "lie")
	Input.action_release("jump")
	_check(p.global_position.distance_to(at) < 0.01, "lying: move / jump input does not move the body")
	_check(pinged[0] > 0, "lying: move input raises move_intent_while_posed (get-up request)")
	p.cancel_action()
	await _frames(0.5, [], "lie")
	_check(p.global_position.distance_to(at) > 0.5, "after getting up you can move again")
	Input.action_release("move_forward")
	await _frames(0.6, [], "sit")
	p.emote("sit")
	await _frames(1.2, [], "sit")
	at = p.global_position
	Input.action_press("move_forward")
	await _frames(0.4, [], "sit")
	_check(p.global_position.distance_to(at) < 0.01, "sitting: input stands you up first (no sliding in the pose)")
	await _frames(0.9, [], "sit")
	_check(p.global_position.distance_to(at) > 0.5, "after standing up you move")
	Input.action_release("move_forward")
	await _frames(0.5, [], "sit")

	# ------------------------------------------------------------ water, Unstuck, fall-out (stub world: lake at x > 20)
	var ws := GDScript.new()
	ws.source_code = WORLD_STUB
	ws.reload()
	var world := Node.new()
	world.set_script(ws)
	add_child(world)
	p._world = world
	var reasons: Array = []
	p.rescued.connect(func(r): reasons.append(r))
	p.teleport_to(Vector3(12, 0.05, 0))
	await _frames(0.3, [], "water")
	# real input: sprint at the lake and jump in
	Input.action_press("move_right")
	Input.action_press("sprint")
	var jumped := false
	for i in 120:
		await _frames(1.0 / 30.0, [], "water")
		if not jumped and p.global_position.x > 17.6:
			jumped = true
			Input.action_press("jump")
		elif jumped:
			Input.action_release("jump")
		if not reasons.is_empty() or p.is_swimming(): break
	Input.action_release("move_right")
	Input.action_release("sprint")
	Input.action_release("jump")
	await _frames(1.0, [], "water")
	# Swimming replaced the old shore rescue (owner: water is not off limits): in deep water you float and swim.
	print("[mv] sprint-jump at the lake: rescued=", reasons, " swimming=", p.is_swimming(), " ended at ", p.global_position)
	_check(p.is_swimming() and reasons.is_empty() and p.global_position.x > 20.0, "after jumping into the lake you are swimming, not rescued (%s)" % str(p.global_position))
	# fell in (as in the playtest): dropped onto the lake bed
	reasons.clear()
	p.teleport_to(Vector3(26, -2.9, 3))
	await _frames(1.5, [], "water")
	_check(p.is_swimming() and reasons.is_empty(), "deep water: you come up and swim, no automatic rescue (%s)" % str(reasons))
	_check(absf(p.global_position.y - (Layout.WATER_Y - p._float_depth())) < 0.15 and p.global_position.x > 20.0, "you float at the surface where you fell in (feet %.2f m)" % p.global_position.y)
	# Unstuck from the water still works: it puts you on the nearest shore
	at = p.global_position
	p.unstuck()
	await _frames(1.2, [], "water")
	_check("unstuck" in reasons and not p.is_swimming() and p.global_position.x < 20.0 and p.is_on_floor() and not p._rescue_busy, "Unstuck from the water puts you standing on the shore (%s)" % str(p.global_position))
	# Unstuck
	reasons.clear()
	Input.action_press("move_left")
	await _frames(1.5, [], "unstuck")
	Input.action_release("move_left")
	await _frames(0.4, [], "unstuck")
	at = p.global_position
	p.unstuck()
	await _frames(1.0, [], "unstuck")
	_check("unstuck" in reasons and p.global_position.distance_to(at) > 2.0 and p.global_position.distance_to(at) < 12.0 and p.is_on_floor(), "Unstuck moves you to a nearby safe spot (%.1f m away)" % p.global_position.distance_to(at))
	# boxed in by geometry: four walls tight around the player -> automatic rescue while trying to move
	reasons.clear()
	at = p.global_position
	for o in [Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)]:
		_box(at + o + Vector3(0, 1.0, 0), Vector3(0.4, 2.0, 1.6) if o.x != 0.0 else Vector3(1.6, 2.0, 0.4), Color(0.5, 0.4, 0.3))
	Input.action_press("move_forward")
	await _frames(float(tune.stuck_seconds) + 2.0, [], "boxed")
	Input.action_release("move_forward")
	await _frames(0.5, [], "boxed")
	_check("stuck" in reasons and p.global_position.distance_to(at) > 1.5, "boxed in by geometry: automatic rescue (%s)" % str(reasons))
	# fell out of the world
	reasons.clear()
	p.teleport_to(Vector3(0, -80, 0))
	await _frames(1.2, [], "fell")
	_check("fell" in reasons and p.global_position.y > -0.5 and p.is_on_floor(), "fall out of the world: back on the ground")

	# ------------------------------------------------------------ swimming (forced on; "auto" waits for the swim clips)
	reasons.clear()
	var mode_keep := String(tune.swim_mode)
	print("[mv] swim mode '%s' -> swimming available now: %s" % [mode_keep, str(p._can_swim())])
	tune.swim_mode = "on"
	p.teleport_to(Vector3(27, -1.0, -4))
	await _frames(1.5, [], "swim")
	var float_feet: float = p.global_position.y
	_check(p.is_swimming() and absf(float_feet - (Layout.WATER_Y - float(tune.swim_float_depth))) < 0.1 and reasons.is_empty(), "swim: you float at the surface in deep water, no rescue (feet %.2f m)" % float_feet)
	Input.action_press("move_right")
	await _frames(1.5, [], "swim")
	Input.action_release("move_right")
	_check(p.is_swimming() and p.global_position.x > 28.5 and p.net_speed <= float(tune.swim_speed) + 0.1, "swim: calm stroke at swim speed (%.2f m/s)" % p.net_speed)
	Input.action_press("move_left")
	await _frames(6.0, [], "swim")
	Input.action_release("move_left")
	await _frames(0.6, [], "swim")
	_check(not p.is_swimming() and p.global_position.x < 20.0 and p.is_on_floor() and reasons.is_empty(), "swim: you climb out onto the bank by swimming at it (%s)" % str(p.global_position))
	tune.swim_mode = mode_keep
	if clip_dir != "":
		# side-on pass for the walk and run cycles
		p._world = null
		p.teleport_to(Vector3(-6, 0.05, 0))
		p.camera.yaw = deg_to_rad(90.0)
		p._yaw = 0.0
		p._target_yaw = 0.0
		await _frames(0.5, [], "side_pre")
		Input.action_press("move_left", 0.5)
		await _frames(3.0, [], "side_walk")
		Input.action_press("move_left", 1.0)
		await _frames(3.0, [], "side_run")
		Input.action_release("move_left")
		await _frames(0.8, [], "side_run")
		p._world = world

	# ------------------------------------------------------------ co-op: a remote player fed at 20 Hz is drawn evenly
	var remote := Player.new()
	remote.setup({"peer_id": 2, "name": "Friend", "appearance": CharacterModel.default_appearance(), "position": Vector3(-20, 0.05, 10)})
	add_child(remote)
	var speeds: Array = []
	var clock := 0.0
	var feed := 0.0
	var prev := remote.global_position
	for i in 120:
		clock += 1.0 / 30.0
		feed += 1.0 / 30.0
		if feed >= 0.05 - 0.0001:
			feed -= 0.05
			remote.net_pos = Vector3(-20.0 + 4.8 * clock, 0.05, 10.0)
			remote.net_yaw = -PI / 2.0
			remote.net_speed = 4.8
		await get_tree().process_frame
		var sp := remote.global_position.distance_to(prev) * 30.0
		prev = remote.global_position
		if i > 30: speeds.append(sp)
	var lo := INF
	var hi := -INF
	for s in speeds:
		lo = minf(lo, s)
		hi = maxf(hi, s)
	var rb := float(remote.model.gait_blend()) if remote.model.has_method("gait_blend") else float(remote.model.anim_tree.get("parameters/loco/blend_position"))
	print("[mv] remote player drawn speed at 4.8 m/s fed at 20 Hz: min %.2f max %.2f m/s; gait blend %.2f" % [lo, hi, rb])
	_check(not remote.is_local(), "second player is a remote one")
	_check(lo > 4.3 and hi < 5.3, "remote player moves at an even speed (no 20 Hz pulsing)")
	_check(rb > 1.8, "remote player shows the run gait")

	# ------------------------------------------------------------ every body build: run on each, feet on the ground
	p._world = null
	var builds: Array = []
	for cat in CharacterModel.get_options().categories:
		if cat.id == "body":
			for o in cat.options: builds.append(String(o.id))
	for b in builds:
		var app: Dictionary = p.get_appearance()
		app["body"] = b
		p.set_appearance(app)
		p.teleport_to(Vector3(-6, 0.05, 0))
		p.camera.yaw = deg_to_rad(90.0)
		await _frames(0.6, [], "build_pre")
		var sk: Skeleton3D = p.model.skeleton
		var lf := sk.find_bone("LeftFoot")
		var rf := sk.find_bone("RightFoot")
		var hb := sk.find_bone("Hips")
		if lf < 0 or rf < 0 or hb < 0: continue
		var ankle_rest: float = sk.get_bone_global_rest(lf).origin.y
		var hips_rest: float = sk.get_bone_global_rest(hb).origin.y
		Input.action_press("move_left")
		await _frames(0.9, [], "build_pre")
		var lo_min := INF
		var lo_max := -INF
		var h_min := INF
		var h_max := -INF
		for i in 30:
			await _frames(1.0 / 30.0, [], "build_" + b)
			var base: float = p.visual_position().y
			var ly: float = (sk.global_transform * sk.get_bone_global_pose(lf)).origin.y - base
			var ry: float = (sk.global_transform * sk.get_bone_global_pose(rf)).origin.y - base
			var hy: float = (sk.global_transform * sk.get_bone_global_pose(hb)).origin.y - base
			lo_min = minf(lo_min, minf(ly, ry) - ankle_rest)
			lo_max = maxf(lo_max, minf(ly, ry) - ankle_rest)
			h_min = minf(h_min, hy)
			h_max = maxf(h_max, hy)
			if i == 12 and out_dir != "":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/build_%s.png" % [out_dir, b])
		Input.action_release("move_left")
		await _frames(0.5, [], "build_pre")
		print("[mv] build %-7s run: hips %.2f..%.2f m (rest %.2f, travel %.3f), lower ankle vs standing height %.3f..%.3f m, clips %s" % [b, h_min, h_max, hips_rest, h_max - h_min, lo_min, lo_max, str(p.model.loco_clips())])
		_check(h_max - h_min < 0.06 and lo_min > -0.07 and lo_max < 0.10 and h_min > hips_rest * 0.8, "build %s: level hips, upright, a foot on the ground every frame" % b)

func _box(pos: Vector3, size: Vector3, col: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	mi.material_override = m
	body.add_child(mi)
	add_child(body)

func _post(pos: Vector3) -> void:
	for k in 2:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 1.0, 0.08)
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.95, 0.9) if k == 0 else Color(0.85, 0.3, 0.25)
		mi.material_override = m
		mi.position = pos + Vector3(0, 0.5 + float(k), 0)
		add_child(mi)

## SPEC v31: a long unbroken sprint eases back to the jog (no UI); a short rest restores it; normal bursts never feel it.
func _sprint_fatigue(p: Player, tune: Resource) -> void:
	var dt := 1.0 / 60.0
	var run := float(tune.run_speed)
	var spr := float(tune.sprint_speed)
	var step := func(secs: float, sprinting: bool) -> void:
		var n := int(round(secs / dt))
		for i in n:
			p._sprinting = sprinting
			p.velocity = Vector3(lerpf(run, spr, p.sprint_factor()) if sprinting else run, 0, 0)
			p._update_sprint_fatigue(dt, tune)
	p._sprint_held = 0.0
	step.call(12.0, true)
	_check(p.sprint_factor() > 0.999, "sprint: full pace after 12 s")
	step.call(float(tune.sprint_full_seconds) + float(tune.sprint_ease_seconds) - 12.0 + 0.2, true)
	_check(p.sprint_factor() < 0.001, "sprint: eased back to the jog after %.0f s" % (float(tune.sprint_full_seconds) + float(tune.sprint_ease_seconds)))
	step.call(float(tune.sprint_recover_seconds) + 0.05, false)
	_check(p.sprint_factor() > 0.999 and p._sprint_held < 0.01, "sprint: %.1f s of jogging restores a full sprint" % float(tune.sprint_recover_seconds))
	# normal play: 8 s sprints with 2.5 s breaks never feel it
	var lowest := 1.0
	for k in 10:
		step.call(8.0, true)
		lowest = minf(lowest, p.sprint_factor())
		step.call(2.5, false)
	_check(lowest > 0.999, "sprint: 8 s bursts with short breaks are never slowed (lowest %.2f)" % lowest)
	# crossing the 800 m map holding sprint: only a little faster than jogging, clearly slower than a mount
	p._sprint_held = 0.0
	var dist := 0.0
	var t := 0.0
	while dist < 800.0 and t < 600.0:
		p._sprinting = true
		var v := lerpf(run, spr, p.sprint_factor())
		p.velocity = Vector3(v, 0, 0)
		p._update_sprint_fatigue(dt, tune)
		dist += v * dt
		t += dt
	print("[mv] 800 m holding sprint: %.0f s (jog %.0f s, unlimited sprint would be %.0f s)" % [t, 800.0 / run, 800.0 / spr])
	_check(t > 800.0 / spr * 1.2 and t < 800.0 / run, "sprint: holding sprint across 800 m is only a little quicker than jogging")
	p._sprint_held = 0.0
	p._sprinting = false
	p.velocity = Vector3.ZERO
