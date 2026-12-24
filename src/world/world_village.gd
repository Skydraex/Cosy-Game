class_name WorldVillage
extends RefCounted
## The village hub: Lookdev's storybook buildings around the cobbled plaza (fallback: KayKit), the Great
## Hearth at the centre, well, benches, lamp posts, tavern patio, herb garden, carpenter's yard, picnic lawn,
## playground swing, village gate, fishing hut + pier, waystones, the hollow oak and the starfall ruin.
## Produces `buildings` and `markers` for WorldBuilder.

const ENV := "res://assets/custom/environment/buildings/"
const KK := "res://assets/kaykit/medieval/buildings/"
const PROPS := "res://assets/kaykit/medieval/decoration/props/"

## v0.2.1 village plan (ENV_BRIEF §3.3, AD round 65): five buildings face the fountain from 16.5-17 m with the five roads
## between them as streets; the rest line two streets (the south arrival street and the west street to the Home Gate).
## Plaza: [angle_deg (atan2 z,x) of the front, front radius, facing jitter (deg), model, role, kaykit fallback]
const PLAZA_PLAN := [
	[52.75, 16.5, -6.0, "bakery", "bakery", "building_home_B_yellow"],
	[130.0, 16.8, 5.0, "florist", "home_2", "building_home_B_green"],
	[197.5, 17.0, -4.0, "general_store", "market", "building_market_yellow"],
	[270.0, 16.5, 0.0, "library", "library", "building_church_blue"],
	[343.0, 17.0, 6.0, "tailor", "home_1", "building_home_A_blue"],
]
## Streets: [model, role, kaykit fallback, front (door) point, facing]. Fronts stand 4.5 m from the road centre (9 m streets).
const STREET_PLAN := [
	["tavern", "tavern", "building_tavern_yellow", Vector3(-8.4, 0, 39.2), Vector3(0.983, 0, 0.184)],
	["blacksmith", "smithy", "building_blacksmith_red", Vector3(1.9, 0, 32.8), Vector3(-0.983, 0, -0.184)],
	["carpenter", "home_3", "building_lumbermill_yellow", Vector3(-33.0, 0, 1.6), Vector3(0, 0, 1)],
	["cottage_thatch", "home_6", "building_home_B_blue", Vector3(-30.0, 0, 11.0), Vector3(0, 0, -1)],
	["cottage_rose", "home_5", "building_home_A_red", Vector3(-39.0, 0, 11.0), Vector3(0, 0, -1)],      # 2 m alley to the thatched cottage (wall-slide test)
]
## Legacy ring (v0.2), kept only because tests/interiors_lab.gd builds its isolated lab from it. The village uses the plans above.
const RING := [
	[30.0, 30.0, "tailor", "home_1", "building_home_A_blue"], [54.0, 31.5, "florist", "home_2", "building_home_B_green"],
	[79.0, 32.5, "carpenter", "home_3", "building_lumbermill_yellow"], [113.0, 30.0, "bakery", "bakery", "building_home_B_yellow"],
	[140.0, 33.0, "tavern", "tavern", "building_tavern_yellow"], [196.0, 31.0, "blacksmith", "smithy", "building_blacksmith_red"],
	[246.0, 34.5, "general_store", "market", "building_market_yellow"], [272.0, 29.5, "cottage_rose", "home_5", "building_home_A_red"],
	[296.0, 30.0, "cottage_thatch", "home_6", "building_home_B_blue"], [328.0, 35.0, "library", "library", "building_church_blue"],
]
## Radius of the cobbled plaza (terrain shader, foliage keep-out and footstep surface all read this).
const PLAZA_R := 16.0      # v0.2.1: paving runs up to the facades (fronts at 16.5-17 m)
## Fountain dais (one level change, AD r65): two 0.18 m steps; the fountain stands on top.
const DAIS_R := [7.4, 6.3]
const DAIS_STEP := 0.18
## v0.2 (owner P15): the big fountain is the heart of the plaza.
const FOUNTAIN_SCALE := 1.45
## SPEC v35 / P84: the square is composed wedge by wedge. Ten 3 m walking lines (the five shop doors and the five roads)
## run from the fountain dais to the plaza edge; every landmark owns one wedge between two of them, with breathing room.
## Angles are polar degrees (atan2(z, x); 90 = south, the arrival street). See team/review/village_square_v35_plan.png.
const HEARTH_POS := Vector3(-5.02, 0, -12.42)   # polar(248, 13.4): NW wedge, forest road <-> library
const LEDGER_POS := Vector3(-2.06, 0, -14.66)   # polar(262, 14.8): beside the hearth guard on the library side, out of the view line
const HELP_BOARD_POS := Vector3(5.91, 0, -13.79)      # polar(293.2, 15.0): NE wedge, library <-> quarry road (centre of the 7 m group)
const COMMUNITY_BOARD_POS := Vector3(-4.98, 0, 12.98) # polar(111, 13.9): SW wedge, arrival street <-> florist
const TREE_POS := Vector3(10.57, 0, 6.86)        # polar(33, 12.6): the blossom tree + ring bench, meadow road <-> bakery
const WINDMILL_POS := Vector3(36.0, 0, -21.0)     # AD r87: north of the tailor, sails clear against the sky
const WELL_POS := Vector3(-11.14, 0, 6.70)      # polar(149, 13.0): its own nook, florist <-> west road
const HOLLOW_OAK := Vector3(-107.3, 0, -245.1)
const STARFALL := Vector3(206.2, 0, 187.0)
const WAYSTONES := {"waystone_forest": Vector3(-93.6, 0, -117.1), "waystone_quarry": Vector3(158.2, 0, -118.6),
	"waystone_meadow": Vector3(149.6, 0, 117.6), "waystone_lake": Vector3(-194.9, 0, 138.7)}
const FOREST_CABIN := Vector3(-81.5, 0, -135.9)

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
var _rects: Array = []      # building footprints: [centre Vector2, axis Vector2 (along the front), half width, half depth]
var _roof_mats: Array = []    # [ShaderMaterial, day albedo]: roofs dim towards slate at night (no snow-white roofs under the moon)
var _window_mats: Array = []  # [ShaderMaterial, base emission energy] for window_glow / lantern_glow on Lookdev buildings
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
	_plaza_night_lights()
	_tavern_patio()
	_herb_garden()
	_carpenter_yard()
	_picnic_and_playground()
	_street_steps()
	# the square's own finishing (before the outlying landmarks, so a missing far-away asset can never strip the square)
	_chat_spots()
	_plaza_pockets()
	_shop_fronts()
	_ground_variation()
	_life = VillageLife.new()
	root.add_child(_life)
	_life.setup(_blooms, [_polar(40.0, 18.5), _polar(125.0, 18.0), _polar(205.0, 18.5), _polar(300.0, 18.5), HEARTH_POS + Vector3(0, 0, 3.6)], Layout.SEED + 35)
	_lane_banks()
	_village_gate()
	_fishing_hut()
	_forest_cabin()
	_waystones()
	_hollow_oak()
	_starfall_ruin()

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
		if CALM_ROOFS.has(model):
			_calm_roof(n, model, float(CALM_ROOFS[model]))
		_collect_glow(n)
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
		# P36 (Systems): collide with the real walls (trimesh below eave height), not a box shrunk to 86 %
		if absf(pos.x) > WorldScenery.PLAY_LIMIT or absf(pos.z) > WorldScenery.PLAY_LIMIT \
				or not BuildingCollision.add_wall_collider(n, sc._body_for(pos.x, pos.z)):
			var aabb := _scene_aabb(n)
			sc._add_box(n.transform, aabb, 0.86)
	return n

const BuildingCollision = preload("res://src/world/building_collision.gd")   # P36 (Systems)
const DECOR := "res://assets/custom/environment/decor/"

