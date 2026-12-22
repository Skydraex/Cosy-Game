extends RefCounted
## Swimming check in the real world (Skill-feel / animation): drops the local player into the lake, waits for the swim
## state, records treading water and a breaststroke swim, saves a contact sheet and 15 fps frames.
##   Forward+ in a private copy, fixed step:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" /home/claude/tools/godot.bin \
##     --audio-driver Dummy --path <copy> --rendering-driver vulkan --rendering-method forward_plus --resolution 1280x720 \
##     --fixed-fps 30 res://tests/smoke_test.tscn -- --autostart --shot=/tmp/swim/last.png --secs=2 \
##     --script=res://tests/skillfeel_swim_steps.gd --sout=/tmp/swim
const CELL := Vector2i(640, 360)

static func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.substr(key.length() + 3)
	return def

static func run(tree: SceneTree) -> void:
	var out := _arg("sout", "/tmp/swim")
	DirAccess.make_dir_recursive_absolute(out + "/frames")
	var me: Node3D = Net.local_player()
	if me == null:
		push_error("swim_steps: no local player")
		return
	print("[swim] can_swim=", me.call("_can_swim"), " has clips: ", CharacterModel.has_animation("hv/swim_idle"), " ", CharacterModel.has_animation("hv/swim_forward"))
	var lake: Vector3 = Layout.LAKE.center
	me.global_position = Vector3(lake.x + 6.0, Layout.WATER_Y - 0.4, lake.z - 4.0)
	me.set("velocity", Vector3.ZERO)
	var cam := Camera3D.new()
	cam.fov = 48.0
	cam.far = 2000.0
	tree.root.add_child(cam)
	cam.current = true
	var frames: Array = []
	var marks := {}
	var t := 0.0
	var fc := 0
	var phase := "sink"
	var fwd_pressed := false
	while t < 9.5:
		await tree.process_frame
		t += tree.root.get_process_delta_time()
		fc += 1
		var p := me.global_position
		var side: Vector3 = (me.call("get_forward") as Vector3).cross(Vector3.UP).normalized()
		cam.global_position = p + side * 4.2 + (me.call("get_forward") as Vector3) * 1.4 + Vector3(0, Layout.WATER_Y - p.y + 1.5, 0)
		cam.look_at(Vector3(p.x, Layout.WATER_Y + 0.15, p.z), Vector3.UP)
		var swimming: bool = me.call("is_swimming")
		if swimming and not marks.has("swim"):
			marks["swim"] = t
			print("[swim] swimming at t=%.2f  y=%.2f (surface %.2f)" % [t, p.y, Layout.WATER_Y])
		if marks.has("swim") and t > float(marks.swim) + 3.0 and not fwd_pressed:
			fwd_pressed = true
			marks["go"] = t
			Input.action_press("move_forward")
		if fwd_pressed and t > float(marks.go) + 4.0:
			break
		if fc % 2 == 0 and marks.has("swim"):
			await RenderingServer.frame_post_draw
			var img := tree.root.get_texture().get_image()
			img.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
			img.convert(Image.FORMAT_RGBA8)
			frames.append([t, img])
	Input.action_release("move_forward")
	print("[swim] marks=", marks, " frames=", frames.size(), " final speed=", me.get("net_speed"), " swimming=", me.call("is_swimming"))
	for i in frames.size():
		(frames[i][1] as Image).save_png(out + "/frames/f%03d.png" % i)
	if frames.is_empty() or not marks.has("swim"):
		print("[swim] FAIL: never entered the swim state")
		return
	var t0: float = marks.swim
	var tg: float = marks.get("go", t0 + 3.0)
	var picks := [t0 + 0.6, t0 + 1.4, t0 + 2.2, t0 + 2.9, tg + 0.5, tg + 1.0, tg + 1.4, tg + 1.8, tg + 2.2, tg + 2.6, tg + 3.0, tg + 3.6]
	var sheet := Image.create(CELL.x * 4, CELL.y * 3, false, Image.FORMAT_RGBA8)
	for i in picks.size():
		var best: Array = frames[0]
		for f in frames:
			if absf(float(f[0]) - float(picks[i])) < absf(float(best[0]) - float(picks[i])):
				best = f
		sheet.blit_rect(best[1], Rect2i(Vector2i.ZERO, CELL), Vector2i((i % 4) * CELL.x, (i / 4) * CELL.y))
	sheet.save_png(out + "/skillfeel_swim.png")
	print("[swim] saved ", out, "/skillfeel_swim.png")
