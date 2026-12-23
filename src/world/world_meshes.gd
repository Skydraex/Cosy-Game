class_name WorldMeshes
extends RefCounted
## Small procedural meshes in the chunky KayKit style (vertex coloured), cached.

static var _cache := {}

## Grass tuft: crossed tapered blades. UV.y = 0 at root, 1 at tip (sway weight).
static func grass_tuft() -> ArrayMesh:
	if _cache.has("grass"):
		return _cache["grass"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# v3 (AD round 15): fuller, softer tufts - more and wider blades spread over ~0.9 m so the ground between tufts is covered
	var blades := 16
	for b in blades:
		var a := TAU * b / blades + rng.randf_range(-0.3, 0.3)
		var r := rng.randf_range(0.03, 0.45)
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var h := rng.randf_range(0.3, 0.66)
		var w := rng.randf_range(0.05, 0.08)
		var face := a + PI * 0.5 + rng.randf_range(-0.6, 0.6)
		var side := Vector3(cos(face), 0, sin(face)) * w
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.08, 0.24)
		# leaf-shaped blade: narrow foot, widest below the middle, soft shoulder, short tip; it bends outwards as it rises
		var tip := base + Vector3(0, h, 0) + lean
		var bl := base - side * 0.5
		var br := base + side * 0.5
		var mid_l := base - side + Vector3(0, h * 0.42, 0) + lean * 0.2
		var mid_r := base + side + Vector3(0, h * 0.42, 0) + lean * 0.2
		var up_l := base - side * 0.62 + Vector3(0, h * 0.8, 0) + lean * 0.62
		var up_r := base + side * 0.62 + Vector3(0, h * 0.8, 0) + lean * 0.62
		_tri(st, bl, br, mid_r, 0.0, 0.0, 0.42)
		_tri(st, bl, mid_r, mid_l, 0.0, 0.42, 0.42)
		_tri(st, mid_l, mid_r, up_r, 0.42, 0.42, 0.8)
		_tri(st, mid_l, up_r, up_l, 0.42, 0.8, 0.8)
		_tri(st, up_l, up_r, tip, 0.8, 0.8, 1.0)
	var m := st.commit()
	_cache["grass"] = m
	return m

## Small soft clump for the near-camera grass mat: 7 wide leaf blades fanning out, 3 triangles each.
static func grass_clump() -> ArrayMesh:
	if _cache.has("grass_clump"):
		return _cache["grass_clump"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4177
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 7:
		var a := TAU * b / 7.0 + rng.randf_range(-0.35, 0.35)
		var r := rng.randf_range(0.0, 0.2)
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var h := rng.randf_range(0.26, 0.52)
		var w := rng.randf_range(0.055, 0.085)
		var face := a + PI * 0.5 + rng.randf_range(-0.7, 0.7)
		var side := Vector3(cos(face), 0, sin(face)) * w
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.1, 0.26)
		var bl := base - side * 0.55
		var br := base + side * 0.55
		var ml := base - side + Vector3(0, h * 0.5, 0) + lean * 0.3
		var mr := base + side + Vector3(0, h * 0.5, 0) + lean * 0.3
		var tip := base + Vector3(0, h, 0) + lean
		_tri(st, bl, br, mr, 0.0, 0.0, 0.5)
		_tri(st, bl, mr, ml, 0.0, 0.5, 0.5)
		_tri(st, ml, mr, tip, 0.5, 0.5, 1.0)
	var m := st.commit()
	_cache["grass_clump"] = m
	return m

## Fine near-camera grass (AD r77): 6 thin curved blades, 2-3.5 cm wide, 12-30 cm tall, 3 triangles each.
static func grass_fine() -> ArrayMesh:
	if _cache.has("grass_fine"):
		return _cache["grass_fine"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5203
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 6:
		var a := TAU * b / 6.0 + rng.randf_range(-0.4, 0.4)
		var r := rng.randf_range(0.0, 0.09)
		var base := Vector3(cos(a) * r, 0, sin(a) * r)
		var h := rng.randf_range(0.12, 0.3)
		var w := rng.randf_range(0.01, 0.0175)
		var face := a + PI * 0.5 + rng.randf_range(-0.8, 0.8)
		var side := Vector3(cos(face), 0, sin(face)) * w
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.03, 0.1)
		var ml := base - side * 0.8 + Vector3(0, h * 0.55, 0) + lean * 0.3
		var mr := base + side * 0.8 + Vector3(0, h * 0.55, 0) + lean * 0.3
		var tip := base + Vector3(0, h, 0) + lean
		_tri(st, base - side, base + side, mr, 0.0, 0.0, 0.55)
		_tri(st, base - side, mr, ml, 0.0, 0.55, 0.55)
		_tri(st, ml, mr, tip, 0.55, 0.55, 1.0)
	var m := st.commit()
	_cache["grass_fine"] = m
	return m

