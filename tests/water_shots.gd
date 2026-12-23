extends SceneTree
## Water specialist: lean World-only review shots (no players/NPCs/UI, so it fits in memory under software Forward+).
##   tools/water/shot.sh <copy> fp|gl <prefix> [views]     -> /tmp/water_out/<prefix><view>.png
## args: --wout=DIR --wprefix=P --wviews=a,b  --water-no-depth
const VIEWS := {
	"lake": [Vector3(-98, 7, 134), Vector3(-150, -1, 104), 15.5],
	"shore": [Vector3(-84.0, 0.6, 96.0), Vector3(-96, -1.4, 106), 15.5],
	"top": [Vector3(-96, 16, 96), Vector3(-100, -1.2, 104), 12.5],
	"river": [Vector3(30, 7, 122), Vector3(4, -1, 146), 14.0],
	"waterfall": [Vector3(-136, 4, 116), Vector3(-158, 4, 110), 15.0],
	"night": [Vector3(-98, 7, 134), Vector3(-150, -1, 104), 22.5],
	"sunset": [Vector3(-75, 5, 82), Vector3(-140, 0, 118), 18.6],
	"pond": [Vector3(66, 5, 92), Vector3(56, -1.2, 80), 10.5],
	"fountain": [Vector3(7.5, 3.4, 9.5), Vector3(0, 1.9, 0), 14.5],
	"fountain_close": [Vector3(3.6, 1.7, 5.6), Vector3(0.5, 0.7, 1.5), 14.5],
	"fountain_night": [Vector3(7.5, 3.4, 9.5), Vector3(0, 1.9, 0), 22.0],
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
	print("[water_shots] saved ", path)

func _run() -> void:
	var out := _arg("wout", "/tmp/water_out")
	var prefix := _arg("wprefix", "")
	var only := _arg("wviews", "").split(",", false)
	print("[water_shots] renderer=", RenderingServer.get_current_rendering_method())
	var w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	await create_timer(2.0).timeout          # let the noise textures finish generating
	var cam := Camera3D.new()
	cam.far = 2000.0
	cam.fov = 60.0
	root.add_child(cam)
	for key in VIEWS:
		if only.size() > 0 and not only.has(key):
			continue
		var v: Array = VIEWS[key]
		cam.current = true
		cam.global_position = v[0]
		cam.look_at(v[1], Vector3.UP)
		w.sky.force_hour(v[2])
		for i in 6:
			await process_frame
		await _snap("%s/%s%s.png" % [out, prefix, key])
	if only.has("falls_now") or only.has("falls_close"):
		# P75: the village waterfall wherever WorldFeatures puts it now (the fixed "waterfall" view predates the 800 m map)
		var f: Vector3 = WorldFeatures.FALLS
		var gy: float = Layout.WATER_Y
		for vk in ["falls_now", "falls_close"]:
			if not only.has(vk):
				continue
			var d := 26.0 if vk == "falls_now" else 12.0
			cam.global_position = Vector3(f.x + d, gy + (6.0 if vk == "falls_now" else 3.0), f.z + d * 0.35)
			cam.look_at(Vector3(f.x, gy + (6.0 if vk == "falls_now" else 4.0), f.z), Vector3.UP)
			w.sky.force_hour(15.0)
			for i in 6:
				await process_frame
			await _snap("%s/%s%s.png" % [out, prefix, vk])
	if only.is_empty() or only.has("moon"):
		# night, looking across the lake straight toward the moon so its path lies on the water
		w.sky.force_hour(22.5)
		for i in 3:
			await process_frame
		var to_light: Vector3 = w.sky.sun.global_transform.basis.z
		var flat := Vector3(to_light.x, 0, to_light.z).normalized()
		var lcm: Vector3 = Layout.LAKE.center
		cam.global_position = Vector3(lcm.x, Layout.WATER_Y + 3.2, lcm.z) - flat * 26.0
		cam.look_at(Vector3(lcm.x, Layout.WATER_Y, lcm.z) + flat * 30.0, Vector3.UP)
		print("[water_shots] moon dir ", to_light, " energy ", w.sky.sun.light_energy)
		for i in 6:
			await process_frame
		await _snap("%s/%smoon.png" % [out, prefix])
	if only.is_empty() or only.has("swim"):
		# a stand-in swimmer crossing the lake: wake rings behind, disturbance rings round it, a splash where it jumped in
		w.sky.force_hour(15.5)
		var lc2: Vector3 = Layout.LAKE.center
		var sw := Node3D.new()
		var body := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.22
		sph.height = 0.44
		body.mesh = sph
		body.position.y = 0.12
		sw.add_child(body)
		root.add_child(sw)
		var a0 := Vector3(lc2.x + 14.0, Layout.WATER_Y, lc2.z - 6.0)
		var b0 := Vector3(lc2.x + 6.0, Layout.WATER_Y, lc2.z - 2.0)
		sw.global_position = a0
		var fx = WorldWater.attach_swim_fx(sw)
		fx.set_state(fx.SWIM, true)
		cam.global_position = b0 + Vector3(3.0, 4.2, 7.5)
		cam.look_at((a0 + b0) * 0.5, Vector3.UP)
		var t0 := Time.get_ticks_msec()
		var dur := 4.0
		while true:
			var k := (Time.get_ticks_msec() - t0) / 1000.0 / dur
			if k >= 1.0:
				break
			sw.global_position = a0.lerp(b0, k)
			if not OS.get_cmdline_user_args().has("--wake-only"):
				w.water.set_disturbance(0, sw.global_position, 1.0)
			await process_frame
		WorldWater.splash_at(root, b0 + Vector3(1.5, 0, 1.5), 1.0)
		var t1 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t1 < 350:
			await process_frame
		await _snap("%s/%sswim.png" % [out, prefix])
		w.water.clear_disturbance(0)
		sw.queue_free()
	if only.is_empty() or only.has("player"):
		w.sky.force_hour(15.5)
		var lc: Vector3 = Layout.LAKE.center
		var dir := Vector3(0.75, 0, -0.66).normalized()
		var spot := lc
		for i in 400:
			var q := lc + dir * (i * 0.25)
			if Layout.WATER_Y - w.height_at(q.x, q.z) < 0.45:
				spot = q
				break
		spot.y = w.height_at(spot.x, spot.z)
		var fig: Node3D
		if ClassDB.class_exists("Node3D") and ResourceLoader.exists("res://src/player/character_model.gd"):
			var cm_script = load("res://src/player/character_model.gd")
			if cm_script and cm_script.can_instantiate():
				fig = cm_script.new()
				root.add_child(fig)
				if fig.has_method("set_appearance"):
					fig.set_appearance(cm_script.default_appearance())
		if fig == null:
			var mi := MeshInstance3D.new()
			var cap := CapsuleMesh.new()
			cap.radius = 0.23
			cap.height = 1.86
			mi.mesh = cap
			mi.position.y = 0.93
			fig = Node3D.new()
			fig.add_child(mi)
			root.add_child(fig)
		fig.global_position = spot
		fig.rotation.y = atan2(dir.x, dir.z)
		if w.water:
			w.water.set_disturbance(0, spot, 0.5)
		cam.global_position = spot + dir * 5.0 + Vector3(1.6, 2.1, 1.2)
		cam.look_at(spot + Vector3(0, 0.8, 0), Vector3.UP)
		for i in 12:
			await process_frame
		await _snap("%s/%splayer.png" % [out, prefix])
	quit()
