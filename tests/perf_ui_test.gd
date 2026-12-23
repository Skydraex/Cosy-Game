extends Node
## P72 UI hitch probe (Performance): opens and closes every HUD panel 3 times in a solo world and reports the wall time of
## each open and close (ms), first time vs later. Headless (layout and script cost are the CPU part of the hitch).
##   tools/godot.sh --headless res://tests/perf_ui_test.tscn
const PANELS_TRY := ["inventory", "skills", "shop", "crafting", "build", "chest", "notice", "wardrobe", "pause", "controls",
	"collection", "map", "friends", "inspect_screen"]

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.profile = {"name": "UiProbe", "appearance": {}}
	GameState.last_position = Vector3.ZERO
	load("res://src/gameplay/starting_kit.gd").give()
	main.start_host(false, "uiprobe", false)
	var t0 := Time.get_ticks_msec()
	while Net.local_player() == null and Time.get_ticks_msec() - t0 < 400000:
		await get_tree().create_timer(0.5).timeout
	print("[perf_ui] player %s after %.1f s" % [str(Net.local_player() != null), (Time.get_ticks_msec() - t0) / 1000.0])
	for i in 60: await get_tree().process_frame
	var hud: Node = get_tree().root.get_node_or_null("Main/WorldRoot/HUD")
	if hud == null:
		print("[perf_ui] no HUD")
		get_tree().quit(1)
		return
	for pn in PANELS_TRY:
		var opens := []
		var frames := []
		var closes := []
		for r in 3:
			var a := Time.get_ticks_usec()
			hud.call("open_panel", pn, {})
			var b := Time.get_ticks_usec()
			await get_tree().process_frame               # the frame that lays the panel out
			var c := Time.get_ticks_usec()
			hud.call("close_panel")
			await get_tree().process_frame
			var e := Time.get_ticks_usec()
			opens.append(snappedf((b - a) / 1000.0, 0.1))
			frames.append(snappedf((c - b) / 1000.0, 0.1))
			closes.append(snappedf((e - c) / 1000.0, 0.1))
			for i in 5: await get_tree().process_frame
		print("[perf_ui] %-15s open %s ms, next frame %s ms, close+frame %s ms" % [pn, str(opens), str(frames), str(closes)])
	# gain / use hitches (P72): the costs behind the item feed and XP popups, and a character save
	for what in ["save_character", "item_gain", "xp_gain", "coins"]:
		var ts := []
		for r in 4:
			var a := Time.get_ticks_usec()
			match what:
				"save_character": GameState.save_character()
				"item_gain": Inventory.add("wood" if r % 2 == 0 else "stone", 1)
				"xp_gain": Skills.add_xp("foraging", 5)
				"coins": Inventory.add_coins(3)
			var b := Time.get_ticks_usec()
			await get_tree().process_frame
			var c := Time.get_ticks_usec()
			ts.append("%.1f+%.1f" % [(b - a) / 1000.0, (c - b) / 1000.0])
			for i in 10: await get_tree().process_frame
		print("[perf_ui] %-15s call+next frame ms: %s" % [what, ", ".join(ts)])
	get_tree().quit()
