class_name HousingShowcase
extends Node3D
## SPEC v24 home showcases: aquariums (tabletop / large / grand walk-past) and bug displays (terrarium / walk-through
## bug house). This is the MODEL of a Farm building (catalogue "model" = src/housing/showcase/<variant>.tscn), so build
## mode moves / rotates / picks it up like any furniture, and visitors see it (the species list lives in the building
## data "tank", host-authoritative: HousingManager.set_showcase).
## Looks: placeholder frame/glass/water/plants/bubbles built in code until Props&Housing art lands (team/inbox/housing.md).
## Creatures: one MultiMesh per species (merged from the real fish / bug models; bug wings get their own MultiMeshes so
## they flap), swimming / fluttering / crawling along simple paths. Animated only while the local player is near AND the
## display is on screen; past ~35 m the creatures are hidden (visibility range). Name plaques show when you are close.

const VARIANTS := {
	# box: outer size of the case; inner: AABB the creatures use (local); stand: height of the cabinet / plinth
	"aquarium_tabletop": {"kind": "fish", "stand": 0.74, "case": Vector3(0.62, 0.44, 0.38), "fish_len": 0.11, "near": 9.0},
	"aquarium_large": {"kind": "fish", "stand": 0.68, "case": Vector3(1.74, 0.82, 0.52), "fish_len": 0.27, "near": 12.0},   # AD r91: fish read small at 0.2
	"aquarium_grand": {"kind": "fish", "stand": 0.5, "case": Vector3(3.7, 1.8, 1.3), "fish_len": 0.36, "near": 20.0},
	"terrarium_small": {"kind": "bug", "stand": 0.7, "case": Vector3(0.56, 0.6, 0.4), "bug_len": 0.07, "near": 9.0},
	"bug_house": {"kind": "bug", "stand": 0.0, "case": Vector3(4.0, 2.7, 3.0), "bug_len": 0.16, "near": 20.0},
}
const CRAWLERS := ["ladybug", "beetle", "jewel_beetle"]
const LOD_END := 35.0
const PLAQUE_DIST := 4.5

@export var variant := "":
	set(v):
		variant = v
		_make_case()
var kind := "fish"
var always_animate := false     # tests / photo shots: animate even when no player or camera sees it

var cfg: Dictionary = {}
var inner := AABB()             # creature volume (local)
var species: Array = []
var plot_id := -1
var uid := ""
var building: Node3D = null     # the owning FarmBuilding (null for build-mode ghosts / previews)
var creatures: Array = []       # [{id, mm: MultiMeshInstance3D, wings: [{mmi, xf, side}], n, paths: [...] , fly, len}]
var plaques: Node3D = null
var bubbles: Array = []
var _notifier: VisibleOnScreenNotifier3D = null
var _active := false
var _check_t := 0.0
var _t := 0.0
var _case_built := false

static var _mesh_cache: Dictionary = {}
static var _mats: Dictionary = {}

# ================================================================== case (built from the setter: exists for AABB queries)
func _make_case() -> void:
	if _case_built or not VARIANTS.has(variant): return
	_case_built = true
	cfg = VARIANTS[variant]
	kind = String(cfg.kind)
	var case_size: Vector3 = cfg.case
	var base := float(cfg.stand)
	if _art_case():
		if variant == "bug_house":
			_glasshouse_walls(case_size)      # the art is visual only: keep the code collision (doorways open)
		return
	match variant:
		"aquarium_tabletop", "aquarium_large":
			_cabinet(Vector3(case_size.x + 0.08, base, case_size.z + 0.08))
			_tank(base, case_size, 0.035)
		"aquarium_grand":
			_plinth(Vector3(case_size.x + 0.2, base, case_size.z + 0.25))
			_tank(base, case_size, 0.08)
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					_box(Vector3(0.12, case_size.y + 0.12, 0.12), Vector3(sx * case_size.x * 0.5, base + case_size.y * 0.5 + 0.06, sz * case_size.z * 0.5), _mat("timber"))
			_box(Vector3(case_size.x + 0.3, 0.12, case_size.z + 0.3), Vector3(0, base + case_size.y + 0.12, 0), _mat("timber"))
		"terrarium_small":
			_cabinet(Vector3(case_size.x + 0.08, base, case_size.z + 0.08))
			_terrarium(base, case_size)
		"bug_house":
			_glasshouse(case_size)
	var w := case_size.x * 0.5 - (0.08 if variant != "bug_house" else 0.35)
	var d := case_size.z * 0.5 - (0.06 if variant != "bug_house" else 0.35)
	var y0 := base + (0.1 if kind == "fish" else 0.06)
	var y1 := base + case_size.y - (0.12 if kind == "fish" else 0.08)
	if variant == "bug_house":
		y0 = 0.55
		y1 = 2.3
	inner = AABB(Vector3(-w, y0, -d), Vector3(w * 2.0, maxf(0.1, y1 - y0), d * 2.0))

