class_name FarmModels
extends RefCounted
## Model loading for the farm, with tidy procedural fallbacks used ONLY while an art file is missing.

static var _mats: Dictionary = {}
static var _aabb_cache: Dictionary = {}

static func exists(path: String) -> bool:
	return path != "" and ResourceLoader.exists(path)

static var _hk = null
static var _hk_checked := false
static func _house_kit():
	if not _hk_checked:
		_hk_checked = true
		var p := "res://src/housing/house_kit.gd"
		if ResourceLoader.exists(p):
			var sc = load(p)
			if sc and sc.has_method("is_kit_path") and sc.has_method("furniture"): _hk = sc
	return _hk

## Instantiates a model scene (or null if the file is missing).
static func instance(path: String) -> Node3D:
	if not exists(path): return null
	# Props&Housing textured furniture: HouseKit binds its texture sets. Reached by path + has_method (never by class
	# name) so Farm still compiles and boots when Housing's script is missing, older or mid-edit.
	var hk = _house_kit()
	if hk and hk.is_kit_path(path):
		var kn: Node3D = hk.furniture(path)
		if kn: return kn
	var s = load(path)
	if s is PackedScene:
		var n = s.instantiate()
		if n is Node3D:
			stylise(n, "kaykit" if path.begins_with("res://assets/kaykit") else "default")
			return n
		if n: n.free()
	return null

const LOOKDEV := "res://src/lookdev/lookdev.gd"
static var _lookdev = null
static var _lookdev_checked := false

## Shared look-dev helper script (Lookdev team) or null if it's missing/broken.
static func lookdev():
	if not _lookdev_checked:
		_lookdev_checked = true
		if ResourceLoader.exists(LOOKDEV):
			var sc = load(LOOKDEV)
			if sc is GDScript and sc.can_instantiate():
				_lookdev = sc
	return _lookdev

## Stylise an imported model with the shared storybook shader (no-op if Lookdev is missing).
static func stylise(n: Node, preset := "default") -> void:
	var ld = lookdev()
	if ld and n: ld.apply(n, preset)

# ------------------------------------------------------------------ texture library (SPEC v4)
## Material roles → candidate texture sets in assets/textures (first that exists wins; re-checked each run,
## so new sets from the Materials team are picked up automatically).
const TEX_ROLES := {
	"wood": ["wood_planks_honey", "wood_planks_light", "wood_planks"],
	"wood_dark": ["wood_planks_dark", "wood_beam", "wood_beams_dark", "wood_planks"],
	"bark": ["bark_oak", "bark", "wood_planks_dark"],
	"stone": ["fieldstone", "stone_field", "cobble", "stone_cobble", "rock", "stone"],
	"soil": ["dirt", "soil", "ground_dirt", "dirt_path", "earth"],
	"metal": ["metal_hammered", "copper", "metal", "iron"],
	"fabric": ["fabric_linen", "fabric", "burlap", "canvas"],
	"rope": ["rope"],
}
static var _tex_index: Dictionary = {}   # set name -> res path of its .tres material (or "" if pngs only)
static var _tex_indexed := false

