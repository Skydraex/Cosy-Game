extends RefCounted
static func run(tree: SceneTree) -> void:
	print("[world_mem] static MB=%.1f objects=%d nodes=%d" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	var w = tree.get_first_node_in_group("world")
	if w:
		var m: Dictionary = w.markers()
		var f := FileAccess.open("/tmp/world_markers.txt", FileAccess.WRITE)
		var keys := m.keys()
		keys.sort()
		for k in keys:
			var v: Vector3 = m[k]
			f.store_line("%s|%.1f|%.1f|%.1f" % [k, v.x, v.y, v.z])
		f.close()
		print("[world_mem] markers=%d" % keys.size())
	tree.quit()
