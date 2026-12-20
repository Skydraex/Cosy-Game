extends SceneTree
func _init() -> void:
	for f in ["soil_tilled","soil_watered","fence","fence_gate","chest","workbench","scarecrow","lamp_post","sign"]:
		var n: Node3D = load("res://assets/custom/farm/%s.glb" % f).instantiate()
		var a := _aabb(n)
		print(f, " ", a)
		n.free()
	quit()
func _aabb(root: Node3D) -> AABB:
	var acc := []
	_c(root, Transform3D.IDENTITY, acc, true)
	var a: AABB = acc[0]
	for b in acc: a = a.merge(b)
	return a
func _c(n: Node, xf: Transform3D, acc: Array, r: bool) -> void:
	var t := xf
	if n is Node3D and not r: t = xf * n.transform
	if n is MeshInstance3D: acc.append(t * n.get_aabb())
	for c in n.get_children(): _c(c, t, acc, false)
