extends RefCounted
## Player screenshot test: walk, sprint, jump, chop with an axe, wave, sit.
##   tools/godot.sh --shot /tmp/p.png 5 --script=res://tests/player_steps.gd
static func run(tree: SceneTree) -> void:
	var smoke = tree.root.get_node("SmokeTest")
	var p = Net.local_player()
	if p == null:
		print("[player_steps] NO LOCAL PLAYER")
		return
	print("[player_steps] player at ", p.global_position, " on_floor=", p.is_on_floor())
	await smoke.snap("/tmp/p_0_idle.png")
	var at: AnimationTree = p.model.anim_tree
	print("[player_steps] state=", at.get("parameters/state/current_state"), " blend=", at.get("parameters/loco/blend_position"), " upper=", at.get("parameters/upper/blend_amount"), " air=", p.net_air, " act=", p.model.current_action(), " active=", at.active, " cb=", at.callback_mode_process)
	Input.action_press("move_forward")
	await tree.create_timer(0.8).timeout
	print("[player_steps] after walk ", p.global_position, " speed=", p.net_speed)
	await smoke.snap("/tmp/p_1_run.png")
	Input.action_press("sprint")
	await tree.create_timer(0.8).timeout
	await smoke.snap("/tmp/p_2_sprint.png")
	Input.action_release("sprint")
	Input.action_press("jump")
	await tree.create_timer(0.25).timeout
	Input.action_release("jump")
	await smoke.snap("/tmp/p_3_jump.png")
	Input.action_release("move_forward")
	await tree.create_timer(1.0).timeout
	p.play_action("1H_Melee_Attack_Chop", 2.5, "res://assets/custom/tools/axe.glb")
	await tree.create_timer(0.45).timeout
	await smoke.snap("/tmp/p_4_chop.png")
	await tree.create_timer(2.5).timeout
	p.play_action("1H_Ranged_Aiming", 1.5, "res://assets/custom/tools/fishing_rod.glb")
	await tree.create_timer(0.6).timeout
	await smoke.snap("/tmp/p_5_fish.png")
	await tree.create_timer(1.2).timeout
	p.emote("sit")
	await tree.create_timer(1.6).timeout
	await smoke.snap("/tmp/p_6_sit.png")
	print("[player_steps] aim point ", p.get_aim_point(), " busy=", p.is_busy())