## Clover sprigs: 4 short stems, each with three round leaflets (hexagon fans) about 6-9 cm up.
static func clover() -> ArrayMesh:
	if _cache.has("clover"):
		return _cache["clover"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 911
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 4:
		var c := Vector3(rng.randf_range(-0.07, 0.07), rng.randf_range(0.05, 0.09), rng.randf_range(-0.07, 0.07))
		for leaf in 3:
			var la := TAU * leaf / 3.0 + rng.randf()
			var lc := c + Vector3(cos(la), 0, sin(la)) * 0.022
			var rr := 0.02
			for e in 6:
				var a0 := TAU * e / 6.0
				var a1 := TAU * (e + 1) / 6.0
				_tri(st, lc, lc + Vector3(cos(a0), 0.004, sin(a0)) * rr, lc + Vector3(cos(a1), 0.004, sin(a1)) * rr, 0.45, 0.45, 0.45)
	var m := st.commit()
	_cache["clover"] = m
	return m

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: float, ub: float, uc: float) -> void:
	for v in [[a, ua], [b, ub], [c, uc]]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.5, v[1]))
		st.add_vertex(v[0])

## Flower: stem + 5 petals + centre. COLOR.a = 1 on petals (tinted per instance), 0 elsewhere.
static func flower() -> ArrayMesh:
	if _cache.has("flower"):
		return _cache["flower"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem_c := Color(0.30, 0.55, 0.20, 0.0)
	var h := 0.42
	# stem (thin cross)
	for k in 2:
		var s := Vector3(0.018, 0, 0) if k == 0 else Vector3(0, 0, 0.018)
		_ctri(st, -s, s, s + Vector3(0, h, 0), stem_c, 0.0, 0.0, 1.0)
		_ctri(st, -s, s + Vector3(0, h, 0), -s + Vector3(0, h, 0), stem_c, 0.0, 1.0, 1.0)
	# leaves
	_ctri(st, Vector3(0, 0.1, 0), Vector3(0.14, 0.2, 0.03), Vector3(0.02, 0.2, 0), stem_c, 0.2, 0.5, 0.5)
	_ctri(st, Vector3(0, 0.16, 0), Vector3(-0.02, 0.26, 0), Vector3(-0.13, 0.27, -0.04), stem_c, 0.3, 0.6, 0.6)
	# petals
	var top := Vector3(0, h, 0)
	var pc := Color(1, 1, 1, 1)
	for i in 5:
		var a0 := TAU * i / 5.0
		var a1 := a0 + TAU / 10.0
		var a2 := a0 - TAU / 10.0
		var tipp := top + Vector3(cos(a0) * 0.13, 0.03, sin(a0) * 0.13)
		var l := top + Vector3(cos(a1) * 0.07, 0.015, sin(a1) * 0.07)
		var r := top + Vector3(cos(a2) * 0.07, 0.015, sin(a2) * 0.07)
		_ctri(st, top, l, tipp, pc, 1.0, 1.0, 1.0)
		_ctri(st, top, tipp, r, pc, 1.0, 1.0, 1.0)
	# centre
	var cc := Color(1.0, 0.82, 0.25, 0.0)
	for i in 6:
		var a0 := TAU * i / 6.0
		var a1 := TAU * (i + 1) / 6.0
		_ctri(st, top + Vector3(0, 0.035, 0), top + Vector3(cos(a1) * 0.035, 0.025, sin(a1) * 0.035), top + Vector3(cos(a0) * 0.035, 0.025, sin(a0) * 0.035), cc, 1.0, 1.0, 1.0)
	var m := st.commit()
	_cache["flower"] = m
	return m

static func _ctri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, ua: float, ub: float, uc: float) -> void:
	for v in [[a, ua], [b, ub], [c, uc]]:
		st.set_color(col)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.5, v[1]))
		st.add_vertex(v[0])

