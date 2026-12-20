extends RefCounted
static func run(sb) -> void:
	var p: Player = sb.player
	var tree: SceneTree = sb.get_tree()
	var at: AnimationTree = p.model.anim_tree
	print("[sb] state=", at.get("parameters/state/current_state"), " air=", p.net_air, " floor=", p.is_on_floor(), " pos=", p.global_position)
	await sb.snap("/tmp/sb_0.png")
	Input.action_press("move_forward")
	await tree.create_timer(0.7).timeout
	print("[sb] state=", at.get("parameters/state/current_state"), " air=", p.net_air, " speed=", p.net_speed, " pos=", p.global_position)
	await sb.snap("/tmp/sb_1.png")
	await tree.create_timer(0.6).timeout
	Input.action_release("move_forward")
	print("[sb] after step pos=", p.global_position)
	await tree.create_timer(0.6).timeout
	await sb.snap("/tmp/sb_2.png")
