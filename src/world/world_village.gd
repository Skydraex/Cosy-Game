class_name WorldVillage
extends RefCounted
## The village hub: Lookdev's storybook buildings around the cobbled plaza (fallback: KayKit), the Great
## Hearth at the centre, well, benches, lamp posts, tavern patio, herb garden, carpenter's yard, picnic lawn,
## playground swing, village gate, fishing hut + pier, waystones, the hollow oak and the starfall ruin.
## Produces `buildings` and `markers` for WorldBuilder.

const ENV := "res://assets/custom/environment/buildings/"
const KK := "res://assets/kaykit/medieval/buildings/"
const PROPS := "res://assets/kaykit/medieval/decoration/props/"

## Ring buildings: [angle_deg (atan2 z,x), radius, lookdev model, role, kaykit fallback]
## v3: the ring sits ~4 m closer to the plaza than v2 (fronts ~9 m from the cobbles) for an intimate square.
const RING := [
	[30.0, 30.0, "tailor", "home_1", "building_home_A_blue"],
	[54.0, 31.5, "florist", "home_2", "building_home_B_green"],
	[79.0, 32.5, "carpenter", "home_3", "building_lumbermill_yellow"],
	[113.0, 30.0, "bakery", "bakery", "building_home_B_yellow"],
	[140.0, 33.0, "tavern", "tavern", "building_tavern_yellow"],
	[196.0, 31.0, "blacksmith", "smithy", "building_blacksmith_red"],
	[246.0, 34.5, "general_store", "market", "building_market_yellow"],
	[272.0, 29.5, "cottage_rose", "home_5", "building_home_A_red"],
	[296.0, 30.0, "cottage_thatch", "home_6", "building_home_B_blue"],
	[328.0, 35.0, "library", "library", "building_church_blue"],
]
## Radius of the cobbled plaza (terrain shader, foliage keep-out and footstep surface all read this).
const PLAZA_R := 12.0      # v0.2 (ENV_BRIEF): was 17; target 12-13 once the stations move into the shops
## v0.2 (owner P15): the big fountain is the heart of the plaza; the Great Hearth stands beside it (south-west).
const FOUNTAIN_SCALE := 1.45
const HEARTH_POS := Vector3(-10.2, 0, 9.0)
const WINDMILL_POS := Vector3(38.8, 0, -9.7)
const WELL_POS := Vector3(-7.0, 0, 17.0)
const HOLLOW_OAK := Vector3(-56, 0, -128)
const STARFALL := Vector3(108, 0, 98)
const WAYSTONES := {"waystone_forest": Vector3(-56, 0, -70), "waystone_quarry": Vector3(88, -0, -66),
	"waystone_meadow": Vector3(84, 0, 66), "waystone_lake": Vector3(-104, 0, 74)}
const FOREST_CABIN := Vector3(-48, 0, -80)

var sc: WorldScenery
var gen: TerrainGen
var root: Node3D
var buildings: Array = []
var markers := {}           # name -> Vector3 (y filled by WorldBuilder via height unless already set: use Vector4 w=1 to keep y)
var yaws := {}              # name -> yaw (radians, facing direction) for seats etc.
var hearth_mat: StandardMaterial3D
var hearth_light: OmniLight3D
var waystone_mats := {}     # name -> StandardMaterial3D (ember socket)
var night_mats: Array[StandardMaterial3D] = []
var windmill_blades: Node3D
var _rng := RandomNumberGenerator.new()

func build(scenery: WorldScenery, parent: Node3D) -> void:
	sc = scenery
	gen = scenery.gen
	_rng.seed = Layout.SEED + 404
	root = Node3D.new()
	root.name = "Village"
	parent.add_child(root)
	_plaza_reserve()
	_ring()
	_windmill()
	_hearth()
	_well()
	_benches()
	_lamps()
	_tavern_patio()
	_herb_garden()
	_carpenter_yard()
	_picnic_and_playground()
	_village_gate()
	_fishing_hut()
	_forest_cabin()
	_waystones()
	_hollow_oak()
	_starfall_ruin()
	_chat_spots()
	_plaza_pockets()

# ------------------------------------------------------------------------------------------ helpers
func _mark(n: String, p: Vector3, yaw := 0.0, keep_y := false) -> void:
	markers[n] = Vector3(p.x, p.y if keep_y else gen.height_at(p.x, p.z), p.z)
	yaws[n] = yaw

func _env(model: String) -> String:
	var p := ENV + model + ".glb"
	return p if ResourceLoader.exists(p) else ""

static func _scene_aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var p: Node = m
		while p != n and p is Node3D:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var a: AABB = xf * m.mesh.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out

## Instance a Lookdev model (scale 1, front -Z) or a KayKit fallback (scale 7, front +Z), facing `toward`.
func _building(model: String, fallback: String, pos: Vector3, toward: Vector3, collide := true) -> Node3D:
	var path := _env(model)
	var n: Node3D
	var d := Vector3(toward.x - pos.x, 0, toward.z - pos.z).normalized()
	if path != "":
		n = (load(path) as PackedScene).instantiate()
		n.rotation.y = atan2(-d.x, -d.z)
		Lookdev.apply(n, "building")
	else:
		# ENV_BRIEF: ring buildings must be Lookdev models. Logged so pre-export checks can count fallbacks (Integration).
		print("[village] WARNING ring building '%s' fell back to KayKit '%s'" % [model, fallback])
		var colour := fallback.get_slice("_", fallback.get_slice_count("_") - 1)
		n = (load("%s%s/%s.gltf" % [KK, colour, fallback]) as PackedScene).instantiate()
		n.rotation.y = atan2(d.x, d.z)
		n.scale = Vector3.ONE * 7.0
	n.position = pos
	root.add_child(n)
	if collide:
		var aabb := _scene_aabb(n)
		sc._add_box(n.transform, aabb, 0.86)
	return n

const DECOR := "res://assets/custom/environment/decor/"

## Lookdev decor piece (front -Z) facing `yaw` (radians, rotation.y). Null when the file is missing.
func decor(item: String, pos: Vector3, yaw: float, collide := false, parent: Node3D = null, scale := 1.0) -> Node3D:
	var path := DECOR + item + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * scale
	(parent if parent else root).add_child(n)
	Lookdev.apply(n, "default")
	if collide:
		sc._add_box(n.transform, _scene_aabb(n), 0.9)
	return n

## Yaw that points a -Z-front model at `target` from `pos`.
static func face_yaw(pos: Vector3, target: Vector3) -> float:
	var d := Vector3(target.x - pos.x, 0, target.z - pos.z)
	return atan2(-d.x, -d.z)