## Lupin spike: stalk + stacked florets tapering to the tip. COLOR.a = 1 on florets (tinted per instance).
static func lupin() -> ArrayMesh:
	if _cache.has("lupin"):
		return _cache["lupin"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem_c := Color(0.28, 0.5, 0.2, 0.0)
	var h := 0.78
	for k in 2:
		var s := Vector3(0.02, 0, 0) if k == 0 else Vector3(0, 0, 0.02)
		_ctri(st, -s, s, s + Vector3(0, h, 0), stem_c, 0.0, 0.0, 1.0)
		_ctri(st, -s, s + Vector3(0, h, 0), -s + Vector3(0, h, 0), stem_c, 0.0, 1.0, 1.0)
	# palmate leaves at the base
	for i in 5:
		var a := TAU * i / 5.0
		var tip := Vector3(cos(a) * 0.2, 0.12, sin(a) * 0.2)
		var l := Vector3(cos(a + 0.35) * 0.06, 0.1, sin(a + 0.35) * 0.06)
		var r := Vector3(cos(a - 0.35) * 0.06, 0.1, sin(a - 0.35) * 0.06)
		_ctri(st, Vector3(0, 0.1, 0), l, tip, stem_c, 0.1, 0.1, 0.15)
		_ctri(st, Vector3(0, 0.1, 0), tip, r, stem_c, 0.1, 0.15, 0.1)
	# florets: rings of small petals up the top half, lighter towards the tip
	var rings := 9
	for j in rings:
		var t := float(j) / (rings - 1)
		var y := lerpf(0.36, h + 0.06, t)
		var rad := lerpf(0.075, 0.02, t)
		var shade := lerpf(0.75, 1.15, t)
		var c := Color(shade, shade, shade, 1.0)
		for i in 5:
			var a := TAU * i / 5.0 + j * 0.6
			var o := Vector3(cos(a) * rad, y, sin(a) * rad)
			var up := Vector3(0, 0.045, 0)
			var side := Vector3(-sin(a), 0, cos(a)) * 0.028
			_ctri(st, o - side, o + side, o + up + Vector3(cos(a), 0, sin(a)) * 0.02, c, y / h, y / h, y / h)
	var m := st.commit()
	_cache["lupin"] = m
	return m

## Lumpy low-poly bush made of a few squashed icospheres, flat-shaded with vertex colours.
static func bush(variant: int = 0) -> ArrayMesh:
	var key := "bush%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + variant * 77
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs := 3 + variant % 2
	var base_col: Color = [Color(0.27, 0.50, 0.18), Color(0.33, 0.56, 0.2), Color(0.24, 0.46, 0.22)][variant % 3]
	for b in blobs:
		var c := Vector3(rng.randf_range(-0.45, 0.45), rng.randf_range(0.45, 0.7), rng.randf_range(-0.45, 0.45))
		if b == 0:
			c = Vector3(0, 0.62, 0)
		var r := rng.randf_range(0.45, 0.7)
		_ico(st, c, Vector3(r, r * 0.85, r), base_col, rng)
	st.generate_normals()
	var m := st.commit()
	_cache[key] = m
	return m

static func _ico(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, rng: RandomNumberGenerator, uv_h: float = 1.4) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var pts := []
	for p in v:
		var n: Vector3 = (p as Vector3).normalized()
		n *= 1.0 + rng.randf_range(-0.12, 0.12)
		pts.append(c + Vector3(n.x * s.x, n.y * s.y, n.z * s.z))
	for tri in f:
		for k in [0, 2, 1]:
			var p: Vector3 = pts[tri[k]]
			var shade := clampf(0.78 + (p.y - c.y) / s.y * 0.25, 0.55, 1.15)
			st.set_color(Color(col.r * shade, col.g * shade, col.b * shade))
			st.set_uv(Vector2(0.5, clampf(p.y / uv_h, 0.0, 1.0)))
			st.add_vertex(p)

## Chunky broadleaf tree (~1 unit tall; scale ~6-9). Variants: 0 green, 1 fresh green, 2 autumn, 3 blossom.
static func broadleaf(variant: int) -> ArrayMesh:
	var key := "broadleaf%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 777 + variant * 131
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# trunk: tapered hexagonal prism with two short branches
	var bark := Color(0.45, 0.30, 0.2)
	_prism(st, Vector3(0, -0.05, 0), Vector3(0.02, 0.62, 0.01), 0.075, 0.045, bark)
	_prism(st, Vector3(0.0, 0.38, 0.0), Vector3(0.16, 0.6, 0.05), 0.035, 0.02, bark)
	_prism(st, Vector3(0.0, 0.42, 0.0), Vector3(-0.14, 0.62, -0.06), 0.03, 0.018, bark)
	var leaf: Color = [Color(0.30, 0.55, 0.2), Color(0.44, 0.66, 0.24), Color(0.92, 0.55, 0.22), Color(1.0, 0.70, 0.78)][variant % 4]
	var blobs := [[Vector3(0, 0.78, 0), 0.34], [Vector3(0.2, 0.68, 0.06), 0.24], [Vector3(-0.19, 0.7, -0.04), 0.25],
		[Vector3(0.02, 0.66, 0.2), 0.22], [Vector3(-0.03, 0.68, -0.2), 0.22], [Vector3(0.06, 0.95, 0.02), 0.2]]
	for b in blobs:
		var c: Vector3 = b[0] + Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.03))
		var r: float = b[1] * rng.randf_range(0.9, 1.1)
		var lc := leaf.lerp(Color(leaf.r * 1.15, leaf.g * 1.1, leaf.b * 1.05), rng.randf())
		_ico(st, c, Vector3(r, r * 0.88, r), lc, rng, 1.2)
	st.generate_normals()
	var m := st.commit()
	_cache[key] = m
	return m

