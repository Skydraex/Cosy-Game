class_name GameplayAssets
extends RefCounted
## Model loading with caching + graceful fallbacks, shared materials, small helpers.
## Every model request goes through here so a missing custom .glb never breaks gameplay:
## we try the custom path first, then KayKit alternatives, then a hand-built low-poly mesh.

const KK_NATURE := "res://assets/kaykit/medieval/decoration/nature/"
const KK_PROPS := "res://assets/kaykit/medieval/decoration/props/"
const KK_BUILD := "res://assets/kaykit/medieval/buildings/"
const KK_FURN := "res://assets/kaykit/furniture/"
const KK_REST := "res://assets/kaykit/restaurant/"
## KayKit Medieval Hexagon props are authored tiny (a barrel is 0.2 units); the characters are ~2.47 tall.
const MED_SCALE := 5.0

static var _scenes: Dictionary = {}
static var _mats: Dictionary = {}

static func exists(path: String) -> bool:
	return path != "" and ResourceLoader.exists(path)

## Instance the first loadable path. Returns null if none load.
static func instance(paths) -> Node3D:
	if paths is String:
		paths = [paths]
	for p in paths:
		if p == "" or not exists(p):
			continue
		var ps: PackedScene = _scenes.get(p)
		if ps == null:
			ps = load(p) as PackedScene
			if ps == null:
				continue
			_scenes[p] = ps
		var n := ps.instantiate()
		if n is Node3D:
			return n
		n.free()
	return null

## Instance a path, or build a fallback with `builder` (Callable returning Node3D).
static func instance_or(paths, builder: Callable) -> Node3D:
	var n := instance(paths)
	if n == null and builder.is_valid():
		n = builder.call()
	return n

static var _lookdev: Script = null
static var _lookdev_checked := false

## Apply the Look-dev team's stylised materials (Lookdev.apply) if available.
static func lookdev(n: Node, preset := "default") -> void:
	if not _lookdev_checked:
		_lookdev_checked = true
		if ResourceLoader.exists("res://src/lookdev/lookdev.gd"):
			_lookdev = load("res://src/lookdev/lookdev.gd") as Script
	if _lookdev and n:
		_lookdev.call("apply", n, preset)

static func world() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return null
	return tree.root.get_node_or_null("/root/Main/WorldRoot/World")

static func ground_y(x: float, z: float, default_y := 0.0) -> float:
	var w := world()
	if w and w.has_method("height_at"):
		return w.height_at(x, z)
	return default_y

static func is_night() -> bool:
	var w := world()
	if w and w.has_method("is_night"):
		return w.is_night()
	var h := GameState.hour_float()
	return h < 6.0 or h >= 20.0

## Recursively set visibility ranges (cheap LOD culling for scattered nodes).
static func set_visibility_range(n: Node, end: float) -> void:
	if n is GeometryInstance3D:
		n.visibility_range_end = end
		n.visibility_range_end_margin = end * 0.08
		n.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	for c in n.get_children():
		set_visibility_range(c, end)

static func set_shadows(n: Node, on: bool) -> void:
	if n is GeometryInstance3D:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children():
		set_shadows(c, on)

## Combined AABB of all meshes under n, in n's local space.
static func local_aabb(n: Node3D) -> AABB:
	return _aabb_rec(n, Transform3D.IDENTITY, true)

static func _aabb_rec(n: Node, xf: Transform3D, is_root: bool) -> AABB:
	var t := xf
	if n is Node3D and not is_root:
		t = xf * (n as Node3D).transform
	var out := AABB()
	var have := false
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out = t * (n as MeshInstance3D).mesh.get_aabb()
		have = true
	for c in n.get_children():
		var b := _aabb_rec(c, t, false)
		if b.size != Vector3.ZERO:
			out = b if not have else out.merge(b)
			have = true
	return out

# ------------------------------------------------------------------ materials
static func mat(color: Color, rough := 0.85, emissive := 0.0, metal := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [color.to_html(), rough, emissive, metal]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emissive
	_mats[key] = m
	return m

static func unshaded(color: Color) -> StandardMaterial3D:
	var key := "u|" + color.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	_mats[key] = m
	return m

static func mesh_node(mesh: Mesh, color: Color, pos := Vector3.ZERO, rough := 0.85) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color, rough)
	mi.position = pos
	return mi

# ------------------------------------------------------------------ procedural fallbacks
# Chunky low-poly shapes in the KayKit palette, used only when a custom .glb is missing.

static func _sphere(r: float, h: float, segs := 7, rings := 4) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h
	s.radial_segments = segs
	s.rings = rings
	return s

static func _cyl(top: float, bottom: float, h: float, segs := 7) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c