func _part(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	(parent if parent else root).add_child(mi)
	return mi

static var _toon_cache := {}
func _toon(c: Color) -> Material:
	var k := c.to_html()
	if not _toon_cache.has(k):
		_toon_cache[k] = Lookdev.toon_material(c)
	return _toon_cache[k]

func _glow_mat(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m

func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, gen.height_at(x, z), z)

# ------------------------------------------------------------------------------------------ ring
func _ring() -> void:
	for b in RING:
		var a := deg_to_rad(b[0])
		var pos := Vector3(cos(a) * b[1], 0, sin(a) * b[1])
		if VillageInteriors.handles(b[2]):   # v13 interiors hook: walk-in building instead of the closed shell
			_interior_site(b, a)
			continue
		var n := _building(b[2], b[4], pos, Vector3.ZERO)
		var aabb := _scene_aabb(n)
		var depth := aabb.size.z * n.scale.z
		var to_c := -pos.normalized()
		var door := pos + to_c * (depth * 0.5 + 1.2)
		var role: String = b[3]
		buildings.append({"role": role, "model": b[2], "pos": pos, "face": atan2(to_c.x, to_c.z), "depth": depth})
		_mark(role + "_door", door, atan2(-to_c.x, -to_c.z))
		_mark(role + "_inside", pos + to_c * (depth * 0.25))
		sc.spawns.occupy(pos.x, 0, pos.z, 7.0)
		_props_beside(pos, to_c, aabb.size.x * n.scale.x * 0.5)
	# role-specific spots (walk-in buildings bring their own, see _interior_site)
	var t: Dictionary = _b("tavern")
	if not t.is_empty() and not t.has("interior"):
		var to_c: Vector3 = -(t.pos as Vector3).normalized()
		var side := Vector3(to_c.z, 0, -to_c.x)
		_mark("tavern_bar", t.pos + to_c * 1.0)
		_mark("tavern_hearth", t.pos - to_c * 1.5 + side * 2.0)
		_mark("tavern_back_door", t.pos - to_c * (float(t.depth) * 0.5 + 1.2))
	var s: Dictionary = _b("smithy")
	if not s.is_empty() and not s.has("interior"):
		var to_c2: Vector3 = -(s.pos as Vector3).normalized()
		var side2 := Vector3(to_c2.z, 0, -to_c2.x)
		_mark("smithy_anvil", s.pos + to_c2 * (float(s.depth) * 0.5 + 2.4))
		_mark("smithy_forge", s.pos + side2 * 5.5 + to_c2 * 1.0)
	var bk: Dictionary = _b("bakery")
	if not bk.is_empty():
		_mark("bakery_counter", bk.pos - (bk.pos as Vector3).normalized() * (float(bk.depth) * 0.5 + 1.6))
	var lib: Dictionary = _b("library")
	if not lib.is_empty():
		var to_c3: Vector3 = -(lib.pos as Vector3).normalized()
		var side3 := Vector3(to_c3.z, 0, -to_c3.x)
		# tower sits on the model's +X; balcony high up
		var tower: Vector3 = lib.pos + side3 * -4.5
		markers["observatory_deck"] = Vector3(tower.x, gen.height_at(tower.x, tower.z) + 8.5, tower.z)
		yaws["observatory_deck"] = 0.0

## v13 interiors hook: a walk-in building (src/interiors) on a ring slot. Keeps the same `buildings` entry and
## `<role>_door` / `<role>_inside` markers as a shell, and adds the building's own indoor markers.
func _interior_site(b: Array, a: float) -> void:
	if buildings.is_empty():
		VillageInteriors.reset()
	var vb: Node3D = VillageInteriors.build_site(b[2], a, root)
	var cr: Array = vb.centre_and_radius()
	var to_c := -Vector3(cos(a), 0, sin(a))
	var depth: float = cr[2]
	var door: Vector3 = vb.door_out_world()
	var role: String = b[3]
	buildings.append({"role": role, "model": b[2], "pos": door - to_c * (depth * 0.5 + 1.2), "face": atan2(to_c.x, to_c.z),
		"depth": depth, "interior": vb})
	_mark(role + "_door", door, atan2(-to_c.x, -to_c.z))
	_mark(role + "_inside", vb.door_in_world(), 0.0, true)
	if role == "tavern":
		_mark("tavern_back_door", door, atan2(-to_c.x, -to_c.z))
	var wm: Dictionary = vb.world_markers()
	for k in wm:
		markers[k] = wm[k][0]
		yaws[k] = wm[k][1]
	var c: Vector3 = cr[0]
	sc.spawns.occupy(c.x, 0, c.z, float(cr[1]) + 1.0)

func _b(role: String) -> Dictionary:
	for b in buildings:
		if b.role == role:
			return b
	return {}

func _props_beside(pos: Vector3, to_c: Vector3, half_w: float) -> void:
	var side := Vector3(to_c.z, 0, -to_c.x)
	var choices := ["barrel", "crate", "sack", "crate_produce", "basket_apples", "bucket", "barrel_water", "crate_stack", "sack_pile", "flower_pot", "flower_pot_yellow"]
	for s: float in [-1.0, 1.0]:
		if _rng.randf() < 0.3:
			continue
		var anchor := pos + side * s * (half_w + 1.4) + to_c * _rng.randf_range(0.5, 2.5)
		for k in _rng.randi_range(1, 3):
			var p := anchor + Vector3(_rng.randf_range(-0.9, 0.9), 0, _rng.randf_range(-0.9, 0.9))
			p.y = gen.height_at(p.x, p.z)
			var m: String = choices[_rng.randi() % choices.size()]
			if decor(m, p, _rng.randf() * TAU, true) == null:
				var n := sc._place(PROPS + "barrel.gltf", p, _rng.randf() * TAU, 5.0, true, root)
				if n:
					Lookdev.apply(n, "kaykit")

func _windmill() -> void:
	var n := _building("windmill", "building_windmill_yellow", WINDMILL_POS, Vector3(0, 0, 0) + Vector3(10, 0, 10))
	var blades := n.find_child("Blades", true, false) as Node3D
	if blades == null:
		for f in n.find_children("*fan*", "Node3D", true, false):
			blades = f
	windmill_blades = blades
	buildings.append({"role": "windmill", "model": "windmill", "pos": WINDMILL_POS, "face": 0.0, "depth": 6.0})
	_mark("windmill_door", WINDMILL_POS + (Vector3(10, 0, 10) - WINDMILL_POS).normalized() * 4.2)
	sc.spawns.occupy(WINDMILL_POS.x, 0, WINDMILL_POS.z, 6.0)

# ------------------------------------------------------------------------------------------ plaza
## The Great Hearth: a ring of mossy stones around an ember bowl at the heart of the plaza.
var hearth_flame: Node3D
var fountain_water: Node3D     # hide = the dry fountain state (restoration `plaza_fountain`)

func _hearth() -> void:
	var c := HEARTH_POS
	var to_centre := Vector3(1, 0, -0.1).normalized()      # the standing side: east of the fire, facing it
	var hs := decor("hearth_shrine", c, 0.0, false)     # Lookdev rebuilt it at landmark size (4.5 m wide, 3.4 m tall)
	if hs:
		hearth_flame = hs.find_child("Flame", true, false) as Node3D
		_hearth_fx()
		sc._add_cylinder(c, 2.3, 1.2)
		sc.spawns.occupy(c.x, 0, c.z, 4.5)
		_take(c, 3.8)
		_mark("hearth_shrine", c + to_centre * 4.4, face_yaw(c + to_centre * 4.4, c))
		_mark("great_hearth", c + to_centre * 4.4, face_yaw(c + to_centre * 4.4, c))
		_mark("plaza_centre", Vector3(0, 0, 6.6))
		_mark("lantern_gathering", Vector3(0, 0, 6.6))
		var ledger := c + Vector3(2.6, 0, 3.6)
		_mark("hearth_ledger", ledger, face_yaw(ledger, ledger + (ledger - c)))
		_take(ledger, 1.4)
		return
	var stone := sc._stone_mat(0.55)
	for i in 12:
		var a := TAU * i / 12.0
		var mi := _part(WorldMeshes.boulder(i % 4), stone, Vector3(cos(a) * 1.55, -0.05, sin(a) * 1.55))
		mi.scale = Vector3(1.05, 0.75, 0.8)
		mi.rotation.y = -a
	var base := _part(sc._cyl(1.35, 1.5, 0.35, 24), stone, Vector3(0, 0.17, 0))
	base.name = "HearthBase"
	var bowl := _part(sc._cyl(1.0, 0.7, 0.4, 20), _toon(Color(0.33, 0.27, 0.24)), Vector3(0, 0.5, 0))
	bowl.name = "HearthBowl"
	hearth_mat = _glow_mat(Color(1.0, 0.45, 0.15), 1.2)
	for i in 9:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.0, 0.6)
		var coal := SphereMesh.new()
		coal.radius = _rng.randf_range(0.12, 0.2)
		coal.height = coal.radius * 1.4
		coal.radial_segments = 8
		coal.rings = 4
		_part(coal, hearth_mat, Vector3(cos(a) * r, 0.72, sin(a) * r))
	_hearth_fx()
	sc._add_cylinder(c, 1.9, 0.9)
	sc.spawns.occupy(0, 0, 0, 3.0)
	_mark("hearth_shrine", Vector3(0, 0, 2.8), PI)
	_mark("great_hearth", Vector3(0, 0, 2.8), PI)
	_mark("plaza_centre", Vector3(0, 0, 4.5))
	_mark("lantern_gathering", Vector3(0, 0, 4.5))

func _hearth_fx() -> void:
	hearth_light = OmniLight3D.new()
	hearth_light.light_color = Color(1.0, 0.55, 0.25)
	hearth_light.omni_range = 7.0
	hearth_light.light_energy = 0.4
	hearth_light.position = HEARTH_POS + Vector3(0, 1.4, 0)
	root.add_child(hearth_light)
	var sparks := GPUParticles3D.new()
	sparks.amount = 18
	sparks.lifetime = 2.2
	sparks.position = HEARTH_POS + Vector3(0, 0.9, 0)
	sparks.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 6, 6))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.5
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 20.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.0
	pm.gravity = Vector3(0, 0.3, 0)
	pm.color_ramp = WorldFx._ramp_tex([Color(1, 0.7, 0.3, 1), Color(1, 0.4, 0.1, 0)])
	sparks.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.vertex_color_use_as_albedo = true
	qm.albedo_color = Color(3, 2, 1)
	q.material = qm
	sparks.draw_pass_1 = q
	root.add_child(sparks)

## Rekindle progress for the main quest: 0 = embers, 1 = roaring hearth.
func set_hearth_level(level: float) -> void:
	if hearth_mat:
		hearth_mat.emission_energy_multiplier = lerpf(1.2, 5.0, level)
	if hearth_flame:
		hearth_flame.scale = Vector3.ONE * lerpf(0.6, 1.6, level)
	if hearth_light:
		hearth_light.light_energy = lerpf(0.4, 3.0, level)
		hearth_light.omni_range = lerpf(7.0, 16.0, level)

func _well() -> void:
	var n := _building("well", "building_well_yellow", WELL_POS, Vector3(0, 0, 5))
	if _env("well") == "":
		n.scale = Vector3.ONE * 6.5
	sc.spawns.occupy(WELL_POS.x, 0, WELL_POS.z, 2.5)
	_mark("well", WELL_POS + (Vector3(0, 0, 5) - WELL_POS).normalized() * 2.2)

func _benches() -> void:
	var i := 1
	for ang in [45.0, 135.0, 225.0, 315.0]:
		var a := deg_to_rad(ang)
		var p := Vector3(cos(a) * 7.8, 0, sin(a) * 7.8)
		if decor("bench", p, face_yaw(p, Vector3.ZERO), true) == null:
			sc._bench(p, atan2(p.x, p.z) + PI, root)
		var seat := p - p.normalized() * 0.15
		_mark("plaza_bench_%d" % i, seat, atan2(-p.x, -p.z))
		i += 1
	# stone-bordered flower beds with a clipped topiary between the benches (not on the spawn side)
	for ang in [0.0, 180.0]:
		var a := deg_to_rad(ang)
		var bp := Vector3(cos(a) * 10.2, 0, sin(a) * 10.2)
		if decor("raised_bed" if ang < 90.0 else "raised_bed_warm", bp, face_yaw(bp, Vector3.ZERO) + PI * 0.5, true) == null:
			_flower_bed(bp, a)
		else:
			sc.spawns.occupy(bp.x, 0, bp.z, 2.0)
	_plaza_fill()
	# topiary balls flanking every ring building's door
	for b in buildings:
		if not String(b.role).begins_with("home") and not b.role in ["bakery", "tavern", "smithy", "market", "library"]:
			continue
		var pos: Vector3 = b.pos
		var to_c := -pos.normalized()
		var side := Vector3(to_c.z, 0, -to_c.x)
		var door: Vector3 = pos + to_c * (float(b.depth) * 0.5 + 0.9)
		for s2: float in [-1.0, 1.0]:
			_topiary(door + side * s2 * 2.3, 0.85)

## Raised bed: an oval ring of rounded stones filled with clustered flowers and a topiary ball.
## v3: make the plaza intimate and full — fountain, blossom tree with a ring bench, globe lamps with string
## lights, raised beds + topiary flanking the shop approach, market clutter, urn planters and bollards at the
## road mouths. Keeps Layout's station spots and the spawn clear.
# ------------------------------------------------------------------------------------------ plaza v3
var _plaza_used: Array = []        # [Vector2 centre, radius] keep-outs: stations, boards, placed decor
var _lanes: Array = []             # [Vector2 a, Vector2 b, half_width] walking lanes that stay open
const CHAT_SPOTS := [Vector3(10, 0, 2), Vector3(-9, 0, -1), Vector3(0.5, 0, -19.5), Vector3(-3.4, 0, 14.6)]

