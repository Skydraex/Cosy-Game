extends Node
## Systems probe (AD r97): prints the top-right HUD rects (clock, minimap, quest slot, tracker) to find the overlap.
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await get_tree().create_timer(0.2).timeout
	GameState.profile = {"name": "Probe", "appearance": {}}
	main.start_host(false, "ProbeWorld", false)
	var t := 0.0
	while Net.local_player() == null and t < 150.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
	await get_tree().create_timer(3.0).timeout
	var hud = get_tree().root.get_node_or_null("Main/WorldRoot/HUD")
	for n in [hud.clock, hud.minimap, hud.minimap.get_parent(), hud.get("_slots")["right_quest"]]:
		var c := n as Control
		print("[probe] %s rect=%s xform_rect=%s scale=%s min=%s" % [c.name, c.get_global_rect(), c.get_global_transform() * Rect2(Vector2.ZERO, c.size), c.scale, c.get_combined_minimum_size()])
	for ch in hud.minimap.get_children():
		if ch is Label:
			var l := ch as Label
			print("[probe] minimap label '%s' rect=%s text_w=%.0f clipped=%s" % [l.text, l.get_global_rect(), l.get_combined_minimum_size().x, l.get_combined_minimum_size().x > l.size.x + 0.5])
	var q = get_tree().get_first_node_in_group("quests")
	var tr: Control = q.tracker
	print("[probe] tracker rect=%s parent=%s follow=%s pos=%s" % [tr.get_global_rect(), tr.get_parent().name, tr.follow_minimap, tr.position])
	print("[probe] viewport=%s content_scale=%s" % [get_viewport().get_visible_rect().size, get_window().content_scale_factor])
	DirAccess.remove_absolute("user://characters/Probe.json")
	DirAccess.remove_absolute("user://worlds/ProbeWorld.json")
	get_tree().quit(0)
