extends Control
## Progression review shots (SPEC v24): Codex + Accomplishments panels with a seeded mid-game character.
##   xvfb-run -a tools/godot.sh --rendering-driver vulkan --rendering-method forward_plus --resolution 1600x900 \
##     res://tests/progression_shots.tscn -- --out=/tmp/prog_shot
func _ready() -> void:
	var out := "/tmp/prog_shot"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = get_viewport_rect().size     # full-screen like the HUD layer, so the panel centres
	var bg := ColorRect.new()
	bg.color = Color("6f8f6a")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	GameState.profile = {"name": "Shot", "appearance": {}}
	Codex.ensure_loaded()
	for s in [["trees_cut", 1240], ["ore_mined", 380], ["fish_caught", 1180], ["epic_fish", 3], ["pool_fish", 40], ["bugs_caught", 160],
			["crops_harvested", 420], ["seeds_planted", 300], ["items_crafted", 90], ["dishes_cooked", 120], ["help_requests", 12], ["rare_resources", 4]]:
		Accomplishments.report(String(s[0]), int(s[1]))
	Codex.equip("title_ember_angler")
	var p := ProgressionPanel.new()
	p.panel_name = "codex"
	add_child(p)
	p.open({"tab": "codex"})
	for i in 20: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "_codex.png")
	p.open({"tab": "codex", "category": "title"})
	for i in 20: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "_titles.png")
	p.open({"tab": "accomplishments", "section": "fishing"})
	for i in 20: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "_accomplishments.png")
	print("[pshot] saved ", out)
	get_tree().quit()
