extends SceneTree
# Renders the 5 raw KayKit characters (Idle), front + back. Dev inspection only.
func _init():
	var root := Node3D.new()
	get_root().add_child.call_deferred(root)
	await process_frame
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.5,0.6,0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6,0.6,0.6)
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); root.add_child(sun)
	var i := 0
	for n in ["Knight","Barbarian","Mage","Rogue","Rogue_Hooded"]:
		var s = load("res://assets/kaykit/characters/%s.glb" % n).instantiate()
		root.add_child(s)
		s.position = Vector3((i - 2) * 1.6, 0, 0)
		for m in s.find_children("*", "MeshInstance3D", true, false):
			if m.get_parent() is BoneAttachment3D and (m.get_parent().name.begins_with("handslot")): m.visible = false
		var ap: AnimationPlayer = s.get_node("AnimationPlayer")
		ap.play("Idle")
		i += 1
	var cam := Camera3D.new(); root.add_child(cam)
	cam.position = Vector3(0, 1.6, 5.5); cam.look_at(Vector3(0, 1.1, 0)); cam.fov = 50
	for k in 10: await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png("/tmp/p_raw_front.png")
	cam.position = Vector3(0, 1.6, -5.5); cam.look_at(Vector3(0, 1.1, 0))
	for k in 3: await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png("/tmp/p_raw_back.png")
	quit()
