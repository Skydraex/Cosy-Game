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
		var f := _mesh_faces(mesh)       # Performance: not Mesh.get_faces(), which caches a full-detail TriangleMesh per mesh (~10-50 MB each)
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
	# (The full band is kept, triangle for triangle; `_simplify()` below is available but unused. The memory saving is from
	# not caching a TriangleMesh on each mesh, above.)
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true          # single-sided walls block from both sides
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.name = "Walls_" + String(n.name)
	cs.shape = sh
	body.add_child(cs)
	return true

## Transform of `node` in the space `n` lives in (n.transform included), without needing the tree.
## Triangle soup of every surface, built from the surface arrays and dropped right after (no cache on the Mesh).
static func _mesh_faces(mesh: Mesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in mesh.get_surface_count():
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
		var a := mesh.surface_get_arrays(s)
		if a.size() <= Mesh.ARRAY_INDEX or a[Mesh.ARRAY_VERTEX] == null: continue
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx = a[Mesh.ARRAY_INDEX]
		if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
			var ix: PackedInt32Array = idx
			var base := out.size()
			out.resize(base + ix.size())
			for i in ix.size(): out[base + i] = v[ix[i]]
		else:
			out.append_array(v)
	return out

## Performance (memory): the wall band is simplified to the first generated LOD when its error is at most SIMPLIFY_MAX_ERR
## metres (flat walls and floors keep their exact planes; only bevels and trim detail go). About half the triangles.
const SIMPLIFY_MAX_ERR := 0.08
static func _simplify(faces: PackedVector3Array) -> PackedVector3Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in faces: st.add_vertex(p)
	st.index()
	st.generate_normals()
	var arrays := st.commit_to_arrays()
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	im.generate_lods(60.0, 25.0, [])
	if im.get_surface_lod_count(0) == 0 or im.get_surface_lod_size(0, 0) > SIMPLIFY_MAX_ERR: return faces
	var lix: PackedInt32Array = im.get_surface_lod_indices(0, 0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var out := PackedVector3Array()
	out.resize(lix.size())
	for i in lix.size(): out[i] = verts[lix[i]]
	return out

static func _rel_xf(node: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != n:
		if cur is Node3D: xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return n.transform * xf
