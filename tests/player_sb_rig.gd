extends RefCounted
## Rig check in the sandbox (v2 humanoid by default, `--kaykit` for the fallback): side-view shots of
## walk, run, jump, axe swing (impact), pickaxe (impact), watering (impact), bench sit; prints foot-lock data.
static func run(sb) -> void:
	var p: Player = sb.player
	var tree: SceneTree = sb.get_tree()
	var nat: Dictionary = p.model.loco_speeds()
	print("[rig] kind=", p.model.rig_kind, " head_y=", p._head_rest_height(), " pivot=", p.camera.pivot_height,
		" tag=", p._tag_height, " natural walk/run=", nat, " RUN_SPEED=", Player.RUN_SPEED)
	p.camera.pitch = deg_to_rad(-6)
	p.camera._zoom_target = 5.0
	# walk (slow input) + run: move along -X so the side camera sees a profile
	for leg in [["walk", 0.35], ["run", 1.0]]:
		p.camera.yaw = 0.0
		Input.action_press("move_left", leg[1])
		await tree.create_timer(1.0).timeout
		var at: AnimationTree = p.model.anim_tree
		print("[rig] %s speed=%.2f blend=%.2f timescale=%.2f" % [leg[0], p.net_speed, at.get("parameters/loco/blend_position"), at.get("parameters/loco_speed/scale")])
		await sb.snap("/tmp/rig_%s.png" % leg[0])
		Input.action_release("move_left")
		await tree.create_timer(0.6).timeout
	Input.action_press("jump")
	await tree.create_timer(0.3).timeout
	Input.action_release("jump")
	await sb.snap("/tmp/rig_jump.png")
	await tree.create_timer(1.2).timeout
	for kind in ["axe", "pickaxe", "watering_can"]:
		p.camera.yaw = p._yaw - PI / 2.0
		await tree.create_timer(0.3).timeout
		var state := {"hit": false}
		p.tool_impact.connect(func(_k, _t): state.hit = true, CONNECT_ONE_SHOT)
		p.play_tool_swing(kind, p.global_position + p.get_forward() * 1.4 + Vector3.UP * 0.6)
		while not state.hit: await tree.process_frame
		await sb.snap("/tmp/rig_%s.png" % kind)
		while p.is_busy(): await tree.process_frame
	p.camera.yaw = p._yaw - PI / 2.0
	var clip := "hv/sit_bench_idle" if CharacterModel.has_animation("hv/sit_bench_idle") and p.model.rig_kind == "kaykit" else "Sit_Chair_Idle"
	p.play_action(clip, 3.0)
	await tree.create_timer(1.0).timeout
	await sb.snap("/tmp/rig_bench.png")
	print("[rig] done")
