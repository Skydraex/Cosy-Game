extends Node3D
## Hairkit diagnostic: which mesh shows through the hair? Renders a child head (bob, no hat) with mesh groups hidden in turn.
##   ... res://tests/hair_fleck_probe.tscn -- --out=/tmp/dir
func _ready() -> void:
	var out := "/tmp/hair_fleck"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	load("res://assets/custom/characters/v2/charart_v2.gd").use_face_kit = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.75, 0.75, 0.8)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.85, 0.9)
	env.environment.ambient_light_energy = 0.7
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -150, 0)
	add_child(sun)
	var m := CharacterModel.new()
	m.allow_child = true
	add_child(m)
	var ap := CharacterModel.default_appearance()
	ap["body"] = "child"
	ap["hair"] = "ca_hk_bob_fringe"
	ap["hat"] = "none"
	ap["hair_color"] = "#a0472a"
	m.set_appearance(ap)
	m.secondary_motion = false
	m.rotation.y = deg_to_rad(-20)
	await get_tree().process_frame
	await get_tree().process_frame
	var hp := m.head_position()
	var cam := Camera3D.new()
	add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.26
	cam.position = hp + Vector3(0, 0.02, 2.0)
	cam.current = true
	var meshes: Array = []
	for n in m.skeleton.get_children():
		if n is MeshInstance3D: meshes.append(n)
	print("PROBE meshes: ", meshes.map(func(x): return String(x.name)))
	var groups := {"all": [], "no_face_kit_except_head": meshes.filter(func(x): return x.has_meta("face_kit") and String(x.name) != "HeadKit"),
		"no_eyes_lids": meshes.filter(func(x): var nm := String(x.name); return nm.begins_with("Eye") or nm.begins_with("Lid") or nm.begins_with("Lash") or nm.begins_with("Liner") or nm.begins_with("Cornea") or nm.begins_with("Catch")),
		"no_brows_paint": meshes.filter(func(x): var nm := String(x.name); return nm.begins_with("Brow") or nm.begins_with("FacePaint") or nm.begins_with("Lips")),
		"no_body": meshes.filter(func(x): return String(x.name).begins_with("Body_")),
		"no_hair": meshes.filter(func(x): return x.has_meta("hairkit")),
		"no_headkit": meshes.filter(func(x): return String(x.name) == "HeadKit"),
		"keys_zero": []}
	var head: MeshInstance3D = null
	for x in meshes:
		if String(x.name) == "HeadKit": head = x
	if head and head.mesh:
		var ks := []
		for i in head.mesh.get_blend_shape_count():
			if head.get_blend_shape_value(i) > 0.001: ks.append("%s=%.2f" % [head.mesh.get_blend_shape_name(i), head.get_blend_shape_value(i)])
		print("PROBE headkit active keys: ", ks)
	for g in groups:
		for x in meshes: x.visible = true
		for x in groups[g]: x.visible = false
		if g == "keys_zero" and head:
			for i in head.mesh.get_blend_shape_count(): head.set_blend_shape_value(i, 0.0)
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, g])
		print("PROBE saved ", g, " hidden=", (groups[g] as Array).map(func(x): return String(x.name)))
	get_tree().quit()
