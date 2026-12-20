extends RefCounted
## UI team: Photo Mode screenshots.
##   tools/godot.sh --shot /tmp/p.png 4 --script=res://tests/ui_photo_steps.gd --uiout=/tmp/ui
static func run(tree: SceneTree) -> void:
	var out := "/tmp/ui"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uiout="): out = a.substr(8)
	var smoke: Node = tree.root.get_node("SmokeTest")
	var hud: Node = tree.root.get_node_or_null("Main/WorldRoot/HUD")
	if hud == null:
		print("[ui_photo] no HUD")
		return
	Events.open_panel.emit("pause", {})
	await tree.create_timer(0.6).timeout
	await smoke.snap(out + "_pause_photo.png")
	hud.close_panel()
	hud.open_photo()
	await tree.create_timer(0.8).timeout
	var pm: UiPhotoMode = hud.photo
	pm._reset_camera()
	await tree.create_timer(0.3).timeout
	await smoke.snap(out + "_photo_camera.png")
	pm._show_page("look")
	pm._filter = "Golden Hour"
	pm._vignette = 0.45
	pm._apply_filter()
	await tree.create_timer(0.4).timeout
	await smoke.snap(out + "_photo_look.png")
	pm._show_page("pose")
	pm._pose("emote_wave", "Cheer")
	await tree.create_timer(0.8).timeout
	await smoke.snap(out + "_photo_pose.png")
	pm._filter = "Moonlit"
	pm._apply_filter()
	pm._toggle_ui()
	await tree.create_timer(0.3).timeout
	await smoke.snap(out + "_photo_clean.png")
	pm._toggle_ui()
	await pm.capture()
	await tree.create_timer(0.2).timeout
	await smoke.snap(out + "_photo_saved.png")
	print("[ui_photo] status: ", pm._status.text)
	hud.close_photo()
	await tree.create_timer(0.3).timeout
	await smoke.snap(out + "_photo_after.png")
	print("[ui_photo] done")
