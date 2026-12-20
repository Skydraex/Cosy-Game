extends Node
## One side of a localhost co-op test. Host starts a world; client joins 127.0.0.1.
## Both walk a bit, the host chops/claims, and each prints what it sees of the other.
var args := {}
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1); args[kv[0]] = kv[1]
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	GameState.profile = {"name": args.get("name", "P"), "appearance": {}}
	Inventory.clear(); Skills.reset()
	if ResourceLoader.exists("res://src/gameplay/starting_kit.gd"): load("res://src/gameplay/starting_kit.gd").give()
	if args.get("role") == "host":
		main.start_host(true, "CoopTest", false)
	else:
		main.start_join("127.0.0.1")
	var secs := float(args.get("secs", "20"))
	var t := 0.0
	while t < secs:
		await get_tree().create_timer(2.0).timeout
		t += 2.0
		var me := Net.local_player()
		var line := "[coop] t=%d me=%s players=%s nodes=" % [t, Net.my_id(), Net.players.keys()]
		for pid in Net.player_nodes:
			var n = Net.player_nodes[pid]
			if is_instance_valid(n): line += " %d@(%.1f,%.1f)" % [pid, n.global_position.x, n.global_position.z]
		print(line, "  plots=", GameState.world.get("plots", {}).keys(), " depleted=", GameState.world.get("nodes", {}).size(), " day=", GameState.day(), " min=", GameState.minute())
		if me and t == 4.0:
			Input.action_press("move_forward")
		if me and t == 8.0:
			Input.action_release("move_forward")
	print("[coop] done")
	get_tree().quit()