## Props&Housing art (assets/custom/housing/showcase/<variant>.glb) replaces the code-built case when it exists:
## its Empty "Inner" gives the creature volume, "AirStone" the bubble source. Water/plants are expected in the GLB.
func _art_case() -> bool:
	var path := "res://assets/custom/housing/showcase/%s.glb" % variant
	if not ResourceLoader.exists(path): return false
	var n: Node3D = HouseKit.piece(path)
	if n == null: return false
	n.name = "Case"
	add_child(n)
	# Props' GLB: child meshes "Glass" / "Water" get the showcase's own transparent glass and water shader
	for g in HouseKit.geoms(n):
		var nm := String((g as Node).name)
		if nm.begins_with("Glass") or nm.begins_with("Water"):
			(g as GeometryInstance3D).material_override = _mat("glass" if nm.begins_with("Glass") else "water")
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# bug house: the planter flowers are Lookdev flower cards (AD r88), a separate GLB that keeps Lookdev's own materials
	var flora_path := "res://assets/custom/housing/showcase/%s_flora.glb" % variant
	if ResourceLoader.exists(flora_path):
		var fl: Node3D = (load(flora_path) as PackedScene).instantiate()
		fl.name = "Flora"
		add_child(fl)
		Lookdev.apply(fl, "default")
		for g in HouseKit.geoms(fl):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := n.find_child("Inner", true, false) as Node3D
	if box:
		var xf := box.transform
		var p := box.get_parent()
		while p and p != n:
			if p is Node3D: xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var e := xf.basis.get_scale()
		inner = AABB(xf.origin - e, e * 2.0)
	else:
		var cs: Vector3 = cfg.case
		var b := float(cfg.stand)
		inner = AABB(Vector3(-cs.x * 0.42, b + 0.1, -cs.z * 0.38), Vector3(cs.x * 0.84, cs.y * 0.7, cs.z * 0.76))
	var st := n.find_child("AirStone", true, false) as Node3D
	if st:
		var marker := Node3D.new()
		marker.name = "AirStone"
		marker.position = st.global_transform.origin if st.is_inside_tree() else st.position
		add_child(marker)
	return true

static func _mat(key: String) -> Material:
	if _mats.has(key): return _mats[key]
	var m: Material
	match key:
		"glass":
			var g := StandardMaterial3D.new()
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.albedo_color = Color(0.82, 0.93, 0.98, 0.14)
			g.roughness = 0.05
			g.metallic_specular = 0.9
			g.cull_mode = BaseMaterial3D.CULL_DISABLED
			g.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			m = g
		"water":
			var sm := ShaderMaterial.new()
			sm.shader = load("res://src/housing/showcase/showcase_water.gdshader")
			m = sm
		"plant":
			var pm := ShaderMaterial.new()
			pm.shader = load("res://src/housing/showcase/showcase_plant.gdshader")
			m = pm
		_:
			var s := StandardMaterial3D.new()
			s.albedo_color = {"timber": Color("8a5a36"), "wood": Color("b07a4a"), "brass": Color("c9a24a"), "stone": Color("b8ab98"),
				"sand": Color("e3cf9f"), "pebble": Color("9a9184"), "soil": Color("6b4a30"), "moss": Color("7fa35a"),
				"plaque": Color("b8903c"), "petal_a": Color("f2a7b8"), "petal_b": Color("f7d36b"), "petal_c": Color("b9a6e8"),
				"leaf": Color("5f9a48"), "path": Color("cdbb98"), "frame": Color("f3ead8")}.get(key, Color.WHITE)
			s.roughness = 0.35 if key == "brass" or key == "plaque" else 0.8
			s.metallic = 0.6 if key == "brass" or key == "plaque" else 0.0
			m = s
	_mats[key] = m
	return m

