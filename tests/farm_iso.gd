extends Node
## Isolated Farm harness (doesn't boot other teams' world parts):
##   tools/godot.sh --headless res://tests/farm_iso.tscn -- --script=res://tests/farm_logic.gd
##   xvfb-run -a tools/godot.sh --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 \
##       res://tests/farm_iso.tscn -- --script=res://tests/farm_steps.gd --shot=/tmp/x.png
## Builds /root/Main/WorldRoot with only Farm (+ optional real Player/Lookdev env), then runs the step script.
var args := {}

func _ready() -> void:
	name = "SmokeTest"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1]
	GameState.profile = {"name": "Tester", "appearance": {}}
	GameState.new_world("FarmIso")
	Net.host(false)
	var main := Node.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	var wr := Node3D.new()
	wr.name = "WorldRoot"
	main.add_child(wr)
	_env(wr)
	var farm: Node = load("res://src/farm/farm_manager.gd").new()
	farm.name = "Farm"
	wr.add_child(farm)
	if args.get("players", "0") == "1" and ResourceLoader.exists("res://src/player/player_manager.gd"):
		var pm: Node = load("res://src/player/player_manager.gd").new()
		pm.name = "Players"
		wr.add_child(pm)
	GameState.in_game = true
	await get_tree().process_frame
	Net.notify_world_ready()
	for i in 30: await get_tree().process_frame
	if args.has("script"):
		var s = load(args.script)
		if s and s.has_method("run"):
			await s.run(get_tree())
	if args.has("shot"):
		await snap(args.shot)
	print("[farm_iso] done")
	get_tree().quit()

func _env(wr: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.shadow_enabled = true
	wr.add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.8, 0.95)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.9)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	wr.add_child(we)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.5, 0.74, 0.34)
	ground.material_override = gm
	ground.position.y = -0.01
	wr.add_child(ground)

func snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[smoke] saved ", path)
