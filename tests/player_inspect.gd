extends SceneTree
func _init():
	for n in ["Knight","Barbarian","Mage","Rogue","Rogue_Hooded"]:
		var s = load("res://assets/kaykit/characters/%s.glb" % n).instantiate()
		print("=== ", n)
		for m in s.find_children("*", "MeshInstance3D", true, false):
			var arr = m.mesh.surface_get_arrays(0)
			var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var hist = {}
			# area-weighted per triangle
			for t in range(0, idx.size(), 3):
				var a = verts[idx[t]]; var b = verts[idx[t+1]]; var c = verts[idx[t+2]]
				var area = (b-a).cross(c-a).length() * 0.5
				var u = (uv[idx[t]] + uv[idx[t+1]] + uv[idx[t+2]]) / 3.0
				var cx = clampi(int(floor(fposmod(u.x,1.0) * 8)), 0, 7)
				var cy = clampi(int(floor(fposmod(u.y,1.0) * 4)), 0, 3)
				var k = cy * 8 + cx
				hist[k] = hist.get(k, 0.0) + area
			var keys = hist.keys()
			keys.sort_custom(func(x, y): return hist[x] > hist[y])
			var out = []
			for k in keys: out.append("%d:%.3f" % [k, hist[k]])
			print("  ", m.name, "  ", " ".join(out))
		s.free()
	quit()