## Lookdev decor piece (front -Z) facing `yaw` (radians, rotation.y). Null when the file is missing.
func decor(item: String, pos: Vector3, yaw: float, collide := false, parent: Node3D = null, scale := 1.0) -> Node3D:
	var path := DECOR + item + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos - Vector3(0, SUNK_BASE.get(item, 0.0) * scale, 0)
	n.rotation.y = yaw
	n.scale = Vector3.ONE * scale
	(parent if parent else root).add_child(n)
	Lookdev.apply(n, "default")
	if item in NO_SHADOW_DECOR:
		for gi in n.find_children("*", "GeometryInstance3D", true, false):
			(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if collide:
		sc._add_box(n.transform, _scene_aabb(n), 0.9)
	return n

## Decor whose mesh base is authored above its origin (they floated): sit them down by that much (times scale).
const SUNK_BASE := {"sack": 0.17, "sack_pile": 0.17}

## Thin overhead pieces whose shadows became long hairline streaks across the ground at a low sun (owner P4).
const NO_SHADOW_DECOR := ["string_lights", "lantern_row", "bunting", "iron_railing", "fence", "fence_picket", "lantern", "signpost"]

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
	VillageInteriors.reset()
	for e in PLAZA_PLAN:
		var front := _polar(e[0], e[1])
		var facing := (-front).normalized().rotated(Vector3.UP, deg_to_rad(e[2]))
		_place_plan(e[3], e[4], e[5], front, facing)
	for e in STREET_PLAN:
		_place_plan(e[0], e[1], e[2], e[3], (e[4] as Vector3).normalized())
	# v0.2.2 lanes: cottages on flat pads along the meadow and quarry roads, beyond their terrace banks (TerrainGen.lane_slots)
	for sl in gen.lane_slots:
		_place_plan(String(sl.model), String(sl.role), "building_home_A_blue", sl.front, (sl.facing as Vector3).normalized())
	if OS.get_cmdline_user_args().has("--world-timing"):
		_check_overlaps()
	# role-specific spots (walk-in buildings bring their own, see _place_plan)
	var t: Dictionary = _b("tavern")
	if not t.is_empty() and not t.has("interior"):
		var f: Vector3 = t.facing
		var side := Vector3(f.z, 0, -f.x)
		_mark("tavern_bar", t.pos + f * 1.0)
		_mark("tavern_hearth", t.pos - f * 1.5 + side * 2.0)
		_mark("tavern_back_door", t.pos - f * (float(t.depth) * 0.5 + 1.2))
	var s: Dictionary = _b("smithy")
	if not s.is_empty() and not s.has("interior"):
		var f2: Vector3 = s.facing
		var side2 := Vector3(f2.z, 0, -f2.x)
		_mark("smithy_anvil", s.pos + f2 * (float(s.depth) * 0.5 + 2.4))
		_mark("smithy_forge", s.pos + side2 * 5.5 + f2 * 1.0)
	var bk: Dictionary = _b("bakery")
	if not bk.is_empty():
		_mark("bakery_counter", bk.pos + (bk.facing as Vector3) * (float(bk.depth) * 0.5 + 1.6))
	var lib: Dictionary = _b("library")
	if not lib.is_empty():
		var f3: Vector3 = lib.facing
		var side3 := Vector3(f3.z, 0, -f3.x)
		# tower sits on the model's +X; balcony high up
		var tower: Vector3 = lib.pos + side3 * -4.5
		markers["observatory_deck"] = Vector3(tower.x, gen.height_at(tower.x, tower.z) + 8.5, tower.z)
		yaws["observatory_deck"] = 0.0

## Places one building with its front (door) at `front`, looking along `facing`: a walk-in site from src/interiors when
## Interiors builds that model, else Lookdev's closed building (KayKit fallback). Registers the footprint, door keep-out,
## `<role>_door` / `<role>_inside` markers and the `buildings` entry {role, model, pos (centre), door, facing, face, depth, width}.
func _place_plan(model: String, role: String, fallback: String, front: Vector3, facing: Vector3) -> void:
	var yaw := atan2(facing.x, facing.z)
	if VillageInteriors.handles(model):   # v13 interiors hook: walk-in building instead of the closed shell
		var vb: Node3D = VillageInteriors.build_site(model, atan2(-facing.z, -facing.x), root)
		vb.position = Vector3(front.x, 0.0, front.z)
		vb.rotation.y = yaw                # local +Z looks out of the front door
		var cr: Array = vb.centre_and_radius()
		var depth: float = cr[2]
		var door: Vector3 = vb.door_out_world()
		buildings.append({"role": role, "model": model, "pos": front - facing * (depth * 0.5), "door": front, "facing": facing,
			"face": yaw, "depth": depth, "width": depth, "interior": vb})
		_mark(role + "_door", door, atan2(-facing.x, -facing.z))
		_mark(role + "_inside", vb.door_in_world(), 0.0, true)
		if role == "tavern":
			_mark("tavern_back_door", door, atan2(-facing.x, -facing.z))
		var wm: Dictionary = vb.world_markers()
		for k in wm:
			markers[k] = wm[k][0]
			yaws[k] = wm[k][1]
		for room in vb.footprint_corners():
			var c0 := Vector2((room[0] as Vector3).x, (room[0] as Vector3).z)
			var c1 := Vector2((room[1] as Vector3).x, (room[1] as Vector3).z)
			var c3 := Vector2((room[3] as Vector3).x, (room[3] as Vector3).z)
			var c2 := Vector2((room[2] as Vector3).x, (room[2] as Vector3).z)
			_rects.append([(c0 + c1 + c2 + c3) * 0.25, (c1 - c0).normalized(), c0.distance_to(c1) * 0.5, c0.distance_to(c3) * 0.5, buildings.size() - 1])
		var cc: Vector3 = cr[0]
		sc.spawns.occupy(cc.x, 0, cc.z, float(cr[1]) + 1.0)
		_take(front + facing * 1.2, 2.2)
		return
	# closed Lookdev building: measure it, then put its front edge on `front`
	var probe := _building(model, fallback, Vector3(0, -500, 0), Vector3(0, -500, -10), false)
	var aabb := _scene_aabb(probe)
	var depth := aabb.size.z * probe.scale.z
	var width := aabb.size.x * probe.scale.x
	probe.free()
	var pos := front - facing * (depth * 0.5)
	var n := _building(model, fallback, pos, pos + facing * 10.0)
	var door := front + facing * 1.2
	buildings.append({"role": role, "model": model, "pos": pos, "door": front, "facing": facing, "face": yaw, "depth": depth, "width": width})
	if CHIMNEYS.has(model) and _env(model) != "":
		_chimney_smoke(n, CHIMNEYS[model])
	_mark(role + "_door", door, atan2(-facing.x, -facing.z))
	_mark(role + "_inside", pos + facing * (depth * 0.25))
	var ax := Vector2(facing.z, -facing.x)
	var ac: Vector3 = n.transform * aabb.get_center()     # P84: the footprint follows the model's real (off-centre) bounds
	_rects.append([Vector2(ac.x, ac.z), ax, width * 0.5, depth * 0.5, buildings.size() - 1])
	sc.spawns.occupy(pos.x, 0, pos.z, maxf(width, depth) * 0.5)
	_take(door, 2.0)
	_props_beside(pos, facing, width * 0.5)

## SPEC v35 "lively": the chimney stacks on Lookdev's closed plaza buildings (local top of the stack, model space) and
## soft smoke rising from them, drifting a little with the breeze. The baker's oven smokes most.
const CHIMNEYS := {"bakery": [Vector3(1.32, 13.55, 1.7), 14], "florist": [Vector3(2.2, 11.95, 1.45), 8]}

static var _puff: GradientTexture2D
static func _soft_puff() -> Texture2D:
	if _puff == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_puff = GradientTexture2D.new()
		_puff.gradient = g
		_puff.fill = GradientTexture2D.FILL_RADIAL
		_puff.fill_from = Vector2(0.5, 0.5)
		_puff.fill_to = Vector2(0.5, 0.0)
		_puff.width = 64
		_puff.height = 64
	return _puff

var _smokes: Array = []      # chimney smoke: thinner and smaller at night (AD r87: no white streak across the night sky)

func _smoke_particles(amount: int, col: Color, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = amount
	p.lifetime = 6.0
	p.preprocess = 6.0
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _soft_puff()
	m.disable_receive_shadows = true
	p.material_override = m
	p.direction = Vector3.UP
	p.spread = 8.0
	p.initial_velocity_min = 0.45
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0.16, 0.18, 0.06)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.18
	var g := Gradient.new()
	g.set_color(0, Color(col, 0.0))
	g.add_point(0.12, Color(col, 0.38))
	g.set_color(g.get_point_count() - 1, Color(col.lightened(0.1), 0.0))
	p.color_ramp = g
	var sc2 := Curve.new()
	sc2.add_point(Vector2(0, 0.45))
	sc2.add_point(Vector2(1, 2.0))
	p.scale_amount_curve = sc2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _chimney_smoke(n: Node3D, spec: Array) -> void:
	var p := _smoke_particles(int(spec[1]), Color(0.86, 0.84, 0.82), 1.0)
	p.name = "ChimneySmoke"
	p.position = spec[0]
	n.add_child(p)
	_smokes.append(p)

## Night: the smoke darkens toward the sky colour, thins and stays low (otherwise it glows white in the moonlight).
var _smoke_nf := -1.0
func _night_smoke(nf: float) -> void:
	if absf(nf - _smoke_nf) < 0.05: return
	_smoke_nf = nf
	for p in _smokes:
		var cp := p as CPUParticles3D
		cp.color = Color(1, 1, 1, 1).lerp(Color(0.42, 0.44, 0.52, 0.45), smoothstep(0.15, 0.8, nf))
		cp.scale_amount_min = lerpf(1.0, 0.6, nf)
		cp.scale_amount_max = cp.scale_amount_min
		cp.emitting = nf < 0.5           # AD r92: no smoke ribbon across the night sky
	if _flames and _flames.get_node_or_null("HearthFire"):
		_flames.get_node("HearthFire").set_night(nf)

## True when p is within `margin` of any building footprint except the one just placed (the last rect).
func _near_other_building(p: Vector3, margin: float) -> bool:
	var q := Vector2(p.x, p.z)
	var last := _rects.size() - 1
	for i in _rects.size():
		var r: Array = _rects[i]
		if i == last or (r.size() > 4 and _rects[last].size() > 4 and r[4] == _rects[last][4]):
			continue
		var d: Vector2 = q - (r[0] as Vector2)
		var ax: Vector2 = r[1]
		if absf(d.dot(ax)) < float(r[2]) + margin and absf(d.dot(ax.orthogonal())) < float(r[3]) + margin:
			return true
	return false

## True when (x, z) lies inside a building footprint grown by `margin` metres (scenery and grass keep out).
func in_footprint(x: float, z: float, margin := 0.0) -> bool:
	var q := Vector2(x, z)
	for r in _rects:
		var d: Vector2 = q - (r[0] as Vector2)
		var ax: Vector2 = r[1]
		if absf(d.dot(ax)) < float(r[2]) + margin and absf(d.dot(ax.orthogonal())) < float(r[3]) + margin:
			return true
	return false

## Debug (--world-timing): warn when two building footprints overlap.
func _check_overlaps() -> void:
	for i in _rects.size():
		for j in range(i + 1, _rects.size()):
			var a: Array = _rects[i]
			var b: Array = _rects[j]
			var pa := _rect_poly(a)
			var pb := _rect_poly(b)
			if a.size() > 4 and b.size() > 4 and a[4] == b[4]:
				continue      # rooms of one walk-in building touch by design
			if not Geometry2D.intersect_polygons(pa, pb).is_empty():
				print("[world] footprint overlap: ", a[0], " / ", b[0])

static func _rect_poly(r: Array) -> PackedVector2Array:
	var c: Vector2 = r[0]
	var ax: Vector2 = r[1]
	var ay := ax.orthogonal()
	var hw: float = r[2]
	var hd: float = r[3]
	return PackedVector2Array([c - ax * hw - ay * hd, c + ax * hw - ay * hd, c + ax * hw + ay * hd, c - ax * hw + ay * hd])

func _b(role: String) -> Dictionary:
	for b in buildings:
		if b.role == role:
			return b
	return {}

func _props_beside(pos: Vector3, to_c: Vector3, half_w: float) -> void:
	var side := Vector3(to_c.z, 0, -to_c.x)
	var choices := ["barrel", "crate", "sack", "crate_produce", "basket_apples", "bucket", "barrel_water", "crate_stack", "sack_pile"]
	for s: float in [-1.0, 1.0]:
		if _rng.randf() < 0.3:
			continue
		var anchor := pos + side * s * (half_w + 1.4) + to_c * _rng.randf_range(0.5, 2.5)
		for k in _rng.randi_range(1, 3):
			var p := anchor + Vector3(_rng.randf_range(-0.9, 0.9), 0, _rng.randf_range(-0.9, 0.9))
			p.y = gen.height_at(p.x, p.z)
			var m: String = choices[_rng.randi() % choices.size()]
			if _near_other_building(p, 1.4) or in_footprint(p.x, p.z, 0.95):
				continue       # keep alleys between buildings walkable (wall-slide test), and never inside a wall
			if not _free(p, 0.75):
				continue       # P84: never into a landmark, a walking line or another prop
			_take(p, 0.75)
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
## The Great Hearth: Lookdev's ceremonial brazier (a ring of mossy stones round an ember bowl), the Hearthlight story's
## centrepiece: the main quest rekindles it (set_hearth_level). SPEC v35 / P84: it owns the NW wedge, with the Hearthlight
## Ledger at its library side and a carved plaque in front that says what it is. Its collider is a solid drum taller than
## anyone can jump (2.2 m), and nothing you can stand on is within a running jump of the fire.
var hearth_flame: Node3D
var fountain_water: Node3D     # always shown (AD r99): the rim jets' arcs; restoration `plaza_fountain` only adds a glow
var _hearth_centre := HEARTH_POS

func hearth_centre() -> Vector3:
	return _hearth_centre

func well_centre() -> Vector3:
	return WELL_POS

func _hearth() -> void:
	var c := Vector3(HEARTH_POS.x, gen.height_at(HEARTH_POS.x, HEARTH_POS.z), HEARTH_POS.z)
	var to_centre := (Vector3.ZERO - c).normalized()      # the standing side faces the fountain
	var yaw := face_yaw(c, Vector3.ZERO)
	var holder := Node3D.new()
	holder.name = "GreatHearth"
	holder.position = c
	holder.rotation.y = yaw
	_square().add_child(holder)
	# AD r87: the brazier names the game. A dressed-stone fire bowl on a plinth inside Lookdev's planted guard ring, with a
	# real fire (layered flame cards, embers, a little smoke, heat haze, a flickering warm light pool), not a cone + gazebo.
	var ring_r := HEARTH_GUARD_R
	var guard := decor("hearth_guard", Vector3.ZERO, 0.0, false, holder, HEARTH_GUARD_SCALE)
	if guard:
		guard.name = "HearthGuard"
	_fire_bowl(holder)
	_hearth_fx()
	# collision: the guard ring is 1.6 m (its own -colonly shape); one solid drum over the bowl area, 2.6 m tall, so nothing
	# can be jumped from into the fire (owner P84)
	sc._add_cylinder(c, ring_r - 0.1, 2.6)
	sc.spawns.occupy(c.x, 0, c.z, ring_r + 0.6)
	_hearth_plaque(c + to_centre * (ring_r + 0.5), yaw)
	_mark("hearth_shrine", c + to_centre * (ring_r + 1.4) + Vector3(-to_centre.z, 0, to_centre.x) * 0.9, atan2(-to_centre.x, -to_centre.z))
	_mark("great_hearth", c + to_centre * (ring_r + 1.4) + Vector3(-to_centre.z, 0, to_centre.x) * 0.9, atan2(-to_centre.x, -to_centre.z))
	_mark("plaza_centre", Vector3(0, 0, 8.6))
	_mark("lantern_gathering", Vector3(0, 0, 8.6))
	# the Hearthlight Ledger lectern (Quests spawns it at this marker) stands beside the guard ring on the library side,
	# out of the line of sight from the square; its reader faces the fountain
	_mark("hearth_ledger", LEDGER_POS, face_yaw(LEDGER_POS, Vector3.ZERO))

const HEARTH_GUARD_SCALE := 0.92
const HEARTH_GUARD_R := 3.31 * 0.92         # outer radius of Lookdev's hearth_guard ring at that scale
var _flames: Node3D
var _flame_mats: Array = []
const HEARTH_FIRE := preload("res://src/lookdev/hearth_fire.gd")

## Stone plinth + fire bowl with logs, glowing coals and seven layered flame cards.
func _fire_bowl(holder: Node3D) -> void:
	var stone := _stand_mat("stone_foundation", Color(0.95, 0.92, 0.88), Color(0.66, 0.6, 0.55))
	var dark := _toon(Color(0.27, 0.23, 0.21))
	if decor("fire_bowl", Vector3.ZERO, 0.0, false, holder) != null:
		pass       # Props' carved bowl (r 1.3 m, rim at 0.85 m) replaces the code-built plinth + bowl
	else:
		_code_bowl(holder, stone, dark)
	_bowl_fill(holder, dark)

func _code_bowl(holder: Node3D, stone: Material, dark: Material) -> void:
	var _n_plinth := _part(sc._cyl(1.05, 1.2, 0.32, 28), stone, Vector3(0, 0.16, 0), holder)
	_n_plinth.name = "Plinth"
	var _n_bowl := _part(sc._cyl(1.3, 0.85, 0.5, 28), stone, Vector3(0, 0.57, 0), holder)
	_n_bowl.name = "Bowl"
	var rim := TorusMesh.new()
	rim.inner_radius = 1.12
	rim.outer_radius = 1.36
	rim.rings = 28
	rim.ring_segments = 8
	var _n_bowlrim := _part(rim, stone, Vector3(0, 0.82, 0), holder)
	_n_bowlrim.name = "BowlRim"

func _bowl_fill(holder: Node3D, dark: Material) -> void:
	var _n_ash := _part(sc._cyl(1.12, 1.12, 0.04, 28), dark, Vector3(0, 0.76, 0), holder)
	_n_ash.name = "Ash"
	var wood := _toon(Color(0.36, 0.24, 0.16))
	for k in 4:
		var log_m := _part(sc._cyl(0.11, 0.13, 1.3, 8), wood, Vector3(0, 0.9, 0), holder)
		log_m.rotation = Vector3(0.35, TAU * k / 4.0 + 0.3, PI * 0.5)
	hearth_mat = _glow_mat(Color(1.0, 0.42, 0.12), 1.6)
	for i in 11:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.05, 0.85)
		var coal := SphereMesh.new()
		coal.radius = _rng.randf_range(0.1, 0.17)
		coal.height = coal.radius * 1.3
		coal.radial_segments = 8
		coal.rings = 4
		_part(coal, hearth_mat, Vector3(cos(a) * r, 0.8, sin(a) * r), holder)
	_flames = Node3D.new()
	_flames.name = "Flames"
	_flames.position = Vector3(0, 0.82, 0)
	holder.add_child(_flames)
	hearth_flame = _flames
	# Lookdev v35 gate: layered flickering flame cards (glow / body / hot core), rising licks, embers, heat shimmer and a
	# small smoke wisp that shrinks at night: src/lookdev/hearth_fire.gd
	var fire := HEARTH_FIRE.new()
	_flames.add_child(fire)
	_flame_mats = fire.flame_mats

