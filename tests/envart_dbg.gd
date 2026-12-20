extends SceneTree
func _init() -> void:
	var n: Node3D = load("res://assets/custom/environment/trees/oak.glb").instantiate()
	root.add_child(n)
	Lookdev.apply(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var src = mi.mesh.surface_get_material(s)
			var m = mi.get_surface_override_material(s)
			print(mi.name, " ", s, " src=", src.resource_name if src else "-", " -> ", m.resource_name if m else "none",
				" tex=", m.get_shader_parameter("use_albedo_tex") if m is ShaderMaterial else "", " scis=", m.get_shader_parameter("alpha_scissor") if m is ShaderMaterial else "")
	print("atlas: ", Lookdev._load_set("leaves_atlas").keys())
	quit()
