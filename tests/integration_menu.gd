extends Node
## INTEGRATION: boots the REAL app flow — main menu -> New villager (character creator) -> Into the Valley -> Play Solo —
## then lets the world run and reports. Driven through the menu's own functions (same code paths as clicking).
##   tools/godot.sh --headless res://tests/integration_menu.tscn [-- --secs=10 --shot=/tmp/menu_world.png]
## With a display (xvfb, like tools/godot.sh --shot) it also saves screenshots of each screen to /tmp/integ_menu_*.png.

var fails := 0
var args := {}

func check(cond: bool, what: String) -> void:
	if not cond: fails += 1
	print("[integ-menu] %s %s" % ["PASS" if cond else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func snap(path: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[integ-menu] saved ", path)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1]
	_run.call_deferred()

func _run() -> void:
	var cname := "MenuTester"
	var wname := "MenuWorld"
	for p in ["user://characters/%s.json" % cname, "user://worlds/%s.json" % wname]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await wait(2.0)
	var menu = main.get("_menu")
	check(menu != null, "main menu loaded")
	if menu == null: return _done()
	await snap("/tmp/integ_menu_title.png")
	menu.show_screen("chars")
	await wait(0.5)
	check(menu.current == "chars", "Your Villagers screen")
	menu.open_creator()
	await wait(1.5)
	check(menu.current == "creator", "character creator open")
	var ed = null
	for c in menu._creator_holder.get_children():
		if c is UiCharacterEditor: ed = c
	check(ed != null, "UiCharacterEditor built")
	if ed == null: return _done()
	ed.randomise_all()
	await wait(0.3)
	ed._name_edit.text = cname
	ed._name_edit.text_changed.emit(cname)
	await snap("/tmp/integ_menu_creator.png")
	ed._on_confirm()
	await wait(0.8)
	check(GameState.profile.get("name", "") == cname, "character created (%s)" % GameState.profile.get("name", ""))
	check(cname in GameState.list_characters(), "character saved to disk")
	check(menu.current == "world", "Into the Valley screen")
	menu._set_mode("solo")
	await wait(0.4)
	menu._selected_world = ""
	if menu._new_world_edit: menu._new_world_edit.text = wname
	await snap("/tmp/integ_menu_world.png")
	menu._start_world(false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	check(Net.local_player() != null, "Play Solo -> in the valley, player spawned (%.1f s)" % t)
	check(GameState.in_game, "GameState.in_game")
	check(main.get("_menu") == null, "menu freed")
	await wait(float(args.get("secs", "10")))
	if args.has("shot"): await snap(args.shot)
	await snap("/tmp/integ_menu_ingame.png")
	# Esc menu -> Save & quit
	main.leave_to_menu()
	await wait(2.0)
	check(main.get("_menu") != null, "Save & quit returns to the menu")
	check(FileAccess.file_exists("user://worlds/%s.json" % wname), "world saved on quit")
	_done()

func _done() -> void:
	print("[integ-menu] RESULT fails=%d" % fails)
	get_tree().quit(1 if fails else 0)