## A carved stone plaque at the hearth's front: names it and says what it is for (owner: "unclear what it is").
func _hearth_plaque(p: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	holder.name = "HearthPlaque"
	holder.position = p
	holder.rotation.y = yaw
	_square().add_child(holder)
	var stone := _stand_mat("stone_foundation", Color(1, 1, 1), Color(0.66, 0.6, 0.55))
	var post := _part(BoxMesh.new(), stone, Vector3(0, 0.36, 0), holder)
	(post.mesh as BoxMesh).size = Vector3(0.7, 0.72, 0.22)
	var face := _part(BoxMesh.new(), _toon(Color("8a6a4a")), Vector3(0, 0.58, -0.115), holder)
	(face.mesh as BoxMesh).size = Vector3(0.6, 0.3, 0.02)
	face.name = "PlaqueFace"
	var lbl := Label3D.new()
	# AD r87: plain engraving that fits the face (the old two-line label overflowed the plaque and read as garble at dusk)
	lbl.text = "THE GREAT\nHEARTH"
	lbl.font_size = 40
	lbl.pixel_size = 0.0018
	lbl.line_spacing = -6.0
	lbl.modulate = Color("f3dcaa")
	lbl.outline_size = 0
	lbl.shaded = true
	lbl.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	lbl.position = Vector3(0, 0.58, -0.128)
	lbl.rotation.y = PI      # readable from the front (-Z)
	lbl.double_sided = false
	holder.add_child(lbl)
	var spot: Node3D = load("res://src/world/hearth_plaque.gd").new()
	spot.position = Vector3(0, 0.6, -0.5)
	holder.add_child(spot)
	sc._add_box(holder.transform, AABB(Vector3(-0.35, 0, -0.11), Vector3(0.7, 0.72, 0.22)), 1.0)

func _hearth_fx() -> void:
	var base := Vector3(HEARTH_POS.x, gen.height_at(HEARTH_POS.x, HEARTH_POS.z), HEARTH_POS.z)
	hearth_light = OmniLight3D.new()
	hearth_light.light_color = Color(1.0, 0.55, 0.22)
	hearth_light.omni_range = 9.0
	hearth_light.light_energy = 1.2
	hearth_light.shadow_enabled = false
	hearth_light.position = base + Vector3(0, 1.9, 0)
	root.add_child(hearth_light)      # (no light-pool quad: the flickering OmniLight lights the cobbles; the 10 m pool quad read as a lit rectangle)
	# (embers: HearthFire, inside the bowl)

## Rekindle progress for the main quest: 0 = embers, 1 = roaring hearth.
## The hearth's fire and lantern glass were authored at emissive strength 4-5 and blew out to a white blob under the
## filmic tonemap (AD r63-66). Give this prop its own copies capped at `cap`, with a deeper orange so the fire reads as flame.
func _tame_glow(n: Node, cap: float) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var mat := m.get_surface_override_material(si)
			if mat == null:
				mat = m.mesh.surface_get_material(si)
			if mat is ShaderMaterial and ("glow" in String(mat.resource_name)):
				var own := (mat as ShaderMaterial).duplicate() as ShaderMaterial
				var e = own.get_shader_parameter("emission_energy")
				own.set_shader_parameter("emission_energy", minf(float(e) if e != null else cap, cap))
				if "fire" in String(mat.resource_name):
					own.set_shader_parameter("emission", Color(1.0, 0.42, 0.1))
					own.set_shader_parameter("albedo", Color(1.0, 0.5, 0.16))
				m.set_surface_override_material(si, own)
			elif mat is StandardMaterial3D and (mat as StandardMaterial3D).emission_enabled:
				var own2 := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				own2.emission_energy_multiplier = minf(own2.emission_energy_multiplier, cap)
				m.set_surface_override_material(si, own2)

var _hearth_level := 0.5
var _flicker_t := 0.0
func set_hearth_level(level: float) -> void:
	_hearth_level = clampf(level, 0.0, 1.0)
	if hearth_mat:
		hearth_mat.emission_energy_multiplier = lerpf(1.3, 3.0, _hearth_level)
	if hearth_flame:
		hearth_flame.scale = Vector3.ONE * lerpf(0.75, 1.25, _hearth_level)   # even the embers stage reads as a living fire
	if hearth_light:
		hearth_light.omni_range = lerpf(8.0, 14.0, _hearth_level)

## Called from update(): the hearth light flickers (two incommensurate sines + jitter), stronger at night.
func _hearth_flicker(nf: float, delta: float) -> void:
	if hearth_light == null: return
	_flicker_t += delta
	var f := 0.82 + 0.1 * sin(_flicker_t * 7.3) + 0.06 * sin(_flicker_t * 13.1 + 1.7) + 0.04 * sin(_flicker_t * 23.0)
	hearth_light.light_energy = lerpf(0.9, 2.4, _hearth_level) * lerpf(0.6, 1.0, nf) * f

## The well (SPEC v35 / P84: it was "plopped" on the cobbles through a bush). Its own nook in the SW wedge, facing the
## fountain, with a bucket, a lantern post and a little planting behind. The farm reads marker `well` to refill the can.
## Collision is one solid drum up to the roof: you walk round it, you can't hop onto the rim or drop into the shaft.
func _well() -> void:
	var c := Vector3(WELL_POS.x, gen.height_at(WELL_POS.x, WELL_POS.z), WELL_POS.z)
	var to_c := Vector3(-c.x, 0, -c.z).normalized()
	var side := Vector3(-to_c.z, 0, to_c.x)
	var path := _env("well")
	var n: Node3D
	if path != "":
		n = (load(path) as PackedScene).instantiate()
		n.rotation.y = face_yaw(c, Vector3.ZERO)
		Lookdev.apply(n, "building")
		_calm_roof(n, "well", 0.35)          # AD r87: the teal roof was the most saturated thing in the square
	else:
		n = (load("%syellow/building_well_yellow.gltf" % KK) as PackedScene).instantiate()
		n.rotation.y = atan2(to_c.x, to_c.z)
		n.scale = Vector3.ONE * 6.5
	n.name = "Well"
	n.position = c
	_square().add_child(n)
	sc._add_cylinder(c, 1.55, 3.6)
	sc.spawns.occupy(c.x, 0, c.z, 2.5)
	_mark("well", c + to_c * 2.4, atan2(-to_c.x, -to_c.z))
	decor("bucket", c + to_c * 1.75 + side * 1.15, 0.7, false, _square())
	var lp := _polar(160.0, 14.7)
	lp.y = gen.height_at(lp.x, lp.z)
	var post := decor("lantern_post", lp, face_yaw(lp, c) + PI * 0.5, false, _square())
	if post:
		sc._add_cylinder(lp, 0.2, 2.4)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.76, 0.46)
		l.omni_range = 6.0
		l.light_energy = 0.0
		l.visible = false
		l.position = Vector3(0.8, 2.1, 0)
		post.add_child(l)
		sc._lamps.append(l)
		sc.light_pool(lp, 3.0)
	_take(lp, 0.7)
	for q in [[c - to_c * 2.35 + side * 1.25, "flowers_blue", 1.0], [c - to_c * 2.25 - side * 1.4, "flowers_white", 1.0]]:
		var qp: Vector3 = q[0]
		qp.y = gen.height_at(qp.x, qp.z) - 0.02
		decor(q[1], qp, _rng.randf() * TAU, false, _square(), q[2])
		_bloom(qp + Vector3(0, 0.6, 0))

## One bench (front -Z) at p facing `toward`; `seat` names its NPC seat marker: the exact seat point, yaw = the way the
## sitter faces (model +Z forward, as npc_places reads it).
func _bench_at(p: Vector3, toward: Vector3, seat := "") -> void:
	p.y = gen.height_at(p.x, p.z)
	var yaw := face_yaw(p, toward)
	if decor("bench", p, yaw, true, _square()) == null:
		sc._bench(p, yaw + PI, _square())
	_take(p, 1.0)
	if seat != "":
		var f := Vector3(toward.x - p.x, 0, toward.z - p.z).normalized()
		# Animation: the sitter stands ON the marker and sit_bench_down moves the hips 0.40 m back onto the seat, so the marker
		# is 0.42 m in front of the bench origin (front edge at 0.30 m)
		_mark(seat, p + f * 0.42, atan2(f.x, f.z))
		_seat_spot(seat, f)

## AD r99: players sit on the square's benches too ("E  Sit" at the seat marker; src/world/bench_seat.gd).
func _seat_spot(seat: String, f: Vector3) -> void:
	var sp: Node3D = load("res://src/world/bench_seat.gd").new()
	sp.name = "Seat_" + seat
	_square().add_child(sp)
	sp.position = markers[seat]
	sp.rotation.y = atan2(f.x, f.z)

## SPEC v35 / P84 seating: never a stacked row. Two conversation nooks on the east side (a pair of benches facing each
## other across a 1.6 m gap, a globe lamp and two urns at the outer end) and two single benches on the west side that
## look at the fountain, a lamp behind each. Door topiaries flank the shop doors, clear of the 3 m walking lines.
func _benches() -> void:
	var seat := 1
	for ang: float in [328.0, 358.0]:
		var c := _polar(ang, 13.6)
		var tan := Vector3(-sin(deg_to_rad(ang)), 0, cos(deg_to_rad(ang)))
		for s: float in [-1.0, 1.0]:
			_bench_at(c + tan * 1.1 * s, c, "plaza_bench_%d" % seat)
			seat += 1
		var lp := _polar(ang, 15.2)
		_globe_lamp(lp)
		for s: float in [-1.0, 1.0]:
			var up := _polar(ang, 15.2) + tan * 0.98 * s
			up.y = gen.height_at(up.x, up.z)
			decor("urn_planter", up, 0.0, true, _square())
			_take(up, 0.5)
	for ang: float in [183.0, 212.0]:
		var bp := _polar(ang, 12.9)
		_bench_at(bp, Vector3.ZERO, "plaza_bench_%d" % seat)
		seat += 1
		var tan2 := Vector3(-sin(deg_to_rad(ang)), 0, cos(deg_to_rad(ang)))
		for s: float in [-1.0, 1.0]:
			var pp := bp + tan2 * 1.35 * s + bp.normalized() * 0.1
			pp.y = gen.height_at(pp.x, pp.z)
			decor("bush_flowering" if s < 0.0 else "bush_hydrangea", pp, _rng.randf() * TAU, true, _square(), 0.55)   # AD r87: no more potted cacti
			_bloom(pp + Vector3(0, 0.55, 0))
			_take(pp, 0.35)
		_globe_lamp(_polar(ang, 14.5))
	_plaza_fill()
	# topiary balls flanking every ring building's door (the plaza shops get curated displays instead, see _shop_fronts)
	for b in buildings:
		if not String(b.role).begins_with("home") and not b.role in ["bakery", "tavern", "smithy", "market", "library"]:
			continue
		if SHOP_FRONTS.has(b.role):
			continue
		var f: Vector3 = b.facing
		var side := Vector3(f.z, 0, -f.x)
		var door: Vector3 = (b.door as Vector3) + f * 0.9
		for s2: float in [-1.0, 1.0]:
			var tp3: Vector3 = door + side * s2 * 2.5
			if not in_footprint(tp3.x, tp3.z, 0.3) and _free(tp3, 0.7):
				tp3.y = gen.height_at(tp3.x, tp3.z)
				_topiary(tp3, 0.85)
				_take(tp3, 0.7)

