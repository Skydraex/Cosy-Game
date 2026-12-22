extends SceneTree
## Water specialist: wake-ring check in an empty scene (fast frames, no world). Saves /tmp/water_out/wake_test.png
##   xvfb-run ... godot.bin --path <copy> --rendering-method gl_compatibility -s res://tests/water_wake_test.gd
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var WW = load("res://src/world/world_water.gd")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.4, 0.55)
	root.add_child(env)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.global_position = Vector3(0, Layout.WATER_Y + 9.0, 9.0)
	cam.look_at(Vector3(0, Layout.WATER_Y, 0), Vector3.UP)
	cam.current = true
	var sw := Node3D.new()
	root.add_child(sw)
	var a0 := Vector3(-6, Layout.WATER_Y, 0)
	var b0 := Vector3(6, Layout.WATER_Y, 0)
	sw.global_position = a0
	var fx = WW.attach_swim_fx(sw)
	fx.set_state(fx.SWIM, true)
	var t0 := Time.get_ticks_msec()
	var frames := 0
	while true:
		var k := (Time.get_ticks_msec() - t0) / 3000.0
		if k >= 1.0:
			break
		sw.global_position = a0.lerp(b0, k)
		frames += 1
		await process_frame
	print("[wake_test] frames=", frames, " in 3 s; wake emitting=", fx._wake.emitting)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/water_out/wake_test.png")
	print("[wake_test] saved")
	quit()
