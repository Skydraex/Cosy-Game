extends RefCounted
## UI team: Forward+ review shots of the HUD, the character screen (Tab), K (skills section) and the wardrobe.
##   xvfb-run -a -s "-screen 0 1600x900x24" tools/godot.sh --audio-driver Dummy --rendering-driver vulkan \
##     --rendering-method forward_plus --resolution 1600x900 res://tests/farm_iso.tscn -- --players=1 \
##     --script=res://tests/ui_shots.gd --uiout=/tmp/ui_fp_1600
## (same with 2560x1440 for the high-res set). Files: <uiout>_hud.png, _character.png, _skills.png, _wardrobe.png.

static func run(tree: SceneTree) -> void:
	var out := "/tmp/ui_fp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uiout="): out = a.substr(8)
	var smoke: Node = tree.root.get_node("SmokeTest")
	UiSettings.set_value("ui", "seen_controls", true, false)
	var wr: Node = tree.root.get_node("Main/WorldRoot")
	var hud: Node = wr.get_node_or_null("HUD")
	if hud == null:
		hud = load("res://src/ui/hud.gd").new()
		hud.name = "HUD"
		wr.add_child(hud)
	await tree.process_frame
	if ResourceLoader.exists("res://src/quests/ui/quest_journal_panel.gd"):
		hud.register_panel("journal", "res://src/quests/ui/quest_journal_panel.gd", "J")
	for k in [["axe", 1], ["pickaxe", 1], ["hoe", 1], ["watering_can", 1], ["fishing_rod", 1], ["log", 24], ["stone", 12],
			["carrot", 6], ["wild_berries", 9], ["trout", 2], ["plank", 10], ["grilled_fish", 3], ["copper_ore", 5], ["mushroom", 4]]:
		if ItemDB.has(k[0]): Inventory.add(k[0], k[1])
	Inventory.add_coins(1250)
	for s in [["woodcutting", 900], ["mining", 400], ["fishing", 260], ["farming", 120], ["foraging", 80], ["cooking", 40]]:
		Skills.add_xp(s[0], s[1])
	if ToolWear.wears("axe"): ToolWear.use("axe", 70)
	GameState.profile["outfits"] = []
	var app := UiOutfits.current_appearance()
	if app.is_empty() and ResourceLoader.exists("res://src/player/character_model.gd"):
		app = load("res://src/player/character_model.gd").default_appearance()
		GameState.profile["appearance"] = app
	UiOutfits.save(0, "Everyday", app)
	var alt := app.duplicate()
	alt["top_color"] = "#5a8ee0"
	UiOutfits.save(1, "Market Day", alt)
	Events.toast.emit("Saved outfit \"Market Day\"", "good")
	Events.interact_prompt.emit("[E] Open Storage")
	Events.chat_message.emit("Bramble Hazelnut", "starfall in grid DJ, bring a net!")
	Events.chat_message.emit(String(GameState.profile.get("name", "Tester")), "on my way")
	Skills.add_xp("woodcutting", 14)
	await tree.create_timer(1.2).timeout
	await smoke.snap(out + "_hud.png")
	hud.open_panel("inventory", {})
	await tree.create_timer(2.5).timeout
	await smoke.snap(out + "_character.png")
	hud.close_panel()
	hud.toggle_panel("skills")
	await tree.create_timer(0.6).timeout
	await smoke.snap(out + "_skills.png")
	hud.close_panel()
	hud.open_panel("wardrobe", {})
	await tree.create_timer(3.0).timeout
	await smoke.snap(out + "_wardrobe.png")
	hud.close_panel()
	print("[ui_shots] done")