static func build_rock(color := Color("8f8a84"), size := 1.0) -> Node3D:
	var root := Node3D.new()
	var a := mesh_node(_sphere(0.9 * size, 1.25 * size, 6, 3), color, Vector3(0, 0.45 * size, 0))
	a.rotation = Vector3(0.1, 0.4, -0.05)
	root.add_child(a)
	var b := mesh_node(_sphere(0.55 * size, 0.8 * size, 6, 3), color.darkened(0.08), Vector3(0.6 * size, 0.28 * size, 0.25 * size))
	b.rotation = Vector3(0.3, 1.0, 0.2)
	root.add_child(b)
	return root

static func build_ore(vein: Color, size := 1.0) -> Node3D:
	var root := build_rock(Color("7d7872"), size)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(vein.to_html())
	for i in 5:
		var ang := TAU * i / 5.0 + rng.randf() * 0.5
		var r := 0.62 * size
		var c := mesh_node(_cyl(0.0, 0.14 * size, 0.45 * size, 5), vein, Vector3(cos(ang) * r, 0.45 * size + rng.randf_range(-0.15, 0.25) * size, sin(ang) * r), 0.3)
		c.material_override = mat(vein, 0.25, 0.25, 0.4)
		c.rotation = Vector3(rng.randf_range(-0.9, 0.9), 0, rng.randf_range(-0.9, 0.9))
		root.add_child(c)
	return root

static func build_crystal_cluster(color: Color) -> Node3D:
	var root := build_rock(Color("6e6a75"), 0.9)
	for i in 4:
		var ang := TAU * i / 4.0 + 0.4
		var c := mesh_node(_cyl(0.0, 0.2, 1.0 - i * 0.12, 6), color, Vector3(cos(ang) * 0.35, 0.95, sin(ang) * 0.35))
		c.material_override = mat(color, 0.15, 0.6)
		c.rotation = Vector3(cos(ang) * 0.4, 0, -sin(ang) * 0.4)
		root.add_child(c)
	return root

static func build_bush(berries: bool) -> Node3D:
	var root := Node3D.new()
	var leaf := Color("4f8f3a")
	for p in [Vector3(0, 0.55, 0), Vector3(0.45, 0.42, 0.15), Vector3(-0.4, 0.45, -0.1), Vector3(0.05, 0.4, 0.45)]:
		root.add_child(mesh_node(_sphere(0.55, 0.95, 7, 4), leaf.lerp(Color("6aa84a"), randf() * 0.5), p))
	if berries:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 12:
			var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 1), rng.randf_range(-1, 1)).normalized()
			var b := mesh_node(_sphere(0.09, 0.18, 6, 3), Color("c0304a"), Vector3(0, 0.5, 0) + d * Vector3(0.75, 0.5, 0.75), 0.35)
			root.add_child(b)
	return root

static func build_mushrooms() -> Node3D:
	var root := Node3D.new()
	for p in [[Vector3(0, 0, 0), 1.0], [Vector3(0.25, 0, 0.12), 0.7], [Vector3(-0.18, 0, 0.2), 0.55]]:
		var s: float = p[1]
		var stem := mesh_node(_cyl(0.06 * s, 0.08 * s, 0.3 * s, 6), Color("efe4cf"), p[0] + Vector3(0, 0.15 * s, 0))
		root.add_child(stem)
		var cap := mesh_node(_sphere(0.2 * s, 0.22 * s, 8, 3), Color("c8452e"), p[0] + Vector3(0, 0.32 * s, 0))
		root.add_child(cap)
	return root

static func build_flowers(color: Color) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(color.to_html())
	for i in 7:
		var p := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
		var h := rng.randf_range(0.25, 0.45)
		root.add_child(mesh_node(_cyl(0.015, 0.02, h, 4), Color("4f8f3a"), p + Vector3(0, h / 2, 0)))
		root.add_child(mesh_node(_sphere(0.07, 0.09, 6, 2), color.lerp(Color.WHITE, rng.randf() * 0.25), p + Vector3(0, h, 0)))
	return root

static func build_grass(color := Color("7fae4a")) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 9:
		var h := rng.randf_range(0.35, 0.7)
		var blade := mesh_node(_cyl(0.0, 0.05, h, 3), color.lerp(Color("c9c06a"), rng.randf() * 0.4), Vector3(rng.randf_range(-0.3, 0.3), h / 2, rng.randf_range(-0.3, 0.3)))
		blade.rotation = Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35))
		root.add_child(blade)
	return root

static func build_fish(color: Color, length := 0.6) -> Node3D:
	var root := Node3D.new()
	var body := mesh_node(_sphere(length * 0.2, length * 0.75, 8, 4), color, Vector3.ZERO, 0.4)
	body.rotation = Vector3(PI / 2, 0, 0)
	body.scale = Vector3(0.7, 1.0, 1.0)
	root.add_child(body)
	var tail := mesh_node(_cyl(0.0, length * 0.16, length * 0.25, 4), color.darkened(0.15), Vector3(0, 0, length * 0.42), 0.4)
	tail.rotation = Vector3(-PI / 2, 0, 0)
	tail.scale = Vector3(0.25, 1, 1)
	root.add_child(tail)
	return root

