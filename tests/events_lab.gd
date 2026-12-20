extends Node
## Events team isolated lab: a minimal /root/Main/WorldRoot (ground, sky light, fallback player) with
## ONLY the event manager, so events can be checked even while other teams' parts are mid-rewrite.
## Run (shared lock like tools/godot.sh --shot):
##   flock -s /tmp/hearthvale_godot.lock timeout 400 xvfb-run -a -s "-screen 0 1600x900x24" /home/claude/tools/godot \
##     --audio-driver Dummy --path . --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 \
##     res://tests/events_lab.tscn -- --ev=all --out=/tmp/ev --act=1
## Reuses tests/events_steps.gd for the tour (it calls SmokeTest.snap -> we provide snap()).

const FB := preload("res://tests/gameplay_fallback.gd")
const Steps := preload("res://tests/events_steps.gd")

var args := {}

func _ready() -> void:
	name = "SmokeTest"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1]
	await get_tree().process_frame
	var main := Node.new()
	main.name = "Main"
	get_tree().root.add_child(main)
	var wr := Node3D.new()
	wr.name = "WorldRoot"
	main.add_child(wr)
	GameState.profile = {"name": "Tester", "appearance": {}}
	GameState.new_world("Lab")
	var kit = load("res://src/gameplay/starting_kit.gd") if ResourceLoader.exists("res://src/gameplay/starting_kit.gd") else null
	if kit and kit.has_method("give"): kit.give()
	for t in ["pickaxe", "axe", "fishing_rod"]:
		if ItemDB.has(t) and Inventory.count(t) == 0: Inventory.add(t)
	Net.players[1] = {"name": "Tester", "appearance": {}}
	FB.ensure(get_tree())
	var ev: Node3D = load("res://src/events/event_manager.gd").new()
	ev.name = "Events"
	wr.add_child(ev)
	for f in DirAccess.get_files_at("res://src/events"):
		if f.ends_with(".gd") and load("res://src/events/" + f) == null:
			print("[lab] FAILED to load ", f)
	await get_tree().create_timer(0.5).timeout
	if String(args.get("ev", "")) == "none":
		get_tree().quit()
		return
	await Steps.run(get_tree())
	await snap(String(args.get("out", "/tmp/ev")) + "_end.png")
	print("[lab] done")
	get_tree().quit()

func snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[smoke] saved ", path)
