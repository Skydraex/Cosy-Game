extends SceneTree
func _init():
	var m = CharacterModel.new()
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mat: ShaderMaterial = mi.material_override
		print(mi.name, " main=", mat.get_shader_parameter("mask_main"), " col=", mat.get_shader_parameter("col_main"), " ref=", mat.get_shader_parameter("ref_main"), " skin=", mat.get_shader_parameter("mask_skin"), " ", mat.get_shader_parameter("ref_skin"))
	m.free()
	quit()
