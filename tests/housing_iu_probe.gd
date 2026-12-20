extends SceneTree
func _init():
	var sh := Shader.new()
	sh.code = "shader_type spatial;\ninstance uniform float fade = 0.0;\nvoid fragment(){ ALBEDO = vec3(fade); }"
	var m := ShaderMaterial.new(); m.shader = sh
	var mi := MeshInstance3D.new(); mi.mesh = BoxMesh.new(); mi.material_override = m
	root.add_child(mi)
	mi.set_instance_shader_parameter("fade", 0.5)
	await process_frame
	print("IU ok ", mi.get_instance_shader_parameter("fade"))
	quit()