# ------------------------------------------------------------------------------------------ the square (SPEC v35)
var _plaza_used: Array = []        # [Vector2 centre, radius] keep-outs: stations, boards, placed decor
var _lanes: Array = []             # [Vector2 a, Vector2 b, half_width] walking lines that stay open
## Villagers' chat spots: on the open ring walk round the dais, never on a walking line's axis.
const CHAT_SPOTS := [Vector3(9.15, 0, 1.94), Vector3(-9.2, 0, -2.13), Vector3(3.24, 0, -9.08), Vector3(-6.12, 0, 7.29)]
## Width of every walking line (to each shop door and each road), as the polish gate checks it.
const WALK_HALF := 1.5
## Community-goal decorations (SocialWorld) each have their own spot, sized for that piece:
## id -> [position, yaw (front -Z)]. Social places "plaza_unlock_<id>" when the marker exists (else the numbered spots).
const UNLOCK_SPOTS := {
	"plaza_flower_tubs": [Vector3(-12.75, 0, -22.6), 2.24],         # lawn beside the forest road, past the library
	"plaza_lantern_arch": [Vector3(12.5, 0, -22.0), -2.30],         # lawn beside the quarry road, past the library
	"plaza_harvest_cart": [Vector3(7.6, 0, 24.5), PI * 0.5],        # lawn east of the arrival street, by the bakery
	"plaza_bunting": [Vector3(-26.0, 0, 5.25), -1.446],            # across the west road, 2 m past its mouth
	"plaza_fountain_lights": [Vector3(27.3, 0, 7.0), -1.963],      # string lights across the meadow road, lantern post on its south side
}

