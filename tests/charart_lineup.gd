extends Node3D
## Character-art lineup: CharArtParts looks dressed onto CharacterModel skeletons, each playing a clip.
## xvfb-run -a tools/godot.sh --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 \
##   res://tests/charart_lineup.tscn -- --shot=/tmp/x.png [--set=villagers|players] [--anim=Walking_A] [--t=0.4] [--back]
const PLAYERS := [
	{"body": "ca_slim", "face": "ca_round", "hair": "ca_bob", "top": "ca_sweater", "bottom": "ca_trousers", "shoes": "ca_boots",
	 "skin": "#f6c8a2", "hair_color": "#7a4a2c", "eye_color": "#3f7fbf", "top_color": "#8fb07a", "top_color2": "#f2e6c8", "legs_color": "#6b4632", "legs_color2": "#e2c17a", "shoes_color": "#6b4632", "shoes_color2": "#3d3d44"},
	{"body": "ca_slim", "face": "ca_heart", "hair": "ca_pigtails", "top": "ca_overalls", "shoes": "ca_slip_ons", "hat": "ca_straw_hat",
	 "skin": "#d89c6e", "hair_color": "#2a2321", "hair_color2": "#e07a8a", "eye_color": "#4f9a48", "top_color": "#6fa8dc", "top_color2": "#f4f4f0", "shoes_color": "#a83a32", "shoes_color2": "#f2e6c8", "hat_color": "#e2c17a", "hat_color2": "#e07a8a"},
	{"body": "ca_sturdy", "face": "ca_square", "hair": "ca_tousled", "top": "ca_tunic", "bottom": "ca_work_trousers", "shoes": "ca_ankle_boots", "acc": ["ca_satchel"],
	 "skin": "#9c6440", "hair_color": "#e8c473", "eye_color": "#7a5432", "top_color": "#2e8b8b", "top_color2": "#d9a42b", "legs_color": "#6b7a3a", "legs_color2": "#c4622d", "shoes_color": "#6b4632", "acc_color": "#c4622d", "acc_color2": "#6b4632"},
	{"body": "ca_slim", "face": "ca_oval", "hair": "ca_long_wavy", "top": "ca_blouse", "bottom": "ca_skirt", "shoes": "ca_clogs", "hat": "ca_flower_crown", "acc": ["ca_glasses"],
	 "skin": "#ffe6d2", "hair_color": "#f08cb4", "eye_color": "#8a5ac8", "top_color": "#f2e6c8", "top_color2": "#a48ad6", "legs_color": "#5f3c7a", "legs_color2": "#f2e6c8", "shoes_color": "#e07a8a", "hat_color": "#f4b6c2", "hat_color2": "#f2e6c8", "acc_color": "#6b4632"},
	{"body": "ca_slim", "face": "ca_round", "hair": "ca_short_spiky", "top": "ca_hooded_cloak", "bottom": "ca_bloomers", "shoes": "ca_wellies", "acc": ["ca_scarf"],
	 "skin": "#bf8258", "hair_color": "#d0702e", "eye_color": "#2e8b8b", "top_color": "#a83a32", "top_color2": "#e2c17a", "legs_color": "#2f4170", "legs_color2": "#e2c17a", "shoes_color": "#d9a42b", "acc_color": "#f2e6c8", "acc_color2": "#a83a32"},
	{"body": "ca_sturdy", "face": "ca_heart", "hair": "ca_braids", "top": "ca_apron_dress", "shoes": "ca_slippers", "hat": "ca_witch_hat",
	 "skin": "#7a4a2e", "hair_color": "#5a8ee0", "hair_color2": "#f2e6c8", "eye_color": "#c4622d", "top_color": "#5f3c7a", "top_color2": "#f2e6c8", "shoes_color": "#f4b6c2", "shoes_color2": "#f2e6c8", "hat_color": "#2f4170", "hat_color2": "#d9a42b"},
]
const ANIMS := ["Idle", "Walking_A", "1H_Melee_Attack_Chop", "Sit_Chair_Idle", "Running_A", "Cheer"]

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.78, 0.87, 0.93)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.55
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 30, 0)
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 20)
	ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.55, 0.72, 0.42)
	ground.material_override = gm
	add_child(ground)
	var looks: Array = []
	if args.get("set", "players") == "villagers":
		var ls: Dictionary = CharArtParts.catalogue().get("looks", {})
		for k in ls: looks.append(ls[k])
	else:
		looks = PLAYERS
	var n := looks.size()
	var spacing := 1.25
	for i in n:
		var m := CharacterModel.new()
		add_child(m)
		m.position = Vector3((i - (n - 1) / 2.0) * spacing, 0, 0)
		m.scale = Vector3.ONE * float(looks[i].get("scale", 1.0))
		for c in m.skeleton.find_children("*", "MeshInstance3D", true, false):
			if not c.has_meta("charart"): c.visible = false
		var nodes := CharArtParts.dress(m.skeleton, looks[i])
		if args.has("blink") and i % 2 == 0: CharArtParts.set_expression(nodes, "blink", 1.0)
		if i % 3 == 1: CharArtParts.set_expression(nodes, "smile", 1.0)
		var anim: String = args.get("anim", ANIMS[i % ANIMS.size()])
		m.play(anim, true)
		if anim.contains("Chop"): m.set_held("res://assets/custom/tools/axe.glb")
	var cam := Camera3D.new()
	add_child(cam)
	var z := -5.6 if args.has("back") else 5.6
	cam.position = Vector3(0, 1.7, z)
	cam.look_at(Vector3(0, 0.95, 0))
	cam.fov = 60 if n > 6 else 52
	cam.current = true
	if args.has("shot"):
		await get_tree().create_timer(float(args.get("t", "0.8"))).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		print("[charart] saved ", args.shot)
		get_tree().quit()