static func _prism(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, col: Color) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var side2 := axis.cross(side).normalized()
	var n := 6
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := side * cos(a0) + side2 * sin(a0)
		var d1 := side * cos(a1) + side2 * sin(a1)
		var p0 := a + d0 * ra
		var p1 := a + d1 * ra
		var q0 := b + d0 * rb
		var q1 := b + d1 * rb
		for v in [p0, q1, q0, p0, p1, q1]:
			st.set_color(col)
			st.set_uv(Vector2(0.5, 0.0))
			st.add_vertex(v)

## Smooth, rounded boulder (subdivided icosphere, noise-displaced, smooth normals). ~1 unit wide.
## Vertex colour carries a subtle stone variation (use with a stone/moss shader).
static func boulder(variant: int) -> ArrayMesh:
	var key := "boulder%d" % variant
	if _cache.has(key):
		return _cache[key]
	var noise := FastNoiseLite.new()
	noise.seed = 300 + variant * 17
	noise.frequency = 1.4
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	for i in verts.size():
		verts[i] = (verts[i] as Vector3).normalized()
	var faces: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for sub in 2:
		var mids := {}
		var nf: Array = []
		for f in faces:
			var m := []
			for e in [[f[0], f[1]], [f[1], f[2]], [f[2], f[0]]]:
				var k := Vector2i(mini(e[0], e[1]), maxi(e[0], e[1]))
				if not mids.has(k):
					mids[k] = verts.size()
					verts.append(((verts[e[0]] as Vector3) + (verts[e[1]] as Vector3)).normalized())
				m.append(mids[k])
			nf.append([f[0], m[0], m[2]])
			nf.append([f[1], m[1], m[0]])
			nf.append([f[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		faces = nf
	var squash: Vector3 = [Vector3(1.0, 0.62, 0.85), Vector3(0.9, 0.8, 1.0), Vector3(1.1, 0.5, 0.9), Vector3(0.8, 1.0, 0.8)][variant % 4]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pos: Array = []
	for v in verts:
		var d: Vector3 = v
		var r := 1.0 + noise.get_noise_3dv(d) * 0.22
		var p := Vector3(d.x * squash.x, d.y * squash.y, d.z * squash.z) * r * 0.5
		p.y = maxf(p.y, -0.06) + 0.06
		pos.append(p)
	for f in faces:
		for k in [0, 2, 1]:
			var p: Vector3 = pos[f[k]]
			var shade := 0.92 + noise.get_noise_3dv(p * 3.0) * 0.12
			st.set_smooth_group(0)
			st.set_color(Color(0.74 * shade, 0.71 * shade, 0.68 * shade))
			st.set_uv(Vector2(p.x + 0.5, p.z + 0.5))
			st.add_vertex(p)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh

## Unit box with given colour (for planks, posts) — returns a BoxMesh with a material.
static func box(size: Vector3, mat: Material) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	b.material = mat
	return b

static func mat(col: Color, rough: float = 0.85) -> StandardMaterial3D:
	var key := "mat_%s_%s" % [col.to_html(), rough]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	_cache[key] = m
	return m
