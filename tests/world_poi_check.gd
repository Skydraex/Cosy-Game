extends SceneTree
## World: lists the decor/props within a radius of each point of interest (debug for "POI pieces don't spawn").
##   tools/godot.sh --headless -s res://tests/world_poi_check.gd -- --no-nav
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	for i in 3:
		await process_frame
	var M: Dictionary = w.markers()
	for k in ["poi_river_overlook", "poi_stables_pad", "poi_folly", "poi_watchtower", "poi_old_mill", "poi_roadside_shrine", "home_garden_gate"]:
		if not M.has(k):
			print("[poi] %s: NO MARKER" % k)
			continue
		var p: Vector3 = M[k]
		var names := {}
		for n in w.find_children("*", "Node3D", true, false):
			var nn := n as Node3D
			if nn.get_parent() is Node3D and nn.get_child_count() > 0 and Vector2(nn.global_position.x - p.x, nn.global_position.z - p.z).length() < 22.0:
				var nm := String(nn.scene_file_path).get_file()
				if nm != "":
					names[nm] = int(names.get(nm, 0)) + 1
		print("[poi] %s at %s ground %.2f water %s: %s" % [k, str(Vector2(p.x, p.z).round()), w.height_at(p.x, p.z), str(w.is_water(p.x, p.z)), str(names)])
		# what actually draws there: mesh instances (hidden by a 1e9 range begin = merged into a MultiMesh) and MM instances
		var shown := 0
		var hidden := 0
		var ends := {}
		for mi in w.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if Vector2(m.global_position.x - p.x, m.global_position.z - p.z).length() < 22.0 and m.global_position.y > p.y - 3.0:
				if m.visibility_range_begin > 1000.0: hidden += 1
				else:
					shown += 1
					ends[int(m.visibility_range_end)] = int(ends.get(int(m.visibility_range_end), 0)) + 1
		var mm := 0
		var mm_far := 0
		for n in w.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := n as MultiMeshInstance3D
			if mmi.multimesh == null: continue
			for i in mmi.multimesh.instance_count:
				var o: Vector3 = mmi.global_transform * mmi.multimesh.get_instance_transform(i).origin
				if Vector2(o.x - p.x, o.z - p.z).length() < 22.0:
					mm += 1
					if absf(o.y - p.y) > 50.0: mm_far += 1
		print("[poi]    meshes shown %d (range_end %s), merged-hidden %d, multimesh instances here %d (%d at a wrong height)" % [shown, str(ends), hidden, mm, mm_far])
	# AD r102: what stands on the north cliff face between the mill path view and the folly (the "ladder rungs")
	var seen := {}
	for n in w.find_children("*", "Node3D", true, false):
		var nn := n as Node3D
		var q := nn.global_position
		if q.x > -10.0 and q.x < 70.0 and q.z > -330.0 and q.z < -290.0 and q.y > 2.0:
			var nm := String(nn.scene_file_path).get_file()
			if nm == "": nm = nn.name
			var key := "%s %s" % [nm, str(nn.get_parent().name)]
			if not seen.has(key):
				seen[key] = q.round()
	for k in seen:
		print("[face] %s at %s" % [k, str(seen[k])])
	for mmi in w.find_children("*", "MultiMeshInstance3D", true, false):
		var m := (mmi as MultiMeshInstance3D).multimesh
		if m == null or m.mesh == null: continue
		for i in m.instance_count:
			var o: Vector3 = (mmi as MultiMeshInstance3D).global_transform * m.get_instance_transform(i).origin
			if o.x > 15.0 and o.x < 50.0 and o.z > -320.0 and o.z < -300.0 and o.y > 4.0:
				print("[face] MM %s mesh=%s at %s" % [mmi.name, m.mesh.resource_name, str(o.round())])
				break
	quit(0)