func _polar(deg: float, r: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(cos(a) * r, 0, sin(a) * r)

func _take(p: Vector3, r: float) -> void:
	_plaza_used.append([Vector2(p.x, p.z), r])

## True when a piece of radius r at p stays clear of stations, boards, walking lanes and other pieces.
func _free(p: Vector3, r: float) -> bool:
	var q := Vector2(p.x, p.z)
	for u in _plaza_used:
		if q.distance_to(u[0]) < r + float(u[1]):
			return false
	for lane in _lanes:
		if Geometry2D.get_closest_point_to_segment(q, lane[0], lane[1]).distance_to(q) < r + float(lane[2]):
			return false
	return true

## Keep-outs and markers for everything other teams put on the plaza (stations, boards, trading post, unlock spots).
func _plaza_reserve() -> void:
	for st in [[Layout.SPAWN, 3.0], [Layout.SHOP, 3.6], [Layout.WARDROBE, 2.6], [Layout.WORKBENCH, 2.6], [Layout.COOKING, 2.6],
			[Layout.NOTICE_BOARD, 2.4], [WELL_POS, 2.2]]:
		_take(st[0], st[1])
	for key in TerrainGen.PATHS:
		var p0: Vector2 = TerrainGen.PATHS[key][0]
		_lanes.append([p0.normalized() * 6.0, p0, 2.3])
	_lanes.append([Vector2(0, 6.0), Vector2(-1, 24), 2.3])       # fountain -> spawn -> south road
	_lanes.append([Vector2(0, -6.0), Vector2(0, -9.5), 2.0])     # fountain -> shop
	# Social: boards on the south side, the Trading Post pavilion on the east lawn (clear 6 m), goal-unlock spots on the verge
	var boards := {"help_board": Vector3(9.0, 0, 15.4), "community_board": Vector3(-11.0, 0, 14.0)}
	for k in boards:
		var bp: Vector3 = boards[k]
		_mark(k, bp, face_yaw(bp, Vector3.ZERO))
		_take(bp, 3.0)
	var post := Vector3(25.5, 0, -5.0)
	_mark("trading_post", post, face_yaw(post, Vector3.ZERO))
	_take(post, 7.0)
	sc.spawns.occupy(post.x, 0, post.z, 6.5)
	var unlock_deg := [352.0, 38.0, 72.0, 178.0, 238.0]
	for i in unlock_deg.size():
		var up := _polar(unlock_deg[i], PLAZA_R + 2.3)
		_mark("plaza_unlock_%d" % (i + 1), up, face_yaw(up, Vector3.ZERO))
		_take(up, 1.6)
		sc.spawns.occupy(up.x, 0, up.z, 1.5)
	for cs in CHAT_SPOTS:
		_take(cs, 1.2)
	for ang in [45.0, 135.0, 225.0, 315.0]:
		_take(_polar(ang, 7.8), 1.2)
	for ang in [0.0, 180.0]:
		_take(_polar(ang, 10.2), 1.6)

func _plaza_fill() -> void:
	# the heart of the plaza: Lookdev's tiered fountain, scaled up into a real centrepiece (benches at r 6.8 and the
	# raised beds at r 8.5 ring it); cone topiaries stand around the Great Hearth beside it
	var fp := Vector3.ZERO
	# Lookdev's grand fountain (basin 9.6 m, 6.3 m tall, built at true size); the small one scaled up until it is imported
	var fnode := decor("fountain_grand", fp, 0.0, false)
	if fnode == null:
		fnode = decor("fountain", fp, 0.0, false, null, FOUNTAIN_SCALE)
	if fnode:
		fountain_water = fnode.find_child("Water", true, false) as Node3D
		sc._add_cylinder(fp, 4.7, 0.7)
		sc._add_cylinder(fp, 1.0, 3.0)
		sc.spawns.occupy(0, 0, 0, 6.0)
		_take(fp, 5.6)
		_mark("fountain", Vector3(0, 0, 6.2), PI)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var tp2 := HEARTH_POS + Vector3(cos(a), 0, sin(a)) * 4.4
		if _free(tp2, 0.7):
			_topiary_kind("topiary_cone", tp2, 1.0)
			_take(tp2, 0.7)
	# blossom tree with a ring bench (NE, near the notice board side)
	var tp := _polar(33.0, 13.6)
	var tree_path := "res://assets/custom/environment/trees/blossom_tree.glb"
	if ResourceLoader.exists(tree_path):
		var t: Node3D = (load(tree_path) as PackedScene).instantiate()
		t.position = tp
		root.add_child(t)
		Lookdev.apply(t, "nature")
	sc._add_cylinder(tp, 0.5, 4.0)
	var ring_wood: Material = Lookdev.textured("wood_planks", 1.0, Color(1, 1, 1), true) if Lookdev.has_texture_set("wood_planks") else _toon(Color(0.62, 0.43, 0.27))
	for k in 6:
		var a := TAU * k / 6.0
		var seg := _part(BoxMesh.new(), ring_wood, tp + Vector3(cos(a), 0, sin(a)) * 1.55 + Vector3(0, 0.46, 0))
		(seg.mesh as BoxMesh).size = Vector3(1.65, 0.1, 0.5)
		seg.rotation.y = -a + PI * 0.5
		var leg := _part(sc._cyl(0.06, 0.07, 0.45, 6), _toon(Color(0.3, 0.28, 0.3)), tp + Vector3(cos(a), 0, sin(a)) * 1.55 + Vector3(0, 0.22, 0))
		leg.name = "Leg"
	# stone tree-pit ring with flowers at the foot of the trunk
	for k in 10:
		var a := TAU * k / 10.0
		decor("rock_small", tp + Vector3(cos(a), 0, sin(a)) * 0.85, a, false, null, 0.55)
	decor("flowers_pink", tp + Vector3(0.35, 0.05, 0.2), 0.0, false, null, 0.8)
	decor("flowers_white", tp + Vector3(-0.3, 0.05, -0.3), 1.0, false, null, 0.8)
	sc._add_cylinder(tp, 1.85, 0.5)
	sc.spawns.occupy(tp.x, 0, tp.z, 3.0)
	_take(tp, 2.4)
	_mark("tree_bench", tp + Vector3(1.0, 0, 1.0).normalized() * 2.3, 0.0)
	# globe lamps on the inner ring, linked by strings of lights
	var globes: Array[Vector3] = []
	for ang in [22.5, 157.5, 202.5, 337.5]:
		var gp := _polar(ang, 9.3)
		globes.append(gp)
		_globe_lamp(gp)
	for pair in [[0, 3], [1, 2]]:
		_string_lights(globes[pair[0]], globes[pair[1]])
	# outer festoons along the cobble edge (poles between the lanes)
	for arc in [[24.0, 46.0], [105.0, 127.0], [127.0, 149.0], [196.0, 218.0], [322.0, 344.0]]:
		var pa := _polar(arc[0], PLAZA_R + 0.6)
		var pb := _polar(arc[1], PLAZA_R + 0.6)
		if _free(pa, 0.3) and _free(pb, 0.3):
			_string_lights(pa, pb)
	for pole_deg in [24.0, 46.0, 105.0, 127.0, 149.0, 196.0, 218.0, 322.0, 344.0]:
		_take(_polar(pole_deg, PLAZA_R + 0.6), 0.45)
	# shop approach: raised beds + topiary pairs, market clutter around the stall
	for sgn: float in [-1.0, 1.0]:
		var bp := Vector3(sgn * 6.5, 0, -15.5)
		if decor("raised_bed_warm" if sgn < 0.0 else "raised_bed", bp, 0.0, true):
			sc.spawns.occupy(bp.x, 0, bp.z, 1.8)
			_take(bp, 1.6)
		_topiary_kind("topiary_double", Vector3(sgn * 3.4, 0, -16.5), 1.0)
		_take(Vector3(sgn * 3.4, 0, -16.5), 0.7)
		var items := ["crate_stack", "crate_produce", "sack_pile", "barrel", "basket_apples"]
		for k in 3:
			var cp := Vector3(sgn * (4.0 + k * 0.9), 0, -12.6 - k * 0.5)
			decor(items[(k + (0 if sgn < 0 else 2)) % items.size()], cp, _rng.randf() * TAU, true)
			_take(cp, 0.6)
	decor("cart", Vector3(9.5, 0, -17.5), 0.6, true)
	_take(Vector3(9.5, 0, -17.5), 1.7)
	for hp in [[Vector3(11.6, 0, -18.6), "hay_bale", 0.4], [Vector3(11.0, 0, -16.2), "pumpkin_pile", 1.2], [Vector3(7.6, 0, -18.4), "barrel", 0.0]]:
		decor(hp[1], hp[0], hp[2], true)
		_take(hp[0], 0.8)
	# market street behind the shop and a food stand by the cooking station: awnings + clutter
	_awning_stand(_polar(258.0, 21.5), Color("d9737a"), ["crate_produce", "basket_apples", "flower_pot"], ["barrel", "crate_stack", "sack"])
	_awning_stand(_polar(284.0, 21.5), Color("5fa8a0"), ["flower_pot_yellow", "pumpkin", "basket_apples"], ["crate", "sack_pile", "bucket"])
	_awning_stand(_polar(168.0, 21.5), Color("e2b04a"), ["basket_apples", "crate_produce", "pumpkin"], ["barrel_water", "crate_stack", "hay_bale"])
	# working clutter behind the public stations (outward side, so the fronts stay clear)
	var station_clutter: Array = [[Layout.WORKBENCH, ["log_pile", "crate_stack", "barrel", "sawhorse"]], [Layout.COOKING, ["barrel_water", "sack_pile", "crate_produce", "pumpkin_pile"]],
			[Layout.WARDROBE, ["crate", "basket_apples", "flower_pot", "flower_pot_yellow"]]]
	if VillageInteriors.replaces_outdoor_stations():   # v13 interiors hook: those stations moved into buildings
		station_clutter = []
	for st in station_clutter:
		var sp: Vector3 = st[0]
		var out := sp.normalized()
		var side := Vector3(-out.z, 0, out.x)
		var names: Array = st[1]
		for k in names.size():
			var cp: Vector3 = sp + out * (2.7 + 0.5 * (k % 2)) + side * (k - 1.5) * 1.25
			if _free(cp, 0.6) and decor(names[k], cp, _rng.randf() * TAU, true):
				_take(cp, 0.7)
	# south entrance: bunting over the lane, topiary pair, signpost
	decor("bunting", Vector3(-0.7, 0, 19.6), 0.0)
	for sgn: float in [-1.0, 1.0]:
		var gp2 := Vector3(-0.7 + sgn * 3.3, 0, 16.6)
		if _free(gp2, 0.6):
			_topiary_kind("topiary_double", gp2, 1.0)
			_take(gp2, 0.7)
	if decor("signpost", Vector3(2.6, 0, 21.6), 0.4, true):
		_take(Vector3(2.6, 0, 21.6), 0.6)
	# urn planters at every road mouth, just off the cobbles
	for key in TerrainGen.PATHS:
		var pts: Array = TerrainGen.PATHS[key]
		var p0: Vector2 = pts[0]
		var dir := (pts[1] as Vector2 - p0).normalized()
		var side2 := Vector2(-dir.y, dir.x)
		var mouth := p0 - dir * 3.0
		for sgn: float in [-1.0, 1.0]:
			var up := mouth + side2 * 3.2 * sgn
			var upos := Vector3(up.x, 0, up.y)
			if upos.length() < PLAZA_R + 1.0 or not _free(upos, 0.6):
				continue
			if decor("urn_planter", upos, 0.0, true) == null:
				decor("stone_bollard", upos, 0.0, true)
			_take(upos, 0.7)
	# the cobble edge: a rhythm of raised beds, topiary, benches under globe lamps, urns and low railings,
	# wherever nothing else (station, board, lane, festoon pole) already stands
	var kinds := ["bed", "topiary", "bench", "rail", "bed_warm", "urn", "topiary", "bench"]
	var slot := 0
	var deg := 4.0
	while deg < 360.0:
		var ep := _polar(deg, PLAZA_R - 1.7)
		var tangent_yaw := face_yaw(ep, Vector3.ZERO)
		var kind: String = kinds[slot % kinds.size()]
		var need := 1.5 if kind in ["bed", "bed_warm", "bench", "rail"] else 0.8
		if _free(ep, need):
			slot += 1
			match kind:
				"bed", "bed_warm":
					if decor("raised_bed" if kind == "bed" else "raised_bed_warm", ep, tangent_yaw, true):
						sc.spawns.occupy(ep.x, 0, ep.z, 1.6)
				"topiary":
					_topiary_kind("topiary_ball" if slot % 2 == 0 else "topiary_cone", ep, 1.0)
					decor("flower_pot" if slot % 4 < 2 else "flower_pot_yellow", ep + Vector3(-ep.z, 0, ep.x).normalized() * 0.95, _rng.randf() * TAU, true)
				"bench":
					if decor("bench", ep + ep.normalized() * 0.4, tangent_yaw, true):
						var lp := ep + ep.normalized() * 0.5 + Vector3(-ep.z, 0, ep.x).normalized() * 1.9
						if _free(lp, 0.3):
							_globe_lamp(lp)
							_take(lp, 0.4)
				"rail":
					decor("iron_railing", ep + ep.normalized() * 0.6, tangent_yaw, true)
					_topiary_kind("topiary_ball", ep + ep.normalized() * 0.6 + Vector3(-ep.z, 0, ep.x).normalized() * 1.5, 0.9)
				"urn":
					decor("urn_planter", ep, 0.0, true)
			_take(ep, need)
			deg += 15.0
		else:
			deg += 5.0

func _globe_lamp(gp: Vector3) -> void:
	var g := decor("lamp_globe", gp, face_yaw(gp, Vector3.ZERO), false)
	if g == null:
		return
	sc._add_cylinder(gp, 0.25, 3.0)
	_take(gp, 0.5)
	sc.light_pool(gp, 4.2)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.5)
	l.omni_range = 9.0
	l.light_energy = 0.0
	l.visible = false
	var lan := g.find_child("Lantern", true, false) as Node3D
	(lan if lan else g).add_child(l)
	if lan == null:
		l.position = Vector3(0, 3.0, 0)
	sc._lamps.append(l)

