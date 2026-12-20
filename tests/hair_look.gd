extends Node3D
## Hair kit look check in the real renderer (hairkit): kit styles on CharacterModel busts, front row + back row.
##   xvfb-run ... res://tests/hair_look.tscn -- --out=/tmp/hair_look.png [--styles=long_waves,braided_pigtails,...] [--colors=#7a4a2c,...]
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var styles: PackedStringArray = String(args.get("styles", "long_waves,braided_pigtails,shoulder_straight,long_curls")).split(",")
	var colors: PackedStringArray = String(args.get("colors", "#5a2f1c,#c8622a,#e3c27a,#8a4b2a")).split(",")
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.72, 0.70, 0.74)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.82, 0.82, 0.88)
	env.environment.ambient_light_energy = 0.55
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -150, 0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.1
	add_child(sun)
	var n := styles.size()
	for row in 2:
		for i in n:
			var m := CharacterModel.new()
			add_child(m)
			var ap := CharacterModel.default_appearance()
			ap["hair"] = "ca_hk_" + styles[i]
			ap["hair_color"] = colors[i % colors.size()]
			if ap.has("hat"): ap["hat"] = "none"
			m.set_appearance(ap)
			m.secondary_motion = false
			m.position = Vector3((i - (n - 1) * 0.5) * 0.53, -row * 0.62, 0)
			m.rotation.y = deg_to_rad(-22.0 if row == 0 else 158.0)
			print("HAIRLOOK ", styles[i], " -> ", m.get_appearance().get("hair"))
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.24
	cam.position = Vector3(0, 1.5 - 0.31, 4.0)
	cam.current = true
	print("HAIRLOOK renderer=", RenderingServer.get_current_rendering_method())
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(String(args.get("out", "/tmp/hair_look.png")))
	print("HAIRLOOK saved")
	get_tree().quit()