func _polar(deg: float, r: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(cos(a) * r, 0, sin(a) * r)

func _take(p: Vector3, r: float) -> void:
	_plaza_used.append([Vector2(p.x, p.z), r])

## True when a piece of radius r at p stays clear of stations, boards, walking lines and other pieces.
func _free(p: Vector3, r: float) -> bool:
	var q := Vector2(p.x, p.z)
	for u in _plaza_used:
		if q.distance_to(u[0]) < r + float(u[1]):
			return false
	for lane in _lanes:
		if Geometry2D.get_closest_point_to_segment(q, lane[0], lane[1]).distance_to(q) < r + float(lane[2]):
			return false
	return not in_footprint(p.x, p.z, r)

## Like _free, but a shop display may stand right against its own facade and beside its door's walking line edge:
## only placed pieces and the walking lines count, not the building footprint.
func _free_of_props(p: Vector3, r: float) -> bool:
	var q := Vector2(p.x, p.z)
	for u in _plaza_used:
		if q.distance_to(u[0]) < r + float(u[1]):
			return false
	for lane in _lanes:
		if Geometry2D.get_closest_point_to_segment(q, lane[0], lane[1]).distance_to(q) < r + float(lane[2]):
			return false
	return true

## All square dressing lives under one node, one child per piece (the polish gate reads it that way).
var _square_node: Node3D
func _square() -> Node3D:
	if _square_node == null:
		_square_node = Node3D.new()
		_square_node.name = "Square"
		root.add_child(_square_node)
	return _square_node

## Keep-outs and markers for everything on the square: the walking lines, every landmark's wedge (including the ones
## other teams build at our markers: notice board, Help and Community Boards, Ledger), unlock spots and chat spots.
func _plaza_reserve() -> void:
	var dais_edge: float = DAIS_R[0] + 0.2
	for e in PLAZA_PLAN:      # 3 m lines from the dais to each shop door
		_lanes.append([Vector2(_polar(e[0], dais_edge).x, _polar(e[0], dais_edge).z), Vector2(_polar(e[0], e[1]).x, _polar(e[0], e[1]).z), WALK_HALF])
	for key in TerrainGen.PATHS:       # ... and down each road to its mouth
		var p0: Vector2 = TerrainGen.PATHS[key][0]
		_lanes.append([p0.normalized() * dais_edge, p0, WALK_HALF])
	var stations: Array = [[Layout.SPAWN, 1.2], [Layout.NOTICE_BOARD, 1.6], [WELL_POS, 1.8], [HEARTH_POS, 2.6], [LEDGER_POS, 0.7],
		[TREE_POS, 2.0], [HELP_BOARD_POS, 3.0], [COMMUNITY_BOARD_POS, 2.4]]
	if not VillageInteriors.replaces_outdoor_stations():
		stations.append_array([[Layout.SHOP, 3.6], [Layout.WARDROBE, 2.6], [Layout.WORKBENCH, 2.6], [Layout.COOKING, 2.6]])
	for st in stations:
		_take(st[0], st[1])
	# Social builds the Help Board group (mailbox left, board, Token Stall right: 7.2 m, centred 1 m right of the board)
	# and the Community Board at these markers, front (-Z) to the fountain
	var hy := face_yaw(HELP_BOARD_POS, Vector3.ZERO)
	var hb := HELP_BOARD_POS - Vector3(cos(hy), 0, -sin(hy)) * 1.0
	_mark("help_board", hb, hy)
	_mark("community_board", COMMUNITY_BOARD_POS, face_yaw(COMMUNITY_BOARD_POS, Vector3.ZERO))
	sc.spawns.occupy(HELP_BOARD_POS.x, 0, HELP_BOARD_POS.z, 3.6)
	sc.spawns.occupy(COMMUNITY_BOARD_POS.x, 0, COMMUNITY_BOARD_POS.z, 2.8)
	var post := Vector3(31.0, 0, 20.0)
	_mark("trading_post", post, face_yaw(post, Vector3.ZERO))
	_take(post, 7.0)
	sc.spawns.occupy(post.x, 0, post.z, 6.5)
	var i := 0
	for id in UNLOCK_SPOTS:
		i += 1
		var up: Vector3 = UNLOCK_SPOTS[id][0]
		_mark("plaza_unlock_" + String(id), up, float(UNLOCK_SPOTS[id][1]))
		_mark("plaza_unlock_%d" % i, up, float(UNLOCK_SPOTS[id][1]))
		var ux := Vector3(cos(float(UNLOCK_SPOTS[id][1])), 0, -sin(float(UNLOCK_SPOTS[id][1])))   # the piece's local X
		var x := -3.3
		while x <= 4.3:          # widest unlock: string lights 6.2 m + lantern post at +3.8
			_take(up + ux * x, 1.0)
			sc.spawns.occupy(up.x + ux.x * x, 0, up.z + ux.z * x, 1.2)
			x += 1.2
	for cs in CHAT_SPOTS:
		_take(cs, 0.8)

func _plaza_fill() -> void:
	# the heart of the square: Lookdev's tiered fountain on its two-step dais
	var fp := Vector3(0, DAIS_STEP * 2.0, 0)
	_dais()
	var fnode := decor("fountain_grand", fp, 0.0, false, _square())
	if fnode == null:
		fnode = decor("fountain", fp, 0.0, false, _square(), FOUNTAIN_SCALE)
	if fnode:
		fnode.name = "Fountain"
		fountain_water = fnode.find_child("Water", true, false) as Node3D
		# AD r99: running water whenever it's seen. The model's basin-wall cap (y 0.5) covers its own water disc (y 0.44),
		# so the basin read dry; World's fountain shader lays a clear surface over the cap and dresses the jets' arcs.
		if fountain_water:
			fountain_water.visible = true
			WorldWater.dress_fountain(fountain_water)
		# the basin is a drum 1.25 m above the dais: you can lean on the rim but never hop into the water (P84)
		sc._add_cylinder(fp, 4.75, 1.25)
		sc._add_cylinder(fp, 1.0, 3.0)
		sc.spawns.occupy(0, 0, 0, 7.6)
		_take(Vector3.ZERO, 7.4)
		_mark("fountain", Vector3(0, 0, 8.0), PI)
	_blossom_tree()
	# notice board (Stations builds it at Layout.NOTICE_BOARD): a globe lamp on its south side, a flower drift behind
	_globe_lamp(_polar(83.0, 14.6))
	for q in [[_polar(70.0, 15.3), "flowers_yellow"], [_polar(76.5, 15.4), "flowers_white"]]:
		var qp: Vector3 = q[0]
		if _free(qp, 0.45):
			qp.y = gen.height_at(qp.x, qp.z) - 0.02
			decor(q[1], qp, _rng.randf() * TAU, false, _square())
			_take(qp, 0.45)
			_bloom(qp + Vector3(0, 0.6, 0))
	# the Great Hearth's wedge: two clipped cones behind it frame the brazier against the library
	for ang: float in [241.0, 255.5]:
		var tc := _polar(ang, 15.6)
		if _free(tc, 0.55):
			tc.y = gen.height_at(tc.x, tc.z)
			decor("topiary_cone", tc, _rng.randf() * TAU, true, _square())
			_take(tc, 0.55)
	# south entrance (AD r87): nothing stands in the arrival view; a painted "Hearthvale" welcome board on the lawn to the east
	_welcome_board(Vector3(5.6, 0, 21.2))
	# urn planters at every road mouth, just off the cobbles
	for key in TerrainGen.PATHS:
		var pts: Array = TerrainGen.PATHS[key]
		var p0: Vector2 = pts[0]
		var dir := (pts[1] as Vector2 - p0).normalized()
		var side2 := Vector2(-dir.y, dir.x)
		var mouth := p0 - dir * 3.0
		for sgn: float in [-1.0, 1.0]:
			var up := mouth + side2 * 3.4 * sgn
			var upos := Vector3(up.x, 0, up.y)
			if upos.length() < PLAZA_R + 1.0 or not _free(upos, 0.6):
				continue
			upos.y = gen.height_at(upos.x, upos.z)
			if decor("urn_planter", upos, 0.0, true, _square()) == null:
				decor("stone_bollard", upos, 0.0, true, _square())
			_take(upos, 0.6)

## The blossom tree in the east wedge: a ring bench round the trunk (seat marker `tree_bench`), a stone tree pit with
## flowers inside it, a globe lamp under the canopy's edge. Nothing else stands within its reach.
func _blossom_tree() -> void:
	var tp := Vector3(TREE_POS.x, gen.height_at(TREE_POS.x, TREE_POS.z), TREE_POS.z)
	var tree_path := "res://assets/custom/environment/trees/blossom_tree.glb"
	if ResourceLoader.exists(tree_path):
		var t: Node3D = (load(tree_path) as PackedScene).instantiate()
		t.name = "BlossomTree"
		t.position = tp
		t.rotation.y = 2.2         # the canopy's long side over the ring walk, away from the bakery
		t.scale = Vector3(0.92, 1.18, 0.92)   # AD: canopy lifted over the walking lines (to the tailor / meadow road): underside ~5.9 m
		_square().add_child(t)
		Lookdev.apply(t, "nature")
	sc._add_cylinder(tp, 0.45, 4.0)
	var ring := Node3D.new()
	ring.name = "RingBench"
	ring.position = tp
	_square().add_child(ring)
	var ring_wood: Material = Lookdev.textured("wood_planks", 1.0, Color(1, 1, 1), true) if Lookdev.has_texture_set("wood_planks") else _toon(Color(0.62, 0.43, 0.27))
	# QA v5: four planks of the hexagon, with gaps at 180 and 300 degrees where the ring walk passes the tree (the
	# great hearth -> bakery door and tree bench -> east road legs used to run into the ring)
	for k: int in [0, 1, 2, 4]:
		var a := TAU * k / 6.0
		var dir := Vector3(cos(a), 0, sin(a))
		var seg := _part(BoxMesh.new(), ring_wood, dir * 1.6 + Vector3(0, 0.46, 0), ring)
		(seg.mesh as BoxMesh).size = Vector3(1.75, 0.1, 0.5)
		seg.rotation.y = -a + PI * 0.5
		var leg := _part(sc._cyl(0.06, 0.07, 0.42, 6), _toon(Color(0.3, 0.28, 0.3)), dir * 1.6 + Vector3(0, 0.21, 0), ring)
		leg.name = "Leg"
		# collider per plank, from the inner edge to just past the centre line (r 1.35-1.62): a sitter stands on the
		# 2.0 m marker with the player capsule (r 0.35) clear of it (AD r99 bench sit), and the gaps stay walkable
		var xf := Transform3D(Basis(Vector3.UP, -a + PI * 0.5), tp + dir * 1.485)
		sc._add_box(xf, AABB(Vector3(-0.85, 0, -0.135), Vector3(1.7, 0.5, 0.27)), 1.0)
	var pit := Node3D.new()
	pit.name = "TreePit"
	pit.position = tp
	_square().add_child(pit)
	for k in 10:
		var a := TAU * k / 10.0
		decor("rock_small", Vector3(cos(a), 0, sin(a)) * 0.95 + Vector3(0, -0.05, 0), a, false, pit, 0.5)
	decor("flowers_pink", Vector3(0.62, -0.02, 0.0), 0.0, false, pit, 0.6)
	decor("flowers_white", Vector3(-0.55, -0.02, 0.3), 1.0, false, pit, 0.6)
	sc.spawns.occupy(tp.x, 0, tp.z, 3.0)
	# seats on plank centres, marker = seat centre (r 1.6) + 0.40 along the facing (r96 rule): `tree_bench` (villagers)
	# on the 240-degree plank facing the fountain, `tree_bench_b` (a second seat, so a villager never takes the only one)
	# on the 120-degree plank facing the south street
	for sd in [["tree_bench", 240.0], ["tree_bench_b", 120.0]]:
		var fb := Vector3(cos(deg_to_rad(float(sd[1]))), 0, sin(deg_to_rad(float(sd[1]))))
		_mark(String(sd[0]), tp + fb * 2.0, atan2(fb.x, fb.z))
		_seat_spot(String(sd[0]), fb)
	_globe_lamp(_polar(22.0, 15.4))

func _globe_lamp(gp: Vector3) -> void:
	gp.y = gen.height_at(gp.x, gp.z)
	var g := decor("lamp_globe", gp, face_yaw(gp, Vector3.ZERO), false, _square())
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

## AD r94 (Rendering): the night plaza lost its warmth when the v35 layout dropped the inner globe lamps and the festoons.
## Back as light only, never clutter: bulb strings hung between existing globe lamps, plus a few edge festoons where free.
func _plaza_night_lights() -> void:
	# bulb strings between the paired globe lamps beside the bench pairs (no new posts: the lamps carry them)
	for pair in [[_polar(328.0, 15.2), _polar(358.0, 15.2)], [_polar(183.0, 14.5), _polar(212.0, 14.5)]]:
		_string_lights(_ground(pair[0].x, pair[0].z), _ground(pair[1].x, pair[1].z))
	# a few festoons along the cobble edge, only where both poles fit clear of everything
	for arc in [[42.0, 62.0], [116.0, 128.0], [250.0, 264.0]]:
		var pa := _polar(arc[0], 15.2)
		var pb := _polar(arc[1], 15.2)
		if _free(pa, 0.35) and _free(pb, 0.35) and not in_footprint(pa.x, pa.z, 0.4) and not in_footprint(pb.x, pb.z, 0.4):
			_string_lights(pa, pb)
			_take(pa, 0.45)
			_take(pb, 0.45)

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
		if not _free(p, 1.0 if bush else 0.8):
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
			if not kind.begins_with("grass"):
				_bloom(p + Vector3(0, 0.6 if not bush else 1.0, 0))
			# drifts: one or two companions of the same kind right beside
			if not bush:
				for k in _rng.randi_range(1, 2):
					var q := p + Vector3(_rng.randf_range(-0.9, 0.9), 0, _rng.randf_range(-0.9, 0.9))
					if _free(q, 0.55) and gen.path_dist_at(q.x, q.z) > 2.4:
						decor(kind, q, _rng.randf() * TAU, false, null, _rng.randf_range(0.7, 1.1))

## The fountain's stone dais: two 0.18 m steps of flagstone with a dressed stone kerb (the plaza's level change).
## Collision is a shallow ramp (12 deg), so players and villagers walk up without a step-climb.
func _dais() -> void:
	var flag := _stand_mat("flagstone", Color(1, 1, 1), Color(0.72, 0.66, 0.6))
	var kerb := _stand_mat("stone_foundation", Color(1, 1, 1), Color(0.66, 0.6, 0.55))
	var holder := Node3D.new()
	holder.name = "Dais"
	_square().add_child(holder)
	for i in DAIS_R.size():
		var r: float = DAIS_R[i]
		var top := DAIS_STEP * (i + 1)
		var step := _part(sc._cyl(r, r, top, 64), kerb, Vector3(0, top * 0.5, 0), holder)
		step.name = "DaisStep%d" % i
		var cap := _part(sc._cyl(r - 0.28, r - 0.28, 0.02, 64), flag, Vector3(0, top + 0.005, 0), holder)
		cap.name = "DaisTop%d" % i
	var body := StaticBody3D.new()
	body.name = "Dais"
	body.collision_mask = 0
	root.add_child(body)
	var pts := PackedVector3Array()
	var r_out: float = DAIS_R[0] + 0.25
	var r_in: float = DAIS_R[1] - 0.15
	for k in 32:
		var a := TAU * k / 32.0
		pts.append(Vector3(cos(a) * r_out, 0.0, sin(a) * r_out))
		pts.append(Vector3(cos(a) * r_in, DAIS_STEP * 2.0, sin(a) * r_in))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.add_to_group("world_nav_source")

# ------------------------------------------------------------------------------------------ v35 AD r87 polish
var _blooms: Array = []        # flower tops butterflies settle on
var _life: VillageLife

func _bloom(p: Vector3) -> void:
	_blooms.append(p)

## The arrival welcome board: two timber posts, a painted plank reading HEARTHVALE (both faces), a little roof board,
## flowers at its feet. Stands on the lawn east of the arrival street, out of the arrival camera's centre.
func _welcome_board(p: Vector3) -> void:
	p.y = gen.height_at(p.x, p.z)
	if not _free(p, 1.2):
		return
	var holder := Node3D.new()
	holder.name = "WelcomeBoard"
	holder.position = p
	holder.rotation.y = face_yaw(p, p + Vector3(-0.35, 0, 1.0))     # faces the arrivals coming up the street
	_square().add_child(holder)
	var post_m := _stand_mat("wood_beam", Color(1, 1, 1), Color(0.42, 0.29, 0.19))
	var board_m := _stand_mat("wood_planks", Color(0.86, 0.7, 0.52), Color(0.62, 0.43, 0.27))
	for sx: float in [-0.95, 0.95]:
		_part(sc._cyl(0.07, 0.08, 2.0, 8), post_m, Vector3(sx, 1.0, 0), holder)
	var plank := _part(BoxMesh.new(), board_m, Vector3(0, 1.45, 0), holder)
	(plank.mesh as BoxMesh).size = Vector3(2.1, 0.62, 0.08)
	var cap := _part(BoxMesh.new(), post_m, Vector3(0, 1.82, 0), holder)
	(cap.mesh as BoxMesh).size = Vector3(2.3, 0.07, 0.2)
	for side: float in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = "HEARTHVALE"
		lbl.font_size = 64
		lbl.pixel_size = 0.0024
		lbl.modulate = Color("fbefd2")
		lbl.outline_size = 10
		lbl.outline_modulate = Color("5a3a22")
		lbl.shaded = true
		lbl.double_sided = false
		lbl.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		lbl.position = Vector3(0, 1.47, 0.045 * side)
		lbl.rotation.y = 0.0 if side > 0.0 else PI
		holder.add_child(lbl)
		var sub := Label3D.new()
		sub.text = "~ welcome home ~"
		sub.font_size = 28
		sub.pixel_size = 0.0024
		sub.modulate = Color("f3d9a6")
		sub.shaded = true
		sub.double_sided = false
		sub.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		sub.position = Vector3(0, 1.25, 0.045 * side)
		sub.rotation.y = 0.0 if side > 0.0 else PI
		holder.add_child(sub)
	for q in [[Vector3(-0.6, 0, 0.45), "flowers_pink"], [Vector3(0.55, 0, 0.5), "flowers_yellow"]]:
		var fp: Vector3 = q[0]
		decor(q[1], fp + Vector3(0, -0.02, 0), _rng.randf() * TAU, false, holder, 0.8)
		_bloom(holder.transform * fp + Vector3(0, 0.55, 0))      # (transform math: the village may be built before it is in the tree)
	sc._add_box(holder.transform, AABB(Vector3(-1.05, 0, -0.1), Vector3(2.1, 1.9, 0.2)), 1.0)
	_take(p, 1.2)

## Shop fronts (AD r87): a little curated display beside each plaza door, clear of the 3 m walking lines.
## [role, item list: [model, along-front offset (m, + = right looking out of the door), out from the facade (m), scale]]
const SHOP_FRONTS := {
	"bakery": [["cart", 3.55, 1.2, 0.9], ["basket_apples", -2.4, 0.7, 1.0], ["bush_flowering", -3.5, 0.8, 0.6]],
	"home_2": [["flowers_tulips", 2.6, 0.95, 1.1], ["bush_flowering", 3.6, 0.8, 0.6]],      # (west side kept open: villagers walk along that facade)
	"library": [],       # (its front is flanked by the Great Hearth ring and the Help Board: no room for a display)
	"market": [["crate_produce", 2.8, 1.45, 1.0], ["sack_pile", 3.8, 1.45, 0.9], ["barrel", -2.8, 1.45, 1.0], ["bush_hydrangea", -3.8, 1.45, 0.6]],
	"home_1": [["planter", 3.0, 0.7, 1.0], ["bush_flowering", -2.9, 0.8, 0.65]],
}

func _shop_fronts() -> void:
	for role in SHOP_FRONTS:
		var b := _b(role)
		if b.is_empty() or not b.has("facing"):
			continue
		var f: Vector3 = b.facing
		var right := Vector3(-f.z, 0, f.x)
		var door: Vector3 = b.door
		for it in SHOP_FRONTS[role]:
			var p: Vector3 = door + right * float(it[1]) + f * float(it[2])
			var r := 1.0 if String(it[0]) in ["cart", "border_bed_cool", "border_bed_warm", "planter"] else 0.55
			if not _free_of_props(p, r * 0.8):
				continue
			p.y = gen.height_at(p.x, p.z)
			var yaw := atan2(-f.x, -f.z) + PI      # backs to the facade, fronts to the square
			if decor(String(it[0]), p, yaw, not String(it[0]).begins_with("flowers"), _square(), float(it[3])):
				_take(p, r * 0.8)
				if String(it[0]).begins_with("flowers") or String(it[0]).begins_with("bush") or String(it[0]) in ["planter", "border_bed_cool", "border_bed_warm"]:
					_bloom(p + Vector3(0, 0.7, 0))

## Ground-level life on the cobbles (AD r87: "big bare cobble in the foreground"): a worn, paler ring where feet go round
## the fountain, moss in the joints near the planting, fallen blossom under the tree, a few loose pebbles, a drain grate.
## Decals (Forward+, the owner's renderer); nothing here collides or changes walking.
func _ground_variation() -> void:
	var holder := Node3D.new()
	holder.name = "GroundDetail"
	_square().add_child(holder)
	_decal(holder, Vector3(0, 0, 0), Vector3(21.5, 2.0, 21.5), _ring_tex(), 0.0, 0.8)
	_decal(holder, TREE_POS, Vector3(7.5, 2.0, 7.5), _petal_tex(), 0.4, 1.0)
	for k in 9:
		var a := 18.0 + k * 40.0
		var mp := _polar(a, 15.0 + (k % 3) * 0.4)
		_decal(holder, mp, Vector3(3.2, 2.0, 2.2), _moss_tex(), a * 0.7, 0.85)
	for q in [[_polar(97.0, 10.6), 0.3], [_polar(281.0, 10.8), 1.2], [_polar(176.0, 10.7), 2.0]]:
		var pp: Vector3 = q[0]
		if _free(pp, 0.4):
			pp.y = gen.height_at(pp.x, pp.z) - 0.03
			decor("pebbles", pp, float(q[1]), false, _square(), 0.7)
	_drain_grate(_square(), _polar(118.0, 10.9))
	# AD r92: small market clusters on the open cobble (seen from the bakery, well and east views), off every walking line.
	# AD r100: none in the south arrival's line of sight to the fountain (the 105-degree one sat right in front of it):
	# one by the well on the market side, one by the east benches
	for q in [[_polar(143.5, 10.6), 1.9], [_polar(358.2, 10.4), 4.2]]:
		_crate_cluster(q[0], q[1])

## A crate with a basket of apples on it, a sack and a bucket beside: about 1.5 m across.
func _crate_cluster(p: Vector3, yaw: float) -> void:
	if not _free(p, 0.75):
		print("[village] crate cluster at ", p, " skipped (not free)")
		return
	var g := Node3D.new()
	g.name = "CrateCluster"
	g.position = Vector3(p.x, gen.height_at(p.x, p.z), p.z)
	g.rotation.y = yaw
	_square().add_child(g)
	decor("crate_produce", Vector3(-0.25, 0, 0), 0.2, false, g)
	decor("sack", Vector3(0.48, 0, 0.1), 1.1, false, g)
	decor("bucket", Vector3(0.4, 0, -0.45), 0.0, false, g, 0.9)
	# the apple basket stands on the cobbles in front of the crate (QA v3 S2: stacked on the crate it read as a 1.2 m basket)
	decor("basket_apples", Vector3(0.02, 0, 0.62), 0.6, false, g, 0.7)
	sc._add_box(g.transform, AABB(Vector3(-0.72, 0, -0.65), Vector3(1.5, 0.9, 1.55)), 1.0)
	_take(p, 0.75)

func _decal(parent: Node3D, p: Vector3, size: Vector3, tex: Texture2D, yaw: float, alpha: float) -> void:
	var d := Decal.new()
	d.size = Vector3(size.x, 0.5, size.z)       # a thin slab: only the cobbles, never the benches or plants standing on them
	d.texture_albedo = tex
	d.albedo_mix = alpha
	d.position = Vector3(p.x, gen.height_at(p.x, p.z), p.z)
	d.rotation.y = yaw
	d.cull_mask = 1
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	parent.add_child(d)

static var _tex_cache := {}
## Paler worn band over the ring walk (r 7.6-10.4 of a 21.5 m decal), broken up with noise.
static func _ring_tex() -> Texture2D:
	if _tex_cache.has("ring"): return _tex_cache["ring"]
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.05
	for y in n:
		for x in n:
			var r := Vector2(x - n * 0.5, y - n * 0.5).length() / (n * 0.5) * 10.75
			var band := smoothstep(7.5, 8.3, r) * smoothstep(10.6, 9.6, r)
			var a := band * clampf(0.35 + noise.get_noise_2d(x, y) * 0.6, 0.0, 1.0) * 0.55
			img.set_pixel(x, y, Color(0.93, 0.87, 0.78, a))
	_tex_cache["ring"] = ImageTexture.create_from_image(img)
	return _tex_cache["ring"]

## Soft pink petals scattered thickest under the canopy's middle.
static func _petal_tex() -> Texture2D:
	if _tex_cache.has("petal"): return _tex_cache["petal"]
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 420:
		var c := Vector2(rng.randf(), rng.randf())
		var rr := (c - Vector2(0.5, 0.5)).length()
		if rng.randf() < rr * 1.6: continue                    # denser near the trunk
		var col := Color(0.98, rng.randf_range(0.68, 0.82), rng.randf_range(0.8, 0.9), 1.0)
		var ang := rng.randf() * TAU
		var px := c * n
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var v := Vector2(dx, dy).rotated(ang)
				if (v.x * v.x) / 7.0 + (v.y * v.y) / 2.5 <= 1.0:
					var q := Vector2i(int(px.x) + dx, int(px.y) + dy)
					if q.x >= 0 and q.y >= 0 and q.x < n and q.y < n:
						img.set_pixel(q.x, q.y, col)
	_tex_cache["petal"] = ImageTexture.create_from_image(img)
	return _tex_cache["petal"]

## Moss in the cobble joints: soft green blotches, ragged edges.
static func _moss_tex() -> Texture2D:
	if _tex_cache.has("moss"): return _tex_cache["moss"]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	var fine := FastNoiseLite.new()
	fine.frequency = 0.35
	fine.seed = 9
	for y in n:
		for x in n:
			var e := 1.0 - Vector2(x - n * 0.5, y - n * 0.5).length() / (n * 0.5)
			var a := clampf((noise.get_noise_2d(x, y) * 0.5 + 0.5) * e * 2.0 - 0.55, 0.0, 1.0) * clampf(fine.get_noise_2d(x, y) * 0.8 + 0.7, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.42, 0.55, 0.26, a * 0.7))
	_tex_cache["moss"] = ImageTexture.create_from_image(img)
	return _tex_cache["moss"]