## A 6 m string of bulbs (own poles at x=±3) stretched between a and b.
func _string_lights(a: Vector3, b: Vector3) -> void:
	var sl := decor("string_lights", (a + b) * 0.5, atan2(-(b - a).z, (b - a).x))
	if sl:
		sl.scale = Vector3(a.distance_to(b) / 6.0, 1.0, 1.0)

static var _stand_mats := {}
func _stand_mat(set_name: String, tint: Color, fallback: Color) -> Material:
	var k := set_name + tint.to_html()
	if not _stand_mats.has(k):
		_stand_mats[k] = Lookdev.textured(set_name, 1.0, tint, true) if Lookdev.has_texture_set(set_name) else _toon(fallback)
	return _stand_mats[k]

## Market stand: timber posts, a plank table and a striped canvas awning (library textures), goods on the table
## and clutter beside it. Front faces the plaza centre.
func _awning_stand(pos: Vector3, stripe: Color, goods: Array, clutter: Array) -> void:
	if not _free(pos, 2.0):
		return
	pos.y = gen.height_at(pos.x, pos.z)
	var holder := Node3D.new()
	holder.name = "AwningStand"
	holder.position = pos
	holder.rotation.y = face_yaw(pos, Vector3.ZERO)
	root.add_child(holder)
	var wood := _stand_mat("wood_planks", Color(1, 1, 1), Color(0.62, 0.43, 0.27))
	var dark := _stand_mat("wood_beam", Color(1, 1, 1), Color(0.42, 0.29, 0.19))
	var cream := _stand_mat("fabric_canvas", Color("f4e8cf"), Color("f4e8cf"))
	var colour := _stand_mat("fabric_canvas", stripe, stripe)
	# posts (front = -Z is lower so the awning slopes towards the customer)
	for sx: float in [-1.25, 1.25]:
		for sz: float in [-0.75, 0.75]:
			var h := 2.25 if sz < 0.0 else 2.7
			_part(sc._cyl(0.06, 0.075, h, 8), dark, Vector3(sx, h * 0.5, sz), holder)
	# table + skirt + shelf
	var top := _part(BoxMesh.new(), wood, Vector3(0, 0.88, -0.1), holder)
	(top.mesh as BoxMesh).size = Vector3(2.6, 0.08, 1.15)
	var skirt := _part(BoxMesh.new(), wood, Vector3(0, 0.5, -0.62), holder)
	(skirt.mesh as BoxMesh).size = Vector3(2.5, 0.7, 0.05)
	for sx: float in [-1.2, 1.2]:
		var leg := _part(BoxMesh.new(), dark, Vector3(sx, 0.44, 0.38), holder)
		(leg.mesh as BoxMesh).size = Vector3(0.09, 0.88, 0.09)
	# striped awning: seven sloped strips + a scalloped valance
	var slope := atan2(2.7 - 2.25, 1.5)
	for i in 7:
		var x := (i - 3) * 0.42
		var strip := _part(BoxMesh.new(), cream if i % 2 == 0 else colour, Vector3(x, 2.52, -0.12), holder)
		(strip.mesh as BoxMesh).size = Vector3(0.425, 0.035, 2.05)
		strip.rotation.x = -slope
		var val := _part(sc._cyl(0.21, 0.21, 0.03, 12), cream if i % 2 == 0 else colour, Vector3(x, 2.13, -1.08), holder)
		val.rotation.x = PI * 0.5
		val.scale = Vector3(1.0, 1.0, 0.75)
	var beam := _part(BoxMesh.new(), dark, Vector3(0, 2.22, -0.76), holder)
	(beam.mesh as BoxMesh).size = Vector3(2.7, 0.07, 0.07)
	var beam2 := _part(BoxMesh.new(), dark, Vector3(0, 2.68, 0.76), holder)
	(beam2.mesh as BoxMesh).size = Vector3(2.7, 0.07, 0.07)
	# goods on the table, hanging lantern, clutter beside
	for i in goods.size():
		decor(goods[i], Vector3((i - (goods.size() - 1) * 0.5) * 0.85, 0.92, -0.12), _rng.randf() * TAU, false, holder, 0.62)
	for i in clutter.size():
		var cp := pos + holder.basis * Vector3(-2.1 + i * 0.75 if i < 2 else 2.05, 0, 0.5 - (i % 2) * 0.8)
		cp.y = gen.height_at(cp.x, cp.z)
		decor(clutter[i], cp, _rng.randf() * TAU, true)
	sc._add_box(holder.transform, AABB(Vector3(-1.35, 0, -0.8), Vector3(2.7, 2.6, 1.6)), 1.0)
	sc.spawns.occupy(pos.x, 0, pos.z, 3.0)
	_take(pos, 2.6)

## Grass-edge pockets around the cobbles: flower drifts, flowering bushes and hydrangeas melt the paving into the lawn.
func _plaza_pockets() -> void:
	var kinds := ["flowers_pink", "bush_flowering", "flowers_white", "bush_hydrangea", "flowers_wild", "flowers_yellow",
		"bush_small", "flowers_blue", "flowers_tulips", "bush_round", "grass_tuft", "grass_tuft"]
	for i in 96:
		var deg := _rng.randf() * 360.0
		var r := _rng.randf_range(PLAZA_R + 0.4, PLAZA_R + 6.5)
		var p := _polar(deg, r)
		var kind: String = kinds[_rng.randi() % kinds.size()]
		var bush := kind.begins_with("bush")
		if not _free(p, 1.0 if bush else 0.6):
			continue
		if gen.path_dist_at(p.x, p.z) < 2.6 or sc.spawns.is_occupied(p.x, p.z, 0.8):
			continue
		# keep doors and building footprints clear
		var blocked := false
		for b in buildings:
			if Vector2(p.x - b.pos.x, p.z - b.pos.z).length() < maxf(float(b.depth), 9.0) * 0.5 + 3.5:
				blocked = true
				break
		if blocked:
			continue
		p.y = gen.height_at(p.x, p.z) - 0.02
		if decor(kind, p, _rng.randf() * TAU, bush, null, _rng.randf_range(0.85, 1.25)):
			_take(p, 0.9 if bush else 0.5)
			# drifts: one or two companions of the same kind right beside
			if not bush:
				for k in _rng.randi_range(1, 2):
					var q := p + Vector3(_rng.randf_range(-0.9, 0.9), 0, _rng.randf_range(-0.9, 0.9))
					if _free(q, 0.3) and gen.path_dist_at(q.x, q.z) > 2.4:
						decor(kind, q, _rng.randf() * TAU, false, null, _rng.randf_range(0.7, 1.1))

func _topiary_kind(kind: String, p: Vector3, s: float) -> void:
	if decor(kind, p, _rng.randf() * TAU, true, null, s) == null:
		_topiary(p, s)
	sc.spawns.occupy(p.x, 0, p.z, 0.9)

func _flower_bed(c: Vector3, ang: float) -> void:
	var stone := sc._stone_mat(0.25)
	var tang := Vector3(-sin(ang), 0, cos(ang))
	var radial := Vector3(cos(ang), 0, sin(ang))
	for i in 14:
		var t := TAU * i / 14.0
		var p := c + tang * cos(t) * 2.6 + radial * sin(t) * 1.3
		var mi := _part(WorldMeshes.boulder(i % 4), stone, p)
		mi.scale = Vector3(0.75, 0.42, 0.6)
		mi.rotation.y = t
	var soil := _part(sc._cyl(1.0, 1.0, 0.18, 20), _toon(Color(0.36, 0.25, 0.17)), c + Vector3(0, 0.06, 0))
	soil.scale = Vector3(2.4, 1.0, 1.2)
	soil.rotation.y = -ang + PI * 0.5
	sc._add_box(Transform3D(Basis(Vector3.UP, -ang + PI * 0.5), c), AABB(Vector3(-2.6, 0, -1.3), Vector3(5.2, 0.5, 2.6)), 1.0)
	var fm := sc._flower_mat()
	var cols := [Color(1.0, 0.62, 0.8), Color(1.0, 0.98, 0.94), Color(0.56, 0.4, 1.0)]
	for k in 3:
		var cc := c + tang * (k - 1) * 1.5
		var lup := k == 2
		for j in 6:
			var fp := cc + Vector3(_rng.randf_range(-0.55, 0.55), 0.14, _rng.randf_range(-0.55, 0.55))
			var mesh: Mesh = WorldMeshes.lupin() if lup else WorldMeshes.flower()
			sc._add_inst("lupin" if lup else "flower", mesh, fm, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 1.4), fp), cols[k], 90.0, false, 32.0)
	_topiary(c + Vector3(0, 0.12, 0), 1.0)
	sc.spawns.occupy(c.x, 0, c.z, 3.0)