func _box(size: Vector3, pos: Vector3, m: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi

func _sphere(r: float, pos: Vector3, m: Material, squash := 1.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0 * squash
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	return mi

func _cabinet(size: Vector3) -> void:
	_box(Vector3(size.x, size.y - 0.06, size.z - 0.04), Vector3(0, (size.y - 0.06) * 0.5, 0), _mat("wood"))
	_box(Vector3(size.x + 0.04, 0.06, size.z + 0.02), Vector3(0, size.y - 0.03, 0), _mat("timber"))
	_box(Vector3(size.x * 0.84, (size.y - 0.06) * 0.6, 0.02), Vector3(0, size.y * 0.45, size.z * 0.5 - 0.01), _mat("timber"))
	_sphere(0.022, Vector3(0, size.y * 0.5, size.z * 0.5 + 0.01), _mat("brass"))

func _plinth(size: Vector3) -> void:
	_box(size, Vector3(0, size.y * 0.5, 0), _mat("stone"))
	_box(Vector3(size.x + 0.06, 0.07, size.z + 0.06), Vector3(0, size.y - 0.035, 0), _mat("timber"))

## Glass case with water, sand, pebbles, plants and an air stone.
func _tank(base: float, s: Vector3, rim: float) -> void:
	var glass := _box(s, Vector3(0, base + s.y * 0.5, 0), _mat("glass"))
	glass.name = "Glass"
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water := _box(Vector3(s.x - 0.02, s.y * 0.88, s.z - 0.02), Vector3(0, base + s.y * 0.44 + 0.01, 0), _mat("water"))
	water.name = "Water"
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# brass / oak rims top and bottom
	for y in [base + rim * 0.5, base + s.y - rim * 0.5]:
		_box(Vector3(s.x + 0.02, rim, s.z + 0.02), Vector3(0, y, 0), _mat("brass" if s.x < 1.0 else "timber"))
	# sand bed + pebbles
	_box(Vector3(s.x - 0.03, 0.05 + s.y * 0.03, s.z - 0.03), Vector3(0, base + rim + 0.02, 0), _mat("sand"))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(variant)
	for i in int(4 + s.x * 5.0):
		_sphere(rng.randf_range(0.015, 0.03) * (1.0 + s.x * 0.4), Vector3(rng.randf_range(-0.45, 0.45) * s.x, base + rim + 0.05, rng.randf_range(-0.35, 0.35) * s.z), _mat("pebble"), 0.6)
	# swaying plants (ribbons)
	var plants := Node3D.new()
	plants.name = "Plants"
	add_child(plants)
	for i in int(3 + s.x * 3.0):
		var h := rng.randf_range(0.35, 0.75) * s.y
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.05 + s.x * 0.015, h)
		qm.subdivide_depth = 4
		mi.mesh = qm
		mi.material_override = _mat("plant")
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var side := -1.0 if i % 2 == 0 else 1.0
		mi.position = Vector3(side * rng.randf_range(0.25, 0.46) * s.x, base + rim + 0.05 + h * 0.5, rng.randf_range(-0.4, 0.2) * s.z)
		mi.rotation.y = rng.randf_range(-0.8, 0.8)
		plants.add_child(mi)
	# air stone
	var stone := _sphere(0.02 + s.x * 0.01, Vector3(s.x * 0.33, base + rim + 0.06, -s.z * 0.2), _mat("pebble"), 0.7)
	stone.name = "AirStone"

func _terrarium(base: float, s: Vector3) -> void:
	var glass := _box(s, Vector3(0, base + s.y * 0.5, 0), _mat("glass"))
	glass.name = "Glass"
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for y in [base + 0.015, base + s.y - 0.015]:
		_box(Vector3(s.x + 0.02, 0.03, s.z + 0.02), Vector3(0, y, 0), _mat("brass"))
	_box(Vector3(s.x - 0.02, 0.06, s.z - 0.02), Vector3(0, base + 0.04, 0), _mat("soil"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 6:
		_sphere(rng.randf_range(0.04, 0.07), Vector3(rng.randf_range(-0.2, 0.2), base + 0.07, rng.randf_range(-0.14, 0.14)), _mat("moss"), 0.45)
	var branch := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.012
	cm.bottom_radius = 0.02
	cm.height = s.x * 0.85
	branch.mesh = cm
	branch.material_override = _mat("timber")
	branch.position = Vector3(0, base + s.y * 0.35, -0.04)
	branch.rotation = Vector3(0, 0.3, PI * 0.5 - 0.35)
	add_child(branch)
	for i in 4:
		_sphere(0.022, Vector3(rng.randf_range(-0.2, 0.2), base + 0.1, rng.randf_range(-0.12, 0.12)), _mat(["petal_a", "petal_b", "petal_c", "petal_a"][i]), 0.8)

## Walk-through glasshouse: oak frame, glass walls with doorways front and back, planters of flowers on both sides.
func _glasshouse(s: Vector3) -> void:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var door := 0.65
	_box(Vector3(1.3, 0.03, s.z + 0.6), Vector3(0, 0.015, 0), _mat("path"))
	for x in [-hx, -hx * 0.33, hx * 0.33, hx]:
		for z in [-hz, hz]:
			_box(Vector3(0.1, s.y, 0.1), Vector3(x, s.y * 0.5, z), _mat("timber"))
	for z in [-hz, 0.0, hz]:
		for x in [-hx, hx]:
			_box(Vector3(0.1, s.y, 0.1), Vector3(x, s.y * 0.5, z), _mat("timber"))
	# eaves + ridge
	for x in [-hx, hx]:
		_box(Vector3(0.12, 0.12, s.z + 0.1), Vector3(x, s.y, 0), _mat("timber"))
	for z in [-hz, hz]:
		_box(Vector3(s.x + 0.1, 0.12, 0.12), Vector3(0, s.y, z), _mat("timber"))
	_box(Vector3(0.12, 0.12, s.z + 0.1), Vector3(0, s.y + 0.75, 0), _mat("timber"))
	var glass := _mat("glass")
	# side walls (full) and end walls (doorway in the middle)
	for x in [-hx, hx]:
		var g := _box(Vector3(0.03, s.y - 0.1, s.z), Vector3(x, s.y * 0.5, 0), glass)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z in [-hz, hz]:
		for sx in [-1, 1]:
			var wpart := hx - door
			var g2 := _box(Vector3(wpart, s.y - 0.1, 0.03), Vector3(sx * (door + wpart * 0.5), s.y * 0.5, z), glass)
			g2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_box(Vector3(door * 2.0, 0.5, 0.03), Vector3(0, s.y - 0.3, z), glass)
		for sx in [-1, 1]:
			_box(Vector3(0.1, s.y, 0.1), Vector3(sx * door, s.y * 0.5, z), _mat("timber"))
	# roof panes (pitched)
	for sx in [-1, 1]:
		var r := _box(Vector3(hx * 1.08, 0.03, s.z + 0.1), Vector3(sx * hx * 0.5, s.y + 0.37, 0), glass)
		r.rotation.z = -sx * atan2(0.75, hx)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# planters with flowers
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for sx in [-1, 1]:
		_box(Vector3(0.9, 0.5, s.z - 0.4), Vector3(sx * (hx - 0.6), 0.25, 0), _mat("wood"))
		_box(Vector3(0.82, 0.04, s.z - 0.48), Vector3(sx * (hx - 0.6), 0.5, 0), _mat("soil"))
		for i in 14:
			var p := Vector3(sx * (hx - 0.6) + rng.randf_range(-0.32, 0.32), 0.52, rng.randf_range(-hz + 0.35, hz - 0.35))
			var stem := _box(Vector3(0.025, 0.28, 0.025), p + Vector3(0, 0.14, 0), _mat("leaf"))
			stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_sphere(rng.randf_range(0.06, 0.1), p + Vector3(0, 0.3, 0), _mat(["petal_a", "petal_b", "petal_c"][i % 3]), 0.7)
			_sphere(0.09, p + Vector3(rng.randf_range(-0.1, 0.1), 0.08, 0), _mat("leaf"), 0.6)
	_glasshouse_walls(s)

## Collision for the bug house: the four walls (doorways open) and the two planters. FarmBuilding adds none for this entry
## ("collide": false), so both the code-built and the Props GLB case use this.
func _glasshouse_walls(s: Vector3) -> void:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var door := 0.65
	var body := StaticBody3D.new()
	body.name = "Walls"
	add_child(body)
	var shapes := [[Vector3(0.12, s.y, s.z), Vector3(-hx, s.y * 0.5, 0)], [Vector3(0.12, s.y, s.z), Vector3(hx, s.y * 0.5, 0)]]
	for z in [-hz, hz]:
		for sx in [-1, 1]:
			shapes.append([Vector3(hx - door, s.y, 0.12), Vector3(sx * (door + (hx - door) * 0.5), s.y * 0.5, z)])
	for sx in [-1, 1]:
		shapes.append([Vector3(0.9, 0.5, s.z - 0.4), Vector3(sx * (hx - 0.6), 0.25, 0)])
	for sh in shapes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sh[0]
		cs.shape = bs
		cs.position = sh[1]
		body.add_child(cs)

# ================================================================== live display (only on a real placed building)
func _ready() -> void:
	if not _case_built: return
	var p := get_parent()
	while p and not (p.get("uid") != null and p.get("plot_id") != null and p.has_method("local_aabb")):   # the FarmBuilding
		p = p.get_parent()
	building = p as Node3D
	if building == null: return   # build-mode ghost / icon preview: no creatures, not interactable
	plot_id = int(building.get("plot_id"))
	uid = String(building.get("uid"))
	var hm := _housing()
	species = hm.showcase_species(plot_id, uid) if hm else []
	add_to_group("interactable")
	add_to_group("housing_showcase")
	_notifier = VisibleOnScreenNotifier3D.new()
	_notifier.aabb = inner.grow(0.2)
	add_child(_notifier)
	_build_creatures()
	_build_plaques()
	_build_bubbles()
	_set_active(always_animate)
	_update_creatures(0.0)
	_update_creatures(0.0)   # one pose so they never pop in at the origin

func _housing() -> Node:
	var t := get_tree()
	return t.root.get_node_or_null("Main/WorldRoot/Housing") if t else null

func _build_creatures() -> void:
	var n_species := species.size()
	if n_species == 0: return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(uid + variant)
	for si in n_species:
		var id := String(species[si])
		var md: Dictionary = creature_mesh(kind, id)
		if md.is_empty(): continue
		var fly := kind == "fish" or not (id in CRAWLERS)
		# how many of each: small schools in the bigger tanks
		var copies := 1
		if kind == "fish" and variant != "aquarium_tabletop" and id in ["minnow", "perch"]: copies = 3
		elif kind == "bug" and variant == "bug_house" and id in ["butterfly", "firefly", "ladybug"]: copies = 3
		var target_len := float(cfg.get("fish_len", cfg.get("bug_len", 0.1)))
		if kind == "fish":
			var tier := int(_script("res://src/fishing/fishing_species.gd", "get_fish").get_fish(id).get("tier", 1)) if _script("res://src/fishing/fishing_species.gd", "get_fish") else 1
			target_len *= 0.8 + 0.12 * tier
		var sc := target_len / maxf(float(md["len"]), 0.01)
		var c := {"id": id, "n": copies, "fly": fly, "scale": sc, "wings": [], "paths": [], "xf": []}
		c.xf.resize(copies)
		c.mm = _multimesh(md.body, copies, "Creature_" + id)
		for w in md.wings:
			c.wings.append({"mmi": _multimesh(w.mesh, copies, "Wing_" + id), "xf": w.xf, "side": w.side})
		for k in copies:
			c.paths.append(_new_path(rng, fly, si, n_species))
		creatures.append(c)

func _multimesh(mesh: Mesh, count: int, nm: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = LOD_END
	mmi.visibility_range_end_margin = 4.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mmi)
	return mmi

## A simple looping path inside the volume. Fish: wide ellipses / figure-eights at their own depth band.
## Fliers: lissajous loops; crawlers: slow wanders over the floor / planters with pauses.
func _new_path(rng: RandomNumberGenerator, fly: bool, si: int, n: int) -> Dictionary:
	var a := inner
	var band := (float(si) + 0.5) / float(maxi(n, 1))
	var p := {"phase": rng.randf() * TAU, "w": rng.randf_range(0.35, 0.6), "eight": rng.randf() < 0.4,
		"rx": a.size.x * rng.randf_range(0.3, 0.46), "rz": a.size.z * rng.randf_range(0.25, 0.42),
		"cx": a.get_center().x + rng.randf_range(-0.08, 0.08) * a.size.x, "cz": a.get_center().z,
		"y": a.position.y + a.size.y * clampf(band + rng.randf_range(-0.12, 0.12), 0.12, 0.88), "bob": rng.randf_range(0.03, 0.08) * a.size.y}
	if not fly:
		p.w = rng.randf_range(0.12, 0.22)
		p.y = a.position.y + (0.0 if variant == "bug_house" else 0.0)
		if variant == "bug_house":
			p.cx = (-1.0 if rng.randf() < 0.5 else 1.0) * (a.size.x * 0.5 - 0.3)
			p.rx = 0.25
			p.rz = a.size.z * 0.38
			p.y = 0.53
	elif kind == "bug":
		p.w = rng.randf_range(0.4, 0.8)
	return p

func _pose(p: Dictionary, t: float, fly: bool) -> Array:
	var ph: float = t * float(p.w) + float(p.phase)
	var x: float = float(p.cx) + sin(ph) * float(p.rx)
	var z: float = float(p.cz) + (sin(ph * 2.0) * 0.5 if bool(p.eight) else cos(ph)) * float(p.rz)
	var y: float = float(p.y) + sin(ph * 2.3) * float(p.bob) if fly else float(p.y)
	if fly and kind == "bug": y += sin(ph * 5.1) * 0.04
	var ph2 := ph + 0.02
	var nx: float = float(p.cx) + sin(ph2) * float(p.rx)
	var nz: float = float(p.cz) + (sin(ph2 * 2.0) * 0.5 if bool(p.eight) else cos(ph2)) * float(p.rz)
	var dir := Vector3(nx - x, 0, nz - z)
	var pos := Vector3(clampf(x, inner.position.x, inner.end.x), clampf(y, inner.position.y, inner.end.y), clampf(z, inner.position.z, inner.end.z))
	return [pos, dir]

func _update_creatures(delta: float) -> void:
	_t += delta
	for c in creatures:
		var sc: float = c.scale
		for k in int(c.n):
			var p: Dictionary = c.paths[k]
			var t := _t
			if not c.fly:   # crawlers stop and start
				t = _t - 0.6 * sin(_t * 0.7 + float(p.phase))
			var pd := _pose(p, t, bool(c.fly))
			var dir: Vector3 = pd[1]
			var basis := Basis.IDENTITY
			if dir.length() > 0.0001:
				basis = Basis.looking_at(dir.normalized(), Vector3.UP)
			if kind == "fish":
				basis = basis * Basis(Vector3.UP, sin(_t * 6.0 + float(p.phase)) * 0.12)   # tail-wag wiggle
			var xf := Transform3D(basis.scaled(Vector3.ONE * sc), pd[0])
			(c.mm as MultiMeshInstance3D).multimesh.set_instance_transform(k, xf)
			c.xf[k] = xf
			for w in c.wings:
				var amp := 0.9 if String(c.id) in ["butterfly", "moth", "starwing"] else 0.45
				var rate := 7.0 if String(c.id) in ["butterfly", "starwing"] else 18.0
				var ang: float = (sin(_t * TAU * rate * 0.25 + float(p.phase)) * 0.5 + 0.5) * amp * (1.0 if w.side < 0 else -1.0)
				if not c.fly: ang = 0.0
				var wxf: Transform3D = w.xf
				var wx: Transform3D = xf * wxf * Transform3D(Basis(Vector3(0, 0, 1), ang), Vector3.ZERO)
				(w.mmi as MultiMeshInstance3D).multimesh.set_instance_transform(k, wx)

## Last pose of creature k of species slot ci (CPU copy: the headless renderer keeps no MultiMesh data).
func creature_transform(ci: int, k: int) -> Transform3D:
	if ci < 0 or ci >= creatures.size(): return Transform3D()
	var v = creatures[ci].xf[k] if k < creatures[ci].xf.size() else null
	return v if v is Transform3D else Transform3D()

func _build_plaques() -> void:
	if species.is_empty(): return
	plaques = Node3D.new()
	plaques.name = "Plaques"
	add_child(plaques)
	var case_size: Vector3 = cfg.case
	var n := species.size()
	var width := case_size.x * (0.92 if variant != "bug_house" else 0.6)
	var cols := n if variant != "bug_house" else mini(n, 4)
	var rows := int(ceil(float(n) / float(cols)))
	var cell := width / float(cols)
	for i in n:
		var id := String(species[i])
		var col := i % cols
		var row := i / cols
		var holder := Node3D.new()
		var x := -width * 0.5 + cell * (col + 0.5)
		if variant == "bug_house":
			# a little board beside the front doorway
			holder.position = Vector3(-1.25 + x * 0.6, 1.35 - row * 0.16, case_size.z * 0.5 + 0.06)
		else:
			holder.position = Vector3(x, float(cfg.stand) - 0.09 - row * 0.1, case_size.z * 0.5 + 0.05)
		plaques.add_child(holder)
		var plate := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(minf(cell * 0.9, 0.34), 0.07, 0.012)
		plate.mesh = bm
		plate.material_override = _mat("plaque")
		holder.add_child(plate)
		var l := Label3D.new()
		l.text = ItemDB.display_name(id)
		l.font_size = 28
		l.pixel_size = 0.0016 if cell > 0.2 else 0.0012
		l.outline_size = 0
		l.modulate = Color("3a2614")
		l.position = Vector3(0, 0, 0.008)
		l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		l.no_depth_test = false
		l.width = 300
		holder.add_child(l)
	plaques.visible = false

func _build_bubbles() -> void:
	if kind != "fish": return
	var stone := find_child("AirStone", false, false) as Node3D
	if stone == null: return
	var p := CPUParticles3D.new()
	p.name = "Bubbles"
	var sm := SphereMesh.new()
	sm.radius = 0.008 + inner.size.x * 0.002
	sm.height = sm.radius * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(0.92, 0.98, 1.0, 0.55)
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = bm
	p.amount = int(8 + inner.size.x * 6.0)
	p.lifetime = maxf(0.6, inner.size.y / 0.5)   # pop at the surface, never above the tank
	p.direction = Vector3.UP
	p.spread = 6.0
	p.gravity = Vector3(0, 0.05, 0)
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.02
	p.position = stone.position
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	bubbles.append(p)

func _set_active(on: bool) -> void:
	_active = on
	for b in bubbles: (b as CPUParticles3D).emitting = on

func is_active() -> bool:
	return _active

func _process(delta: float) -> void:
	if building == null: return
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.3
		var me := _local_player()
		var dist := global_position.distance_to(me.global_position) if me else INF
		var seen := _notifier != null and _notifier.is_on_screen()
		var on := always_animate or (dist < float(cfg.get("near", 12.0)) and seen)
		if on != _active: _set_active(on)
		if plaques:
			var focused: bool = me != null and me.get("_focus") == self
			plaques.visible = (dist < PLAQUE_DIST * (2.0 if variant in ["aquarium_grand", "bug_house"] else 1.0)) or focused
	if _active and not creatures.is_empty():
		_update_creatures(delta)

func _local_player() -> Node3D:
	var p := Net.local_player()
	if p == null and is_inside_tree(): p = get_tree().get_first_node_in_group("local_player") as Node3D
	return p

# ================================================================== interactable
func _entry() -> Dictionary:
	return BuildCatalogue.get_entry(variant)

func _who(player) -> String:
	var f: Node = building.get("farm") if building else null
	return String(f.name_of(player)) if f and f.has_method("name_of") else ""

func get_interact_text(player) -> String:
	if building == null: return ""
	var hm := _housing()
	var nm := String(_entry().get("name", variant))
	if hm and hm.can_edit_showcase(plot_id, uid, _who(player)):
		return ("Fill the %s" if species.is_empty() else "Arrange the %s") % nm
	return "Look at the %s" % nm

func get_interact_position() -> Vector3:
	var case_size: Vector3 = cfg.get("case", Vector3.ONE)
	if variant == "bug_house": return global_position
	return global_transform * Vector3(0, 0, case_size.z * 0.5 + 0.3)

func interact_radius() -> float:
	var case_size: Vector3 = cfg.get("case", Vector3.ONE)
	return maxf(2.2, case_size.x * 0.5 + 1.4)

func interact(player) -> void:
	if building == null: return
	var hm := _housing()
	Events.open_panel.emit("showcase", {"plot_id": plot_id, "uid": uid, "variant": variant, "kind": kind,
		"slots": int(_entry().get("slots", 1)), "name": String(_entry().get("name", variant)),
		"can_edit": hm != null and hm.can_edit_showcase(plot_id, uid, _who(player))})

# ================================================================== creature meshes (merged, cached per species)
## {body: ArrayMesh, wings: [{mesh, xf: Transform3D (wing pivot in model space), side: -1 | 1}], len: float}
## Fish are measured along Z (head to -Z), bugs along their longest horizontal axis.
## Other teams' scripts by path (this display keeps working while their files are mid-edit). null if missing/broken.
static func _script(path: String, method: String):
	if not ResourceLoader.exists(path): return null
	var s = load(path)
	return s if s is GDScript and (s as GDScript).can_instantiate() and s.has_method(method) else null

static func creature_mesh(k: String, id: String) -> Dictionary:
	var key := k + ":" + id
	if _mesh_cache.has(key): return _mesh_cache[key]
	var root: Node3D = null
	if k == "fish":
		var fm = _script("res://src/fishing/fishing_models.gd", "fish")
		root = fm.fish(id) if fm else null
	else:
		var path := "res://assets/custom/bugs/%s.glb" % id
		var it_model := String(ItemDB.get_item(id).get("model", ""))
		if it_model != "" and ResourceLoader.exists(it_model): path = it_model
		if ResourceLoader.exists(path):
			var ps = load(path)
			if ps is PackedScene: root = ps.instantiate()
		var ga = _script("res://src/gameplay/gp_assets.gd", "build_bug")
		if root == null and ga:
			var bc = load("res://src/gameplay/bug_critter.gd") if ResourceLoader.exists("res://src/gameplay/bug_critter.gd") else null
			var sp: Dictionary = bc.get_script_constant_map().get("SPECIES", {}).get(id, {}) if bc else {}
			root = ga.build_bug(sp.get("color", Color("8a6a3a")), sp.get("wing", Color(1, 1, 1, 0.6)))
	if root == null:
		_mesh_cache[key] = {}
		return {}
	var body := ArrayMesh.new()
	var wings := []
	var wing_meshes := {}
	_collect(root, Transform3D.IDENTITY, body, wings, wing_meshes, "", Transform3D.IDENTITY)
	var out := {}
	if body.get_surface_count() > 0:
		var a := body.get_aabb()
		var l := a.size.z if k == "fish" else maxf(a.size.x, a.size.z)
		for w in wings:
			var wt: Transform3D = w.xf
			a = a.merge(wt * (w.mesh as ArrayMesh).get_aabb())
		out = {"body": body, "wings": wings, "len": maxf(l, 0.001) if k == "fish" else maxf(maxf(a.size.x, a.size.z), 0.001)}
	root.free()
	_mesh_cache[key] = out
	return out

static func _collect(n: Node, xf: Transform3D, body: ArrayMesh, wings: Array, wing_meshes: Dictionary, wing: String, wing_xf: Transform3D) -> void:
	var t := xf
	if n is Node3D: t = xf * (n as Node3D).transform
	var w := wing
	var wxf := wing_xf
	if w == "" and (String(n.name).begins_with("WingL") or String(n.name).begins_with("WingR")):
		w = String(n.name).substr(0, 5)
		wxf = t
		var wm := ArrayMesh.new()
		wing_meshes[w] = wm
		wings.append({"mesh": wm, "xf": t, "side": -1 if w == "WingL" else 1})
	if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).visible:
		var mi := n as MeshInstance3D
		var local := t if w == "" else wxf.affine_inverse() * t
		_append(mi, local, body if w == "" else wing_meshes[w])
	for c in n.get_children():
		_collect(c, t, body, wings, wing_meshes, w, wxf)

static func _append(mi: MeshInstance3D, xf: Transform3D, dst: ArrayMesh) -> void:
	var mesh := mi.mesh
	for s in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in verts.size(): verts[i] = xf * verts[i]
		arrays[Mesh.ARRAY_VERTEX] = verts
		var nb := xf.basis.inverse().transposed()
		if arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
			var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in ns.size(): ns[i] = (nb * ns[i]).normalized()
			arrays[Mesh.ARRAY_NORMAL] = ns
		arrays[Mesh.ARRAY_TANGENT] = null
		arrays[Mesh.ARRAY_BONES] = null
		arrays[Mesh.ARRAY_WEIGHTS] = null
		dst.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var m := mi.get_active_material(s)
		if m: dst.surface_set_material(dst.get_surface_count() - 1, m)