## A small iron drain grate set flush in the cobbles.
func _drain_grate(parent: Node3D, p: Vector3) -> void:
	var g := Node3D.new()
	g.name = "DrainGrate"
	g.position = Vector3(p.x, gen.height_at(p.x, p.z), p.z)
	g.rotation.y = face_yaw(p, Vector3.ZERO)
	parent.add_child(g)
	var iron := _toon(Color(0.2, 0.2, 0.22))
	var frame := _part(BoxMesh.new(), _stand_mat("stone_foundation", Color(0.8, 0.78, 0.75), Color(0.6, 0.58, 0.55)), Vector3(0, 0.005, 0), g)
	(frame.mesh as BoxMesh).size = Vector3(0.78, 0.02, 0.5)
	for k in 6:
		var bar := _part(BoxMesh.new(), iron, Vector3(-0.28 + k * 0.112, 0.018, 0), g)
		(bar.mesh as BoxMesh).size = Vector3(0.05, 0.012, 0.38)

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
	# a pair at every road mouth, just off the paving
	for key in TerrainGen.PATHS:
		var p0: Vector2 = TerrainGen.PATHS[key][0]
		var ang := rad_to_deg(atan2(p0.y, p0.x))
		for sgn: float in [-1.0, 1.0]:
			var lp := _polar(ang + sgn * 13.5, 17.6)
			if not in_footprint(lp.x, lp.z, 0.6) and _free(lp, 0.6):
				lp.y = gen.height_at(lp.x, lp.z)
				lamp(lp, true, root)
				_take(lp, 0.6)
	# along the two streets, alternating sides
	for lp2 in [Vector3(-5.0, 0, 27.4), Vector3(-1.5, 0, 44.6), Vector3(-29.0, 0, 8.8), Vector3(-36.0, 0, 3.8)]:
		if not in_footprint(lp2.x, lp2.z, 0.6):
			lamp(_ground(lp2.x, lp2.z), true, root)
	for key in TerrainGen.PATHS:
		var poly: PackedVector2Array = gen.path_polylines[TerrainGen.PATHS.keys().find(key)]
		var at := mini(poly.size() - 2, 14)
		var p := poly[at]
		var dir := (poly[at + 1] - poly[at - 1]).normalized()
		var lp := p + Vector2(-dir.y, dir.x) * 3.4
		if not in_footprint(lp.x, lp.y, 0.6):
			lamp(_ground(lp.x, lp.y), true, root)

## Lamp post (Lookdev model if present) with a night light at the lantern.
func lamp(pos: Vector3, with_light: bool, parent: Node3D) -> void:
	var path := _env("lamp_post")
	if path == "":
		sc._lamp_post(pos, with_light, parent)
		return
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	# the arm (local +X) reaches towards the plaza, so the lantern hangs over the walkway beside its own post
	# (AD r66: seen from the wrong side, a lantern whose post is out of frame reads as floating)
	var to_plaza := Vector3(-pos.x, 0, -pos.z).normalized() if Vector2(pos.x, pos.z).length() > 0.5 else Vector3(1, 0, 0)
	n.rotation.y = atan2(-to_plaza.z, to_plaza.x)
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
	var f: Vector3 = t.facing
	var along := Vector3(f.z, 0, -f.x)          # along the front
	var door: Vector3 = t.door
	var k := 0
	for off: float in [-4.6, 4.4, 10.6]:
		var p: Vector3 = door + f * 2.3 + along * off
		if in_footprint(p.x, p.z, 0.6) or gen.path_dist_at(p.x, p.z) < 2.6:
			p = door + f * 2.0 + along * off
		if decor("patio_table", p, face_yaw(p, door), true) == null and decor("picnic_table", p, face_yaw(p, door), true) == null:
			_table(p, root)
		for sgn: float in [-1.0, 1.0]:
			decor("stool", p + along * 0.95 * sgn, _rng.randf() * TAU, false)
		k += 1
		_mark("tavern_table_%d" % k, p + along * 1.2, atan2(-along.x, -along.z))
		_take(p, 1.4)
	_mark("tavern_patio", door + f * 1.6)
	for i in 3:
		markers["tavern_patio_%d" % (i + 1)] = markers["tavern_table_%d" % (i + 1)]
	# (no bunting across the patio: its pole stood in the middle of the south street, AD r69)

func _herb_garden() -> void:
	var f: Dictionary = _b("home_2")
	if f.is_empty():
		return
	# beside the florist on the south street corner, beds facing the road
	var to_c := Vector3(0.95, 0, 0.31).normalized()
	var side := Vector3(to_c.z, 0, -to_c.x)
	var c := Vector3(-6.5, 0, 20.0)
	# AD r92: Lookdev's planted raised beds (leafy, full of blooms) instead of bare wooden boxes with stick flowers
	for k in 2:            # (two beds: the third closed the walk between the florist's corner and the street, Systems routes)
		var bp := c + side * (k - 1) * 2.2
		bp.y = gen.height_at(bp.x, bp.z)
		var yaw := atan2(to_c.x, to_c.z) + PI * 0.5        # the bed's long side runs toward the road
		if decor("raised_bed" if k != 1 else "raised_bed_warm", bp, yaw, true) == null:
			var bed := _part(BoxMesh.new(), _toon(Color(0.55, 0.38, 0.24)), bp + Vector3(0, 0.25, 0))
			(bed.mesh as BoxMesh).size = Vector3(1.6, 0.5, 2.6)
			bed.rotation.y = yaw - PI * 0.5
		_take(bp, 1.4)
		_bloom(bp + Vector3(0, 0.8, 0))
	_mark("herb_garden", c + to_c * 1.8, atan2(-to_c.x, -to_c.z))
	sc.spawns.occupy(c.x, 0, c.z, 4.0)

func _carpenter_yard() -> void:
	var f: Dictionary = _b("home_3")
	if f.is_empty():
		return
	var pos: Vector3 = f.pos
	var to_c: Vector3 = f.facing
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
	var pc := Vector3(22.0, 0, 12.5)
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

## v0.2.2 terraces: where each lane road climbs its bank (TerrainGen.LANES) a flight of stone steps crosses the road and
## retaining walls hold the bank on both sides; urns at the top, lamps along the lane every ~12 m.
func _lane_banks() -> void:
	var stone := _stand_mat("stone_foundation", Color(1, 1, 1), Color(0.66, 0.6, 0.55))
	var flag := _stand_mat("flagstone", Color(1, 1, 1), Color(0.72, 0.66, 0.6))
	for lane in TerrainGen.LANES:
		var key := String(lane[0])
		var s0: float = lane[1]
		var bl: float = lane[2]
		var rise: float = lane[3]
		var steps := maxi(3, int(round(rise / 0.17)))
		for k in steps:
			var sk := s0 + (k + 0.5) * bl / steps
			var rp: Array = gen.road_at(key, sk)
			var p: Vector2 = rp[0]
			var dir: Vector2 = rp[1]
			var yaw := atan2(dir.x, dir.y)
			var h := rise * (k + 1) / steps + 0.06
			var slab := _part(BoxMesh.new(), stone, Vector3(p.x, (h - 0.3) * 0.5, p.y))
			(slab.mesh as BoxMesh).size = Vector3(5.2, h + 0.3, bl / steps + 0.04)
			slab.rotation.y = yaw
			var top := _part(BoxMesh.new(), flag, Vector3(p.x, h + 0.01, p.y))
			(top.mesh as BoxMesh).size = Vector3(5.0, 0.02, bl / steps - 0.02)
			top.rotation.y = yaw
		var mid: Array = gen.road_at(key, s0 + bl * 0.5)
		var mp: Vector2 = mid[0]
		var md: Vector2 = mid[1]
		var n := Vector2(-md.y, md.x)
		for sgn: float in [-1.0, 1.0]:
			for k in 3:
				var wp2 := mp + n * sgn * (4.6 + k * 4.0)
				# QA v4 (S3): seat each wall on the ground at its own spot (a 0.25 m footing) instead of a fixed rise - 1.3,
				# which buried 0.4-0.7 m of the 1.43 m wall on the higher stretches of the bank
				var wp := Vector3(wp2.x, maxf(rise - 1.3, gen.height_at(wp2.x, wp2.y) - 0.25), wp2.y)
				if in_footprint(wp.x, wp.z, 0.5):
					continue
				if decor("retaining_wall", wp, face_yaw(wp, wp - Vector3(md.x, 0, md.y)), true) == null:
					var wb := _part(BoxMesh.new(), stone, wp + Vector3(0, 0.7, 0))
					(wb.mesh as BoxMesh).size = Vector3(4.0, 1.4, 0.6)
					wb.rotation.y = atan2(md.x, md.y)
			var top_p: Vector2 = (gen.road_at(key, s0 + bl + 0.8)[0] as Vector2) + n * sgn * 3.1
			decor("urn_planter", Vector3(top_p.x, gen.height_at(top_p.x, top_p.y), top_p.y), 0.0, true)
		sc.spawns.occupy(mp.x, 0, mp.y, 4.0)
		# QA v3 (S1): the first lamp stood on the bank-top urn (lane[4] is only 0.2 m past it); start 2.2 m further so the
		# urn (r ~0.45) clears the lamp's 0.64 m iron flange with walking room between
		var sl: float = float(lane[4]) + 2.2
		var sgn2 := 1.0
		while sl < float(lane[5]):
			var lp: Array = gen.road_at(key, sl)
			var q: Vector2 = (lp[0] as Vector2) + Vector2(-(lp[1] as Vector2).y, (lp[1] as Vector2).x) * 3.3 * sgn2
			if not in_footprint(q.x, q.y, 0.6):
				lamp(_ground(q.x, q.y), true, root)
			sgn2 = -sgn2
			sl += 12.0