func _topiary(p: Vector3, s: float) -> void:
	var n := decor("bush_round", p, _rng.randf() * TAU, false, null, s)
	if n == null:
		var mi := _part(WorldMeshes.bush(1), sc._bush_material_plain(), p)
		mi.scale = Vector3.ONE * s * 1.2

func _lamps() -> void:
	for ang in [42.0, 66.0, 82.0, 104.0, 126.0, 160.0, 216.0, 259.0, 284.0, 305.0]:
		var a := deg_to_rad(ang)
		lamp(Vector3(cos(a) * 22.0, 0, sin(a) * 22.0), true, root)
	for key in TerrainGen.PATHS:
		var poly: PackedVector2Array = gen.path_polylines[TerrainGen.PATHS.keys().find(key)]
		var at := mini(poly.size() - 2, 14)
		var p := poly[at]
		var dir := (poly[at + 1] - poly[at - 1]).normalized()
		var lp := p + Vector2(-dir.y, dir.x) * 3.4
		lamp(_ground(lp.x, lp.y), true, root)

## Lamp post (Lookdev model if present) with a night light at the lantern.
func lamp(pos: Vector3, with_light: bool, parent: Node3D) -> void:
	var path := _env("lamp_post")
	if path == "":
		sc._lamp_post(pos, with_light, parent)
		return
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = atan2(pos.x, pos.z) + PI * 0.5
	parent.add_child(n)
	Lookdev.apply(n, "building")
	sc._add_cylinder(pos, 0.3, 3.0)
	sc.spawns.occupy(pos.x, pos.y, pos.z, 1.0)
	if with_light:
		sc.light_pool(pos + Vector3(0.95, 0, 0).rotated(Vector3.UP, n.rotation.y), 3.8)
		var lan := n.find_child("Lantern", true, false) as Node3D
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.74, 0.45)
		l.omni_range = 13.0
		l.omni_attenuation = 1.2
		l.light_energy = 0.0
		l.visible = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 70.0
		l.distance_fade_length = 20.0
		if lan:
			lan.add_child(l)
		else:
			l.position = Vector3(0.95, 2.6, 0)
			n.add_child(l)
		sc._lamps.append(l)

# ------------------------------------------------------------------------------------------ village life spots
func _table(p: Vector3, parent: Node3D) -> void:
	var wood := _toon(Color(0.62, 0.43, 0.27))
	_part(sc._cyl(0.8, 0.8, 0.1, 18), wood, p + Vector3(0, 0.85, 0), parent)
	_part(sc._cyl(0.12, 0.2, 0.85, 10), wood, p + Vector3(0, 0.42, 0), parent)
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		_part(sc._cyl(0.25, 0.22, 0.5, 12), _toon(Color(0.55, 0.37, 0.22)), p + Vector3(cos(a) * 1.25, 0.25, sin(a) * 1.25), parent)
	var mug := _part(sc._cyl(0.07, 0.07, 0.16, 10), _toon(Color(0.85, 0.75, 0.55)), p + Vector3(0.2, 0.98, 0.1), parent)
	mug.name = "Mug"
	sc._add_cylinder(p, 0.85, 1.0)

func _tavern_patio() -> void:
	var t: Dictionary = _b("tavern")
	if t.is_empty():
		return
	var to_c: Vector3 = -(t.pos as Vector3).normalized()
	var side := Vector3(to_c.z, 0, -to_c.x)
	var door: Vector3 = t.pos + to_c * (float(t.depth) * 0.5 + 1.2)
	for i in 3:
		var p: Vector3 = door + to_c * 3.4 + side * (i - 1) * 3.6 + side * 1.0
		if decor("picnic_table", p, face_yaw(p, door), true) == null:
			_table(p, root)
		_mark("tavern_table_%d" % (i + 1), p + to_c * 1.3, atan2(-to_c.x, -to_c.z))
		_take(p, 1.8)
	_mark("tavern_patio", door + to_c * 2.0)
	for i in 3:
		markers["tavern_patio_%d" % (i + 1)] = markers["tavern_table_%d" % (i + 1)]
	var bt := decor("bunting", door + to_c * 3.4 + side * 1.0, atan2(side.x, side.z) + PI * 0.5)
	if bt:
		return
	# string of lanterns over the patio
	var lm := _glow_mat(Color(1.0, 0.78, 0.45), 1.0)
	night_mats.append(lm)
	for i in 7:
		var p: Vector3 = door + to_c * 3.4 + side * (i - 3) * 1.6
		var orb := SphereMesh.new()
		orb.radius = 0.12
		orb.height = 0.24
		_part(orb, lm, p + Vector3(0, 3.0 - absf(i - 3) * -0.08, 0))

func _herb_garden() -> void:
	var f: Dictionary = _b("home_2")
	if f.is_empty():
		return
	var pos: Vector3 = f.pos
	var to_c: Vector3 = -pos.normalized()
	var side := Vector3(to_c.z, 0, -to_c.x)
	var c: Vector3 = pos + side * 8.0 + to_c * 2.0
	var wood := _toon(Color(0.55, 0.38, 0.24))
	var soil := _toon(Color(0.36, 0.25, 0.17))
	var fm := sc._flower_mat()
	for k in 3:
		var bp := c + side * (k - 1) * 2.2
		var bed := _part(BoxMesh.new(), wood, bp + Vector3(0, 0.25, 0))
		(bed.mesh as BoxMesh).size = Vector3(1.6, 0.5, 2.6)
		bed.rotation.y = atan2(to_c.x, to_c.z)
		var top := _part(BoxMesh.new(), soil, bp + Vector3(0, 0.5, 0))
		(top.mesh as BoxMesh).size = Vector3(1.4, 0.04, 2.4)
		top.rotation.y = bed.rotation.y
		sc._add_box(Transform3D(Basis(Vector3.UP, bed.rotation.y), bp), AABB(Vector3(-0.8, 0, -1.3), Vector3(1.6, 0.6, 2.6)), 1.0)
		for j in 10:
			var fp := bp + Vector3(_rng.randf_range(-0.6, 0.6), 0.5, _rng.randf_range(-0.6, 0.6))
			var col: Color = [Color(0.55, 0.45, 0.95), Color(1, 1, 1), Color(1.0, 0.85, 0.35)][k]
			sc._add_inst("flower", WorldMeshes.flower(), fm, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 1.3), fp), col, 80.0, false, 32.0)
	_mark("herb_garden", c + to_c * 1.8, atan2(-to_c.x, -to_c.z))
	sc.spawns.occupy(c.x, 0, c.z, 4.0)

func _carpenter_yard() -> void:
	var f: Dictionary = _b("home_3")
	if f.is_empty():
		return
	var pos: Vector3 = f.pos
	var to_c: Vector3 = -pos.normalized()
	var side := Vector3(to_c.z, 0, -to_c.x)
	var c: Vector3 = pos - side * 8.5 + to_c * 1.5
	var wood := _toon(Color(0.66, 0.48, 0.3))
	# sawhorses
	for k in 2:
		var sp: Vector3 = c + side * (k - 0.5) * 2.4
		var beam := _part(sc._cyl(0.09, 0.09, 1.6, 8), wood, sp + Vector3(0, 0.85, 0))
		beam.rotation = Vector3(0, atan2(to_c.x, to_c.z), PI * 0.5)
		for s: float in [-0.6, 0.6]:
			var leg := _part(sc._cyl(0.05, 0.06, 0.95, 6), wood, sp + to_c.rotated(Vector3.UP, PI * 0.5) * s + Vector3(0, 0.42, 0))
			leg.rotation.z = 0.15
	var plank := _part(BoxMesh.new(), _toon(Color(0.78, 0.6, 0.4)), c + Vector3(0, 0.98, 0))
	(plank.mesh as BoxMesh).size = Vector3(0.45, 0.08, 3.0)
	plank.rotation.y = atan2(side.x, side.z)
	# half-built timber frame (Rowan's unfinished extension)
	for k in 4:
		var fp: Vector3 = c - to_c * 4.0 + side * (k - 1.5) * 1.6
		_part(sc._cyl(0.12, 0.13, 2.8, 8), wood, fp + Vector3(0, 1.4, 0))
		sc._add_cylinder(fp, 0.15, 2.8)
	var top := _part(sc._cyl(0.1, 0.1, 5.0, 8), wood, c - to_c * 4.0 + Vector3(0, 2.8, 0))
	top.rotation = Vector3(0, atan2(to_c.x, to_c.z), PI * 0.5)
	sc._place(PROPS + "ladder.gltf", c - to_c * 3.2 + side * 2.6, atan2(to_c.x, to_c.z), 5.0, false, root)
	sc._place(PROPS + "resource_lumber.gltf", c + side * 3.6, 0.4, 5.0, true, root)
	_mark("carpenter_yard", c + to_c * 1.6, atan2(-to_c.x, -to_c.z))
	sc.spawns.occupy(c.x, 0, c.z, 5.0)

func _picnic_and_playground() -> void:
	# picnic blanket + basket on the lawn between the plaza and the homes
	var pc := Vector3(18.6, 0, 16.6)
	_take(pc, 2.2)
	decor("basket_apples", pc + Vector3(1.6, 0, -0.8), 0.3)
	if decor("picnic_blanket", pc, 0.5) == null:
		var blanket := _part(BoxMesh.new(), _toon(Color(0.9, 0.42, 0.42)), pc + Vector3(0, 0.02, 0))
		(blanket.mesh as BoxMesh).size = Vector3(2.4, 0.03, 1.8)
		blanket.rotation.y = 0.5
		var basket := _part(sc._cyl(0.3, 0.24, 0.32, 12), _toon(Color(0.75, 0.55, 0.3)), pc + Vector3(0.6, 0.18, 0.2))
		basket.name = "Basket"
	_mark("picnic_lawn", pc + Vector3(-1.2, 0, 1.0), 0.5)
	# playground: a blossom tree with a rope swing, behind the homes
	var pg := Vector3(42, 0, 34)
	pg.y = gen.height_at(pg.x, pg.z)
	var tree_path := "res://assets/custom/environment/trees/blossom_tree.glb"
	var trunk_top := 3.6
	if ResourceLoader.exists(tree_path):
		var t: Node3D = (load(tree_path) as PackedScene).instantiate()
		t.position = pg
		root.add_child(t)
		Lookdev.apply(t, "nature")
		trunk_top = 3.4
	else:
		var mi := _part(WorldMeshes.broadleaf(3), sc._bush_material_plain(), pg)
		mi.scale = Vector3.ONE * 7.0
	sc._add_cylinder(pg, 0.5, 4.0)
	var swing := pg + Vector3(2.0, 0, 0)
	if decor("swing", swing + Vector3(1.5, 0, 0), PI * 0.5, true):
		_mark("playground", swing + Vector3(1.5, 0, 2.2), PI)
		sc.spawns.occupy(pg.x, 0, pg.z, 5.0)
		decor("birdhouse", pg + Vector3(-1.4, 0, 1.0), 0.6)
		return
	var rope := _toon(Color(0.82, 0.72, 0.5))
	for s: float in [-0.4, 0.4]:
		_part(sc._cyl(0.025, 0.025, trunk_top - 0.6, 6), rope, swing + Vector3(0, 0.6 + (trunk_top - 0.6) * 0.5, s))
	var seat := _part(BoxMesh.new(), _toon(Color(0.6, 0.4, 0.25)), swing + Vector3(0, 0.6, 0))
	(seat.mesh as BoxMesh).size = Vector3(0.4, 0.06, 1.0)
	var branch := _part(sc._cyl(0.12, 0.12, 2.6, 8), _toon(Color(0.45, 0.32, 0.22)), pg + Vector3(1.3, trunk_top, 0))
	branch.rotation.z = PI * 0.5
	_mark("playground", swing + Vector3(1.2, 0, 0), -PI * 0.5)
	sc.spawns.occupy(pg.x, 0, pg.z, 5.0)

