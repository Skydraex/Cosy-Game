extends RefCounted
## Swing test in the sandbox: for each tool, screenshot at wind-up peak and at the impact (hit-stop) frame.
static func run(sb) -> void:
	var p: Player = sb.player
	var tree: SceneTree = sb.get_tree()
	p.camera.yaw = p._yaw - PI / 2.0      # side view
	p.camera.pitch = deg_to_rad(-8)
	p.camera._zoom_target = 5.0
	await tree.create_timer(0.6).timeout
	for kind in ["axe", "pickaxe", "hoe", "bug_net", "fishing_rod", "watering_can", "hammer"]:
		var target := p.global_position + p.get_forward() * 1.4 + Vector3.UP * 0.8
		var state := {"hit": false}
		var cb := func(_k, _t): state.hit = true
		p.tool_impact.connect(cb)
		print("[swing] ", kind, " clip=", Player.swing_clip(kind))
		p.play_tool_swing(kind, target)
		await tree.create_timer(0.3).timeout
		await sb.snap("/tmp/sw_%s_a.png" % kind)
		while not state.hit:
			await tree.process_frame
		await sb.snap("/tmp/sw_%s_b.png" % kind)
		while p.is_busy():
			await tree.process_frame
		p.tool_impact.disconnect(cb)
		await tree.create_timer(0.2).timeout
