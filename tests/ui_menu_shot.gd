extends Node
## UI team: boots scenes/main.tscn normally (menu), walks through the menu screens and saves PNGs.
##   xvfb-run ... godot ... res://tests/ui_menu_shot.tscn -- --out=/tmp/ui_menu
var out := "/tmp/ui_menu"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await _wait(2.5)
	var menu: Node = main.get_node_or_null("MainMenu")
	if menu == null:
		for c in main.get_children():
			if c.has_method("show_screen"): menu = c
	if menu == null:
		print("[ui_menu_shot] no menu found")
		get_tree().quit()
		return
	await snap("title")
	# make sure there is at least one saved character for the select screen
	if GameState.list_characters().is_empty():
		GameState.profile = {"name": "Bramble Hazelnut", "appearance": {}}
		Inventory.clear()
		Inventory.add_coins(1240)
		GameState.save_character()
	menu.show_screen("chars")
	await _wait(1.5)
	await snap("chars")
	menu.open_creator()
	await _wait(1.5)
	await snap("creator")
	var ed = menu._creator_holder.get_child(0)
	if ed and ed.has_method("randomise_all"):
		ed.randomise_all()
		ed._select_tab("colours")
	await _wait(1.0)
	await snap("creator_colours")
	if ed and ed._parts.size() > 0:
		ed._select_tab(ed._parts[0].key)
		await _wait(0.6)
		await snap("creator_part")
	GameState.load_character(GameState.list_characters()[0])
	menu.show_screen("world")
	await _wait(1.0)
	await snap("world_solo")
	menu._set_mode("host")
	await _wait(0.5)
	await snap("world_host")
	menu._set_mode("join")
	await _wait(0.5)
	await snap("world_join")
	menu.show_screen("settings")
	await _wait(0.8)
	await snap("settings")
	menu.show_screen("chars")
	await _wait(0.6)
	menu._confirm_delete()
	await _wait(0.6)
	await snap("delete_confirm")
	for c in menu.root.get_children():
		if c is UiDialog: c._choose(0)
	menu.show_message("Couldn't reach the host.")
	await _wait(0.6)
	await snap("message")
	for c in menu.root.get_children():
		if c is UiDialog: c._choose(0)
	menu.show_loading("Growing Bramble's Valley…")
	await _wait(0.6)
	await snap("loading")
	print("[ui_menu_shot] done")
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s_%s.png" % [out, name])
	print("[ui_menu_shot] saved ", name)
