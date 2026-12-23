extends SceneTree
## Owner P80 check: no floating tree crowns.
## A) every tree GLB: the wood (Body) must reach into the crown (Canopy): >= 30 wood vertices inside the crown's box and the crown's
##    lowest point below the wood's top.
## B) with `-- --world`: builds the world and checks every placed scenery tree (WorldScenery MultiMesh parts): each crown instance has
##    a trunk instance with the same transform, and each trunk sits on the ground (base not above the terrain at any of 5 footprint
##    points, not buried by more than 1.5 m), using the real terrain collision.
##   xvfb-run -a tools/godot.sh --rendering-driver opengl3 --rendering-method gl_compatibility -s res://tests/envart_tree_check.gd [-- --world]
##   (needs a real renderer: the headless dummy renderer keeps no MultiMesh instance data)
const DIR := "res://assets/custom/environment/trees/"
var fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _rel_xf(node: Node, top: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var p := node
	while p != null and p != top:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t

func _points(n: Node, part: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi in n.find_children(part, "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m == null:
			continue
		var xf := _rel_xf(mi, n)
		for s in m.get_surface_count():
			for v in (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				out.append(xf * v)
	return out

func _check_glbs() -> void:
	var d := DirAccess.open(DIR)
	var files := d.get_files()
	files.sort()
	for f in files:
		if not f.ends_with(".glb") or "stump" in f or "fallen" in f:
			continue
		var n: Node = (load(DIR + f) as PackedScene).instantiate()
		var wood := _points(n, "Body")
		var crown := _points(n, "Canopy")
		n.free()
		if wood.is_empty() or crown.is_empty():
			print("[trees] skip %s (no Body/Canopy)" % f)
			continue
		var box := AABB(crown[0], Vector3.ZERO)
		for p in crown:
			box = box.expand(p)
		box = box.grow(0.3)
		var inside := 0
		var wood_top := -1e9
		for p in wood:
			wood_top = maxf(wood_top, p.y)
			if box.has_point(p):
				inside += 1
		var ok := inside >= 30 and box.position.y + 0.3 < wood_top
		if not ok:
			fails += 1
		print("[trees] %s %s: %d wood verts inside the crown, crown bottom %.1f m, wood top %.1f m" % ["ok  " if ok else "FAIL", f, inside, box.position.y + 0.3, wood_top])

func _check_world() -> void:
	var w: Node = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	for i in 4:
		await physics_frame
	var gen = w.get("gen")
	var trunks := {}     # rounded origin key -> true
	var crowns := []
	var checked := 0
	var bad_ground := 0
	for mmi in w.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (mmi as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null:
			continue
		var mname := ""
		for s in mm.mesh.get_surface_count():
			var mat := mm.mesh.surface_get_material(s)
			if mat:
				mname += String(mat.resource_name) + " "
		var is_wood := "bark" in mname
		var tall := mm.mesh.get_aabb().end.y > 3.0          # tree crowns, not bushes/topiary/hedges
		var is_crown := tall and "foliage" in mname and ("leafcard" in mname or "leafcore" in mname)
		if is_wood and not tall:
			continue                                          # logs, stumps, fences
		if not (is_wood or is_crown):
			continue
		var gx := (mmi as Node3D).global_transform
		for i in mm.instance_count:
			var xf := gx * mm.get_instance_transform(i)
			var key := "%d,%d,%d" % [roundi(xf.origin.x * 20), roundi(xf.origin.y * 20), roundi(xf.origin.z * 20)]
			if is_crown:
				crowns.append([key, xf.origin])
				continue
			trunks[key] = true
			checked += 1
			# terrain height from the generator (the render mesh and HeightMapShape are built from it); a raycast would hit the
			# tree's own collision cylinder
			var r := 0.6 * xf.basis.get_scale().x
			var lo := 1e9
			var hi := -1e9
			for o in [Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
				var gy: float = gen.height_at(xf.origin.x + o.x, xf.origin.z + o.z)
				lo = minf(lo, gy)
				hi = maxf(hi, gy)
			if lo > 1e8:
				continue
			if xf.origin.y > lo + 0.5 or xf.origin.y < hi - 1.5:     # roots/flare cover up to ~0.5 m on the downhill side
				bad_ground += 1
				if bad_ground <= 10:
					print("[trees]   ungrounded trunk at %s: base y %.2f, ground %.2f..%.2f" % [str(xf.origin.round()), xf.origin.y, lo, hi])
	var orphans := 0
	for c in crowns:
		if not trunks.has(c[0]):
			orphans += 1
			if orphans <= 10:
				print("[trees]   crown without a trunk at %s" % str((c[1] as Vector3).round()))
	print("[trees] world: %d placed trunks, %d crowns; %d ungrounded trunks, %d crowns without a trunk" % [checked, crowns.size(), bad_ground, orphans])
	if bad_ground > 0 or orphans > 0:
		fails += 1

func _run() -> void:
	_check_glbs()
	if OS.get_cmdline_user_args().has("--world"):
		await _check_world()
	print("[trees] %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	quit(1 if fails > 0 else 0)
