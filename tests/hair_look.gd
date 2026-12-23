extends Node3D
## Hair kit look check in the real renderer (hairkit): kit styles on CharacterModel busts, front row + back row.
##   xvfb-run ... res://tests/hair_look.tscn -- --out=/tmp/hair_look.png [--styles=long_waves,braided_pigtails,...] [--colors=#7a4a2c,...]
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if Engine.has_meta("hair_args"): args = Engine.get_meta("hair_args")      # tests/hair_all.gd runs several in one engine start
	var styles: PackedStringArray = String(args.get("styles", "long_waves,braided_pigtails,shoulder_straight,long_curls")).split(",")
	var colors: PackedStringArray = String(args.get("colors", "#5a2f1c,#c8622a,#e3c27a,#8a4b2a")).split(",")
	if args.has("kit_face"):
		load("res://assets/custom/characters/v2/charart_v2.gd").use_face_kit = true      # the new kit head
	var hats: PackedStringArray = String(args.get("hats", "")).split(",", false)
	var interior := String(args.get("light", "day")) == "interior"
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.72, 0.70, 0.74)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.82, 0.82, 0.88)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	if interior:
		# like the starter house in the evening: dim cool ambient, two warm lamps close to the player, glow on
		env.environment.background_color = Color(0.42, 0.36, 0.33)
		env.environment.ambient_light_color = Color(0.75, 0.68, 0.72)
		env.environment.ambient_light_energy = 0.45
		env.environment.glow_enabled = true
		for lp in [Vector3(-1.2, 2.1, 1.6), Vector3(1.4, 1.5, 1.2), Vector3(0.2, 2.3, -1.4)]:
			var lamp := OmniLight3D.new()
			lamp.position = lp
			lamp.light_color = Color(1.0, 0.78, 0.5)
			lamp.light_energy = 2.2
			lamp.omni_range = 6.0
			add_child(lamp)
	else:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-38, -150, 0)
		sun.light_color = Color(1.0, 0.96, 0.88)
		sun.light_energy = 1.1
		add_child(sun)
	var n := styles.size()
	var models: Array = []
	for i in n:
		var m := CharacterModel.new()
		if args.has("body"): m.allow_child = String(args.body) == "child"      # NPC-only build (SPEC v15)
		add_child(m)
		var ap := CharacterModel.default_appearance()
		if args.has("body"): ap["body"] = String(args.body)
		ap["hair"] = "ca_hk_" + styles[i]
		ap["hair_color"] = colors[i % colors.size()]
		if ap.has("hat"): ap["hat"] = hats[i % hats.size()] if not hats.is_empty() else "none"
		ap["hat_color"] = "#7fa6c9"
		m.set_appearance(ap)
		m.secondary_motion = false
		m.position = Vector3((i - (n - 1) * 0.5) * 0.4, 0, 0)
		models.append(m)
		print("HAIRLOOK ", styles[i], " -> ", m.get_appearance().get("hair"))
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.9
	cam.position = Vector3(0, 1.47, 4.0)
	cam.current = true
	print("HAIRLOOK renderer=", RenderingServer.get_current_rendering_method())
	var out := String(args.get("out", "/tmp/hair_look.png")).get_basename()
	var views := [["front", -20.0], ["side", 90.0], ["back", 160.0]]
	if args.has("three_quarter"): views = [["q34_left", -38.0], ["q34_right", 38.0]]
	for view in views:
		for m in models: m.rotation.y = deg_to_rad(view[1])
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, view[0]])
	# hairline / parting close-up on the two middle heads
	for m in models: m.rotation.y = deg_to_rad(-12.0)
	cam.size = 0.36
	cam.position = Vector3(0.0, 1.63, 4.0)
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_close.png" % out)
	print("HAIRLOOK saved")
	_finish()


func _finish() -> void:
	if Engine.has_meta("hair_args"): queue_free()
	else: get_tree().quit()
