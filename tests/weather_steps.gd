extends RefCounted
## Weather team visual test. For each view x state x hour: teleports the player, places a camera
## behind them, forces the weather (instant) and the sky hour, waits, saves /tmp/wx_<view>_<state>_<hour>.png
##   tools/godot.sh --shot /tmp/wx.png 4 --script=res://tests/weather_steps.gd --views=plaza --states=rain,storm --hours=11,22
## --transition=1 instead records a clear -> rain -> rainbow sequence (several frames over game minutes).

const VIEWS := {
	# player position, camera offset from player, look-at offset
	"plaza": [Vector3(2, 0, 14), Vector3(5, 3.6, 9), Vector3(-1, 1.6, -8)],
	"lake": [Vector3(-92, 0, 96), Vector3(6, 4.0, -9), Vector3(-18, 0, 18)],
	"plots": [Vector3(-48, 0, 22), Vector3(9, 4.5, 6), Vector3(-18, 1, -2)],
	"wide": [Vector3(6, 0, 30), Vector3(14, 9, 22), Vector3(-8, 4, -40)],
}

static func run(tree: SceneTree) -> void:
	var world = tree.get_first_node_in_group("world")
	var weather = tree.get_first_node_in_group("weather")
	if world == null or weather == null:
		push_error("weather_steps: missing world/weather")
		return
	var views: PackedStringArray = ["plaza"]
	var states: PackedStringArray = ["clear"]
	var hours: PackedStringArray = ["11"]
	var transition := false
	var combos: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--views="): views = a.substr(8).split(",")
		elif a.begins_with("--states="): states = a.substr(9).split(",")
		elif a.begins_with("--hours="): hours = a.substr(8).split(",")
		elif a.begins_with("--transition="): transition = true
		elif a.begins_with("--shots="): combos = a.substr(8).split(",")
	var cam := Camera3D.new()
	cam.far = 900.0
	cam.fov = 62.0
	tree.root.add_child(cam)
	cam.current = true
	var shot = tree.root.get_node("SmokeTest")
	var me: Node3D = Net.local_player()
	if transition:
		await _transition(tree, world, weather, cam, me, shot)
		return
	if combos.size() > 0:
		for c in combos:
			var parts := c.split(":")
			await _one(tree, world, weather, cam, me, shot, parts[0], parts[1], parts[2])
		return
	for v in views:
		for h in hours:
			for s in states:
				await _one(tree, world, weather, cam, me, shot, v, s, h)

static func _one(tree: SceneTree, world, weather, cam: Camera3D, me: Node3D, shot, v: String, s: String, h: String) -> void:
	var d: Array = VIEWS[v]
	_place(world, cam, me, d)
	_set_hour(world, float(h))
	weather.force_weather(s, 600, true)
	for i in 45:
		await tree.process_frame
		_place(world, cam, me, d)
	await shot.snap("/tmp/wx_%s_%s_%s.png" % [v, s, h])

static func _set_hour(world, h: float) -> void:
	world.sky.force_hour(h)
	GameState.world.time.minute = int(h * 60.0) % 1440

static func _place(world, cam: Camera3D, me: Node3D, d: Array) -> void:
	var p: Vector3 = d[0]
	p.y = world.height_at(p.x, p.z)
	if me:
		me.global_position = p
		if me is CharacterBody3D:
			(me as CharacterBody3D).velocity = Vector3.ZERO
	cam.global_position = p + d[1]
	cam.look_at(p + d[2], Vector3.UP)

static func _transition(tree: SceneTree, world, weather, cam: Camera3D, me: Node3D, shot) -> void:
	var d: Array = VIEWS["plaza"]
	_set_hour(world, 13.0)
	weather.force_weather("clear", 600, true)
	for i in 30:
		await tree.process_frame
		_place(world, cam, me, d)
	weather.force_weather("rain", 600, false)
	# run game minutes fast: 1 frame ~ several game minutes via faster clock
	var seq := [0, 10, 20, 35, 60]
	var last := 0
	for m in seq:
		var dt: int = m - last
		last = m
		for i in dt:
			weather._process(1.0)       # one game minute per call
		for i in 20:
			await tree.process_frame
			_place(world, cam, me, d)
		await shot.snap("/tmp/wx_tr_rain_%02d.png" % m)
	weather.force_weather("rainbow", 600, false)
	last = 0
	for m in [0, 20, 45, 80]:
		var dt2: int = m - last
		last = m
		for i in dt2:
			weather._process(1.0)
		for i in 20:
			await tree.process_frame
			_place(world, cam, me, d)
		await shot.snap("/tmp/wx_tr_rainbow_%02d.png" % m)
