extends Node3D
## v2 character lineup in Godot: villager looks (or --set=players) on the humanoid rig, relaxed pose (or a baked clip if
## the Animation team's humanoid library exists). Run:
##   xvfb-run -a tools/godot.sh --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 \
##     res://tests/charart_v2.tscn -- --shot=/tmp/v2.png [--set=players] [--anim=Walk] [--back] [--close]
const PLAYERS := [
	{"body": "ca2_slim", "hair": "ca2_bob", "top": "ca2_sweater", "bottom": "ca2_trousers", "shoes": "ca2_boots",
	 "skin": "#f6c8a2", "hair_color": "#7a4a2c", "eye_color": "#3f7fbf", "top_color": "#8fb07a", "top_color2": "#f2e6c8", "legs_color": "#7a6450", "legs_color2": "#6b4632", "shoes_color": "#8a5a3a", "shoes_color2": "#3d2a20"},
	{"body": "ca2_sturdy", "hair": "ca2_tousled", "top": "ca2_tunic", "bottom": "ca2_trousers", "shoes": "ca2_boots",
	 "skin": "#bf8258", "hair_color": "#e8c473", "eye_color": "#7a5432", "top_color": "#2e8b8b", "top_color2": "#d9a42b", "legs_color": "#5a4636", "legs_color2": "#3d2a20", "shoes_color": "#6b4632", "shoes_color2": "#2a2321"},
	{"body": "ca2_slim", "hair": "ca2_long_wavy", "top": "ca2_apron_dress", "shoes": "ca2_slip_ons",
	 "skin": "#eab48c", "hair_color": "#2a2321", "eye_color": "#4f9a48", "top_color": "#a48ad6", "top_color2": "#f6efe0", "shoes_color": "#a83a32", "shoes_color2": "#3d2a20"},
]

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.80, 0.88, 0.94)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.6
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 25, 0)
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 20)
	ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.55, 0.72, 0.42)
	ground.material_override = gm
	add_child(ground)
	var looks: Array = []
	if args.get("set", "villagers") == "players":
		looks = PLAYERS
	else:
		var ls: Dictionary = CharArtV2.catalogue().get("looks", {})
		for k in ls: looks.append(ls[k])
	var n := looks.size()
	var spacing := 0.95
	for i in n:
		var ch := CharArtV2.instantiate_look(looks[i])
		add_child(ch)
		ch.position = Vector3((i - (n - 1) / 2.0) * spacing, 0, 0)
		_relax(ch.get_meta("skeleton"), i)
	var cam := Camera3D.new()
	add_child(cam)
	var z := -6.0 if args.has("back") else 6.0
	if args.has("close"): z *= 0.45
	cam.position = Vector3(0, 1.45 if not args.has("close") else 1.6, z)
	cam.look_at(Vector3(0, 1.0 if not args.has("close") else 1.5, 0))
	cam.fov = 50 if n > 4 else 40
	cam.current = true
	if args.has("shot"):
		await get_tree().create_timer(float(args.get("t", "0.6"))).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		print("[charart_v2] saved ", args.shot)
		get_tree().quit()

## Relaxed standing pose without animation clips: arms down, slight variation per character.
func _relax(sk: Skeleton3D, i: int) -> void:
	for side in ["Left", "Right"]:
		var sgn := 1.0 if side == "Left" else -1.0
		var b := sk.find_bone(side + "UpperArm")
		if b < 0: continue
		# rotate about the skeleton's forward axis in the bone's parent space
		var parent_g := sk.get_bone_global_rest(sk.get_bone_parent(b))
		var local_axis_q := Quaternion(parent_g.basis.inverse() * Vector3(0, 0, 1), -sgn * deg_to_rad(68.0 + (i % 3) * 3.0))
		sk.set_bone_pose_rotation(b, local_axis_q * sk.get_bone_rest(b).basis.get_rotation_quaternion())
		var la := sk.find_bone(side + "LowerArm")
		var pg2 := sk.get_bone_global_rest(sk.get_bone_parent(la))
		var q2 := Quaternion(pg2.basis.inverse() * Vector3(1, 0, 0), deg_to_rad(-12.0))
		sk.set_bone_pose_rotation(la, q2 * sk.get_bone_rest(la).basis.get_rotation_quaternion())
