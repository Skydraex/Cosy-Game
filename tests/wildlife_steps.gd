extends RefCounted
## Wildlife team visual test.
##   tools/godot.sh --shot /tmp/wl/x.png 5 --script=res://tests/wildlife_steps.gd [--views=lineup,meadow,...]
## Saves /tmp/wl/<view>.png per view: lineup, meadow, village, plots, lake, frogs, night, sky.

const OUT := "/tmp/wl/"

static func _snap(tree: SceneTree, nm: String) -> void:
	await tree.root.get_node("SmokeTest").snap(OUT + nm + ".png")
	printerr("[wl] snap ", nm, " t=", Time.get_ticks_msec())

static func _wait(tree: SceneTree, secs: float) -> void:
	await tree.create_timer(secs).timeout

static func _move_player(tree: SceneTree, p: Vector3) -> void:
	var me := Net.local_player()
	if me:
		me.global_position = p + Vector3(0, 0.3, 0)
		if "velocity" in me:
			me.velocity = Vector3.ZERO

static func run(tree: SceneTree) -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	var world = tree.get_first_node_in_group("world")
	var wl = tree.get_first_node_in_group("wildlife")
	if world == null or wl == null:
		push_error("wildlife_steps: world or wildlife missing")
		return
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--views="):
			only = a.substr(8).split(",")
	var cam := Camera3D.new()
	cam.fov = 50.0
	cam.far = 1500.0
	tree.root.add_child(cam)
	cam.current = true
	var want := func(k: String) -> bool: return only.is_empty() or only.has(k)
	printerr("[wl] counts at start ", wl.counts(), " perches=", wl.perch_groups.size(), " high=", wl.high_perches.size(),
		" frogs=", wl.frogs.size(), " ducks=", wl.ducks.size(), " flocks=", wl.flocks.size())

	if want.call("lineup"):
		# every model side by side on the plaza, posed a little, close camera
		world.sky.force_hour(10.0)
		var base := Vector3(-6, 0, 22)
		var names := ["rabbit", "rabbit_grey", "rabbit_cream", "squirrel", "hedgehog", "frog", "duck_male", "duck_female",
			"duckling", "bird_robin", "bird_blue", "bird_yellow", "magpie", "owl", "fox", "deer"]
		var holder := Node3D.new()
		tree.root.add_child(holder)
		var x := 0.0
		for nm in names:
			var m := WildAssets.instance(nm)
			holder.add_child(m)
			var s := 1.5
			m.scale = Vector3.ONE * s
			m.position = base + Vector3(x, world.height_at(base.x + x, base.z), 0)
			m.rotation.y = PI * 0.82
			x += 0.85 if nm != "deer" else 1.2
		_move_player(tree, Vector3(-20, 0, 40))
		cam.global_position = base + Vector3(5.6, 1.4, 5.2)
		cam.look_at(base + Vector3(5.6, 0.35, 0), Vector3.UP)
		await _wait(tree, 0.5)
		await _snap(tree, "lineup")
		cam.global_position = base + Vector3(1.4, 0.7, 2.0)
		cam.look_at(base + Vector3(1.4, 0.3, 0), Vector3.UP)
		await _wait(tree, 0.2)
		await _snap(tree, "lineup_close")
		cam.global_position = base + Vector3(9.5, 0.8, 2.4)
		cam.look_at(base + Vector3(9.8, 0.35, 0), Vector3.UP)
		await _wait(tree, 0.2)
		await _snap(tree, "lineup_birds")
		holder.queue_free()

	if want.call("meadow"):
		world.sky.force_hour(8.0)
		var c: Vector3 = Layout.MEADOW.center
		_move_player(tree, c + Vector3(-30, 0, 0))
		await _wait(tree, 3.0)
		var best := _nearest_of(wl.active, c + Vector3(-30, 0, 0), ["rabbit", "deer", "squirrel"])
		printerr("[wl] meadow ", wl.counts())
		if best:
			var p: Vector3 = best.position
			cam.global_position = p + Vector3(3.5, 1.8, 3.5)
			cam.look_at(p + Vector3(0, 0.3, 0), Vector3.UP)
		await _wait(tree, 1.0)
		await _snap(tree, "meadow")
		if best:
			var p: Vector3 = best.position
			cam.global_position = p + Vector3(1.6, 0.6, 1.4)
			cam.look_at(p + Vector3(0, 0.25, 0), Vector3.UP)
		await _wait(tree, 0.6)
		await _snap(tree, "meadow_close")

	if want.call("village"):
		world.sky.force_hour(10.5)
		_move_player(tree, Vector3(0, 0, 18))
		await _wait(tree, 3.0)
		var fl = wl.flocks[0]
		printerr("[wl] village flock state ", fl.state, " group ", fl.cur_group)
		var bc: Vector3 = fl.birds[0].position
		cam.global_position = bc + Vector3(4, 2.5, 5)
		cam.look_at(bc, Vector3.UP)
		await _wait(tree, 0.3)
		await _snap(tree, "village_perched")
		# scare them: run the player through
		_move_player(tree, bc + Vector3(1.0, 0, 1.0))
		await _wait(tree, 1.2)
		cam.global_position = bc + Vector3(10, 4, 12)
		cam.look_at(fl.birds[0].position, Vector3.UP)
		await _snap(tree, "village_scatter")
		await _wait(tree, 2.5)
		cam.global_position = Vector3(10, 3, 30)
		cam.look_at(fl.birds[0].position, Vector3.UP)
		await _snap(tree, "village_flying")

	if want.call("lake"):
		world.sky.force_hour(16.0)
		var lc: Vector3 = Layout.LAKE.center
		_move_player(tree, lc + Vector3(0, 0, -60))
		await _wait(tree, 2.0)
		var d = wl.ducks[0]
		var p: Vector3 = d.position
		cam.global_position = p + Vector3(3.0, 1.6, 3.5)
		cam.look_at(p, Vector3.UP)
		await _wait(tree, 0.5)
		await _snap(tree, "lake_ducks")
		cam.global_position = p + Vector3(8.0, 5.0, 9.0)
		cam.look_at(p, Vector3.UP)
		await _wait(tree, 2.0)
		await _snap(tree, "lake_wide")

	if want.call("frogs"):
		world.sky.force_hour(19.0)
		if wl.frogs.size() > 0:
			var f = wl.frogs[0]
			_move_player(tree, f.pad_pos + Vector3(0, 0, -40))
			await _wait(tree, 2.0)
			var p: Vector3 = f.pad_pos
			cam.global_position = p + Vector3(1.4, 0.9, 1.6)
			cam.look_at(p + Vector3(0, 0.1, 0), Vector3.UP)
			await _wait(tree, 1.0)
			await _snap(tree, "frogs")

	if want.call("night"):
		world.sky.force_hour(23.0)
		_move_player(tree, Vector3(0, 0, 18))
		await _wait(tree, 3.0)
		printerr("[wl] night ", wl.counts())
		var shown := false
		for o in wl.owls:
			var b = o.birds[0]
			if b.visible:
				cam.global_position = b.position + Vector3(2.2, 0.4, 2.6)
				cam.look_at(b.position + Vector3(0, 0.3, 0), Vector3.UP)
				shown = true
				break
		if not shown:
			cam.global_position = Vector3(0, 5, 30)
			cam.look_at(Vector3(0, 2, 0), Vector3.UP)
		await _wait(tree, 0.5)
		await _snap(tree, "night_owl")
		cam.global_position = Vector3(6, 3, 34)
		cam.look_at(Vector3(0, 3, 0), Vector3.UP)
		await _snap(tree, "night_village")

	if want.call("sky"):
		world.sky.force_hour(12.0)
		_move_player(tree, Vector3(0, 0, 18))
		wl.debug_passage(Vector3(1, 0, 0), -20.0)
		await _wait(tree, 5.5)
		var pp: Vector3 = wl.passage.center
		cam.global_position = Vector3(pp.x - 30, 4, pp.z + 25)
		cam.look_at(pp, Vector3.UP)
		await _snap(tree, "sky_passage")

	world.sky.force_hour(-1.0)
	printerr("[wl] done ", wl.counts())

static func _nearest_of(arr: Array, p: Vector3, kinds: Array) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for c in arr:
		if kinds.has(c.species):
			var d: float = c.position.distance_to(p)
			if d < bd:
				bd = d
				best = c
	return best
