extends SceneTree
## Headless wildlife simulation test with a fake flat World (no rendering, no other teams):
##   tools/godot.sh --headless -s res://tests/wildlife_sim_test.gd
## Runs ~40 simulated seconds per scenario, walking/running a fake player around, and prints
## timings + counts. Catches runtime errors and runaway loops in src/wildlife quickly.

const FAKE_WORLD := """
extends Node3D
var sky = null
func height_at(x: float, z: float) -> float:
	return 0.4 * sin(x * 0.05) * cos(z * 0.04)
func is_water(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(Vector2(Layout.LAKE.center.x, Layout.LAKE.center.z)) < Layout.LAKE.radius
func get_spawn_points(kind: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in 10:
		out.append(Vector3(20 + i * 4, 0, -20 - i * 3))
	return out
func is_night() -> bool:
	return false
"""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var wr := Node3D.new()
	wr.name = "WorldRoot"
	root.add_child(wr)
	var ws := GDScript.new()
	ws.source_code = FAKE_WORLD
	ws.reload()
	var w: Node3D = ws.new()
	w.name = "World"
	w.add_to_group("world")
	wr.add_child(w)
	var player := Node3D.new()
	player.add_to_group("player")
	wr.add_child(player)
	var cam := Camera3D.new()
	wr.add_child(cam)
	cam.current = true
	var gs: Node = root.get_node("GameState")
	gs.in_game = true
	var t0 := Time.get_ticks_msec()
	var wl: Node3D = load("res://src/wildlife/wildlife_manager.gd").new()
	wr.add_child(wl)
	print("[wlsim] manager added in %d ms" % (Time.get_ticks_msec() - t0))
	for i in 5:
		await physics_frame
	var spots := [["meadow", Layout.MEADOW.center, 8.0], ["plots", Layout.LEGACY_PLOTS[0], 7.0], ["village", Layout.VILLAGE, 13.0],
		["lake", Layout.LAKE.center + Vector3(0, 0, -Layout.LAKE.radius - 4.0), 19.0], ["night", Layout.VILLAGE, 23.0]]
	for sp in spots:
		gs.world.time.minute = int(sp[2] * 60.0)
		var c: Vector3 = sp[1]
		player.position = c + Vector3(-12, 0, 0)
		cam.position = player.position + Vector3(0, 3, 6)
		var worst := 0
		var total := 0
		var frames := 0
		for f in 2400:     # 40 s at 60 fps
			var t := f / 60.0
			# stroll for 20 s, then sprint through
			var spd := 1.5 if t < 20.0 else 6.0
			player.position += Vector3(cos(t * 0.3), 0, sin(t * 0.3)) * spd / 60.0
			cam.position = player.position + Vector3(0, 3, 6)
			cam.look_at(player.position)
			var s := Time.get_ticks_usec()
			await process_frame
			var e := Time.get_ticks_usec() - s
			worst = maxi(worst, e)
			total += e
			frames += 1
		print("[wlsim] %s: avg frame %.2f ms, worst %.1f ms, counts %s" % [sp[0], total / 1000.0 / frames, worst / 1000.0, wl.counts()])
	print("[wlsim] perches=%d high=%d frogs=%d ducks=%d flocks=%d owls=%d" % [wl.perch_groups.size(), wl.high_perches.size(), wl.frogs.size(), wl.ducks.size(), wl.flocks.size(), wl.owls.size()])
	print("[wlsim] done")
	quit()
