extends RefCounted
## Rig check (run with --humanoid): walk (side), axe swing at impact, sit — side camera.
static func run(sb) -> void:
	var p: Player = sb.player
	var tree: SceneTree = sb.get_tree()
	print("[rig] kind=", p.model.rig_kind, " head_y=", p._head_rest_height(), " pivot=", p.camera.pivot_height)
	p.camera.yaw = p._yaw - PI / 2.0
	p.camera.pitch = deg_to_rad(-6)
	p.camera._zoom_target = 5.0
	await tree.create_timer(0.5).timeout
	Input.action_press("move_left")
	await tree.create_timer(0.9).timeout
	await sb.snap("/tmp/rig_walk.png")
	Input.action_release("move_left")
	await tree.create_timer(0.8).timeout
	p.camera.yaw = p._yaw - PI / 2.0
	await tree.create_timer(0.4).timeout
	var state := {"hit": false}
	p.tool_impact.connect(func(_k, _t): state.hit = true, CONNECT_ONE_SHOT)
	p.play_tool_swing("axe", p.global_position + p.get_forward() * 1.4 + Vector3.UP)
	while not state.hit: await tree.process_frame
	await sb.snap("/tmp/rig_axe.png")
	while p.is_busy(): await tree.process_frame
	p.emote("sit")
	await tree.create_timer(2.0).timeout
	await sb.snap("/tmp/rig_sit.png")
