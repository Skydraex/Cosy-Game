extends SceneTree
## Owner P48 check: no wall/prop triangle may sit inside a door's frame volume.
## Loads every building GLB, finds the exported "DoorVolume_<i>_<closed|open>" empties (unit cube -1..1 in their own space)
## and tests every non-door triangle (UV2 = DoorMask: door triangles carry (1, 1)) against the volume shrunk by 10 %.
## tools/godot.sh --headless -s res://tests/envart_door_check.gd   -> prints a line per building, exit code 1 on any failure.
const DIR := "res://assets/custom/environment/buildings/"
const SHRINK := 0.9

## Transform of node relative to the scene root `top` (global_transform is not valid in _init: the tree is not running yet).
func _xf(node: Node, top: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var p := node
	while p != null and p != top:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t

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
				vols.append(_xf(c, n).affine_inverse())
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
			var xf: Transform3D = _xf(mi, n)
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
							if bad <= 3 and OS.get_environment("DOORCHECK_DEBUG") == "1":
								var mat := m.surface_get_material(s)
								print("   tri in %s surf %d (%s) uv2=%s local=%s" % [mi.name, s, mat.resource_name if mat else "-",
									str([uv2[i0], uv2[i1], uv2[i2]]) if has_mask else "none", str((inv as Transform3D) * ((a + b + c) / 3.0))])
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