static func build_bug(body: Color, wing: Color) -> Node3D:
	var root := Node3D.new()
	var b := mesh_node(_sphere(0.05, 0.22, 6, 3), body, Vector3.ZERO, 0.5)
	b.rotation = Vector3(PI / 2, 0, 0)
	root.add_child(b)
	for side in [-1, 1]:
		var pivot := Node3D.new()
		pivot.name = "WingL" if side < 0 else "WingR"
		root.add_child(pivot)
		var q := MeshInstance3D.new()
		var pm := QuadMesh.new()
		pm.size = Vector2(0.2, 0.15)
		q.mesh = pm
		var m := mat(wing, 0.6)
		m = m.duplicate()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		q.material_override = m
		q.rotation = Vector3(-PI / 2, 0, 0)
		q.position = Vector3(0.1 * side, 0, 0)
		pivot.add_child(q)
	return root

static func build_bobber() -> Node3D:
	var root := Node3D.new()
	root.add_child(mesh_node(_sphere(0.09, 0.1, 10, 3), Color("d93a3a"), Vector3(0, 0.03, 0), 0.4))
	root.add_child(mesh_node(_sphere(0.09, 0.09, 10, 3), Color("f4efe4"), Vector3(0, -0.02, 0), 0.4))
	root.add_child(mesh_node(_cyl(0.012, 0.012, 0.12, 5), Color("3a3a3a"), Vector3(0, 0.12, 0)))
	return root

## A painted icon as a flat, lit quad (no floating world text: playtest P18). `icon` = item id in assets/icons or a res:// path.
static func icon_quad(icon: String, size := 0.45) -> MeshInstance3D:
	var path := icon if icon.begins_with("res://") else "res://assets/icons/%s.png" % icon
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.roughness = 0.9
	if ResourceLoader.exists(path):
		m.albedo_texture = load(path)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		m.albedo_color = Color("f1d9a0")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Small wooden plaque with the icon painted on both faces. Origin = plaque centre, faces look along +Z and -Z.
static func icon_plaque(icon: String, size := 0.55) -> Node3D:
	var root := Node3D.new()
	var wood := Color("9a6a3f")
	var rim := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(size * 1.3, size * 1.3, 0.06)
	rim.mesh = rb
	rim.material_override = mat(wood.darkened(0.25))
	root.add_child(rim)
	var face := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(size * 1.14, size * 1.14, 0.08)
	face.mesh = fb
	face.material_override = mat(Color("ead9b5"))
	root.add_child(face)
	for side in [1.0, -1.0]:
		var q := icon_quad(icon, size)
		q.position = Vector3(0, 0, 0.043 * side)
		q.rotation.y = 0.0 if side > 0 else PI
		root.add_child(q)
	return root

## Two posts and a board with the icon painted on both faces (was a text sign).
static func build_sign(icon: String, width := 2.2) -> Node3D:
	var root := Node3D.new()
	var wood := Color("9a6a3f")
	for x in [-width * 0.42, width * 0.42]:
		root.add_child(mesh_node(_cyl(0.06, 0.07, 2.4, 6), wood.darkened(0.2), Vector3(x, 1.2, 0)))
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.6, 0.1)
	board.mesh = bm
	board.material_override = mat(wood)
	board.position = Vector3(0, 2.05, 0)
	root.add_child(board)
	for side in [1.0, -1.0]:
		var q := icon_quad(icon, 0.5)
		q.position = Vector3(0, 2.05, 0.056 * side)
		q.rotation.y = 0.0 if side > 0 else PI
		root.add_child(q)
	return root

static var _font_cache: Font = null
static var _font_checked := false
## The UI team's rounded font if they bundled one (src/ui/fonts/*), else the default font.
static func ui_font() -> Font:
	if _font_checked:
		return _font_cache
	_font_checked = true
	for p in ["res://src/ui/fonts/fredoka-latin-600-normal.woff2", "res://src/ui/fonts/fredoka-latin-700-normal.woff2"]:
		if ResourceLoader.exists(p):
			_font_cache = load(p)
			return _font_cache
	var d := DirAccess.open("res://src/ui/fonts")
	if d:
		for f in d.get_files():
			if f.ends_with(".ttf") or f.ends_with(".otf") or f.ends_with(".woff2") or f.ends_with(".woff"):
				_font_cache = load("res://src/ui/fonts/" + f)
				if _font_cache: return _font_cache
	return null
