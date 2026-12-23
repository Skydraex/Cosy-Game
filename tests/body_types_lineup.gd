extends Node3D
## Character Body lead (SPEC v25) lineup: feminine and masculine x slim / sturdy / elder, default outfit, idle or walk.
##   xvfb-run -a tools/godot.sh --rendering-driver vulkan --rendering-method forward_plus --resolution 1800x900 \
##     res://tests/body_types_lineup.tscn -- --out=/tmp/bt/lineup [--walk] [--back]
## Writes <out>_idle.png or <out>_walk.png (front three-quarter; --back = from behind).
const BodyTypes := preload("res://assets/custom/characters/v2/body_types.gd")
var out := "/tmp/bt/lineup"

func _ready() -> void:
	var walk := false
	var back := false
	var close := false
	var outfit := {}          # --top=ca_vest_shirt --legs=... --acc=... --hat=... (P49 repro)
	var only: Array = []      # --bodies=slim_m,sturdy_m
	var turn := 0.0           # --turn=35: models turned (three-quarter view)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a == "--walk": walk = true
		if a == "--back": back = true
		if a == "--close": close = true
		if a.begins_with("--turn="): turn = float(a.substr(7))
		for k in ["top", "legs", "shoes", "hat", "acc", "hair", "top_color", "top_color2", "legs_color", "legs_color2", "shoes_color", "acc_color", "hair_color"]:
			if a.begins_with("--%s=" % k): outfit[k] = a.substr(k.length() + 3)
		if a.begins_with("--bodies="): only = Array(a.substr(9).split(","))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("b9d4e6")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c9c0e6")
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 28, 0)
	sun.light_color = Color("ffe2b0")
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 200, 0)
	fill.light_color = Color("b7a9d6")
	fill.light_energy = 0.35
	add_child(fill)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 12)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("8fb07a")
	ground.material_override = gm
	add_child(ground)
	var bodies: Array = ["slim", "slim_m", "sturdy", "sturdy_m", "elder", "elder_m"]
	if not only.is_empty(): bodies = only
	var hair := {"slim": "ca_hk_long_waves", "sturdy": "ca_hk_messy_bun", "elder": "ca_hk_bob_fringe",
		"slim_m": "ca_hk_tousled_crop", "sturdy_m": "ca_hk_side_part", "elder_m": "ca_hk_swept_undercut"}
	var hair_col := {"slim": "#7a4a2c", "slim_m": "#4b3024", "sturdy": "#a0472a", "sturdy_m": "#2a2321", "elder": "#c8c8cc", "elder_m": "#9a9a9e"}
	for i in bodies.size():
		var body: String = bodies[i]
		var a := CharacterModel.default_appearance()
		if BodyTypes.is_masc(body):
			a = BodyTypes.switch_type(a, BodyTypes.MASC)
		a.body = body
		a.hair = hair[body]
		a.hair_color = hair_col[body]
		for k in outfit: a[k] = outfit[k]
		var m := CharacterModel.new()
		add_child(m)
		m.position = Vector3((i - (bodies.size() - 1) * 0.5) * 1.05, 0, 0)
		m.set_appearance(a)
		m.rotation_degrees.y = turn
		if walk:
			m.play_locomotion()
			m.set_move_speed(1.3)
		print("[btlineup] %s %s" % [body, JSON.stringify({"top": a.top, "legs": a.legs, "shoes": a.shoes, "hair": a.hair})])
		var lab := Label3D.new()
		lab.text = BodyTypes.label(body)
		lab.font_size = 26
		lab.pixel_size = 0.004
		lab.position = Vector3(m.position.x, 0.05, 0.55)
		lab.rotation_degrees = Vector3(-90, 0, 0)
		lab.modulate = Color("3a2e2a")
		add_child(lab)
	var cam := Camera3D.new()
	cam.fov = 30
	add_child(cam)
	var z := -6.2 if back else 6.2
	cam.look_at_from_position(Vector3(-0.6 if not back else 0.6, 1.45, z), Vector3(0, 0.95, 0))
	if close:      # creator-like framing: chest, shoulders and hands
		cam.fov = 26
		cam.look_at_from_position(Vector3(-0.3, 1.3, 5.6 if not back else -5.6), Vector3(0, 1.1, 0))
	await get_tree().create_timer(2.4 if walk else 1.6).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var path := out + ("_walk" if walk else "_idle") + ("_back" if back else "") + ("_close" if close else "") + ("_t%d" % int(turn) if turn != 0.0 else "") + ".png"
	img.save_png(path)
	print("[btlineup] wrote ", path)
	get_tree().quit()