func _village_gate() -> void:
	# a timber arch over the south road where newcomers arrive
	var poly: PackedVector2Array = gen.path_polylines[TerrainGen.PATHS.keys().find("south")]
	var best := 0
	for i in poly.size():
		if poly[i].y > 46.0:
			best = i
			break
	var p := poly[best]
	var dir := (poly[best + 1] - poly[best - 1]).normalized()
	var side := Vector2(-dir.y, dir.x)
	var wood := _toon(Color(0.5, 0.34, 0.21))
	var y := gen.height_at(p.x, p.y)
	for s: float in [-1.0, 1.0]:
		var pp := p + side * 3.0 * s
		_part(sc._cyl(0.2, 0.24, 4.6, 10), wood, Vector3(pp.x, gen.height_at(pp.x, pp.y) + 2.3, pp.y))
		sc._add_cylinder(Vector3(pp.x, gen.height_at(pp.x, pp.y), pp.y), 0.3, 4.6)
	var beam := _part(sc._cyl(0.18, 0.18, 7.4, 10), wood, Vector3(p.x, y + 4.5, p.y))
	beam.rotation = Vector3(0, atan2(side.x, side.y) - PI * 0.5, PI * 0.5)
	var sign := _part(BoxMesh.new(), _toon(Color(0.85, 0.68, 0.42)), Vector3(p.x, y + 3.85, p.y))
	(sign.mesh as BoxMesh).size = Vector3(3.2, 0.7, 0.12)
	sign.rotation.y = atan2(side.x, side.y) - PI * 0.5
	var lm := _glow_mat(Color(1.0, 0.8, 0.5), 1.0)
	night_mats.append(lm)
	for s: float in [-1.0, 1.0]:
		var lp := p + side * 2.6 * s
		var orb := SphereMesh.new()
		orb.radius = 0.16
		orb.height = 0.32
		_part(orb, lm, Vector3(lp.x, y + 4.0, lp.y))
	_mark("village_gate", Vector3(p.x, 0, p.y) + Vector3(dir.x, 0, dir.y) * 2.0)
	_mark("plots_path", Vector3(-44, 0, 7.5))
	_home_gate()

## DESIGN v12: the Home Gate on the west road at the village edge. Walking through it takes a player to their own
## instanced home plot (Home-plots team hooks the trigger to marker `home_gate`; yaw = direction of travel through it).
func _home_gate() -> void:
	var poly: PackedVector2Array = gen.path_polylines[TerrainGen.PATHS.keys().find("west")]
	var at := 0
	for i in poly.size():
		if poly[i].x < -47.0:
			at = i
			break
	var p := poly[at]
	var dir := (poly[at + 1] - poly[at - 1]).normalized()
	var side := Vector2(-dir.y, dir.x)
	var c := Vector3(p.x, gen.height_at(p.x, p.y), p.y)
	var yaw := atan2(-dir.x, -dir.y)
	# the landmark every player uses to go home: a tall rose arch over the road (3.4 m model at x1.9 = 6.5 m, 4.6 m wide),
	# stone piers, clipped cones and raised beds flanking it, globe lamps, bunting above and hedges running out to each side
	_home_gate_arch(c, yaw)
	var along := Vector3(dir.x, 0, dir.y)
	var across := Vector3(side.x, 0, side.y)
	for sgn: float in [-1.0, 1.0]:
		var tp := c + across * 5.0 * sgn - along * 1.6
		tp.y = gen.height_at(tp.x, tp.z)
		decor("topiary_cone", tp, 0.0, true, null, 1.35)
		var rb := c + across * 5.6 * sgn - along * 4.0
		rb.y = gen.height_at(rb.x, rb.z)
		decor("raised_bed" if sgn > 0.0 else "raised_bed_warm", rb, yaw + PI * 0.5, true)
		var lp := c + across * 3.6 * sgn - along * 5.6
		lp.y = gen.height_at(lp.x, lp.z)
		var g := decor("lamp_globe", lp, yaw, false)
		if g:
			sc._add_cylinder(lp, 0.25, 3.0)
			sc.light_pool(lp, 4.0)
			var gl := OmniLight3D.new()
			gl.light_color = Color(1.0, 0.78, 0.5)
			gl.omni_range = 9.0
			gl.light_energy = 0.0
			gl.visible = false
			var lan := g.find_child("Lantern", true, false) as Node3D
			(lan if lan else g).add_child(gl)
			if lan == null:
				gl.position = Vector3(0, 3.0, 0)
			sc._lamps.append(gl)
		for k in 4:
			var fp := c + across * (6.2 + k * 2.0) * sgn
			fp.y = gen.height_at(fp.x, fp.z)
			decor("hedge", fp, yaw, true)
		var bp := c + across * 4.6 * sgn + along * 1.8
		bp.y = gen.height_at(bp.x, bp.z)
		decor("bush_hydrangea" if sgn > 0.0 else "bush_flowering", bp, _rng.randf() * TAU, false, null, 1.2)
	var sp := c + Vector3(side.x, 0, side.y) * 3.0 - Vector3(dir.x, 0, dir.y) * 3.4
	sp.y = gen.height_at(sp.x, sp.z)
	decor("signpost", sp, yaw + 0.5, true)
	sc.spawns.occupy(c.x, 0, c.z, 6.0)
	markers["home_gate"] = c
	yaws["home_gate"] = yaw
	_mark("home_gate_arrive", c - Vector3(dir.x, 0, dir.y) * 3.0, yaw + PI)

func _fishing_hut() -> void:
	var pts: Array = TerrainGen.PATHS["west"]
	var end2: Vector2 = pts[pts.size() - 1]
	var lc := Vector2(Layout.LAKE.center.x, Layout.LAKE.center.z)
	var dir := (lc - end2).normalized()
	var p := end2
	for i in 60:
		if gen.water_sd_at(p.x, p.y) < 0.0:
			break
		p += dir
	var hut_p := p - dir * 3.5
	var hp := Vector3(hut_p.x, gen.height_at(hut_p.x, hut_p.y), hut_p.y)
	var path := _env("fishing_hut")
	var basis_y := atan2(-dir.x, -dir.y)
	if path == "":
		sc._build_dock()
		var dock := sc.get_node_or_null("Dock") as Node3D
		if dock:
			_mark("pier_end", dock.to_global(Vector3(0, 0, 11.5)), 0.0, true)
			_mark("pier_bench", dock.to_global(Vector3(0.8, 0, 6.0)), 0.0, true)
		return
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = hp
	n.rotation.y = basis_y
	root.add_child(n)
	Lookdev.apply(n, "building")
	# collision: hut box + pier deck
	var body := StaticBody3D.new()
	body.collision_mask = 0
	n.add_child(body)
	var hut := CollisionShape3D.new()
	var hb := BoxShape3D.new()
	hb.size = Vector3(4.4, 3.0, 3.8)
	hut.shape = hb
	hut.position = Vector3(0, 2.0, 0.2)
	body.add_child(hut)
	var deck_y := Layout.WATER_Y + 0.75 - hp.y
	var deck := CollisionShape3D.new()
	var db := BoxShape3D.new()
	db.size = Vector3(2.4, 0.4, 9.5)
	deck.shape = db
	deck.position = Vector3(0, deck_y - 0.2, -2.0 - 4.75)
	body.add_child(deck)
	_mark("pier_end", n.to_global(Vector3(0, deck_y + 0.05, -10.6)), atan2(dir.x, dir.y), true)
	_mark("pier_bench", n.to_global(Vector3(0.7, deck_y + 0.05, -6.0)), atan2(dir.x, dir.y), true)
	_mark("pier_start", n.to_global(Vector3(0, 0, 2.8)))
	_mark("lake_cottage_door", n.to_global(Vector3(0, 0, 2.6)))
	buildings.append({"role": "lake_cottage", "model": "fishing_hut", "pos": hp, "face": basis_y, "depth": 4.0})
	sc.spawns.occupy(hp.x, 0, hp.z, 5.0)
	var mid := n.to_global(Vector3(0, 0, -6.5))
	sc.spawns.occupy(mid.x, 0, mid.z, 5.0)
	_dress_hut(n)

