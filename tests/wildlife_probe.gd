extends RefCounted
## Wildlife team probe: what can birds perch on? Prints raycast hits over the village/plots.
static func run(tree: SceneTree) -> void:
	var w = tree.get_first_node_in_group("world")
	var space: PhysicsDirectSpaceState3D = w.get_world_3d().direct_space_state
	var hits := []
	for x in range(-60, 61, 3):
		for z in range(-60, 61, 3):
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 40, z), Vector3(x, -10, z))
			var r := space.intersect_ray(q)
			if r.is_empty(): continue
			var g: float = w.height_at(x, z)
			if r.position.y > g + 1.0:
				hits.append("(%d,%d) y=%.1f g=%.1f n=%.2f %s" % [x, z, r.position.y, g, r.normal.y, r.collider.get_path()])
	print("[wlprobe] hits=", hits.size())
	for i in range(0, hits.size(), max(1, hits.size() / 60)):
		print("[wlprobe] ", hits[i])
	var tr: Array = w.get_spawn_points("tree_birch")
	print("[wlprobe] trees ", tr.size(), " ", tr.slice(0, 3))
	print("[wlprobe] groups player=", tree.get_nodes_in_group("player").size())
	var wr = tree.root.get_node_or_null("Main/WorldRoot")
	if wr:
		for c in wr.get_children(): print("[wlprobe] part ", c.name, " ", c.get_class(), " ", c.get_script().resource_path if c.get_script() else "")
