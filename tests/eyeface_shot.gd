extends Node3D
## Eye & Face kit in-engine check (eyeface). Player CharacterModel (humanoid rig) with the kit head, shot at 0.9 m, 3 m and 8 m.
##   xvfb-run -a tools/godot.sh --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 1600x900 \
##     res://tests/eyeface_shot.tscn -- --out=/tmp/eyeface [--body=slim] [--nofacestyle]
var out := "/tmp/eyeface"
var body := "slim"

func _ready() -> void:
	var plain := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--body="): body = a.substr(7)
		if a == "--nofacestyle": plain = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("cfe0ea")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c9c0e6")
	env.environment.ambient_light_energy = 0.35
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe2b0")
	key.light_energy = 0.75
	key.rotation_degrees = Vector3(-30, 25, 0)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("8a86c0")
	fill.light_energy = 0.2
	fill.rotation_degrees = Vector3(-10, -50, 0)
	add_child(fill)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.56, 0.72, 0.45)
	ground.material_override = gm
	add_child(ground)
	var ok := true
	CharArtV2.use_face_kit = true
	print("[eyeface] kit slim=", CharArtV2.has_face_kit("slim"), " soft=", CharArtV2.has_face_kit("soft"))
	var model = CharacterModel.new()
	add_child(model)
	var a: Dictionary = CharacterModel.default_appearance()
	a["body"] = body
	for c in CharacterModel.get_options().categories:
		if c.id == "hair":
			for o in c.options:
				if String(o.id).contains("long_waves"): a["hair"] = o.id
	a["hair_color"] = "#7a4a2c"
	a["eye_color"] = "#4f9a58"
	model.set_appearance(a)
	if plain:
		CharArtV2.use_face_kit = true
	var names := []
	var keys := 0
	for m in model.find_children("*", "MeshInstance3D", true, false):
		names.append(String(m.name))
		if (m as MeshInstance3D).find_blend_shape_by_name("blink") >= 0: keys += 1
	print("[eyeface] meshes: ", names)
	for need in ["HeadKit", "EyeLeft", "LidUpperLeft", "LashesLeft", "BrowLeft", "Lips"]:
		if not names.has(need):
			ok = false
			push_error("[eyeface] missing kit mesh " + need)
	if names.has("Body_Head"):
		ok = false
		push_error("[eyeface] Body_Head still present")
	print("[eyeface] blink-capable meshes: ", keys)
	var cam := Camera3D.new()
	cam.fov = 40.0
	add_child(cam)
	cam.current = true
	var head_y := 1.60
	var sk: Skeleton3D = model.skeleton
	var hb := sk.find_bone("Head")
	if hb >= 0: head_y = (sk.global_transform * sk.get_bone_global_pose(hb)).origin.y + 0.07
	print("[eyeface] head_y ", head_y)
	for shot in [["close", 0.75, 0.0], ["close34", 0.75, 35.0], ["3m", 3.0, 0.0], ["8m", 8.0, 0.0]]:
		var d: float = shot[1]
		var yaw := deg_to_rad(float(shot[2]))
		var target := Vector3(0, head_y if d < 2.0 else 1.3 if d < 5.0 else 1.0, 0)
		cam.fov = 32.0 if d < 2.0 else 40.0
		cam.position = target + Vector3(sin(yaw) * d, 0.05 if d < 2.0 else 0.3, cos(yaw) * d)
		cam.look_at(target)
		for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, shot[0]])
	print("[eyeface] done ok=", ok)
	get_tree().quit(0 if ok else 1)