## v3: Barnaby's hut reads as lived-in from the path side: firewood, barrels, a bench and lantern, flower pots,
## a signpost at the path end, shore rocks, reeds and lily pads by the pier (all Lookdev kit pieces).
func _dress_hut(n: Node3D) -> void:
	var yaw := n.rotation.y
	# [item, local x, local z (+Z = path side, -Z = lake/pier), yaw offset, scale, collide]
	var items := [
		["log_pile", -3.5, 0.9, PI * 0.5, 1.0, true], ["barrel", 3.0, 1.5, 0.0, 1.0, true], ["crate_stack", 3.4, 0.2, 0.5, 1.0, true],
		["barrel_water", -2.9, 2.6, 0.0, 1.0, true], ["bucket", -2.2, 3.0, 0.8, 1.0, false], ["sack_pile", 3.9, 2.2, 1.9, 0.9, true],
		["flower_pot", 1.5, 2.7, 0.0, 1.0, false], ["flower_pot_yellow", -1.4, 2.7, 0.0, 1.0, false],
		["bench", 5.8, 1.4, 0.0, 1.0, true], ["signpost", 4.6, 6.8, 0.6, 1.0, true], ["crate", 2.6, 3.0, 0.3, 0.9, true],
		["rock_cluster", -6.5, -1.5, 0.4, 1.3, true], ["rock_cluster", 6.2, -2.4, 2.0, 1.1, true], ["rock_small", 7.4, -0.9, 1.0, 1.4, false],
		["rock_small", -5.2, 0.6, 2.2, 1.6, false], ["bush_flowering", -5.6, 3.6, 0.0, 1.1, false], ["bush_hydrangea", 6.2, 4.2, 0.0, 1.1, false],
		["flowers_wild", -4.2, 5.2, 0.0, 1.2, false], ["flowers_white", 3.4, 5.4, 0.0, 1.1, false], ["flowers_blue", -6.8, 2.2, 0.0, 1.1, false],
	]
	for it in items:
		var p := n.to_global(Vector3(float(it[1]), 0, float(it[2])))
		var h := gen.height_at(p.x, p.z)
		if h < Layout.WATER_Y + 0.15 and not String(it[0]).begins_with("rock"):
			continue
		p.y = h - (0.12 if String(it[0]).begins_with("rock") else 0.02)
		decor(it[0], p, yaw + float(it[3]), it[5], null, it[4])
	# lantern post with a warm night light by the door
	var lp := n.to_global(Vector3(-2.4, 0, 4.4))
	lp.y = gen.height_at(lp.x, lp.z)
	var post := decor("lantern_post", lp, yaw + PI, false)
	if post:
		sc._add_cylinder(lp, 0.2, 2.2)
		sc.light_pool(lp, 3.2)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.74, 0.45)
		l.omni_range = 10.0
		l.light_energy = 0.0
		l.visible = false
		var lan := post.find_child("Lantern", true, false) as Node3D
		(lan if lan else post).add_child(l)
		if lan == null:
			l.position = Vector3(0, 1.9, 0)
		sc._lamps.append(l)
	# a low fence along the path side of the yard
	for k in 3:
		var fp := n.to_global(Vector3(-7.0 + k * 1.62, 0, 7.6))
		fp.y = gen.height_at(fp.x, fp.z)
		if fp.y > Layout.WATER_Y + 0.3:
			decor("fence", fp, yaw, false)
	# reeds in the shallows either side of the pier and lily pads beyond them
	var placed := 0
	for k in 60:
		if placed >= 16:
			break
		var lx := _rng.randf_range(2.2, 9.0) * (1.0 if k % 2 == 0 else -1.0)
		var p := n.to_global(Vector3(lx, 0, _rng.randf_range(-9.0, 0.5)))
		var sd := gen.water_sd_at(p.x, p.z)
		if sd > 0.4 or sd < -3.2:
			continue
		if sd > -1.3:
			p.y = maxf(gen.height_at(p.x, p.z), Layout.WATER_Y - 0.5) - 0.2
			decor("reeds", p, _rng.randf() * TAU, false, null, _rng.randf_range(0.9, 1.3))
		else:
			p.y = Layout.WATER_Y + 0.03
			decor("lily_pads", p, _rng.randf() * TAU, false, null, _rng.randf_range(0.9, 1.4))
		placed += 1

## The Home Gate: Hearthvale's own design (owner ref_24 = mood only: tall, warm, decorated). Two stout timber columns
## on fieldstone plinths carry a tie beam, a bowed arch and a little rose-shingled roof, 8.3 m to the lintel (about
## 4.5 player heights) over a 5.4 m opening. A carved home emblem hangs in a ring at the centre, cloth pennants hang from
## the beam, and a lantern hangs from an iron bracket on each face of each column (lit at night). Front (-Z) = way through.
func _home_gate_arch(c: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.name = "HomeGate"
	g.position = c
	g.rotation.y = yaw
	root.add_child(g)
	var timber := _stand_mat("wood_beam", Color(1, 1, 1), Color(0.5, 0.34, 0.21))
	var plank := _stand_mat("wood_planks", Color(1, 1, 1), Color(0.62, 0.43, 0.27))
	var stone := _stand_mat("fieldstone", Color(1, 1, 1), Color(0.62, 0.58, 0.54))
	var roof := _stand_mat("roof_shingle_clay", Color("c9707a"), Color("c9707a"))
	var teal := _toon(Color("3f8f8a"))
	var gold := _toon(Color("e2b04a"))
	var cream := _toon(Color("f4e8cf"))
	var iron := _toon(Color(0.2, 0.19, 0.22))
	var glow := _glow_mat(Color(1.0, 0.78, 0.45), 1.0)
	night_mats.append(glow)
	var half := 3.2
	for sgn: float in [-1.0, 1.0]:
		var x := half * sgn
		var pl := _part(BoxMesh.new(), stone, Vector3(x, 0.55, 0), g)
		(pl.mesh as BoxMesh).size = Vector3(1.7, 1.3, 1.7)
		var cap := _part(BoxMesh.new(), stone, Vector3(x, 1.26, 0), g)
		(cap.mesh as BoxMesh).size = Vector3(1.95, 0.2, 1.95)
		_part(sc._cyl(0.44, 0.52, 7.2, 16), timber, Vector3(x, 4.9, 0), g)
		for by: float in [1.75, 2.15, 7.55]:
			_part(sc._cyl(0.58, 0.58, 0.2, 16), teal if by > 2.0 else gold, Vector3(x, by, 0), g)
		_part(sc._cyl(0.66, 0.5, 0.35, 16), timber, Vector3(x, 8.5, 0), g)
		# iron brackets with hanging lanterns on both faces (attached: bracket arm -> chain -> lantern)
		for face: float in [-1.0, 1.0]:
			var arm := _part(BoxMesh.new(), iron, Vector3(x, 4.5, face * 0.95), g)
			(arm.mesh as BoxMesh).size = Vector3(0.09, 0.09, 1.1)
			var brace := _part(BoxMesh.new(), iron, Vector3(x, 4.2, face * 0.72), g)
			(brace.mesh as BoxMesh).size = Vector3(0.06, 0.06, 0.8)
			brace.rotation.x = face * 0.75
			_part(sc._cyl(0.015, 0.015, 0.36, 5), iron, Vector3(x, 4.28, face * 1.38), g)
			var lan := decor("lantern", Vector3(x, 4.1 - 0.37 * 2.4, face * 1.38), 0.0, false, g, 2.4)
			if lan == null:
				var orb := SphereMesh.new()
				orb.radius = 0.22
				orb.height = 0.5
				_part(orb, glow, Vector3(x, 3.75, face * 1.38), g)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.72, 0.42)
			l.omni_range = 9.0
			l.light_energy = 0.0
			l.visible = false
			l.position = Vector3(x, 3.7, face * 1.38)
			g.add_child(l)
			sc._lamps.append(l)
		decor("ivy_wall", Vector3(x, 1.0, -0.56), 0.0, false, g, 1.5)
		decor("ivy_wall", Vector3(x, 1.0, 0.56), PI, false, g, 1.5)
		var wp := g.to_global(Vector3(x, 0, 0))
		sc._add_cylinder(wp, 1.0, 8.0)
		sc.light_pool(g.to_global(Vector3(x, 0, 1.6)), 3.6)
		sc.light_pool(g.to_global(Vector3(x, 0, -1.6)), 3.6)
	# beams
	var tie := _part(BoxMesh.new(), timber, Vector3(0, 7.9, 0), g)
	(tie.mesh as BoxMesh).size = Vector3(half * 2.0 + 2.4, 0.5, 0.56)
	var lintel := _part(BoxMesh.new(), timber, Vector3(0, 8.95, 0), g)
	(lintel.mesh as BoxMesh).size = Vector3(half * 2.0 + 3.6, 0.6, 0.72)
	for ex: float in [-1.0, 1.0]:
		for bx: float in [half * 0.45, half, half + 1.45]:
			var strut := _part(BoxMesh.new(), timber, Vector3(ex * bx, 8.42, 0), g)
			(strut.mesh as BoxMesh).size = Vector3(0.26, 0.6, 0.4)
		var endcap := _part(BoxMesh.new(), teal, Vector3(ex * (half + 1.83), 8.95, 0), g)
		(endcap.mesh as BoxMesh).size = Vector3(0.1, 0.66, 0.78)
	# bowed arch under the tie beam (9 short segments)
	var prev := Vector3(-half + 0.4, 6.1, 0)
	for i in range(1, 10):
		var t := i / 9.0
		var cur := Vector3(lerpf(-half + 0.4, half - 0.4, t), 6.1 + sin(t * PI) * 1.35, 0)
		var seg := _part(BoxMesh.new(), plank, (prev + cur) * 0.5, g)
		(seg.mesh as BoxMesh).size = Vector3(prev.distance_to(cur) + 0.06, 0.3, 0.38)
		seg.rotation.z = atan2(cur.y - prev.y, cur.x - prev.x)
		prev = cur
	# little shingled roof over the lintel
	for face: float in [-1.0, 1.0]:
		var slab := _part(BoxMesh.new(), roof, Vector3(0, 9.72, face * 0.62), g)
		(slab.mesh as BoxMesh).size = Vector3(half * 2.0 + 4.4, 0.16, 1.6)
		slab.rotation.x = face * 0.6
	var ridge := _part(sc._cyl(0.14, 0.14, half * 2.0 + 4.6, 8), timber, Vector3(0, 10.2, 0), g)
	ridge.rotation.z = PI * 0.5
	for ex: float in [-1.0, 1.0]:
		var fin := SphereMesh.new()
		fin.radius = 0.2
		fin.height = 0.4
		_part(fin, gold, Vector3(ex * (half + 2.35), 10.2, 0), g)
	# emblem: a carved home (house + heart of flame) in a golden ring, hung from the tie beam on both faces
	var ring := TorusMesh.new()
	ring.inner_radius = 0.66
	ring.outer_radius = 0.84
	var rm := _part(ring, gold, Vector3(0, 6.95, 0), g)
	rm.rotation.x = PI * 0.5
	var disc := _part(sc._cyl(0.66, 0.66, 0.1, 24), cream, Vector3(0, 6.95, 0), g)
	disc.rotation.x = PI * 0.5
	for face: float in [-1.0, 1.0]:
		var hb := _part(BoxMesh.new(), teal, Vector3(0, 6.8, face * 0.08), g)
		(hb.mesh as BoxMesh).size = Vector3(0.56, 0.4, 0.06)
		var hr := PrismMesh.new()
		hr.size = Vector3(0.78, 0.36, 0.06)
		_part(hr, roof, Vector3(0, 7.18, face * 0.08), g)
		var fl := SphereMesh.new()
		fl.radius = 0.1
		fl.height = 0.26
		_part(fl, glow, Vector3(0, 6.76, face * 0.12), g)
	for cx: float in [-0.3, 0.3]:
		_part(sc._cyl(0.02, 0.02, 0.2, 5), iron, Vector3(cx, 7.72, 0), g)
	# cloth pennants along the tie beam
	var cols := [Color("d9737a"), Color("f4e8cf"), Color("5fa8a0"), Color("e2b04a")]
	var k := 0
	var px := -half + 0.75
	while px < half - 0.7:
		if absf(px) > 1.05:
			var pn := PrismMesh.new()
			pn.size = Vector3(0.34, 0.62, 0.03)
			var pm := _part(pn, _toon(cols[k % cols.size()]), Vector3(px, 7.33 - (0.0 if k % 2 == 0 else 0.07), 0), g)
			pm.rotation.z = PI
			k += 1
		px += 0.44
	# flagstone apron through the gate
	var apron := _part(BoxMesh.new(), _stand_mat("flagstone", Color(1, 1, 1), Color(0.7, 0.66, 0.6)), Vector3(0, -0.04, 0), g)
	(apron.mesh as BoxMesh).size = Vector3(half * 2.0 - 1.9, 0.18, 7.0)

