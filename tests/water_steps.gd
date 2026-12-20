extends RefCounted
## Water specialist visual test. Saves <out>/<prefix><view>.png for each view.
##   Forward+ (private copy):  see tools/water/shot.sh
##   args: --wout=/tmp/water_out  --wprefix=fp_  --wviews=lake,shore
const VIEWS := {
	"lake": [Vector3(-80, 10, 70), Vector3(-125, -1, 120), 15.5],
	"shore": [Vector3(-84.0, 0.6, 96.0), Vector3(-96, -1.4, 106), 15.5],
	"top": [Vector3(-96, 16, 96), Vector3(-100, -1.2, 104), 12.5],
	"river": [Vector3(30, 7, 122), Vector3(4, -1, 146), 14.0],
	"waterfall": [Vector3(-136, 4, 116), Vector3(-158, 4, 110), 15.0],
	"night": [Vector3(-80, 8, 72), Vector3(-125, -1, 120), 22.5],
	"sunset": [Vector3(-75, 5, 82), Vector3(-140, 0, 118), 18.6],
	"pond": [Vector3(66, 5, 92), Vector3(56, -1.2, 80), 10.5],
	"fountain": [Vector3(-2.0, 2.4, 9.0), Vector3(0, 1.2, 0), 14.0],
}

static func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.substr(key.length() + 3)
	return def

static func run(tree: SceneTree) -> void:
	var world = tree.get_first_node_in_group("world")
	if world == null:
		push_error("water_steps: no world")
		return
	var out := _arg("wout", "/tmp/water_out")
	var prefix := _arg("wprefix", "")
	var only := _arg("wviews", "").split(",", false)
	var smoke = tree.root.get_node("SmokeTest")
	var cam := Camera3D.new()
	cam.far = 2000.0
	cam.fov = 60.0
	tree.root.add_child(cam)
	print("[water_steps] renderer=", RenderingServer.get_current_rendering_method())
	for key in VIEWS:
		if only.size() > 0 and not only.has(key):
			continue
		var v: Array = VIEWS[key]
		cam.current = true
		cam.global_position = v[0]
		cam.look_at(v[1], Vector3.UP)
		world.sky.force_hour(v[2])
		for i in 8:
			await tree.process_frame
		await smoke.snap("%s/%s%s.png" % [out, prefix, key])
	# player standing in the shallows
	if only.is_empty() or only.has("player"):
		var p = Net.local_player()
		if p:
			world.sky.force_hour(15.5)
			var lc: Vector3 = Layout.LAKE.center
			var dir := Vector3(0.75, 0, -0.66).normalized()
			var spot := lc
			for i in 400:
				var q := lc + dir * (i * 0.25)
				if Layout.WATER_Y - world.height_at(q.x, q.z) < 0.45:
					spot = q
					break
			spot.y = world.height_at(spot.x, spot.z) + 0.05
			p.global_position = spot
			p.velocity = Vector3.ZERO
			cam.current = true
			cam.global_position = spot + dir * 5.5 + Vector3(1.5, 2.0, 1.0)
			cam.look_at(spot + Vector3(0, 0.8, 0), Vector3.UP)
			for i in 20:
				await tree.process_frame
			await smoke.snap("%s/%splayer.png" % [out, prefix])
	world.sky.force_hour(-1.0)
