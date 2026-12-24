extends RefCounted
## Diagnostic (Content): lists every mesh within 3 m (XZ) of each road-mouth lamp in the built world, with its node path
## and owning script, to identify stray props. Run headless via smoke_test --script.

static func run(tree: SceneTree) -> void:
	var w = null
	for i in 240:
		w = tree.root.get_node_or_null("Main/WorldRoot/World")
		var res = tree.root.get_node_or_null("Main/WorldRoot/Resources")
		if w and res and Net.local_player():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(5.0).timeout
	var lamps: Array = []
	for key in TerrainGen.PATHS:
		var p0: Vector2 = TerrainGen.PATHS[key][0]
		var ang := atan2(p0.y, p0.x)
		for sgn in [-1.0, 1.0]:
			var a := ang + deg_to_rad(sgn * 13.5)
			lamps.append([key, Vector3(cos(a) * 17.6, 0, sin(a) * 17.6)])
	var wr: Node = tree.root.get_node_or_null("Main/WorldRoot")
	var seen := {}
	for mi in wr.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.is_visible_in_tree():
			continue
		var p := m.global_position
		for l in lamps:
			var d := Vector2(p.x - l[1].x, p.z - l[1].z).length()
			if d < 3.0:
				# report the topmost ancestor below a team root, once
				var n: Node = m
				var chain := []
				while n and n != wr:
					chain.push_front(String(n.name) + ("(" + n.get_script().resource_path.get_file() + ")" if n.get_script() else ""))
					n = n.get_parent()
				var key := "/".join(chain.slice(0, mini(4, chain.size())))
				if not seen.has(key):
					seen[key] = true
					var mesh_name: String = String(m.mesh.resource_name) if m.mesh else ""
					print("[diag] %s lamp %.1f m  %s  mesh=%s aabb=%s" % [l[0], d, "/".join(chain), mesh_name, str(m.get_aabb().size)])
	print("[diag] done")