static func _index_textures() -> void:
	if _tex_indexed: return
	_tex_indexed = true
	var stack := ["res://assets/textures"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		var d := DirAccess.open(dir)
		if d == null: continue
		for sub in d.get_directories(): stack.append(dir + "/" + sub)
		for f in d.get_files():
			var fn := f.trim_suffix(".remap")
			if fn.ends_with(".tres"):
				# only sets whose textures are imported already (the library is being filled in live)
				var albedo := dir + "/" + fn.get_basename() + "_albedo.png"
				if FileAccess.file_exists(albedo + ".import") or not FileAccess.file_exists(albedo):
					_tex_index[fn.get_basename()] = dir + "/" + fn

## Textured material for a role ("wood", "wood_dark", "stone", "soil", "metal", "fabric", "rope"), tinted by
## `tint`, triplanar-mapped (procedural meshes need no UVs). null if the library has no set for that role yet.
static func tex_mat(role: String, tint := Color.WHITE, uv_scale := 0.6) -> Material:
	var key := "tex:%s:%s:%.2f" % [role, tint.to_html(), uv_scale]
	if _mats.has(key): return _mats[key]
	_index_textures()
	var m: Material = null
	for set_name in TEX_ROLES.get(role, [role]):
		if _tex_index.has(set_name):
			var base = load(_tex_index[set_name])
			if base is StandardMaterial3D:
				var sm: StandardMaterial3D = base.duplicate()
				sm.albedo_color = tint
				sm.uv1_triplanar = true
				sm.uv1_world_triplanar = false
				sm.uv1_scale = Vector3.ONE * uv_scale
				sm.uv1_triplanar_sharpness = 4.0
				m = sm
				break
		var ld = lookdev()
		if ld and ld.has_method("has_texture_set") and ld.has_texture_set(set_name):
			m = ld.textured(set_name, uv_scale, tint, true)
			break
	_mats[key] = m
	return m

## Stop-gap painted texture (noise albedo + normal) for roles the library doesn't cover yet,
## so nothing reads as flat clay. Replaced automatically once the Materials team ships a set.
static func _noise_mat(role: String, col: Color) -> StandardMaterial3D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR if role == "stone" else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.03 if role == "stone" else 0.06
	n.fractal_octaves = 4
	n.seed = hash(role)
	var ramp := Gradient.new()
	ramp.set_color(0, col.darkened(0.28))
	ramp.set_color(1, col.lightened(0.18))
	ramp.add_point(0.55, col)
	var alb := NoiseTexture2D.new()
	alb.width = 256
	alb.height = 256
	alb.seamless = true
	alb.noise = n
	alb.color_ramp = ramp
	var nrm := NoiseTexture2D.new()
	nrm.width = 256
	nrm.height = 256
	nrm.seamless = true
	nrm.noise = n
	nrm.as_normal_map = true
	nrm.bump_strength = 6.0 if role == "stone" else 3.0
	var m := StandardMaterial3D.new()
	m.albedo_texture = alb
	m.normal_enabled = true
	m.normal_texture = nrm
	m.normal_scale = 0.8
	m.roughness = 0.92
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * (1.2 if role == "stone" else 0.7)
	return m

## Which texture role a procedural material key belongs to.
static func _role_for(key: String) -> String:
	if key.contains("bed_post") or key.contains("_q") or key.contains("dark") or key == "post": return "wood_dark"
	if key.contains("wood") or key.contains("sign"): return "wood"
	if key.contains("stone") or key.contains("pebble"): return "stone"
	if key.contains("soil") or key.contains("dirt"): return "soil"
	if key.contains("metal") or key.contains("copper") or key.contains("brass"): return "metal"
	if key.contains("rope"): return "rope"
	if key.contains("shirt") or key.contains("sack"): return "fabric"
	return ""

## Cached material for procedural pieces: textured from the library when a set exists for the key's role
## (wood grain, stone, soil…), else the storybook toon shader, else plain StandardMaterial3D.
static func mat(key: String, col: Color, rough := 0.85) -> Material:
	if _mats.has(key): return _mats[key]
	var role := _role_for(key)
	if role != "":
		# keep the texture's own painted colour, nudged toward the intended hue
		var tm := tex_mat(role, Color.WHITE.lerp(col, 0.35).lightened(0.1), 0.55)
		if tm:
			_mats[key] = tm
			return tm
	if role in ["stone", "soil", "fabric"]:
		var nm := _noise_mat(role, col)
		_mats[key] = nm
		return nm
	var m: Material
	var ld = lookdev()
	if ld:
		m = ld.toon_material(col)
	else:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = col
		sm.roughness = rough
		m = sm
	_mats[key] = m
	return m

## Emissive storybook material (lanterns etc.).
static func ld_mat(key: String, col: Color, emit: Color, energy: float) -> Material:
	if _mats.has(key): return _mats[key]
	var m: Material
	var ld = lookdev()
	if ld:
		m = ld.toon_material(col, emit, energy)
	else:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = col
		sm.emission_enabled = true
		sm.emission = emit
		sm.emission_energy_multiplier = energy
		m = sm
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
	sm.radial_segments = 20
	sm.rings = 10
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

## Soft, untilled soil mound filling one 2 m tile (procedural: rounded, hand-made look).
static func soil_raw() -> Node3D:
	var art := instance("res://assets/custom/farm/soil_raw.glb")
	if art: return art
	var root := Node3D.new()
	root.name = "SoilRaw"
	var dirt := mat("soil_raw", Color(0.44, 0.29, 0.18), 0.95)
	var mound := _sphere(root, 0.93, Vector3(0, -0.02, 0), dirt, 0.2)
	mound.scale = Vector3(1.0, 1.0, 1.0)
	var pebble := mat("pebble", Color(0.72, 0.68, 0.6))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 4:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.3, 0.7)
		_sphere(root, rng.randf_range(0.05, 0.09), Vector3(cos(a) * r, 0.08, sin(a) * r), pebble, 0.6)
	for i in 3:
		var a := rng.randf() * TAU
		var tuft := _sphere(root, 0.08, Vector3(cos(a) * 0.75, 0.06, sin(a) * 0.75), mat("tuft", Color(0.45, 0.7, 0.32)), 1.4)
		tuft.name = "Tuft%d" % i
	return root

