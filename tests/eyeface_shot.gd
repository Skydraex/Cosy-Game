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
	var x0: float = models[0].position.x
	for shot in [["close", 0.75, 0.0, x0, heads[0] + 0.02, 30.0], ["close34", 0.75, 35.0, x0, heads[0] + 0.02, 30.0],
			["3m", 3.0, 0.0, 0.0, 1.25, 40.0], ["3m_heads", 3.0, 0.0, 0.0, 1.55, 16.0], ["8m", 8.0, 0.0, 0.0, 1.0, 40.0]]:
		var d: float = shot[1]
		var yaw := deg_to_rad(float(shot[2]))
		var target := Vector3(shot[3], shot[4], 0)
		cam.fov = shot[5]
		cam.position = target + Vector3(sin(yaw) * d, 0.05 if d < 2.0 else 0.25, cos(yaw) * d)
		cam.look_at(target)
		for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, shot[0]])
	# ---- diagnosis shots (slim, close): what covers the eyeball? + the same head through the plain loader (no FaceStyle)
	var m0: Node = models[0]
	for m in m0.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var nm := String(mi.name)
		if nm.begins_with("Eye") or nm.begins_with("Cornea") or nm.begins_with("LidShadow") or nm.begins_with("Liner") or nm.begins_with("Catch"):
			for si in mi.mesh.get_surface_count():
				var ov := mi.get_surface_override_material(si)
				var src := mi.mesh.surface_get_material(si)
				var act: Material = ov if ov else src
				var desc := "null"
				if act is ShaderMaterial: desc = "Shader:" + (act as ShaderMaterial).shader.resource_path.get_file()
				elif act is BaseMaterial3D: desc = "Std transp=%d albedo=%s tex=%s cull=%d" % [(act as BaseMaterial3D).transparency, (act as BaseMaterial3D).albedo_color, (act as BaseMaterial3D).albedo_texture != null, (act as BaseMaterial3D).cull_mode]
				print("[eyeface] mat ", nm, "#", si, " src=", src.resource_name if src else "-", " override=", ov != null, " -> ", desc, " prio=", act.render_priority if act else 0, " vis=", mi.visible)
	cam.fov = 12.0
	var eye_t := Vector3(x0, heads[0] + 0.065, 0.1)
	cam.position = eye_t + Vector3(0, 0.02, 0.75)
	cam.look_at(eye_t)
	for step in [["dbg0_all", ""], ["dbg1_nocornea", "Cornea"], ["dbg2_nolidshadow", "LidShadow"], ["dbg3_nocatch", "Catch"]]:
		for m in m0.find_children("*", "MeshInstance3D", true, false):
			if step[1] != "" and String(m.name).begins_with(step[1]): (m as MeshInstance3D).visible = false
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [out, step[0]])
	var plain := CharArtV2.instantiate_look({"body": "ca2_slim", "skin": "#efbb92", "hair_color": "#7a4a2c"})
	add_child(plain)
	plain.position = Vector3(x0, 0, 3.0)
	cam.fov = 30.0
	var pt := Vector3(x0, heads[0] + 0.02, 3.0)
	cam.position = pt + Vector3(0, 0.05, 0.75)
	cam.look_at(pt)
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_plain_close.png" % out)
	print("[eyeface] done ok=", ok)
	get_tree().quit(0 if ok else 1)
