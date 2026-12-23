extends SceneTree
## Rendering: night-sky lab. SkyCycle + RenderDirector + the world grade pass + a small lit ground and a few blocks, no World
## (light on memory). Prints mean sky / cloud brightness and saves /tmp/render_out/sky_<prefix>_<hour>.png.
##   xvfb-run -a godot --rendering-method forward_plus -s res://tests/render_sky_lab.gd -- --hours=21.5,12 [--render-legacy] [--rprefix=x]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var prefix := "after"
	var hours: Array = [21.5]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rprefix="): prefix = a.substr(10)
		if a.begins_with("--hours="):
			hours = []
			for t in a.substr(8).split(","): hours.append(float(t))
	var sky: Node = load("res://src/world/sky_cycle.gd").new()
	root.add_child(sky)
	var layer := CanvasLayer.new()
	layer.name = "WorldGrade"
	layer.layer = -1
	root.add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var gm := ShaderMaterial.new()
	gm.shader = load("res://src/world/shaders/grade.gdshader")
	rect.material = gm
	layer.add_child(rect)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.45, 0.55, 0.35)
	ground.material_override = gmat
	root.add_child(ground)
	for i in 5:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(4, 6, 4)
		b.mesh = bm
		b.position = Vector3(-16 + i * 8, 3, -24)
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.95, 0.9, 0.8)
		b.material_override = mm
		root.add_child(b)
	var cam := Camera3D.new()
	cam.fov = 60
	root.add_child(cam)
	cam.position = Vector3(0, 2, 6)
	cam.look_at(Vector3(0, 9, -30), Vector3.UP)
	cam.current = true
	DirAccess.make_dir_recursive_absolute("/tmp/render_out")
	for h in hours:
		sky.force_hour(float(h))
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png("/tmp/render_out/sky_%s_%s.png" % [prefix, str(h)])
		var w := img.get_width()
		var hh := img.get_height()
		var top := Color(0, 0, 0)
		var mx := 0.0
		var n := 0
		for y in range(0, int(hh * 0.45), 4):
			for x in range(0, w, 4):
				var c := img.get_pixel(x, y)
				top += c
				n += 1
				mx = maxf(mx, (c.r + c.g + c.b) / 3.0)
		top /= float(n)
		var gnd := img.get_pixel(w / 2, int(hh * 0.92))
		print("[sky_lab] %s h=%.1f sky_mean=%d,%d,%d brightest_sky=%d ground=%d,%d,%d" % [prefix, h, top.r * 255, top.g * 255, top.b * 255,
			mx * 255, gnd.r * 255, gnd.g * 255, gnd.b * 255])
	quit()
