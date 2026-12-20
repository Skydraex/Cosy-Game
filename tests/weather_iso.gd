extends Node
## Weather isolated harness (World + Weather only, no players/UI): fast weather screenshots.
##   xvfb-run ... godot --path . res://tests/weather_iso.tscn -- --shots=plaza:rain:11,lake:storm:21,rainbow:rainbow:16 [--transition]
## Saves /tmp/wx_<view>_<state>_<hour>.png; --transition saves /tmp/wx_tr_rain_<min>.png (partly cloudy -> rain).
const VIEWS := {
	"plaza": [Vector3(-4, 3.2, 22), Vector3(2, 1.8, 2)],
	"lake": [Vector3(-86, 4.0, 87), Vector3(-110, 0, 114)],
	"plots": [Vector3(-39, 4.5, 28), Vector3(-66, 1, 20)],
	"rainbow": [Vector3(-2, 5, 6), Vector3(60, 16, -36)],
	"wide": [Vector3(20, 9, 52), Vector3(-2, 4, -10)],
}
func _ready() -> void:
	var combos: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="): combos = a.substr(8).split(",")
	GameState.new_world("Iso")
	GameState.in_game = true
	Engine.time_scale = 0.01
	var main := Node.new(); main.name = "Main"; get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	var wr := Node3D.new(); wr.name = "WorldRoot"; main.add_child(wr)
	var w: Node = load("res://src/world/world_builder.gd").new(); w.name = "World"; wr.add_child(w)
	var we: Node = load("res://src/weather/weather_manager.gd").new(); we.name = "Weather"; wr.add_child(we)
	print("[iso] weather added")
	var cam := Camera3D.new(); cam.far = 900.0; cam.fov = 62.0; wr.add_child(cam); cam.current = true
	print("[iso] built")
	var skip_weather := OS.get_cmdline_user_args().has("--noweather")
	if skip_weather: we.queue_free()

	for c in combos:
		var p := c.split(":")
		var v: Array = VIEWS[p[0]]
		cam.global_position = v[0]; cam.look_at(v[1], Vector3.UP)
		w.sky.force_hour(float(p[2]))
		GameState.world.time.minute = int(float(p[2]) * 60.0)
		if is_instance_valid(we): we.force_weather(p[1], 600, true)
		for i in 14: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/wx_%s_%s_%s.png" % [p[0], p[1], p[2]])
		print("[iso] saved ", c)
	if OS.get_cmdline_user_args().has("--transition"):
		var v2: Array = VIEWS["plaza"]
		cam.global_position = v2[0]; cam.look_at(v2[1], Vector3.UP)
		w.sky.force_hour(13.0); GameState.world.time.minute = 780
		we.force_weather("partly_cloudy", 600, true)
		for i in 3: await get_tree().process_frame
		we.force_weather("rain", 600, false)
		var last := 0
		for m in [0, 15, 30, 50]:
			for k in m - last: we._process(1.0)
			last = m
			for i in 12: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("/tmp/wx_tr_rain_%02d.png" % m)
			print("[iso] saved tr ", m)
	get_tree().quit()
