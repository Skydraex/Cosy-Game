extends Node
## Farm tool path in the FULL world (main.tscn, every team's part): boots a fresh solo session like the menu does,
## then runs tests/farm_toolpath_test.gd (hoe / seeds / can / growth / harvest by real clicks).
##   tools/godot.sh --headless res://tests/farm_toolpath_full.tscn
const WORLD_NAME := "FarmToolpath"
const CHAR_NAME := "Tiller"

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for p in ["user://worlds/%s.json" % WORLD_NAME, "user://characters/%s.json" % CHAR_NAME]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	for i in 3: await get_tree().process_frame
	GameState.profile = {"name": CHAR_NAME, "appearance": {}}
	GameState.last_position = Vector3.ZERO
	Inventory.clear()
	Skills.reset()
	load("res://src/gameplay/starting_kit.gd").give()
	GameState.save_character()
	main.start_host(false, WORLD_NAME, false)
	var t := 0.0
	while Net.local_player() == null and t < 90.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
	var fails := 1
	if Net.local_player() == null or get_tree().root.get_node_or_null("Main/WorldRoot/Farm") == null:
		print("[toolpath] FAIL full world did not boot (player or Farm missing)")
		print("[toolpath] SUMMARY passes=0 fails=1")
	else:
		await get_tree().create_timer(3.0).timeout
		fails = await load("res://tests/farm_toolpath_test.gd").run(get_tree())
	for p in ["user://worlds/%s.json" % WORLD_NAME, "user://characters/%s.json" % CHAR_NAME]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	get_tree().quit(1 if fails > 0 else 0)