static func _capsule(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = maxf(h, r * 2.0)
	cm.radial_segments = 10
	cm.rings = 3
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

## Frame/border for a soil buildable (the tiles inside draw the soil itself).
static func soil_frame(bid: String) -> Node3D:
	var root := Node3D.new()
	root.name = "SoilFrame"
	var e := BuildCatalogue.get_entry(bid)
	var n: int = int(e.get("soil", 1))
	var half := n * Layout.TILE * 0.5 + 0.08
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(bid)
	if n == 1:
		# a ring of rounded field stones
		var stone := mat("field_stone", Color(0.78, 0.74, 0.66))
		var stone2 := mat("field_stone2", Color(0.66, 0.66, 0.6))
		var count := 16
		for i in count:
			var t := float(i) / count
			var p := _square_point(t, half - 0.02)
			var s := _sphere(root, rng.randf_range(0.13, 0.19), Vector3(p.x, 0.05, p.y), stone if i % 3 else stone2, 0.6)
			s.rotation.y = rng.randf() * TAU
			s.scale = Vector3(rng.randf_range(1.0, 1.4), 1, rng.randf_range(0.9, 1.2))
		return root
	var quality := float(e.get("grow_bonus", 0.0)) > 0.0
	var wood := mat("bed_wood_q" if quality else "bed_wood", Color(0.56, 0.36, 0.22) if quality else Color(0.74, 0.52, 0.3))
	var wood_dark := mat("bed_post_q" if quality else "bed_post", Color(0.42, 0.27, 0.16) if quality else Color(0.58, 0.39, 0.22))
	var side_len := half * 2.0
	for side in 4:
		var horizontal := side % 2 == 0
		var sgn := -1.0 if side < 2 else 1.0
		for layer in 2:
			var y := 0.12 + layer * 0.2
			var wob := rng.randf_range(-1.5, 1.5)
			var pos := Vector3(0, y, sgn * half) if horizontal else Vector3(sgn * half, y, 0)
			var rot := Vector3(wob, 0 if horizontal else 90, 90)
			_capsule(root, 0.12, side_len - 0.1, pos, wood, rot)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var post := _capsule(root, 0.15, 0.75, Vector3(cx * half, 0.3, cz * half), wood_dark, Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)))
			post.name = "Post"
			_sphere(root, 0.12, Vector3(cx * half, 0.68, cz * half), wood_dark, 0.7)
	if quality:
		# little flower clumps on the corners + moss
		var petals := [Color(0.96, 0.62, 0.72), Color(0.98, 0.85, 0.4), Color(0.75, 0.62, 0.95), Color(1, 1, 0.95)]
		for i in 4:
			var cx: float = [-1.0, 1.0, 1.0, -1.0][i] * (half - 0.45)
			var cz: float = [-1.0, -1.0, 1.0, 1.0][i] * (half + 0.0)
			for j in 3:
				var o := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.12, 0.12))
				_sphere(root, 0.1, Vector3(cx, 0.52, cz) + o, mat("petal%d" % ((i + j) % 4), petals[(i + j) % 4]), 0.8)
			_sphere(root, 0.2, Vector3(cx, 0.45, cz), mat("moss", Color(0.42, 0.62, 0.3)), 0.5)
	return root

