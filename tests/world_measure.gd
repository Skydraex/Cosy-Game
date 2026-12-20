extends SceneTree
func _init() -> void:
	for p in ["res://assets/kaykit/medieval/decoration/nature/tree_single_A.gltf","res://assets/kaykit/medieval/buildings/yellow/building_windmill_yellow.gltf","res://assets/kaykit/medieval/decoration/nature/cloud_big.gltf"]:
		var n: Node = load(p).instantiate()
		for c in n.find_children("*", "MeshInstance3D", true, false):
			var mi := c as MeshInstance3D
			var m = mi.mesh.surface_get_material(0)
			print(p, " ", c.name, " parent=", c.get_parent().name, " xf=", mi.transform, " mat=", m, " tex=", m.albedo_texture.resource_path if m is StandardMaterial3D and m.albedo_texture else "none", " col=", m.albedo_color if m is StandardMaterial3D else "")
		n.free()
	quit()