## The Visiting Board for home plots (design v12): a notice board dressed with a lantern, a mailbox and flowers.
## Home team: `var b := WorldVillage.build_visiting_board(); parent.add_child(b)`; origin at the base, front faces -Z.
static func build_visiting_board() -> Node3D:
	var holder := Node3D.new()
	holder.name = "VisitingBoard"
	var pieces := [[ENV + "notice_board.glb", Vector3.ZERO, 0.0, 1.15], [DECOR + "lantern_post.glb", Vector3(-2.3, 0, 0.1), 0.0, 1.0],
		[DECOR + "mailbox.glb", Vector3(2.2, 0, -0.1), 0.0, 1.0], [DECOR + "flower_pot.glb", Vector3(-1.4, 0, -0.7), 0.6, 1.0],
		[DECOR + "flower_pot_yellow.glb", Vector3(1.4, 0, -0.75), 1.9, 1.0], [DECOR + "flowers_wild.glb", Vector3(0, 0, 0.9), 0.0, 1.2],
		[DECOR + "stepping_stones.glb", Vector3(0, 0, -2.4), 0.0, 1.0]]
	for pc in pieces:
		if not ResourceLoader.exists(pc[0]):
			continue
		var n: Node3D = (load(pc[0]) as PackedScene).instantiate()
		n.position = pc[1]
		n.rotation.y = pc[2]
		n.scale = Vector3.ONE * float(pc[3])
		holder.add_child(n)
		Lookdev.apply(n, "default")
	return holder

func _forest_cabin() -> void:
	var cp := FOREST_CABIN
	cp.y = gen.height_at(cp.x, cp.z)
	var poly: PackedVector2Array = gen.path_polylines[TerrainGen.PATHS.keys().find("forest")]
	var near := poly[0]
	for q in poly:
		if q.distance_to(Vector2(cp.x, cp.z)) < near.distance_to(Vector2(cp.x, cp.z)):
			near = q
	var toward := Vector3(near.x, 0, near.y)
	var n := _building("cottage_tall", "building_home_A_green", cp, toward)
	var d := Vector3(toward.x - cp.x, 0, toward.z - cp.z).normalized()
	var depth := _scene_aabb(n).size.z * n.scale.z
	_mark("forest_cabin_door", cp + d * (depth * 0.5 + 1.2))
	_mark("forest_cabin_inside", cp)
	buildings.append({"role": "forest_cabin", "model": "cottage_tall", "pos": cp, "face": atan2(d.x, d.z), "depth": depth})

# ------------------------------------------------------------------------------------------ quest landmarks
func _waystones() -> void:
	var stone := sc._stone_mat(0.85)
	for key in WAYSTONES:
		var p: Vector3 = WAYSTONES[key]
		p.y = gen.height_at(p.x, p.z)
		var ws := decor("waystone", p, _rng.randf() * TAU)
		var mi: Node3D = ws
		if ws == null:
			mi = _part(WorldMeshes.boulder(1), stone, p)
			mi.scale = Vector3(0.9, 1.6, 0.7)
			mi.rotation.y = _rng.randf() * TAU
		var m := _glow_mat(Color(1.0, 0.5, 0.2), 0.15)
		var socket := SphereMesh.new()
		socket.radius = 0.12
		socket.height = 0.24
		_part(socket, m, p + Vector3(0, 0.95, 0) + Vector3(sin(mi.rotation.y), 0, cos(mi.rotation.y)) * 0.28)
		waystone_mats[key] = m
		sc._add_cylinder(p, 0.5, 1.2)
		_mark(key, p + Vector3(1.4, 0, 0))
		# settle it into the ground: small rocks, glow mushrooms and flowers at the foot
		var foot := ["rock_small", "flowers_blue", "mushrooms_glow", "rock_small", "flowers_white", "grass_tuft", "grass_tuft"]
		for k in foot.size():
			var fa := TAU * k / foot.size() + _rng.randf() * 0.5
			if absf(wrapf(fa, -PI, PI)) < 0.45:
				continue          # keep the marker side (east) open
			var fpos := p + Vector3(cos(fa), 0, sin(fa)) * _rng.randf_range(0.75, 1.3)
			fpos.y = gen.height_at(fpos.x, fpos.z) - 0.03
			decor(foot[k], fpos, _rng.randf() * TAU, false, null, _rng.randf_range(0.8, 1.2))

## Quests: light a waystone's ember socket.
func set_waystone_lit(stone_name: String, lit: bool) -> void:
	if waystone_mats.has(stone_name):
		(waystone_mats[stone_name] as StandardMaterial3D).emission_energy_multiplier = 3.5 if lit else 0.15

## An enormous hollow oak you can step inside, with a tiny candle shrine.
func _hollow_oak() -> void:
	var c := HOLLOW_OAK
	c.y = gen.height_at(c.x, c.z)
	var ho := decor("hollow_oak", c, face_yaw(c, c + Vector3(1, 0, 0)))
	if ho:
		# ring collider with an opening facing +X
		for i in 10:
			var a := TAU * i / 10.0
			if absf(wrapf(a, -PI, PI)) < 0.5:
				continue
			sc._add_cylinder(c + Vector3(cos(a), 0, sin(a)) * 2.8, 0.7, 7.0)
		_hollow_oak_candles(c)
		_mark("secret_hollow_oak", c)
		_mark("hollow_oak_entrance", c + Vector3(4.5, 0, 0))
		return
	var bark := _toon(Color(0.42, 0.3, 0.21))
	for i in 9:
		var a := TAU * i / 9.0
		if i == 0:
			continue          # the opening
		var p := c + Vector3(cos(a), 0, sin(a)) * 2.6
		var seg := _part(sc._cyl(0.55, 0.95, 9.0, 8), bark, p + Vector3(0, 4.3, 0))
		seg.rotation = Vector3(sin(a) * 0.08, 0, -cos(a) * 0.08)
		sc._add_cylinder(p, 0.8, 8.0)
	for k in 5:
		var a := TAU * k / 5.0
		var root_m := _part(sc._cyl(0.25, 0.55, 3.0, 6), bark, c + Vector3(cos(a), 0, sin(a)) * 3.6 + Vector3(0, 0.4, 0))
		root_m.rotation = Vector3(sin(a) * 1.2, 0, -cos(a) * 1.2)
	var fol := sc._bush_material_plain()
	for k in 7:
		var a := TAU * k / 7.0
		var cm := _part(WorldMeshes.bush(k % 3), fol, c + Vector3(cos(a) * 3.0, 8.5 + _rng.randf() * 1.5, sin(a) * 3.0))
		cm.scale = Vector3.ONE * _rng.randf_range(4.0, 5.5)
	var top := _part(WorldMeshes.bush(1), fol, c + Vector3(0, 10.0, 0))
	top.scale = Vector3.ONE * 6.0
	_hollow_oak_candles(c)
	_mark("secret_hollow_oak", c)
	_mark("hollow_oak_entrance", c + Vector3(4.0, 0, 0))

func _hollow_oak_candles(c: Vector3) -> void:
	var cm2 := _glow_mat(Color(1.0, 0.8, 0.45), 2.0)
	night_mats.append(cm2)
	for k in 5:
		var cp := c + Vector3(_rng.randf_range(-0.8, 0.8), 0.0, _rng.randf_range(-0.8, 0.8)) + Vector3(-0.8, 0, 0)
		_part(sc._cyl(0.04, 0.04, 0.18 + k * 0.03, 6), _toon(Color(0.96, 0.92, 0.82)), cp + Vector3(0, 0.1, 0))
		var flame := SphereMesh.new()
		flame.radius = 0.035
		flame.height = 0.09
		_part(flame, cm2, cp + Vector3(0, 0.24 + k * 0.03, 0))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.omni_range = 4.0
	l.light_energy = 0.8
	l.position = c + Vector3(-0.8, 0.8, 0)
	root.add_child(l)

## A ring of broken pillars on top of the meadow hill that glows faintly at night.
func _starfall_ruin() -> void:
	var c := STARFALL
	c.y = gen.height_at(c.x, c.z)
	var stone: Material = sc._stone_mat(0.6)
	if stone is ShaderMaterial:
		stone = (stone as ShaderMaterial).duplicate()
		stone.set_shader_parameter("use_vertex_color", false)
		stone.set_shader_parameter("albedo", Color(0.76, 0.73, 0.7))
	var rune := _glow_mat(Color(0.55, 0.75, 1.0), 0.2)
	night_mats.append(rune)
	for i in 9:
		var a := TAU * i / 9.0
		var p := Vector3(c.x + cos(a) * 6.0, 0, c.z + sin(a) * 6.0)
		p.y = gen.height_at(p.x, p.z)
		var h: float = [3.2, 1.4, 2.6, 0.9, 3.4, 2.0, 1.2, 2.9, 1.7][i]
		var col := _part(sc._cyl(0.38, 0.45, h, 12), stone, p + Vector3(0, h * 0.5 - 0.1, 0))
		col.rotation = Vector3(_rng.randf_range(-0.08, 0.08), 0, _rng.randf_range(-0.08, 0.08))
		var band := _part(sc._cyl(0.47, 0.47, 0.12, 12), rune, p + Vector3(0, minf(h - 0.3, 1.2), 0))
		band.name = "Rune"
		sc._add_cylinder(p, 0.45, h)
	decor("ruin_arch", c + Vector3(0, 0, -6.5), 0.0, true)
	var slab := _part(WorldMeshes.boulder(2), stone, c)
	slab.scale = Vector3(3.0, 0.6, 3.0)
	var star := SphereMesh.new()
	star.radius = 0.3
	star.height = 0.6
	_part(star, rune, c + Vector3(0, 0.6, 0))
	_mark("secret_starfall_ruin", c + Vector3(2.0, 0, 0))
	sc.spawns.occupy(c.x, 0, c.z, 7.5)

func _chat_spots() -> void:
	var spots := CHAT_SPOTS
	for i in spots.size():
		_mark("chat_spot_%d" % (i + 1), spots[i])

## Called every frame by WorldScenery with the smooth night factor.
func update(nf: float, delta: float, wind: float) -> void:
	for m in night_mats:
		m.emission_energy_multiplier = 0.25 + nf * 2.5
	if windmill_blades:
		windmill_blades.rotate_object_local(Vector3(0, 0, 1), delta * (0.35 + wind * 1.2))
