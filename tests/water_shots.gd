extends SceneTree
## Water specialist: lean World-only review shots (no players/NPCs/UI, so it fits in memory under software Forward+).
##   tools/water/shot.sh <copy> fp|gl <prefix> [views]     -> /tmp/water_out/<prefix><view>.png
## args: --wout=DIR --wprefix=P --wviews=a,b  --water-no-depth
const VIEWS := {
	"lake": [Vector3(-60, 17, 102), Vector3(-128, -3, 116), 15.5],
	"shore": [Vector3(-84.0, 0.6, 96.0), Vector3(-96, -1.4, 106), 15.5],
	"top": [Vector3(-96, 16, 96), Vector3(-100, -1.2, 104), 12.5],
	"river": [Vector3(30, 7, 122), Vector3(4, -1, 146), 14.0],
	"waterfall": [Vector3(-136, 4, 116), Vector3(-158, 4, 110), 15.0],
	"night": [Vector3(-60, 12, 102), Vector3(-128, -3, 116), 22.5],
	"sunset": [Vector3(-75, 5, 82), Vector3(-140, 0, 118), 18.6],
	"pond": [Vector3(66, 5, 92), Vector3(56, -1.2, 80), 10.5],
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
