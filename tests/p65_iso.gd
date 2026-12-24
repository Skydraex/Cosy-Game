extends Node
## Low-memory full-map harness for the P65 ground frames: builds /root/Main/WorldRoot with only World, Resources and
## Players (no NPCs, interiors, housing, HUD), then runs tests/p65_ground_shots.gd (or `--script=res://...` with a static run(tree)). Forward+ needs HV_HEAVY=1:
##   HV_HEAVY=1 VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 1280x720x24" /home/claude/tools/godot.bin \
##     --audio-driver Dummy --path <copy> --rendering-driver vulkan --rendering-method forward_plus --resolution 1280x720 \
##     res://tests/p65_iso.tscn -- --out=/tmp/p65

func _ready() -> void:
	GameState.profile = {"name": "Tester", "appearance": {}}
	GameState.new_world("P65Iso")
	Net.host(false)
	var main := Node.new()
	main.name = "Main"
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	var wr := Node3D.new()
	wr.name = "WorldRoot"
	main.add_child(wr)
	for part in [["World", "res://src/world/world_builder.gd"], ["Resources", "res://src/gameplay/resource_manager.gd"],
			["Players", "res://src/player/player_manager.gd"]]:
		var n: Node = load(part[1]).new()
		n.name = part[0]
		wr.add_child(n)
		await get_tree().process_frame
	GameState.in_game = true
	Net.notify_world_ready()
	var script_path := "res://tests/p65_ground_shots.gd"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--script="):
			script_path = a.substr(9)
	await load(script_path).run(get_tree())
	get_tree().quit()
