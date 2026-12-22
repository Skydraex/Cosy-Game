extends Node3D
## Eye & Face kit in-engine check (eyeface). Dressed player CharacterModels (humanoid rig) with the kit head on every
## build, shot at 0.75 m (slim), 3 m and 8 m. Forward+ is the sign-off renderer:
##   xvfb-run -a /home/claude/tools/godot.bin --audio-driver Dummy --path <copy> --rendering-driver vulkan \
##     --rendering-method forward_plus --resolution 1600x900 res://tests/eyeface_shot.tscn -- --out=/tmp/eyeface [--old] [--builds=slim,soft]
var out := "/tmp/eyeface"
var builds := ["slim", "soft", "sturdy", "elder", "child"]

func _ready() -> void:
	var old := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--builds="): builds = Array(a.substr(9).split(","))
		if a == "--old": old = true
	print("[eyeface] renderer ", RenderingServer.get_current_rendering_method(), " / ", RenderingServer.get_video_adapter_name())
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("b9cfdc")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("c9c0e6")
	env.environment.ambient_light_energy = 0.35
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe2b0")
	key.light_energy = 0.9
	key.rotation_degrees = Vector3(-30, 25, 0)
	key.shadow_enabled = true
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("8a86c0")
	fill.light_energy = 0.25
	fill.rotation_degrees = Vector3(-10, -50, 0)
	add_child(fill)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.5, 0.3)
	ground.material_override = gm
	add_child(ground)
	CharArtV2.use_face_kit = not old
	var ok := true
	var models := []
	var heads := []
	for i in builds.size():
		var b: String = builds[i]
		var model = CharacterModel.new()
		add_child(model)
		model.position = Vector3((i - (builds.size() - 1) * 0.5) * 0.85, 0, 0)
		var a: Dictionary = CharacterModel.default_appearance()
		a["body"] = b
		a["hair_color"] = "#7a4a2c"
		a["eye_color"] = "#2e8049"
		model.set_appearance(a)
		models.append(model)
		var names := []
		var vis := 0
		for m in model.find_children("*", "MeshInstance3D", true, false):
			names.append(String(m.name))
			if (m as MeshInstance3D).visible: vis += 1
		var sk: Skeleton3D = model.skeleton
		var hb := sk.find_bone("Head")
		var hy: float = (sk.global_transform * sk.get_bone_global_pose(hb)).origin.y
		heads.append(hy)
		# P1 guard: the face meshes must sit at the head, not at the origin
		var face_y := -1.0
		for m in model.find_children("HeadKit", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var sknode := mi.skin
			var bound := true
			for bi in sknode.get_bind_count():
				var bn := String(sknode.get_bind_name(bi))
				if bn != "" and sk.find_bone(bn) < 0: bound = false
			face_y = 1.0 if bound else 0.0
		print("[eyeface] ", b, " kit=", CharArtV2.has_face_kit(b), " meshes=", names.size(), " visible=", vis, " head_y=", snappedf(hy, 0.01), " headkit_bound=", face_y,
			" hair=", names.any(func(n): return n.begins_with("Locks") or n.begins_with("Hair")), " top=", names.has("Top"))
		if not old:
			for need in ["HeadKit", "EyeLeft", "LidUpperLeft", "LashesLeft", "BrowLeft", "Lips", "Teeth"]:
				if not names.has(need):
					ok = false
					push_error("[eyeface] %s: missing kit mesh %s" % [b, need])
			if names.has("Body_Head") or names.has("Head") or face_y < 0.5:
				ok = false
				push_error("[eyeface] %s: old head present or HeadKit skin not bound" % b)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	# portraits use a long lens (AD): 3 m, narrow FOV, one tile per build; plus the 3 m line-up and the 8 m gameplay view
	var x0: float = models[0].position.x
	var shots := [["close", 2.4, 0.0, x0, heads[0] + 0.045, 9.0], ["close34", 2.4, 32.0, x0, heads[0] + 0.045, 9.0]]
	for i in builds.size():
		shots.append(["3m_" + String(builds[i]), 3.0, 0.0, models[i].position.x, heads[i] + 0.03, 9.5])
	shots.append(["3m", 3.4, 0.0, 0.0, 1.2, 40.0])
	shots.append(["8m", 8.0, 0.0, 0.0, 1.0, 40.0])
	for shot in shots:
		var d: float = shot[1]
		var yaw := deg_to_rad(float(shot[2]))
		var target := Vector3(shot[3], shot[4], 0)
		cam.fov = shot[5]
		cam.position = target + Vector3(sin(yaw) * d, 0.02 if float(shot[5]) < 12.0 else 0.25, cos(yaw) * d)
		cam.look_at(target)
		for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, shot[0]])
	print("[eyeface] done ok=", ok)
	get_tree().quit(0 if ok else 1)
