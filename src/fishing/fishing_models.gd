class_name FishingModels
extends RefCounted
## Models used by fishing: fish (Art's .glb when it exists, else a soft procedural storybook fish
## tinted per species), the bobber, the held rod for each tier, and the rod-tip position.
## Fish models are authored along Z, head toward -Z, origin roughly centred.

const FISH_DIR := "res://assets/custom/fish/"
const BOBBER := "res://assets/custom/fish/bobber.glb"
const ROD_DIR := "res://assets/custom/tools/"

static var _scenes: Dictionary = {}
static var _mats: Dictionary = {}

static func _load(path: String) -> PackedScene:
	if path == "" or not ResourceLoader.exists(path): return null
	if not _scenes.has(path):
		_scenes[path] = load(path) as PackedScene
	return _scenes[path]

static func fish_model_path(id: String) -> String:
	var it := ItemDB.get_item(id)
	var p: String = it.get("model", "")
	if p != "" and ResourceLoader.exists(p): return p
	p = FISH_DIR + id + ".glb"
	return p if ResourceLoader.exists(p) else ""

## A fish about `length_m` long (null length = model's own size). Always returns a node.
static func fish(id: String, length_m := -1.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Fish_" + id
	var ps := _load(fish_model_path(id))
	var inner: Node3D = ps.instantiate() if ps else build_fish(FishingSpecies.get_fish(id))
	root.add_child(inner)
	if length_m > 0.0:
		var bb := aabb(inner)
		var l := maxf(bb.size.z, 0.05)
		inner.scale = Vector3.ONE * (length_m / l)
		inner.position = -bb.get_center() * inner.scale.x
	var sp := FishingSpecies.get_fish(id)
	if sp.has("glow") and ps != null:
		_add_glow(root, sp.glow)   # the procedural model adds its own
	return root

static func _add_glow(root: Node3D, c: Color) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 0.6
	l.omni_range = 1.2
	l.shadow_enabled = false
	root.add_child(l)

static func _mat(c: Color, rough := 0.55, emit := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [c.to_html(), rough, emit]
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[key] = m
	return m

static func _ellipsoid(radius: float, height: float, rings := 10, segs := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = height
	s.radial_segments = segs
	s.rings = rings
	return s

static func _mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	m.scale = scl
	return m

## A double-sided rounded fin (fan of triangles) in the local XY plane.
static func _fin(points: PackedVector2Array, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [1.0, -1.0]:
		st.set_normal(Vector3(side, 0, 0))
		for i in range(1, points.size() - 1):
			var a := points[0]
			var b := points[i]
			var c := points[i + 1]
			if side > 0:
				st.add_vertex(Vector3(0, a.y, a.x)); st.add_vertex(Vector3(0, b.y, b.x)); st.add_vertex(Vector3(0, c.y, c.x))
			else:
				st.add_vertex(Vector3(0, a.y, a.x)); st.add_vertex(Vector3(0, c.y, c.x)); st.add_vertex(Vector3(0, b.y, b.x))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

## Soft, chunky storybook fish ~0.5 m long. Head toward -Z.
static func build_fish(sp: Dictionary) -> Node3D:
	var root := Node3D.new()
	var body_c: Color = sp.get("body", Color("9fae7a"))
	var belly_c: Color = sp.get("belly", Color.WHITE)
	var fin_c: Color = sp.get("fin", body_c.darkened(0.2))
	var shape: String = sp.get("shape", "slim")
	var glow := 0.0
	if sp.has("glow"): glow = 0.9
	var L := 0.5
	var R := 0.11
	var H := 0.16
	match shape:
		"round": R = 0.14; H = 0.2
		"perch": R = 0.11; H = 0.19
		"catfish": R = 0.12; H = 0.13; L = 0.56
		"sturgeon": R = 0.09; H = 0.11; L = 0.66
		"moon": R = 0.12; H = 0.27; L = 0.42
		"sun": R = 0.12; H = 0.2
		"koi": R = 0.12; H = 0.16
	var bm := _mat(body_c, 0.45, glow)
	var body := _mi(_ellipsoid(0.5, 1.0), bm, Vector3.ZERO, Vector3.ZERO, Vector3(R * 2.0, H * 2.0, L * 0.8))
	root.add_child(body)
	# belly: a lighter, slightly lower ellipsoid
	root.add_child(_mi(_ellipsoid(0.5, 1.0), _mat(belly_c, 0.5, glow * 0.6), Vector3(0, -H * 0.28, -L * 0.03), Vector3.ZERO,
		Vector3(R * 1.86, H * 1.4, L * 0.7)))
	# koi patches
	if shape == "koi":
		var pm := _mat(Color("fff4e8"), 0.45)
		for p in [Vector3(0.0, H * 0.55, -0.08), Vector3(0.0, H * 0.45, 0.1)]:
			root.add_child(_mi(_ellipsoid(0.5, 1.0), pm, p, Vector3.ZERO, Vector3(R * 1.3, H * 0.9, L * 0.22)))
	# tail fin
	var fm := _mat(fin_c, 0.5, glow)
	var tz := L * 0.38
	var tail := _fin(PackedVector2Array([Vector2(tz - 0.02, 0), Vector2(tz + 0.16, H * 0.85), Vector2(tz + 0.13, 0.0),
		Vector2(tz + 0.16, -H * 0.85)]), fm)
	tail.name = "Tail"
	root.add_child(tail)
	# dorsal fin
	var dz := -L * 0.05
	var dh := H * (1.15 if shape in ["perch", "sun"] else 0.8)
	root.add_child(_fin(PackedVector2Array([Vector2(dz - 0.12, H * 0.82), Vector2(dz - 0.07, H * 0.82 + dh * 0.5),
		Vector2(dz + 0.04, H * 0.82 + dh * 0.45), Vector2(dz + 0.12, H * 0.72)]), fm))
	# pectoral fins
	for side in [-1.0, 1.0]:
		var pf := _fin(PackedVector2Array([Vector2(-0.07, -H * 0.2), Vector2(0.0, -H * 0.55), Vector2(0.05, -H * 0.3)]), fm)
		pf.position = Vector3(side * R * 0.9, 0, 0)
		pf.rotation.z = side * 0.5
		root.add_child(pf)
	# eyes
	var ew := _mat(Color.WHITE, 0.3)
	var eb := _mat(Color("1d1a22"), 0.2)
	for side in [-1.0, 1.0]:
		var e := Vector3(side * R * 0.78, H * 0.22, -L * 0.28)
		root.add_child(_mi(_ellipsoid(0.026, 0.052, 6, 10), ew, e))
		root.add_child(_mi(_ellipsoid(0.016, 0.032, 6, 10), eb, e + Vector3(side * 0.012, 0.004, -0.006)))
	# species details
	if shape == "catfish":
		var wm := _mat(Color("3c3a32"), 0.6)
		for side in [-1.0, 1.0]:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.004
			cyl.bottom_radius = 0.009
			cyl.height = 0.18
			cyl.radial_segments = 5
			root.add_child(_mi(cyl, wm, Vector3(side * 0.07, -0.02, -L * 0.42), Vector3(-1.2, 0, side * 0.6)))
	elif shape == "sturgeon":
		var sm := _mat(fin_c.lightened(0.2), 0.4)
		for i in 5:
			root.add_child(_mi(_ellipsoid(0.018, 0.03, 4, 6), sm, Vector3(0, H * 0.95, -L * 0.25 + i * 0.09)))
		var snout := CylinderMesh.new()
		snout.top_radius = 0.01
		snout.bottom_radius = 0.04
		snout.height = 0.12
		root.add_child(_mi(snout, bm, Vector3(0, -0.01, -L * 0.45), Vector3(-PI / 2, 0, 0)))
	elif shape == "perch" or shape == "sun":
		var stripe := _mat(body_c.darkened(0.35) if shape == "perch" else Color("ff9b2f"), 0.5, glow)
		for i in 4:
			var z := -L * 0.18 + i * 0.075
			root.add_child(_mi(_ellipsoid(0.5, 1.0), stripe, Vector3(0, H * 0.25, z), Vector3.ZERO, Vector3(R * 2.03, H * 1.3, 0.02)))
	if sp.has("glow"):
		_add_glow(root, sp.glow)
	return root

static func bobber() -> Node3D:
	var ps := _load(BOBBER)
	if ps: return ps.instantiate()
	var root := Node3D.new()
	root.add_child(_mi(_ellipsoid(0.09, 0.1, 6, 12), _mat(Color("e0483e"), 0.35), Vector3(0, 0.03, 0)))
	root.add_child(_mi(_ellipsoid(0.09, 0.09, 6, 12), _mat(Color("f6efe2"), 0.4), Vector3(0, -0.02, 0)))
	return root

## The rod model to hold for an item id. Tier models are used once the Player's grip table knows
## them (otherwise CharacterModel would palm-fit and shrink them), else the base rod.
static func rod_model(rod_id: String) -> String:
	var p := ROD_DIR + rod_id + ".glb"
	var base := ROD_DIR + "fishing_rod.glb"
	if rod_id != "fishing_rod" and ResourceLoader.exists(p):
		var cm = load("res://src/player/character_model.gd")
		if cm and cm.has_method("has_grip"):
			if cm.has_grip(rod_id): return p
		elif cm and cm.get_script_constant_map().get("GRIPS", {}).has(rod_id):
			return p
	return base

## World position of the rod tip if the player holds a rod model, else an estimate.
static func rod_tip(player: Node3D) -> Vector3:
	if player == null or not is_instance_valid(player): return Vector3.ZERO
	if player.has_method("get_held_node"):
		var h = player.get_held_node()
		if h is Node3D and (h as Node3D).is_inside_tree():
			return (h as Node3D).global_transform * Vector3(0, 2.45, 0)
	var model = player.get("model")
	if model is Node3D:
		var held = model.get("_held_root")
		if held is Node3D and (held as Node3D).get_child_count() > 0:
			var rod := (held as Node3D).get_child(0) as Node3D
			if rod and rod.is_inside_tree():
				return rod.global_transform * Vector3(0, 2.45, 0)
	# Fallback (no held model): above and in front of the hand.
	var fwd := -player.global_transform.basis.z
	if player.has_method("get_forward"): fwd = player.get_forward()
	return player.global_position + fwd * 1.5 + Vector3(0, 2.9, 0)

static func aabb(n: Node3D) -> AABB:
	return _aabb_rec(n, Transform3D.IDENTITY, true)

static func _aabb_rec(n: Node, xf: Transform3D, is_root: bool) -> AABB:
	var out := AABB()
	var have := false
	var x := xf
	if not is_root and n is Node3D:
		x = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out = x * (n as MeshInstance3D).get_aabb()
		have = true
	for c in n.get_children():
		var a := _aabb_rec(c, x, false)
		if a.size != Vector3.ZERO:
			out = out.merge(a) if have else a
			have = true
	return out