## The south street climbs 0.48 m to the village gate (TerrainGen.STREET_RISE): three dressed stone steps across the road
## and low walls holding the bank on either side. The terrain itself carries the rise, so collision is the ground.
func _street_steps() -> void:
	var z0: float = TerrainGen.STEPS_Z
	var cx := -6.0
	var dirv := Vector3(-0.243, 0, 0.97).normalized()
	var across := Vector3(dirv.z, 0, -dirv.x)
	var yaw := atan2(dirv.x, dirv.z)
	var stone := _stand_mat("stone_foundation", Color(1, 1, 1), Color(0.66, 0.6, 0.55))
	var flag := _stand_mat("flagstone", Color(1, 1, 1), Color(0.72, 0.66, 0.6))
	for k in 3:
		var along: float = (k + 0.5) * TerrainGen.STREET_RISE_LEN / 3.0
		var p := Vector3(cx, 0, z0) + dirv * along
		var h := TerrainGen.STREET_RISE * (k + 1) / 3.0
		var slab := _part(BoxMesh.new(), stone, Vector3(p.x, h * 0.5 - 0.02, p.z))
		(slab.mesh as BoxMesh).size = Vector3(5.2, h + 0.04, TerrainGen.STREET_RISE_LEN / 3.0 + 0.03)
		slab.rotation.y = yaw
		var top := _part(BoxMesh.new(), flag, Vector3(p.x, h + 0.01, p.z))
		(top.mesh as BoxMesh).size = Vector3(5.0, 0.02, TerrainGen.STREET_RISE_LEN / 3.0 - 0.06)
		top.rotation.y = yaw
	for sgn: float in [-1.0, 1.0]:
		for k in 3:
			var wp := Vector3(cx, 0, z0) + dirv * 0.7 + across * sgn * (3.9 + k * 3.0)
			if in_footprint(wp.x, wp.z, 0.3):
				continue
			wp.y = gen.height_at(wp.x, wp.z) - 0.05     # QA v4 (S3): y 0 buried up to 85 % of the 0.51 m wall where the street rises
			if decor("low_wall", wp, yaw, true) == null:
				var wb := _part(BoxMesh.new(), stone, wp + Vector3(0, 0.25, 0))
				(wb.mesh as BoxMesh).size = Vector3(3.0, 0.5, 0.45)
				wb.rotation.y = yaw
		var urn := Vector3(cx, 0, z0) + dirv * 1.6 + across * sgn * 3.3
		urn.y = gen.height_at(urn.x, urn.z)
		decor("urn_planter", urn, 0.0, true)
	sc.spawns.occupy(cx, 0, z0 + 0.7, 4.0)

func _village_gate() -> void:
	# a timber arch over the south road where newcomers arrive
	var poly: PackedVector2Array = gen.path_polylines[TerrainGen.PATHS.keys().find("south")]
	var best := 0
	for i in poly.size():
		if poly[i].y > 52.0:
			best = i
			break
	var p := poly[best]
	var dir := (poly[best + 1] - poly[best - 1]).normalized()
	var side := Vector2(-dir.y, dir.x)
	# v0.2.1 (producer): no code-built timber arch. The village entrance is made only of approved kit pieces: Lookdev's
	# lantern row strung across the road (two 4.4 m posts, seven lit lanterns), urn planters and clipped cones at the
	# posts, a signpost and flower beds. The posts stand outside the road edge; the lanterns hang over the road.
	var c := Vector3(p.x, gen.height_at(p.x, p.y), p.y)
	var along := Vector3(dir.x, 0, dir.y)
	var across := Vector3(side.x, 0, side.y)
	var yaw := atan2(across.x, across.z) - PI * 0.5      # lantern_row spans local X: lay it across the road
	var row := decor("lantern_row", c, atan2(-across.z, across.x), false)
	if row:
		for sgn: float in [-1.0, 1.0]:
			var pp := c + across * 4.0 * sgn
			sc._add_cylinder(pp, 0.18, 4.4)
		var gl := OmniLight3D.new()
		gl.light_color = Color("ffb45a")
		gl.omni_range = 9.0
		gl.light_energy = 0.0
		gl.visible = false
		gl.position = c + Vector3(0, 3.8, 0)
		root.add_child(gl)
		sc._lamps.append(gl)
		sc.light_pool(c, 4.2)
	for sgn: float in [-1.0, 1.0]:
		var up := c + across * 4.9 * sgn + along * 0.8
		up.y = gen.height_at(up.x, up.z)
		decor("urn_planter", up, 0.0, true)
		var tc := c + across * 4.9 * sgn - along * 1.0
		tc.y = gen.height_at(tc.x, tc.z)
		_topiary_kind("topiary_cone", tc, 1.1)
		var rb := c + across * 6.6 * sgn - along * 2.6
		rb.y = gen.height_at(rb.x, rb.z)
		decor("raised_bed" if sgn > 0.0 else "raised_bed_warm", rb, yaw, true)
	var sp := c + across * 5.6 + along * 3.0
	sp.y = gen.height_at(sp.x, sp.z)
	decor("signpost", sp, atan2(-along.x, -along.z) + 0.4, true)
	sc.spawns.occupy(c.x, 0, c.z, 6.0)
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
	# Lookdev's approved Home Gate (fieldstone piers, brick arch, timber gatehouse) at scale 1; front (-Z) = way through.
	# There is deliberately no code-built fallback: if the model is missing, only the setting is placed.
	var gate_path := ENV + "home_gate.glb"
	if ResourceLoader.exists(gate_path):
		var gate: Node3D = (load(gate_path) as PackedScene).instantiate()
		gate.name = "HomeGate"
		gate.position = c
		gate.rotation.y = yaw
		root.add_child(gate)
		Lookdev.apply(gate, "building")
		for sx: float in [-1.0, 1.0]:
			sc._add_box(Transform3D(Basis(Vector3.UP, yaw), c + Basis(Vector3.UP, yaw) * Vector3(2.75 * sx, 0, 0)), AABB(Vector3(-0.9, 0, -1.0), Vector3(1.8, 6.0, 2.0)), 1.0)
			sc._add_box(Transform3D(Basis(Vector3.UP, yaw), c + Basis(Vector3.UP, yaw) * Vector3(5.8 * sx, 0, 0)), AABB(Vector3(-2.2, 0, -0.35), Vector3(4.4, 1.4, 0.7)), 1.0)
			# one warm light per side for the globe lamps on the piers (lit at night with the village lamps)
			var gl2 := OmniLight3D.new()
			gl2.light_color = Color("ffb45a")
			gl2.omni_range = 10.0
			gl2.light_energy = 0.0
			gl2.visible = false
			gl2.position = Vector3(2.75 * sx, 3.6, -1.4)
			gate.add_child(gl2)
			sc._lamps.append(gl2)
			sc.light_pool(c + Basis(Vector3.UP, yaw) * Vector3(2.75 * sx, 0, -2.2), 3.6)
	var along := Vector3(dir.x, 0, dir.y)
	var across := Vector3(side.x, 0, side.y)
	for sgn: float in [-1.0, 1.0]:
		var tp := c + across * 5.4 * sgn - along * 2.2
		tp.y = gen.height_at(tp.x, tp.z)
		decor("topiary_cone", tp, 0.0, true, null, 1.35)
		var rb := c + across * 5.6 * sgn - along * 4.7      # QA v3 (S2): 4.0 put the bed's end inside the 1.35x cone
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
			var fp := c + across * (9.0 + k * 2.0) * sgn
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
	n.rotation.y = basis_y
	# P78: seat the hut so its pier deck (0.53 m above the model origin) is a real pier ~0.9 m over the water, and give
	# the deck, walls and a landing + steps from the bank colliders that match what you see.
	const DECK_TOP := 0.53      # deck plank tops in fishing_hut.glb (vertex heights; the 2.78 m values are the pier lantern)
	var back := hp + Vector3(-dir.x, 0, -dir.y) * 1.5
	var deck_w := maxf(Layout.WATER_Y + 0.9, gen.height_at(back.x, back.z) + 0.05)
	n.position = Vector3(hp.x, deck_w - DECK_TOP, hp.z)
	root.add_child(n)
	Lookdev.apply(n, "building")
	var body := StaticBody3D.new()
	body.collision_mask = 0
	n.add_child(body)
	var shapes := [
		[Vector3(3.5, 6.2, 3.6), Vector3(0.02, 3.7, -0.48)],                       # hut walls (visible body x -1.73..1.77, z -2.28..1.31)
		[Vector3(4.06, 0.4, 8.48), Vector3(0.33, DECK_TOP - 0.2, -6.52)],          # pier deck in front of the hut
		[Vector3(1.7, 0.4, 3.6), Vector3(3.2, DECK_TOP - 0.2, -2.3)],              # landing beside the hut (+x)
	]
	for sh in shapes:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = sh[0]
		cs.shape = bx
		cs.position = sh[1]
		body.add_child(cs)
	# steps down from the landing to the bank (+x), as a smooth ramp collider (players and villagers) + plank treads
	var foot_l := Vector3(7.9, 0, -2.3)
	var foot_g := n.to_global(foot_l)
	var rise := deck_w - gen.height_at(foot_g.x, foot_g.z)
	var planks := Node3D.new()
	planks.name = "PierLanding"
	n.add_child(planks)
	var wood := StandardMaterial3D.new()
	wood.resource_name = "wood"
	wood.albedo_color = Color(0.55, 0.4, 0.27)
	var deck_m := MeshInstance3D.new()
	deck_m.mesh = WorldMeshes.box(Vector3(1.7, 0.16, 3.6), wood)
	deck_m.position = Vector3(3.2, DECK_TOP - 0.08, -2.3)
	planks.add_child(deck_m)
	for leg in [Vector3(2.5, 0, -0.6), Vector3(3.9, 0, -0.6), Vector3(2.5, 0, -4.0), Vector3(3.9, 0, -4.0)]:
		var post := MeshInstance3D.new()
		post.mesh = WorldMeshes.box(Vector3(0.2, DECK_TOP + 0.4, 0.2), wood)
		post.position = leg + Vector3(0, DECK_TOP * 0.5 - 0.3, 0)
		planks.add_child(post)
	if rise > 0.12:
		var run := 4.05 - 0.2               # landing edge x 4.05 -> foot x ~6.9
		var nsteps := maxi(2, ceili(rise / 0.18))
		for k in nsteps:
			var t := float(k + 1) / nsteps          # AD r93: the last tread sits on the sand
			var tread := MeshInstance3D.new()
			tread.mesh = WorldMeshes.box(Vector3(run / nsteps + 0.05, 0.12, 1.6), wood)
			tread.position = Vector3(4.05 + run * (k + 0.5) / nsteps, DECK_TOP - rise * t + 0.06, -2.3)
			planks.add_child(tread)
			# a riser block under each tread down to the one below (no open stair floating over the bank)
			var riser := MeshInstance3D.new()
			riser.mesh = WorldMeshes.box(Vector3(run / nsteps + 0.05, rise / nsteps, 1.5), wood)
			riser.position = tread.position - Vector3(0, rise / nsteps * 0.5 + 0.06, 0)
			planks.add_child(riser)
		var ramp := CollisionShape3D.new()
		var rb := BoxShape3D.new()
		var rlen := Vector2(run + 0.4, rise).length()
		rb.size = Vector3(rlen, 0.3, 1.6)
		ramp.shape = rb
		ramp.position = Vector3(4.05 + run * 0.5, DECK_TOP - rise * 0.5 - 0.15, -2.3)
		ramp.rotation.z = -atan2(rise, run + 0.4)
		body.add_child(ramp)
	# AD r93: porch rail round the landing's outer edges (the steps side stays open)
	for rl in [[Vector3(3.2, 0, -4.05), Vector3(1.7, 0.1, 0.1)], [Vector3(3.2, 0, -0.55), Vector3(1.7, 0.1, 0.1)]]:
		var rail := MeshInstance3D.new()
		rail.mesh = WorldMeshes.box(rl[1], wood)
		rail.position = (rl[0] as Vector3) + Vector3(0, DECK_TOP + 0.95, 0)
		planks.add_child(rail)
		var rcs := CollisionShape3D.new()
		var rbx := BoxShape3D.new()
		rbx.size = Vector3(1.7, 1.0, 0.15)
		rcs.shape = rbx
		rcs.position = (rl[0] as Vector3) + Vector3(0, DECK_TOP + 0.5, 0)
		body.add_child(rcs)
		for px: float in [-0.8, 0.8]:
			var post2 := MeshInstance3D.new()
			post2.mesh = WorldMeshes.box(Vector3(0.12, 1.0, 0.12), wood)
			post2.position = (rl[0] as Vector3) + Vector3(px, DECK_TOP + 0.5, 0)
			planks.add_child(post2)
	Lookdev.apply(planks, "building")
	var deck_y := DECK_TOP
	_mark("pier_end", n.to_global(Vector3(0.3, deck_y + 0.05, -10.2)), atan2(dir.x, dir.y), true)
	_mark("pier_bench", n.to_global(Vector3(0.7, deck_y + 0.05, -6.0)), atan2(dir.x, dir.y), true)
	# QA v3: a real bench behind the pier_bench marker (0.42 m back), facing the lake
	var bpos := n.to_global(Vector3(1.55, deck_y, -6.0))
	decor("bench", bpos, n.rotation.y - PI * 0.5, false)
	# villager route (P78): bank -> steps -> landing -> pier. NPCs must walk these in order, never off the deck.
	# Systems route fix: landing exactly at the foot of the steps (dry bank), start at their top, both on the ramp axis
	var land_p := n.to_global(foot_l + Vector3(0.5, 0, 0))
	land_p.y = gen.height_at(land_p.x, land_p.z)
	_mark("pier_landing", land_p, 0.0, true)
	_mark("pier_start", n.to_global(Vector3(3.3, deck_y + 0.05, -2.3)), 0.0, true)
	_mark("pier_mid", n.to_global(Vector3(0.4, deck_y + 0.05, -6.8)), 0.0, true)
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
		["log_pile", -3.5, 0.9, PI * 0.5, 1.0, true], ["barrel", 3.0, 3.4, 0.0, 1.0, true], ["crate_stack", 4.6, 3.0, 0.5, 1.0, true],
		["barrel_water", -2.9, 2.6, 0.0, 1.0, true], ["bucket", -2.2, 3.0, 0.8, 1.0, false], ["sack_pile", 5.6, 3.8, 1.9, 0.9, true],
		["flower_pot", 1.5, 2.7, 0.0, 1.0, false], ["flower_pot_yellow", -1.4, 2.7, 0.0, 1.0, false],
		["bench", 7.4, 1.6, 0.0, 1.0, true], ["signpost", 4.6, 6.8, 0.6, 1.0, true], ["crate", 2.2, 4.2, 0.3, 0.9, true],
		["rock_cluster", -6.5, -1.5, 0.4, 1.3, true], ["rock_cluster", 6.4, -5.6, 2.0, 1.1, true], ["rock_small", 9.2, -0.4, 1.0, 1.4, false],
		["rock_small", -5.9, 0.1, 2.2, 1.6, false], ["bush_flowering", -5.6, 3.6, 0.0, 1.1, false], ["bush_hydrangea", 6.2, 4.2, 0.0, 1.1, false],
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
	# QA sweep v1 (S1): the ring is turned so the arch stands in the gap between two columns (no column inside the arch),
	# each rune band follows its column's lean, the old stacked-boulder arch is replaced by Props' fitted stone arch, and the
	# star orb rests in a cup on a low plinth instead of floating over the slab.
	var arch_a := -PI * 0.5                       # the arch sits on the ring at -Z
	for i in 9:
		var a := arch_a + TAU * (i + 0.5) / 9.0    # columns at +-20 deg either side of the arch, never on it
		if i == 0: a += deg_to_rad(5.0)              # QA v3: the stones beside the arch get ~0.5 m more air (moss + chipped drums)
		elif i == 8: a -= deg_to_rad(5.0)
		var p := Vector3(c.x + cos(a) * 6.0, 0, c.z + sin(a) * 6.0)
		p.y = gen.height_at(p.x, p.z)
		var h: float = [3.2, 1.4, 2.6, 0.9, 3.4, 2.0, 1.2, 2.9, 1.7][i]
		# AD r93: weathered rune stones (Props' GLBs: drums, broken mossy tops, carved glyphs) instead of grey cylinders with bands
		var cols := ["rune_column_1", "rune_column_2", "rune_column_3", "rune_column_4"]
		var hs := [1.0, 1.7, 2.6, 3.3]
		var best := 0
		for k in hs.size():
			if absf(hs[k] - h) < absf(hs[best] - h): best = k
		var cpath := "res://assets/custom/environment/ruin/%s.glb" % cols[best]
		if ResourceLoader.exists(cpath):
			var stone_n: Node3D = (load(cpath) as PackedScene).instantiate()
			stone_n.name = "RuneStone"
			stone_n.position = p
			stone_n.rotation.y = face_yaw(p, c) + _rng.randf_range(-0.25, 0.25)    # glyph faces toward the ring centre
			_rng.randf()                                  # same draws as the old cylinder path: the village after this stays as it was
			stone_n.scale = Vector3(1.0, h / float(hs[best]), 1.0)
			root.add_child(stone_n)
			Lookdev.apply(stone_n, "nature")
			var runes := stone_n.find_child("Runes", true, false) as MeshInstance3D
			if runes: runes.material_override = rune
		else:
			var col := _part(sc._cyl(0.38, 0.45, h, 12), stone, p + Vector3(0, h * 0.5 - 0.1, 0))
			col.rotation = Vector3(_rng.randf_range(-0.08, 0.08), 0, _rng.randf_range(-0.08, 0.08))
			var band_y := minf(h - 0.3, 1.2) - (h * 0.5 - 0.1)
			var r_at := lerpf(0.45, 0.38, (band_y + h * 0.5) / h) + 0.03
			var band := _part(sc._cyl(r_at, r_at, 0.12, 12), rune, Vector3.ZERO)
			band.transform = col.transform * Transform3D(Basis(), Vector3(0, band_y, 0))
			band.name = "Rune"
		sc._add_cylinder(p, 0.45, h)
	var ap := Vector3(c.x + cos(arch_a) * 6.0, 0, c.z + sin(arch_a) * 6.0)
	ap.y = gen.height_at(ap.x, ap.z)
	var arch_path := "res://assets/custom/environment/ruin/starfall_arch.glb"
	if ResourceLoader.exists(arch_path):
		var arch: Node3D = (load(arch_path) as PackedScene).instantiate()
		arch.name = "ruin_arch"
		arch.position = ap
		arch.rotation.y = -arch_a - PI * 0.5       # the passage runs along the ring's radius
		root.add_child(arch)
		Lookdev.apply(arch, "nature")
		for s in [-1.0, 1.0]:                      # one box per pillar: the passage stays open
			sc._add_box(arch.transform * Transform3D(Basis(), Vector3(s * 1.075, 0, 0)), AABB(Vector3(-0.33, 0, -0.4), Vector3(0.66, 2.1, 0.8)), 1.0)
		sc._add_box(arch.transform, AABB(Vector3(-1.4, 2.0, -0.4), Vector3(2.8, 1.5, 0.8)), 1.0)
	else:
		decor("ruin_arch", ap, 0.0, true)
	var slab := _part(WorldMeshes.boulder(2), stone, c)
	slab.scale = Vector3(3.0, 0.6, 3.0)
	var plinth := _part(sc._cyl(0.3, 0.42, 0.55, 14), stone, c + Vector3(0, 0.275, 0))
	plinth.name = "OrbPlinth"
	var cup := _part(sc._cyl(0.33, 0.24, 0.1, 14), stone, c + Vector3(0, 0.6, 0))
	cup.name = "OrbCup"
	var star := SphereMesh.new()
	star.radius = 0.3
	star.height = 0.6
	_part(star, rune, c + Vector3(0, 0.55 + 0.1 + 0.22, 0))     # sits down in the cup
	sc._add_cylinder(c, 0.45, 1.0)
	_mark("secret_starfall_ruin", c + Vector3(2.0, 0, 0))
	sc.spawns.occupy(c.x, 0, c.z, 7.5)

