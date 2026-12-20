extends RefCounted
## World team visual test: flies a camera to vantage points at different times of day.
## tools/godot.sh --shot /tmp/world.png 4 --script=res://tests/world_steps.gd [--views=village,lake]
## Saves /tmp/w_<view>.png for each view.

const VIEWS := {
	"village": [Vector3(28, 14, 46), Vector3(0, 2, 0), 10.0],
	"plaza": [Vector3(-2.0, 1.9, 18.2), Vector3(-3.6, 2.3, 2.0), 17.3],            # hero: eye height, ~8 m from the fountain, golden hour
	"plaza_wide": [Vector3(8, 3.2, 20), Vector3(0, 2, -10), 15.0],
	"lake_shore": [Vector3(-73.5, 4.6, 105), Vector3(-150, 2.0, 111), 16.5],                  # hero: shore level, framed by the bank trees
	"night_plaza": [Vector3(-2.0, 1.9, 18.2), Vector3(-3.6, 2.3, 2.0), 22.5],
	"plots": [Vector3(-20, 26, 110), Vector3(-30, 0, 50), 9.0],
	"forest": [Vector3(-40, 12, -45), Vector3(-85, 4, -100), 11.0],
	"quarry": [Vector3(60, 22, -40), Vector3(112, 4, -98), 13.0],
	"lake": [Vector3(-93.5, 7.5, 70), Vector3(-125, -1, 118), 16.5],
	"meadow": [Vector3(60, 8, 50), Vector3(110, 1, 100), 12.0],
	"overview": [Vector3(0, 190, 260), Vector3(0, 0, -10), 12.0],
	"sunset": [Vector3(-97.5, 4.6, 59.0), Vector3(-126, 4.0, 112), 18.6],
	"night": [Vector3(-3, 6, 24), Vector3(0, 2, -8), 22.5],
	"night_meadow": [Vector3(80, 4, 70), Vector3(105, 1, 95), 23.0],
	"dawn": [Vector3(60, 14, 40), Vector3(120, 8, -20), 5.9],
	"river": [Vector3(30, 9, 118), Vector3(0, -1, 146), 14.0],
	"river_end": [Vector3(130, 30, 125), Vector3(195, 2, 172), 11.0],
	"ground": [Vector3(-46, 1.8, -50), Vector3(-80, 2, -90), 10.5],
	"glade": [Vector3(-114.5, 6.2, -131.4), Vector3(-126, 4.0, -136.5), 21.5],
	"glade_day": [Vector3(-114.5, 6.2, -131.4), Vector3(-126, 4.0, -136.5), 12.0],
	"hut": [Vector3(-85, 4.0, 68), Vector3(-96, 1.5, 81), 16.5],
	"door": [Vector3(-4.5, 1.7, 17.5), Vector3(-11.0, 3.6, 26.0), 14.0],                    # scale check: 1.86 m figure at the bakery door
	"home_gate": [Vector3(-33.5, 2.2, 10.6), Vector3(-48.0, 3.4, 7.3), 15.5],
	"orchard": [Vector3(-50, 5.5, 46), Vector3(-70, 2.0, 30), 15.5],
	"plaza_n": [Vector3(-9, 2.6, -24), Vector3(2, 1.6, 0), 16.0],
	"tunnel": [Vector3(-86, 4.5, -106), Vector3(-98, 3, -117), 11.0],
	"waterfall": [Vector3(-130, 6, 112), Vector3(-158, 5, 110), 15.0],
	"cave": [Vector3(-162, 1.0, 110.5), Vector3(-180, 0.5, 108), 15.0],
	"garden": [Vector3(112, 9, 32), Vector3(128, -0.5, 18), 16.0],
	"ponds": [Vector3(70, 8, 95), Vector3(56, -1, 80), 10.0],
	"plots_close": [Vector3(-40, 9, 22), Vector3(-70, 0, 20), 9.5],
}

static func run(tree: SceneTree) -> void:
	var world = tree.get_first_node_in_group("world")
	if world == null:
		push_error("world_steps: no world")
		return
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--views="):
			only = a.substr(8).split(",")
	var cam := Camera3D.new()
	cam.far = 2000.0
	cam.fov = 60.0
	tree.root.add_child(cam)
	for key in VIEWS:
		if only.size() > 0 and not only.has(key):
			continue
		var v: Array = VIEWS[key]
		cam.current = true
		cam.global_position = v[0]
		cam.look_at(v[1], Vector3.UP)
		world.sky.force_hour(v[2])
		for i in 12:
			await tree.process_frame
		await tree.root.get_node("SmokeTest").snap("/tmp/w_%s.png" % key)
	world.sky.force_hour(-1.0)
	if OS.get_cmdline_user_args().has("--dump-markers"):
		var f := FileAccess.open("/tmp/world_markers.txt", FileAccess.WRITE)
		var m: Dictionary = world.markers()
		var keys := m.keys()
		keys.sort()
		for k in keys:
			var v: Vector3 = m[k]
			f.store_line("%s|%.1f|%.1f|%.1f" % [k, v.x, v.y, v.z])
		f.close()
	var t := 0
	while not world.nav_ready and t < 600:
		await tree.process_frame
		t += 1
	print("[world_steps] nav_ready=%s polys=%d" % [world.nav_ready, world.nav.navigation_mesh.get_polygon_count()])
