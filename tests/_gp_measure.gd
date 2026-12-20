extends SceneTree
func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var t := xf
	if n is Node3D: t = xf * n.transform
	if n is MeshInstance3D and n.mesh:
		var a: AABB = t * n.mesh.get_aabb()
		out = a; first = false
	for c in n.get_children():
		var b := _aabb(c, t)
		if b.size != Vector3.ZERO:
			out = b if first else out.merge(b); first = false
	return out
func _init():
	var paths := OS.get_cmdline_user_args()
	for p in paths:
		var s = load(p)
		if s == null: print(p, " FAIL"); continue
		var n = s.instantiate()
		print(p.get_file(), " ", _aabb(n, Transform3D()))
		n.free()
	quit()
