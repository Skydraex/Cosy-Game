extends RefCounted
## UI team: in-game HUD + panel screenshots.
##   tools/godot.sh --shot /tmp/u.png 5 --script=res://tests/ui_steps.gd -- (extra args: --uiout=/tmp/ui)

static func run(tree: SceneTree) -> void:
	var out := "/tmp/ui"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uiout="): out = a.substr(8)
	var smoke: Node = tree.root.get_node("SmokeTest")
	var hud: Node = tree.root.get_node_or_null("Main/WorldRoot/HUD")
	if hud == null:
		print("[ui_steps] no HUD")
		return
	# some loot so panels have content
	for k in [["log", 24], ["stone", 12], ["carrot", 6], ["wild_berries", 9], ["trout", 2], ["plank", 10], ["grilled_fish", 3], ["copper_ore", 5], ["mushroom", 4]]:
		if ItemDB.has(k[0]): Inventory.add(k[0], k[1])
	Inventory.add_coins(350)
	Events.toast.emit("Welcome to the valley!", "good")
	Events.toast.emit("You need a Bug Net to catch bugs.", "warn")
	Events.interact_prompt.emit("[E] Chop Oak Tree")
	Skills.add_xp("woodcutting", 40)
	Skills.add_xp("fishing", 12)
	Events.chat_message.emit("Bramble Hazelnut", "anyone want to go fishing at the lake?")
	Events.chat_message.emit("Tester", "sure! meet at the dock")
	Inventory.select(2)
	await tree.create_timer(0.8).timeout
	await smoke.snap(out + "_hud.png")
	Events.level_up.emit("woodcutting", 5)
	await tree.create_timer(0.6).timeout
	await smoke.snap(out + "_levelup.png")
	Events.interact_prompt.emit("")
	for p in [["inventory", {}], ["skills", {}], ["shop", {}], ["shop", {"tab": "sell"}], ["crafting", {"station": "workbench"}], ["crafting", {"station": "cooking"}],
			["build", {}], ["chest", {"chest_uid": "test"}], ["notice", {}], ["wardrobe", {}], ["pause", {}], ["settings", {}], ["controls", {}]]:
		Events.open_panel.emit(p[0], p[1])
		await tree.create_timer(0.7).timeout
		var tag: String = p[0] + ("_" + str(p[1].values()[0]) if p[1].size() > 0 else "")
		await smoke.snap("%s_%s.png" % [out, tag])
	hud.close_panel()
	hud.chat.open_input()
	await tree.create_timer(0.3).timeout
	await smoke.snap(out + "_chat.png")
	hud.chat.close_input()
	print("[ui_steps] done")
