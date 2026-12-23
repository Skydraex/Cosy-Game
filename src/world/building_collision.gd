extends RefCounted
## P36 (owner v0.2.1, Systems): closed village buildings used ONE box per model, shrunk to 86 % of the model's bounds.
## Anything outside that box (the greenhouse beside Juniper's house, porches, bay walls, corners) could be walked into,
## and the box stood off the real walls elsewhere. This builds the collider from the model itself: a trimesh of every
## triangle that reaches below `band_top` metres above the building's base (walls, porch, steps, annexes), leaving the
## roof out, so you collide with exactly what you see and can never stand inside a wall.
## Used by WorldVillage._building(); `body` is the scenery batch body (same space as WorldScenery._add_box).

const BAND_TOP := 2.8

## Adds the collider under `body` for model `n` (n.transform is in the body's space). Returns false when the model has
## no usable triangles (the caller then keeps its old box).
static func add_wall_collider(n: Node3D, body: Node3D, band_top := BAND_TOP) -> bool:
	if n == null or body == null: return false
	var base_y := n.transform.origin.y
	var faces := PackedVector3Array()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null: continue
		var xf := _rel_xf(mi as Node3D, n)
		var f := mesh.get_faces()
		var i := 0
		while i + 2 < f.size():
			var a: Vector3 = xf * f[i]
			var b: Vector3 = xf * f[i + 1]
			var c: Vector3 = xf * f[i + 2]
			i += 3
			if minf(a.y, minf(b.y, c.y)) - base_y > band_top: continue
			faces.append(a)
			faces.append(b)
			faces.append(c)
	if faces.size() < 12: return false
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true          # single-sided walls block from both sides
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.name = "Walls_" + String(n.name)
	cs.shape = sh
	body.add_child(cs)
	return true

## Transform of `node` in the space `n` lives in (n.transform included), without needing the tree.
static func _rel_xf(node: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != n:
		if cur is Node3D: xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return n.transform * xf
