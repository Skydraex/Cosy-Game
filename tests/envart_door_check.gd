extends SceneTree
## Owner P48 check: no wall/prop triangle may sit inside a door's frame volume.
## Loads every building GLB, finds the exported "DoorVolume_<i>_<closed|open>" empties (unit cube -1..1 in their own space)
## and tests every non-door triangle (UV2 = DoorMask: door triangles carry (1, 1)) against the volume shrunk by 10 %.
## tools/godot.sh --headless -s res://tests/envart_door_check.gd   -> prints a line per building, exit code 1 on any failure.
const DIR := "res://assets/custom/environment/buildings/"
const SHRINK := 0.9

func _init() -> void:
	var fails := 0
	var checked := 0
	var d := DirAccess.open(DIR)
	var files := d.get_files()
	files.sort()
	for f in files:
		if not f.ends_with(".glb"):
			continue
		var ps: PackedScene = load(DIR + f)
		if ps == null:
			continue
		var n: Node3D = ps.instantiate()
		root.add_child(n)
		var vols: Array = []
		for c in n.find_children("DoorVolume*", "", true, false):
			if c is Node3D:
				vols.append((c as Node3D).global_transform.affine_inverse())
		if vols.is_empty():
			print("[doors] %s: no doors" % f)
			n.free()
			continue
		var bad := 0
		var tris := 0
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).mesh
			if m == null:
				continue
			var xf: Transform3D = (mi as MeshInstance3D).global_transform
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var uv2 = arr[Mesh.ARRAY_TEX_UV2]
				var idx = arr[Mesh.ARRAY_INDEX]
				if idx == null or (idx as PackedInt32Array).is_empty():
					idx = PackedInt32Array(range(v.size()))
				var has_mask: bool = uv2 != null and (uv2 as PackedVector2Array).size() == v.size()
				for t in range(0, (idx as PackedInt32Array).size(), 3):
					var i0: int = idx[t]
					var i1: int = idx[t + 1]
					var i2: int = idx[t + 2]
					if has_mask and uv2[i0].x > 0.5 and uv2[i1].x > 0.5 and uv2[i2].x > 0.5:
						continue
					tris += 1
					var a := xf * v[i0]
					var b := xf * v[i1]
					var c := xf * v[i2]
					var probes := [a, b, c, (a + b + c) / 3.0, (a + b) * 0.5, (b + c) * 0.5, (a + c) * 0.5]
					for inv in vols:
						var hit := false
						for p in probes:
							var q: Vector3 = (inv as Transform3D) * p
							if absf(q.x) < SHRINK and absf(q.y) < SHRINK and absf(q.z) < SHRINK:
								hit = true
								break
						if hit:
							bad += 1
							break
		checked += 1
		if bad > 0:
			fails += 1
			print("[doors] FAIL %s: %d of %d non-door triangles inside %d door volume(s)" % [f, bad, tris, vols.size()])
		else:
			print("[doors] ok   %s: %d door volume(s), %d non-door triangles clear" % [f, vols.size(), tris])
		n.free()
	print("[doors] checked %d buildings with doors, %d failing" % [checked, fails])
	quit(1 if fails > 0 else 0)
