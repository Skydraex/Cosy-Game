class_name FarmModels
extends RefCounted
## Model loading for the farm, with tidy procedural fallbacks used ONLY while an art file is missing.

static var _mats: Dictionary = {}
static var _aabb_cache: Dictionary = {}

static func exists(path: String) -> bool:
	return path != "" and ResourceLoader.exists(path)

## Instantiates a model scene (or null if the file is missing).
static func instance(path: String) -> Node3D:
	if not exists(path): return null
	var s = load(path)
	if s is PackedScene:
		var n = s.instantiate()
		if n is Node3D: return n
		if n: n.free()
	return null

static func mat(key: String, col: Color, rough := 0.85) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	_mats[key] = m
	return m

static func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

static func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, top := -1.0, sides := 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = r
	cm.top_radius = r if top < 0 else top
	cm.height = h
	cm.radial_segments = sides
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _sphere(parent: Node3D, r: float, pos: Vector3, m: Material, squash := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0 * squash
	sm.radial_segments = 12
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

## Merged AABB of all visible meshes, in the node's local space.
static func aabb_of(root: Node3D) -> AABB:
	var acc := []
	_collect(root, Transform3D.IDENTITY, acc, true)
	if acc.is_empty(): return AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
	var a: AABB = acc[0]
	for b in acc: a = a.merge(b)
	return a

static func _collect(n: Node, xf: Transform3D, acc: Array, is_root: bool) -> void:
	var t := xf
	if n is Node3D and not is_root: t = xf * (n as Node3D).transform
	if n is VisualInstance3D and n is GeometryInstance3D and (n as Node3D).visible:
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			acc.append(t * (n as MeshInstance3D).get_aabb())
	for c in n.get_children():
		_collect(c, t, acc, false)

# ------------------------------------------------------------------------------------- crops & soil
const SOIL_PATH := "res://assets/custom/farm/soil_tilled.glb"

const SOIL_WET_PATH := "res://assets/custom/farm/soil_watered.glb"

static func has_wet_soil() -> bool:
	return exists(SOIL_WET_PATH)

static func soil(wet := false) -> Node3D:
	var n := instance(SOIL_WET_PATH if wet and has_wet_soil() else SOIL_PATH)
	if n: return n
	var root := Node3D.new()
	root.name = "SoilFallback"
	var dirt := mat("soil", Color(0.42, 0.27, 0.16), 0.95)
	var dirt_hi := mat("soil_hi", Color(0.5, 0.33, 0.2), 0.95)
	_box(root, Vector3(1.86, 0.12, 1.86), Vector3(0, 0.04, 0), dirt)
	for i in 3:
		var z := -0.55 + i * 0.55
		var r := _box(root, Vector3(1.6, 0.1, 0.3), Vector3(0, 0.12, z), dirt_hi)
		r.scale = Vector3(1, 1, 1)
	return root

static func crop(crop_id: String, stage: int) -> Node3D:
	var n := instance(CropData.model_path(crop_id, stage))
	if n: return n
	return _crop_fallback(crop_id, stage)

static func _crop_fallback(crop_id: String, stage: int) -> Node3D:
	var root := Node3D.new()
	root.name = "CropFallback"
	var leaf := mat("leaf", Color(0.33, 0.66, 0.25), 0.8)
	var leaf_dark := mat("leaf_dark", Color(0.22, 0.5, 0.2), 0.8)
	var fruit_cols := {"carrot": Color(0.95, 0.5, 0.12), "tomato": Color(0.88, 0.18, 0.12), "potato": Color(0.72, 0.56, 0.35),
		"wheat": Color(0.93, 0.78, 0.35), "pumpkin": Color(0.95, 0.55, 0.1), "strawberry": Color(0.9, 0.15, 0.25),
		"corn": Color(0.98, 0.85, 0.3), "onion": Color(0.85, 0.7, 0.85)}
	var fc: Color = fruit_cols.get(crop_id, Color(0.9, 0.4, 0.2))
	var h: float = [0.25, 0.5, 0.8, 1.0][clampi(stage, 0, 3)]
	if crop_id == "wheat" or crop_id == "corn":
		h *= 1.6 if crop_id == "corn" else 1.2
	var count := 3 if stage == 0 else 5
	for i in count:
		var a := TAU * i / count + 0.3
		var off := Vector3(cos(a), 0, sin(a)) * (0.08 + 0.05 * stage)
		var blade := _box(root, Vector3(0.08, h, 0.18), off + Vector3(0, h * 0.5, 0),
			leaf if i % 2 == 0 else leaf_dark, Vector3(rad_to_deg(sin(a)) * 0.35, rad_to_deg(a), rad_to_deg(cos(a)) * 0.35))
		blade.name = "Leaf%d" % i
	if stage >= 2:
		var fm := mat("fruit_" + crop_id, fc.lerp(Color(0.5, 0.7, 0.3), 0.5 if stage == 2 else 0.0), 0.6)
		match crop_id:
			"pumpkin":
				_sphere(root, 0.3 if stage == 3 else 0.18, Vector3(0, 0.25, 0.15), fm, 0.75)
			"carrot", "potato", "onion":
				_sphere(root, 0.16 if stage == 3 else 0.1, Vector3(0, 0.08, 0), fm, 0.8)
			"wheat", "corn":
				for i in 3:
					var a := TAU * i / 3.0
					_box(root, Vector3(0.1, 0.28, 0.1), Vector3(cos(a) * 0.1, h * 0.85, sin(a) * 0.1), fm)
			_:
				for i in 4:
					var a := TAU * i / 4.0 + 0.5
					_sphere(root, 0.08 if stage == 3 else 0.05, Vector3(cos(a) * 0.22, h * 0.55, sin(a) * 0.22), fm)
	return root

# ------------------------------------------------------------------------------------- farm structures
static func sign_model() -> Node3D:
	var n := instance("res://assets/custom/farm/sign.glb")
	if n: return n
	var root := Node3D.new()
	root.name = "SignFallback"
	var wood := mat("wood", Color(0.62, 0.42, 0.24))
	var wood_dark := mat("wood_dark", Color(0.45, 0.29, 0.16))
	_box(root, Vector3(0.16, 1.6, 0.16), Vector3(-0.7, 0.8, 0), wood_dark)
	_box(root, Vector3(0.16, 1.6, 0.16), Vector3(0.7, 0.8, 0), wood_dark)
	_box(root, Vector3(1.8, 0.8, 0.1), Vector3(0, 1.25, 0), wood)
	_box(root, Vector3(1.9, 0.08, 0.14), Vector3(0, 1.67, 0), wood_dark)
	return root

static func seed_bag_path() -> String:
	return "res://assets/custom/farm/seed_bag.glb"

## Model for a buildable (already scaled). Never null.
static func building(bid: String) -> Node3D:
	var e := BuildCatalogue.get_entry(bid)
	var n := instance(e.get("model", ""))
	if n:
		var s: float = e.get("scale", 1.0)
		if not is_equal_approx(s, 1.0):
			var wrap := Node3D.new()
			wrap.name = "Model"
			n.scale = Vector3.ONE * s
			wrap.add_child(n)
			return wrap
		return n
	return _building_fallback(bid, e)

static func _building_fallback(bid: String, e: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Fallback_" + bid
	var wood := mat("wood", Color(0.62, 0.42, 0.24))
	var wood_dark := mat("wood_dark", Color(0.45, 0.29, 0.16))
	var metal := mat("metal", Color(0.35, 0.36, 0.4), 0.5)
	match bid:
		"fence":
			for x in [-0.95, 0.95]:
				_box(root, Vector3(0.18, 1.1, 0.18), Vector3(x, 0.55, 0), wood_dark)
			_box(root, Vector3(2.0, 0.14, 0.08), Vector3(0, 0.75, 0), wood)
			_box(root, Vector3(2.0, 0.14, 0.08), Vector3(0, 0.4, 0), wood)
		"fence_gate":
			for x in [-0.95, 0.95]:
				_box(root, Vector3(0.2, 1.25, 0.2), Vector3(x, 0.62, 0), wood_dark)
			for y in [0.35, 0.8]:
				_box(root, Vector3(1.6, 0.12, 0.07), Vector3(0, y, 0), wood)
			_box(root, Vector3(1.75, 0.1, 0.07), Vector3(0, 0.58, 0), wood, Vector3(0, 0, 18))
		"chest":
			_box(root, Vector3(1.3, 0.7, 0.8), Vector3(0, 0.35, 0), wood)
			_box(root, Vector3(1.34, 0.28, 0.84), Vector3(0, 0.84, 0), wood_dark)
			_box(root, Vector3(0.18, 0.22, 0.06), Vector3(0, 0.66, 0.43), mat("gold", Color(0.95, 0.75, 0.3), 0.4))
			for x in [-0.55, 0.55]:
				_box(root, Vector3(0.08, 0.98, 0.86), Vector3(x, 0.49, 0), metal)
		"workbench":
			_box(root, Vector3(1.9, 0.14, 0.9), Vector3(0, 0.95, 0), wood)
			for p in [Vector2(-0.8, -0.35), Vector2(0.8, -0.35), Vector2(-0.8, 0.35), Vector2(0.8, 0.35)]:
				_box(root, Vector3(0.14, 0.9, 0.14), Vector3(p.x, 0.45, p.y), wood_dark)
			_box(root, Vector3(1.7, 0.08, 0.7), Vector3(0, 0.3, 0), wood_dark)
			_box(root, Vector3(0.4, 0.1, 0.1), Vector3(0.4, 1.07, 0.1), metal)
		"scarecrow":
			_box(root, Vector3(0.14, 2.2, 0.14), Vector3(0, 1.1, 0), wood_dark)
			_box(root, Vector3(1.6, 0.12, 0.12), Vector3(0, 1.55, 0), wood_dark)
			_box(root, Vector3(0.7, 0.8, 0.4), Vector3(0, 1.45, 0), mat("shirt", Color(0.75, 0.3, 0.25)))
			_sphere(root, 0.26, Vector3(0, 2.1, 0), mat("sack", Color(0.88, 0.78, 0.55)))
			_cyl(root, 0.5, 0.06, Vector3(0, 2.3, 0), mat("straw", Color(0.92, 0.8, 0.4)), 0.5)
			_cyl(root, 0.25, 0.3, Vector3(0, 2.45, 0), mat("straw", Color(0.92, 0.8, 0.4)), 0.18)
		"lamp_post":
			_cyl(root, 0.08, 2.6, Vector3(0, 1.3, 0), metal, -1, 8)
			_cyl(root, 0.25, 0.15, Vector3(0, 0.07, 0), metal, 0.18, 8)
			_box(root, Vector3(0.36, 0.4, 0.36), Vector3(0, 2.75, 0), mat("lampglass", Color(1.0, 0.85, 0.5), 0.3))
			_cyl(root, 0.3, 0.18, Vector3(0, 3.02, 0), metal, 0.05, 4)
		_:
			var fp: Vector2i = e.get("footprint", Vector2i(1, 1))
			var h: float = 0.8 if e.get("category", "") == "furniture" else 2.0
			_box(root, Vector3(fp.x * 0.9, h, fp.y * 0.9), Vector3(0, h * 0.5, 0), wood)
	return root

## Local-space AABB of a buildable model at its catalogue scale (cached).
static func building_aabb(bid: String) -> AABB:
	if _aabb_cache.has(bid): return _aabb_cache[bid]
	var n := building(bid)
	var a := aabb_of(n)
	n.free()
	_aabb_cache[bid] = a
	return a

## Footprint in metres (x along local X, y along local Z) used for overlap tests.
## Measured from the real model (rounded to 0.1 m); falls back to the catalogue size.
static func footprint_m(bid: String) -> Vector2:
	var r := footprint_local(bid)
	return r.size

## Footprint rect in the model's local XZ plane (centre may be offset from the origin).
static func footprint_local(bid: String) -> Rect2:
	var e := BuildCatalogue.get_entry(bid)
	var a := building_aabb(bid)
	if a.size.x <= 0.01:
		var fp := Vector2(e.get("footprint", Vector2i(1, 1)))
		return Rect2(-fp * 0.5, fp)
	var w := maxf(0.4, snappedf(a.size.x, 0.1))
	var d := maxf(0.4, snappedf(a.size.z, 0.1))
	if e.get("fence", false):
		d = 0.4
	var c := Vector2(a.get_center().x, a.get_center().z)
	return Rect2(c - Vector2(w, d) * 0.5, Vector2(w, d))
