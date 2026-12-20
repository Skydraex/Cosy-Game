extends Node
## Boots the game straight into a solo world, waits, saves a screenshot, quits.
## Args (after --):  --shot=/tmp/x.png  --secs=6  --script=res://tests/my_steps.gd
##   The optional script must define:  static func run(tree: SceneTree) -> void  (may await)
##   Use it to move the camera/player, open panels, act, etc. before the screenshot.
##   Extra shots: call  SmokeTest.snap("/tmp/y.png")  from your script (awaitable).

var args := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1]
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	GameState.profile = {"name": args.get("name", "Tester"), "appearance": {}}
	var kit = load("res://src/gameplay/starting_kit.gd") if ResourceLoader.exists("res://src/gameplay/starting_kit.gd") else null
	if kit and kit.has_method("give"): kit.give()
	main.start_host(false, "SmokeTest", false)
	var secs := float(args.get("secs", "6"))
	await get_tree().create_timer(secs).timeout
	if args.has("script"):
		var s = load(args.script)
		if s and s.has_method("run"):
			await s.run(get_tree())
	await snap(args.get("shot", "/tmp/shot.png"))
	print("[smoke] errors-check done; quitting")
	get_tree().quit()

func snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[smoke] saved ", path)