func _chat_spots() -> void:
	var spots := CHAT_SPOTS
	for i in spots.size():
		_mark("chat_spot_%d" % (i + 1), spots[i])
	# AD r87: a pair of villagers chatting face to face on the ring walk, in view of the arrival street and the bakery
	var ca := _polar(60.0, 9.1)
	var cb := _polar(69.0, 9.1)
	_mark("square_chat_a", ca, atan2(cb.x - ca.x, cb.z - ca.z))      # yaw = facing (model +Z forward), toward the partner
	_mark("square_chat_b", cb, atan2(ca.x - cb.x, ca.z - cb.z))
	var hw := HEARTH_POS + (Vector3.ZERO - HEARTH_POS).normalized() * (HEARTH_GUARD_R + 1.1) + Vector3(-1.2, 0, 0.4)
	_mark("hearth_warm", hw, atan2(HEARTH_POS.x - hw.x, HEARTH_POS.z - hw.z))   # someone warming their hands at the fire

## Called every frame by WorldScenery with the smooth night factor.
## AD r77: the stone cottage's royal-blue roof shouts in the lane frames; these models get a calmer (desaturated) roof copy.
const CALM_ROOFS := {"cottage_stone": 0.5, "cottage_tall": 0.7}
static var _calm_cache := {}
func _calm_roof(n: Node, model: String, sat: float) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var mat := m.get_surface_override_material(si)
			if mat == null:
				mat = m.mesh.surface_get_material(si)          # Lookdev leaves most materials on the mesh, not as overrides
			if not (mat is ShaderMaterial) or not ("roof" in String(mat.resource_name)):
				continue
			var key := model + ":" + str(mat.get_instance_id())
			if not _calm_cache.has(key):
				var d := (mat as ShaderMaterial).duplicate() as ShaderMaterial
				d.set_shader_parameter("saturation", sat)
				_calm_cache[key] = d
			m.set_surface_override_material(si, _calm_cache[key])

## Window and lantern glass on Lookdev buildings: brighter and warmer as night falls (materials are shared, so this is cheap).
func _collect_glow(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for si in m.mesh.get_surface_count():
			var mat := m.get_surface_override_material(si)
			if mat == null:
				mat = m.mesh.surface_get_material(si)
			if not (mat is ShaderMaterial):
				continue
			var nm := String(mat.resource_name)
			if "roof" in nm:
				var known := false
				for rm in _roof_mats:
					if rm[0] == mat:
						known = true
				var alb = (mat as ShaderMaterial).get_shader_parameter("albedo")
				if not known and alb is Color:
					_roof_mats.append([mat, alb])
				continue
			if not ("window_glow" in nm or "lantern_glow" in nm):
				continue
			var seen := false
			for w in _window_mats:
				if w[0] == mat:
					seen = true
			if not seen:
				var e = (mat as ShaderMaterial).get_shader_parameter("emission_energy")
				_window_mats.append([mat, float(e) if e != null else 1.0, "window" in nm])

func update(nf: float, delta: float, wind: float) -> void:
	_hearth_flicker(nf, delta)
	if _life:
		_life.tick(delta, sc.sky.current_hour() if sc.sky else 12.0, nf, wind)
	_night_smoke(nf)
	for rm in _roof_mats:
		var c: Color = rm[1]
		var day := Color(c.r * 0.8, c.g * 0.78, c.b * 0.8, c.a)          # roofs read pale at golden hour: deeper by day
		var night := Color(c.r * 0.4, c.g * 0.42, c.b * 0.52, c.a)       # and slate-dark under the moon
		(rm[0] as ShaderMaterial).set_shader_parameter("albedo", day.lerp(night, smoothstep(0.2, 0.8, nf)))
	for w in _window_mats:
		var mat: ShaderMaterial = w[0]
		var lit := smoothstep(0.15, 0.7, nf)
		mat.set_shader_parameter("emission_energy", float(w[1]) * lerpf(1.0, 4.5 if w[2] else 3.0, lit))
		if w[2]:
			mat.set_shader_parameter("emission", Color(1.0, 0.62, 0.26).lerp(Color(1.0, 0.56, 0.2), lit))
	for m in night_mats:
		m.emission_energy_multiplier = 0.25 + nf * 2.5
	if windmill_blades:
		windmill_blades.rotate_object_local(Vector3(0, 0, 1), delta * (0.35 + wind * 1.2))