## Point along the perimeter of a square of half-size h, t in 0..1.
static func _square_point(t: float, h: float) -> Vector2:
	var d := t * 8.0 * h
	var side := int(d / (2.0 * h))
	var along := fmod(d, 2.0 * h) - h
	match side:
		0: return Vector2(along, -h)
		1: return Vector2(h, along)
		2: return Vector2(-along, h)
		_: return Vector2(-h, -along)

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
	if int(e.get("soil", 0)) > 0:
		var sm := instance(String(e.get("model", "")))
		return sm if sm else soil_frame(bid)
	var n := instance(e.get("model", ""))
	if n == null and String(e.get("use", "")) == "chest":
		n = instance("res://assets/custom/farm/chest.glb")   # tier model not imported yet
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
		_ when String(e.get("display", "")) != "":
			var kind := String(e.display)
			var wood_c := mat("display_wood", Color(0.62, 0.42, 0.26))
			var w := 1.8
			var h := 1.4 if kind in ["fish", "bug"] else 1.9
			var d := 0.7
			var base_h := 0.5 if kind in ["fish", "bug"] else 0.12
			_box(root, Vector3(w + 0.1, base_h, d + 0.1), Vector3(0, base_h * 0.5, 0), wood_c)
			if kind in ["fish", "bug"]:
				var glass := StandardMaterial3D.new()
				glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				glass.albedo_color = Color(0.55, 0.8, 0.95, 0.22) if kind == "fish" else Color(0.85, 0.95, 0.85, 0.15)
				glass.roughness = 0.05
				glass.metallic_specular = 0.9
				_box(root, Vector3(w, h - base_h, d), Vector3(0, base_h + (h - base_h) * 0.5, 0), glass)
				_box(root, Vector3(w + 0.12, 0.08, d + 0.12), Vector3(0, h, 0), wood_c)
				if kind == "fish":
					_box(root, Vector3(w - 0.1, 0.12, d - 0.1), Vector3(0, base_h + 0.06, 0), mat("display_sand", Color(0.9, 0.82, 0.62)))
				else:
					_sphere(root, 0.3, Vector3(-0.5, base_h + 0.05, 0), mat("moss", Color(0.42, 0.62, 0.3)), 0.6)
			else:
				for x in [-w * 0.5, w * 0.5]:
					_box(root, Vector3(0.1, h, d), Vector3(x, h * 0.5, 0), wood_c)
				_box(root, Vector3(w, 0.1, d), Vector3(0, h, 0), wood_c)
				_box(root, Vector3(w, h, 0.05), Vector3(0, h * 0.5, -d * 0.5), mat("display_back", Color(0.45, 0.22, 0.28) if kind == "gem" else Color(0.55, 0.4, 0.28)))
				for y in [0.6, 1.2]:
					_box(root, Vector3(w, 0.06, d), Vector3(0, y, 0), wood_c)
		"hearth_lantern":
			var copper := mat("copper", Color(0.85, 0.5, 0.28), 0.45)
			_capsule(root, 0.07, 1.9, Vector3(0, 0.95, 0), wood_dark)
			_sphere(root, 0.2, Vector3(0, 0.06, 0), wood_dark, 0.5)
			_capsule(root, 0.05, 0.5, Vector3(0.2, 1.85, 0), copper, Vector3(0, 0, 90))
			var glass := ld_mat("lantern_glass", Color(1.0, 0.82, 0.45), Color(1.0, 0.7, 0.3), 2.5)
			_sphere(root, 0.2, Vector3(0.38, 1.55, 0), glass, 1.2)
			_cyl(root, 0.24, 0.1, Vector3(0.38, 1.8, 0), copper, 0.08, 12)
			_cyl(root, 0.2, 0.06, Vector3(0.38, 1.3, 0), copper, 0.2, 12)
		"star_telescope":
			var brass := mat("brass", Color(0.86, 0.68, 0.32), 0.35)
			for i in 3:
				var a := TAU * i / 3.0
				_capsule(root, 0.04, 1.3, Vector3(cos(a) * 0.3, 0.6, sin(a) * 0.3), wood_dark, Vector3(sin(a) * 18, 0, -cos(a) * 18))
			var tube := _capsule(root, 0.11, 1.2, Vector3(0, 1.35, 0), brass, Vector3(55, 0, 0))
			tube.name = "Tube"
			_sphere(root, 0.13, Vector3(0, 1.84, -0.35), mat("lens", Color(0.55, 0.75, 0.95), 0.2), 0.6)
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
	if int(e.get("soil", 0)) > 0:
		var sz := float(int(e.soil)) * Layout.TILE
		return Rect2(-sz * 0.5, -sz * 0.5, sz, sz)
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
