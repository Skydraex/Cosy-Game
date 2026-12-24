class_name WorldFeatures
extends Node3D
## Hand-authored landmarks and secrets:
##  - Starwood glade: a hidden clearing ringed by steep hills, reached only through a hill tunnel.
##  - Waterfall cave: a cascade pouring into the lake from the western cliffs, with a cave behind it.
##  - Sunken garden: an overgrown walled hollow east of the village, entered down hidden steps.
##  - Ponds: small lily ponds (fishable water).
## Static functions shape the terrain (called by TerrainGen); build() adds the meshes.

const GLADE := Vector3(-217.0, 0, -249.0)
const GLADE_FLOOR := 3.0
const GLADE_R := 14.0
const GLADE_WALL := 11.0
const TUNNEL_A := Vector2(-206.0, -239.0)      # inside the glade
const TUNNEL_B := Vector2(-189.0, -224.0)       # forest side entrance
const TUNNEL_HW := 2.6

const FALLS := Vector3(-295.1, 0, 220.7)           # where the curtain falls (in front of the cave mouth)
const FALLS_POOL := Vector3(-289.1, 0, 220.7)      # plunge pool (joins the lake)
const FALLS_POOL_R := 6.5
const CAVE_A := Vector2(-297.6, 220.7)         # cave mouth (behind the falls)
const CAVE_B := Vector2(-319.1, 218.7)         # back of the cave
const CAVE_HW := 2.8
const CAVE_FLOOR := -0.75
const CLIFF_TOP := 13.0

const SUNKEN := Vector3(240.6, 0, 33.8)
const SUNKEN_R := 10.0
const SUNKEN_FLOOR := -0.3
const SUNKEN_WALL := 3.6
const STAIR_A := Vector2(231.6, 38.8)          # bottom of the hidden stair (inside)
const STAIR_B := Vector2(222.6, 43.8)          # top (outside, behind the hedge)

## Open clearings kept free of trees/rocks for world events: name -> [centre, radius]
const CLEARINGS := {"grand_oak_glade": [Vector2(-75.6, -183.5), 12.0], "fairy_glade": [Vector2(-194.5, -134.6), 6.0]}

const PONDS := [[Vector2(-197.2, -76.7), 8.0], [Vector2(96.8, 138.2), 6.0], [Vector2(233.2, 221.4), 7.0], [Vector2(-30, 70), 7.5]]   # last: garden pond on a retired plot (v12)
## SPEC v33: more ponds spread over the map (fishing and forage away from the lake)
const PONDS_V33 := [[Vector2(-40, -185), 9.0], [Vector2(185, -70), 7.0], [Vector2(-120, -300), 6.0], [Vector2(300, -160), 7.0], [Vector2(-280, 120), 6.0]]
## SPEC v33: lowland streams (water level, shallow, 3-4 m wide) linking ponds, the river and the lake. None crosses a road.
const STREAMS := [
	[Vector2(30, -300), Vector2(14, -262), Vector2(-6, -222), Vector2(-32, -192)],                     # north ridge foot -> pond
	[Vector2(330, -22), Vector2(292, -40), Vector2(240, -58), Vector2(192, -68)],                      # escarpment foot -> pond
	[Vector2(97, 138), Vector2(84, 186), Vector2(64, 236), Vector2(44, 282)],                          # pond -> river
	[Vector2(-110, 150), Vector2(-128, 194), Vector2(-148, 236), Vector2(-152, 256)],                  # spring -> river
	[Vector2(-322, 10), Vector2(-302, 62), Vector2(-282, 114), Vector2(-272, 150), Vector2(-262, 174)], # west bluffs foot -> pond -> lake
]
const STREAM_HW := 1.8
const STREAM_DEPTH := 0.6

# ------------------------------------------------------------------------------------------ terrain
static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> Array:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return [p.distance_to(a + ab * t), t]

## Signed distance to pond water (negative inside), for TerrainGen's water carve.
## SPEC v33 points of interest (world_pois.gd): kept clear of trees, boulders and gatherables. [centre, radius]
const POI_SPOTS := [[Vector2(40, -327), 9.0], [Vector2(265, -125), 8.0], [Vector2(-22, 272), 6.0], [Vector2(-301, 228), 5.0],
	[Vector2(356, 60), 6.0], [Vector2(-347, 40), 5.0], [Vector2(230, -290), 5.0], [Vector2(10, -238), 13.0],
	[Vector2(117, -93), 6.0], [Vector2(65.4, 58.5), 21.0],
	[Vector2(-283, 221), 16.0]]     # last: open ground in front of the waterfall (the view onto the fall)

static func all_ponds() -> Array:
	return PONDS + PONDS_V33

static func pond_sd(x: float, z: float, noise: FastNoiseLite) -> float:
	var best := 1.0e6
	for pd in all_ponds():
		var c: Vector2 = pd[0]
		var d := Vector2(x, z).distance_to(c)
		if d > pd[1] + 50.0:
			continue
		var ang := atan2(z - c.y, x - c.x)
		var r: float = pd[1] * (1.0 + 0.15 * noise.get_noise_2d(cos(ang) * 30.0 + c.x, sin(ang) * 30.0))
		best = minf(best, d - r)
	return best

## Applied after the base terrain + water carve, before village/plot flattening.
## Waterfall hill (AD r86): crest height along the arc (dz = z - FALLS.z): ~15 m at the fall, tapering to 0 over 14-45 m.
static func falls_top(dz: float) -> float:
	# AD r84 rule 4: the ends roll down into grassy slope (~26 deg over 14-45 m), never a bare steep flank
	return (CLIFF_TOP + 2.0 + sin(dz * 0.3) * 0.8) * (1.0 - smoothstep(14.0, 45.0, absf(dz)))

## x of the cliff foot along the arc (concave, opening east), recessed where the water pours.
static func falls_face_x(dz: float) -> float:
	return FALLS.x + 1.4 - 0.012 * dz * dz - 1.2 * (1.0 - smoothstep(2.0, 6.0, absf(dz)))

static func shape(x: float, z: float, h: float) -> float:
	var p := Vector2(x, z)
	# --- glade: bowl floor + steep ring of hills, opened only by the tunnel
	var gd := p.distance_to(Vector2(GLADE.x, GLADE.z))
	if gd < 46.0:
		var ring := smoothstep(GLADE_R, GLADE_R + 5.0, gd) * (1.0 - smoothstep(30.0, 44.0, gd))
		var top := GLADE_FLOOR + GLADE_WALL + sin(atan2(z - GLADE.z, x - GLADE.x) * 5.0) * 1.5
		var hr := lerpf(GLADE_FLOOR, top, smoothstep(GLADE_R, GLADE_R + 6.0, gd))
		if gd < GLADE_R + 6.0:
			h = lerpf(GLADE_FLOOR, hr, smoothstep(GLADE_R, GLADE_R + 6.0, gd))
		else:
			h = maxf(h, lerpf(h, hr, ring))
		var td: Array = _seg_dist(p, TUNNEL_A, TUNNEL_B)
		var tw := 1.0 - smoothstep(TUNNEL_HW, TUNNEL_HW + 1.2, td[0])
		if tw > 0.0:
			h = lerpf(h, lerpf(GLADE_FLOOR, GLADE_FLOOR + 0.6, td[1]), tw)
	# --- waterfall cliff + cave corridor
	var fd := p.distance_to(Vector2(FALLS.x, FALLS.z))
	if fd < 90.0:
		# AD r86: a real cliff hill (kit-skinned, see WorldCliffs.waterfall) instead of the rounded mound: a concave arc of
		# ~81 deg face opening east onto the pool, notched where the water pours, tapering into the slope at both ends,
		# with a flat crest and a walkable back slope to the west.
		var dz := z - FALLS.z
		var top := falls_top(dz)
		if top > 0.05:
			var e := falls_face_x(dz) - x
			if e > 0.0:
				var hill := minf(top, e * 6.3)
				var e_top := top / 6.3 + 6.0
				if e > e_top:
					hill = top - (e - e_top) * 0.3
				h = maxf(h, hill)
		# plunge pool, blended over a wide band (the old 4 m cut-off left a hard step at the water's edge)
		var pd := p.distance_to(Vector2(FALLS_POOL.x, FALLS_POOL.z)) - FALLS_POOL_R
		if pd < 8.0:
			var pool_h := Layout.WATER_Y - 0.05 - 1.6 * (1.0 - exp(minf(pd, 0.0) * 0.5)) + maxf(pd, 0.0) * 0.35
			h = lerpf(h, minf(h, pool_h), 1.0 - smoothstep(2.0, 8.0, pd))
		var cd: Array = _seg_dist(p, CAVE_A, CAVE_B)
		var chamber := p.distance_to(CAVE_B) - 5.5
		var cwd := minf(cd[0] - CAVE_HW, chamber)
		var cw := 1.0 - smoothstep(0.0, 1.2, cwd)
		if cw > 0.0:
			h = lerpf(h, CAVE_FLOOR + cd[1] * 0.4, cw)
	# --- level pads under the outlying cottages
	for ct in WorldScenery.COTTAGES:
		var cp: Vector3 = ct[1]
		var cd2 := p.distance_to(Vector2(cp.x, cp.z))
		if cd2 < 16.0:
			h = lerpf(h, 0.6, 1.0 - smoothstep(6.0, 15.0, cd2))
	# --- sunken garden: walled hollow + hidden stair ramp
	var sd := p.distance_to(Vector2(SUNKEN.x, SUNKEN.z))
	if sd < 36.0:
		var wall_top := maxf(h, 1.0) + SUNKEN_WALL
		var rim := smoothstep(SUNKEN_R - 0.5, SUNKEN_R + 1.5, sd) * (1.0 - smoothstep(SUNKEN_R + 4.0, SUNKEN_R + 14.0, sd))
		if sd < SUNKEN_R + 1.5:
			h = lerpf(SUNKEN_FLOOR, wall_top, smoothstep(SUNKEN_R - 0.5, SUNKEN_R + 1.5, sd))
		else:
			h = lerpf(h, wall_top, rim)
		var st: Array = _seg_dist(p, STAIR_A, STAIR_B)
		var sw := 1.0 - smoothstep(1.6, 2.6, st[0])
		if sw > 0.0:
			h = lerpf(h, lerpf(SUNKEN_FLOOR, 1.2, st[1]), sw)
	return h

## No decorative trees/boulders here (keeps secret spaces open). `clear` grows the zones.
static func in_reserved(x: float, z: float, clear: float) -> bool:
	var p := Vector2(x, z)
	# boot perf: quick reject unless near one of the few reserved areas (the full tests allocate per call)
	var near := p.distance_squared_to(Vector2(GLADE.x, GLADE.z)) < pow(52.0 + clear, 2.0) \
		or p.distance_squared_to(Vector2(FALLS.x, FALLS.z)) < pow(40.0 + clear, 2.0) \
		or p.distance_squared_to(Vector2(SUNKEN.x, SUNKEN.z)) < pow(32.0 + clear, 2.0) \
		or p.distance_squared_to(Vector2(RIVER_END.x, RIVER_END.z)) < pow(10.0 + clear, 2.0)
	for ps in POI_SPOTS:
		if p.distance_to(ps[0]) < float(ps[1]) + clear:
			return true
	if not near:
		for k in CLEARINGS:
			if p.distance_to(CLEARINGS[k][0]) < float(CLEARINGS[k][1]) + clear:
				return true
		return false
	if p.distance_to(Vector2(GLADE.x, GLADE.z)) < GLADE_R + 3.0 + clear:
		return true
	if (_seg_dist(p, TUNNEL_A, TUNNEL_B)[0] as float) < TUNNEL_HW + 3.0 + clear:
		return true
	if p.distance_to(TUNNEL_B) < 8.0 + clear:
		return true
	if (_seg_dist(p, CAVE_A, CAVE_B)[0] as float) < 8.0 + clear or p.distance_to(Vector2(FALLS.x, FALLS.z)) < 8.0 + clear:
		return true
	if p.distance_to(Vector2(SUNKEN.x, SUNKEN.z)) < SUNKEN_R + 4.0 + clear:
		return true
	if (_seg_dist(p, STAIR_A, STAIR_B)[0] as float) < 2.5 + clear:
		return true
	for k in CLEARINGS:
		if p.distance_to(CLEARINGS[k][0]) < float(CLEARINGS[k][1]) + clear:
			return true
	if p.distance_to(Vector2(RIVER_END.x, RIVER_END.z)) < 9.0 + clear:
		return true
	return false

## Spawns (gatherables) avoid secrets' structures and outlying cottages, but may sit inside the glade.
static func blocks_spawns(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for ps in POI_SPOTS:
		if p.distance_to(ps[0]) < float(ps[1]):
			return true
	if (_seg_dist(p, TUNNEL_A, TUNNEL_B)[0] as float) < TUNNEL_HW + 3.0 or p.distance_to(TUNNEL_B) < 7.0:
		return true
	if (_seg_dist(p, CAVE_A, CAVE_B)[0] as float) < 9.0 or p.distance_to(Vector2(FALLS.x, FALLS.z)) < 9.0:
		return true
	if p.distance_to(Vector2(FALLS_POOL.x, FALLS_POOL.z)) < FALLS_POOL_R + 3.0:
		return true
	if p.distance_to(Vector2(SUNKEN.x, SUNKEN.z)) < SUNKEN_R + 5.0 or (_seg_dist(p, STAIR_A, STAIR_B)[0] as float) < 5.0:
		return true
	for ct in WorldScenery.COTTAGES:
		var cp: Vector3 = ct[1]
		if p.distance_to(Vector2(cp.x, cp.z)) < 10.0:
			return true
	if p.distance_to(Vector2(WorldVillage.HOLLOW_OAK.x, WorldVillage.HOLLOW_OAK.z)) < 8.0:
		return true
	if p.distance_to(Vector2(WorldVillage.STARFALL.x, WorldVillage.STARFALL.z)) < 10.0:
		return true
	for k in WorldVillage.WAYSTONES:
		var w: Vector3 = WorldVillage.WAYSTONES[k]
		if p.distance_to(Vector2(w.x, w.z)) < 3.5:
			return true
	if p.distance_to(Vector2(-200.6, 178.7)) < 14.0:      # fishing hut + pier at the west path's lake end (TerrainGen.PATHS west)
		return true
	if p.distance_to(Vector2(42, 34)) < 6.0:        # playground tree
		return true
	for k in CLEARINGS:
		if p.distance_to(CLEARINGS[k][0]) < float(CLEARINGS[k][1]) + 1.0:
			return true
	return false

## No grass at all (floors of tunnel/cave).
static func in_hard_reserved(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	if (_seg_dist(p, TUNNEL_A, TUNNEL_B)[0] as float) < TUNNEL_HW + 0.5:
		return true
	if (_seg_dist(p, CAVE_A, CAVE_B)[0] as float) < CAVE_HW + 0.5 or p.distance_to(CAVE_B) < 6.0:
		return true
	if (_seg_dist(p, STAIR_A, STAIR_B)[0] as float) < 1.8:
		return true
	return false

# ------------------------------------------------------------------------------------------ meshes
var gen: TerrainGen
var scenery: WorldScenery
var _rng := RandomNumberGenerator.new()
var _glow_mats: Array[StandardMaterial3D] = []
var _glow_lights: Array[OmniLight3D] = []
var _falls_mat: ShaderMaterial
var first_stump := Vector3.ZERO

func build(g: TerrainGen, sc: WorldScenery) -> void:
	name = "Features"
	gen = g
	scenery = sc
	_rng.seed = Layout.SEED + 303
	_build_tunnel()
	_build_glade()
	_build_waterfall()
	_build_cave()
	_build_sunken_garden()
	_build_river_end()

func set_night(nf: float) -> void:
	for m in _glow_mats:
		m.emission_energy_multiplier = 0.6 + nf * 2.4
	for l in _glow_lights:
		l.light_energy = 0.3 + nf * 1.4

func _y(x: float, z: float) -> float:
	return gen.height_at(x, z)

## A decorative rock whose base may not sit above the terrain: the lowest of the 5 footprint samples (centre + 4 corners)
## caps its height, and it is sunk by a quarter of its height so it reads as bedded in. Skipped if that would bury it.
func _seated_rock(pos: Vector3, scale: Vector3, rot: float, moss: float) -> void:
	var hx := scale.x * 0.35
	var hz := scale.z * 0.35
	var ground := gen.height_at(pos.x, pos.z)
	for o in [Vector2(hx, hz), Vector2(-hx, hz), Vector2(hx, -hz), Vector2(-hx, -hz)]:
		ground = minf(ground, gen.height_at(pos.x + o.x, pos.z + o.y))
	var y := minf(pos.y, ground - scale.y * 0.25)
	if y + scale.y * 0.6 < ground:
		return      # would be fully buried: drop it
	_rock(Vector3(pos.x, y, pos.z), scale, rot, moss, false)
	# P75 wet rocks: everything beside the falling water is darker, glossier and less mossy
	var mi := get_child(get_child_count() - 1) as MeshInstance3D
	if mi and mi.material_override is ShaderMaterial:
		if _wet_mat == null:
			_wet_mat = (mi.material_override as ShaderMaterial).duplicate()
			_wet_mat.set_shader_parameter("albedo", Color(0.58, 0.6, 0.66))
			_wet_mat.set_shader_parameter("moss_amount", 0.25)
			_wet_mat.set_shader_parameter("roughness", 0.25)
		mi.material_override = _wet_mat

var _wet_mat: ShaderMaterial

func _rock(pos: Vector3, scale: Vector3, rot: float, moss: float, collide := true) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = WorldMeshes.boulder(_rng.randi() % 4)
	mi.material_override = scenery._stone_mat(moss)
	mi.position = pos
	mi.rotation.y = rot
	mi.scale = scale
	add_child(mi)
	if collide:
		var body := StaticBody3D.new()
		body.collision_mask = 0
		body.position = pos
		body.rotation.y = rot
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(scale.x * 0.8, scale.y * 0.62, scale.z * 0.8)
		cs.shape = sh
		cs.position = Vector3(0, scale.y * 0.33, 0)
		body.add_child(cs)
		add_child(body)

## Rocky arch segments along a corridor: two wall rows + overlapping roof boulders.
func _arch(a: Vector2, b: Vector2, hw: float, floor_a: float, floor_b: float, height: float, moss: float) -> void:
	var len := a.distance_to(b)
	var dir := (b - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	var n := int(len / 2.6) + 1
	for i in n + 1:
		var t := float(i) / n
		var c := a.lerp(b, t)
		var fy := lerpf(floor_a, floor_b, t)
		for s: float in [-1.0, 1.0]:
			var wp := c + side * (hw + 0.9) * s
			_rock(Vector3(wp.x, fy - 0.3, wp.y), Vector3(3.2, height * 1.15, 3.4), _rng.randf() * TAU, moss)
		var rp := c + side * _rng.randf_range(-0.4, 0.4)
		_rock(Vector3(rp.x, fy + height - 0.4, rp.y), Vector3(hw * 2.0 + 3.4, 2.6, 3.6), atan2(dir.x, dir.y), moss * 1.2, false)
	# ceiling collider so players can't jump out through gaps
	var body := StaticBody3D.new()
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(hw * 2.0 + 2.0, 1.0, len)
	cs.shape = bx
	var mid := (a + b) * 0.5
	cs.position = Vector3(mid.x, (floor_a + floor_b) * 0.5 + height + 0.3, mid.y)
	cs.rotation.y = atan2(dir.x, dir.y)
	body.add_child(cs)
	add_child(body)

## QA (floating orbs): every lantern hangs from a chain (ceiling given) or stands on a slim post with a cap.
func _lantern(pos: Vector3, col: Color, with_light: bool, ceiling := -1000.0) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.16, 0.15, 0.14)
	iron.roughness = 0.7
	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.06
	cm.bottom_radius = 0.22
	cm.height = 0.14
	cm.material = iron
	cap.mesh = cm
	cap.position = pos + Vector3(0, 0.2, 0)
	add_child(cap)
	var mount := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.material = iron
	if ceiling > pos.y:
		mm.top_radius = 0.02
		mm.bottom_radius = 0.02
		mm.height = ceiling - pos.y - 0.25
		mount.position = pos + Vector3(0, 0.27 + mm.height * 0.5, 0)
	else:
		var gy := _y(pos.x, pos.z)
		mm.top_radius = 0.05
		mm.bottom_radius = 0.08
		mm.height = maxf(0.2, pos.y - 0.2 - gy + 0.3)
		mount.position = Vector3(pos.x, gy - 0.3 + mm.height * 0.5, pos.z)
		var arm := MeshInstance3D.new()
		var am := CylinderMesh.new()
		am.top_radius = 0.03
		am.bottom_radius = 0.03
		am.height = 0.5
		am.material = iron
		arm.mesh = am
		arm.position = pos + Vector3(0, 0.3, 0)
		add_child(arm)
	mount.mesh = mm
	add_child(mount)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.5
	_glow_mats.append(m)
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.material = m
	orb.mesh = sm
	orb.position = pos
	add_child(orb)
	if with_light:
		var l := OmniLight3D.new()
		l.light_color = col
		l.omni_range = 9.0
		l.light_energy = 0.8
		l.position = pos
		l.distance_fade_enabled = true
		l.distance_fade_begin = 60.0
		l.distance_fade_length = 15.0
		add_child(l)
		_glow_lights.append(l)

func _glow_mushroom(pos: Vector3, s: float, col: Color) -> void:
	var cap_m := StandardMaterial3D.new()
	cap_m.albedo_color = col
	cap_m.emission_enabled = true
	cap_m.emission = col
	cap_m.emission_energy_multiplier = 1.0
	_glow_mats.append(cap_m)
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * s
	root.rotation = Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf() * TAU, _rng.randf_range(-0.15, 0.15))
	add_child(root)
	var stem := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.08
	cm.height = 0.35
	cm.radial_segments = 10
	cm.material = WorldMeshes.mat(Color(0.95, 0.92, 0.85))
	stem.mesh = cm
	stem.position = Vector3(0, 0.175, 0)
	root.add_child(stem)
	var cap := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.2
	sp.height = 0.2
	sp.is_hemisphere = true
	sp.radial_segments = 14
	sp.rings = 5
	sp.material = cap_m
	cap.mesh = sp
	cap.position = Vector3(0, 0.33, 0)
	root.add_child(cap)

func _build_tunnel() -> void:
	var fa := _y(TUNNEL_A.x, TUNNEL_A.y)
	var fb := _y(TUNNEL_B.x, TUNNEL_B.y)
	_arch(TUNNEL_A, TUNNEL_B, TUNNEL_HW, fa, fb, 4.2, 0.9)
	# ivy-draped entrance: a curtain of bushes beside the forest-side mouth, plus a little lantern
	var dir := (TUNNEL_B - TUNNEL_A).normalized()
	var side := Vector2(-dir.y, dir.x)
	for i in 6:
		var p := TUNNEL_B + dir * _rng.randf_range(0.5, 3.0) + side * (TUNNEL_HW + _rng.randf_range(0.8, 3.0)) * (1.0 if i % 2 == 0 else -1.0)
		var bm := MeshInstance3D.new()
		bm.mesh = WorldMeshes.bush(i % 3)
		bm.material_override = scenery._bush_material_plain()
		bm.position = Vector3(p.x, _y(p.x, p.y) - 0.1, p.y)
		bm.scale = Vector3.ONE * _rng.randf_range(1.4, 2.2)
		add_child(bm)
	var lp := TUNNEL_A.lerp(TUNNEL_B, 0.5)
	_lantern(Vector3(lp.x, (fa + fb) * 0.5 + 3.2, lp.y), Color(0.6, 0.85, 1.0), true, (fa + fb) * 0.5 + 4.2)

func _build_glade() -> void:
	var cols := [Color(0.45, 0.8, 1.0), Color(0.75, 0.55, 1.0), Color(0.5, 1.0, 0.85)]
	for i in 26:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(3.0, GLADE_R - 1.0)
		var x := GLADE.x + cos(a) * r
		var z := GLADE.z + sin(a) * r
		_glow_mushroom(Vector3(x, _y(x, z), z), _rng.randf_range(1.2, 2.6), cols[i % cols.size()])
	# a ring of standing stones and floating light motes
	for i in 7:
		var a := TAU * i / 7.0 + 0.3
		var x := GLADE.x + cos(a) * (GLADE_R - 2.0)
		var z := GLADE.z + sin(a) * (GLADE_R - 2.0)
		_rock(Vector3(x, _y(x, z) - 0.2, z), Vector3(1.1, 3.4, 1.0), a, 0.8)
	_lantern(Vector3(GLADE.x, GLADE_FLOOR + 2.4, GLADE.z), Color(0.55, 0.75, 1.0), true)
	# "where the first tree fell": a huge mossy elder stump
	var sp := "res://assets/custom/environment/trees/elder_stump.glb"
	var stump_pos := Vector3(GLADE.x - 5.0, 0, GLADE.z + 4.0)
	stump_pos.y = _y(stump_pos.x, stump_pos.z) - 0.1
	if ResourceLoader.exists(sp):
		var st: Node3D = (load(sp) as PackedScene).instantiate()
		st.position = stump_pos
		st.scale = Vector3.ONE * 2.6
		add_child(st)
		Lookdev.apply(st, "nature")
	else:
		_rock(stump_pos, Vector3(3.0, 1.6, 3.0), 0.0, 1.0, false)
	scenery._add_cylinder(stump_pos, 1.4, 1.5)
	first_stump = stump_pos
	var fx := GPUParticles3D.new()
	fx.amount = 70
	fx.lifetime = 6.0
	fx.preprocess = 6.0
	fx.position = Vector3(GLADE.x, GLADE_FLOOR + 1.5, GLADE.z)
	fx.visibility_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 15, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(GLADE_R, 1.5, GLADE_R)
	pm.gravity = Vector3(0, 0.05, 0)
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.4
	pm.spread = 180.0
	fx.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.albedo_color = Color(0.6, 0.85, 1.0) * 3.0
	qm.albedo_texture = WorldFx._dot_texture()
	q.material = qm
	fx.draw_pass_1 = q
	add_child(fx)

func _build_waterfall() -> void:
	# falling sheet: a curved ribbon from the cliff lip down to the lake, scrolling foam shader
	var top := Vector3(FALLS.x - 0.9, CLIFF_TOP + 0.5, FALLS.z)
	var bottom := Vector3(FALLS.x + 0.9, Layout.WATER_Y, FALLS.z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	var width := 7.5        # QA/P75: the 6 m sheet read as a narrow flat strip
	var pts := []
	for r in rows + 1:
		var t := float(r) / rows
		var x := lerpf(top.x, bottom.x, 1.0 - pow(1.0 - t, 2.0))
		var y := lerpf(top.y, bottom.y, t * t * 0.5 + t * 0.5)
		pts.append(Vector3(x, y, 0))
	for r in rows:
		var a: Vector3 = pts[r]
		var b: Vector3 = pts[r + 1]
		var t0 := float(r) / rows
		var t1 := float(r + 1) / rows
		var w0 := width * (1.0 + t0 * 0.25) * 0.5
		var w1 := width * (1.0 + t1 * 0.25) * 0.5
		var v := [[Vector3(a.x, a.y, FALLS.z - w0), Vector2(0, t0)], [Vector3(a.x, a.y, FALLS.z + w0), Vector2(1, t0)],
			[Vector3(b.x, b.y, FALLS.z + w1), Vector2(1, t1)], [Vector3(b.x, b.y, FALLS.z - w1), Vector2(0, t1)]]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(v[idx][1])
			st.set_normal(Vector3(1, 0.2, 0).normalized())
			st.add_vertex(v[idx][0])
	_falls_mat = ShaderMaterial.new()
	_falls_mat.shader = preload("res://src/world/shaders/waterfall.gdshader")
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _falls_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# P75 depth: a second, wider, fainter sheet just behind the front one with its own strand pattern, so the fall has volume
	var back_mat := _falls_mat.duplicate() as ShaderMaterial
	back_mat.set_shader_parameter("layer_seed", 17.3)
	back_mat.set_shader_parameter("layer_alpha", 0.6)
	back_mat.set_shader_parameter("fall_speed", 1.3)
	var back := MeshInstance3D.new()
	back.mesh = mesh
	back.material_override = back_mat
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	back.position = Vector3(-0.55, 0.0, 0.0)
	back.scale = Vector3(1.0, 1.0, 1.12)
	back.position.z = FALLS.z * (1.0 - 1.12)      # scale about the fall's centre line
	add_child(back)
	# rocks framing the fall + the rock face above the cave mouth (the lip the water pours over).
	# Owner P75: these used fixed heights and floated once the terrain changed (800 m stretch, smoothing): every rock is now
	# seated in the ground under it (never higher than the terrain allows), so none can hang in the air.
	# AD r86: the framing rocks and the lip slab (which seated itself mid-fall as a floating "mushroom shelf") are gone;
	# the cliff kit columns (WorldCliffs.waterfall) are the face. Base rocks sit IN the pool, tops 0.3-1.0 m out of the
	# water; each is a "falls_foam_spot" (group) for Lookdev's foam rings.
	var bases := [Vector2(3.2, -2.6), Vector2(4.6, 1.8), Vector2(2.4, 3.9), Vector2(6.2, -0.6), Vector2(5.4, -4.4)]
	for k in bases.size():
		var bp: Vector2 = bases[k]
		var s := 1.3 + 0.35 * float(k % 3)
		var pos := Vector3(FALLS.x + bp.x, Layout.WATER_Y + _rng.randf_range(0.3, 1.0) - s * 0.9, FALLS.z + bp.y)
		_rock(pos, Vector3(s * 1.2, s, s), _rng.randf() * TAU, 0.6, true)
		var foam := Marker3D.new()
		foam.name = "FallsFoam%d" % k
		foam.position = Vector3(pos.x, Layout.WATER_Y, pos.z)
		foam.set_meta("radius", s * 0.9)
		foam.add_to_group("falls_foam_spot")
		add_child(foam)
	# (mist and spray at the foot are drawn by the Water team: WorldWater._build_falls_mist)

func _build_cave() -> void:
	_arch(CAVE_A, CAVE_B, CAVE_HW, CAVE_FLOOR, CAVE_FLOOR + 0.4, 3.8, 0.5)
	# back chamber: a dome of rocks with crystals
	for i in 9:
		var a := TAU * i / 9.0
		var p := CAVE_B + Vector2(cos(a), sin(a)) * 6.3
		_rock(Vector3(p.x, CAVE_FLOOR - 0.4, p.y), Vector3(3.6, 5.0, 3.6), a, 0.3)
	_rock(Vector3(CAVE_B.x, CAVE_FLOOR + 4.0, CAVE_B.y), Vector3(15.0, 3.0, 15.0), 0.0, 0.4, false)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.55, 0.7, 1.0)
	cm.emission_enabled = true
	cm.emission = Color(0.45, 0.65, 1.0)
	cm.emission_energy_multiplier = 1.5
	cm.roughness = 0.2
	_glow_mats.append(cm)
	for i in 10:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(2.5, 4.8)
		var cr := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.35, _rng.randf_range(0.8, 1.8), 0.35)
		pm.material = cm
		cr.mesh = pm
		cr.position = Vector3(CAVE_B.x + cos(a) * r, CAVE_FLOOR + 0.5, CAVE_B.y + sin(a) * r)
		cr.rotation = Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4))
		add_child(cr)
	_lantern(Vector3(CAVE_B.x, CAVE_FLOOR + 2.5, CAVE_B.y), Color(0.5, 0.7, 1.0), true)

## The river slips away under a mossy rock arch at the foot of the eastern hills.
const RIVER_END := Vector3(392, 0, 363.0)
func _build_river_end() -> void:
	var c := RIVER_END
	var base_y := Layout.WATER_Y - 0.6
	for i in 7:
		var a := -PI * 0.5 + PI * float(i) / 6.0
		var p := c + Vector3(cos(a) * 1.5, 0, sin(a) * 7.0)
		_rock(Vector3(p.x, base_y, p.z), Vector3(4.5, 5.5 + absf(sin(a * 2.0)) * 2.0, 4.0), _rng.randf() * TAU, 0.85)
	_rock(Vector3(c.x + 0.5, _y(c.x + 0.5, c.z) - 0.6, c.z), Vector3(6.0, 3.0, 13.0), 0.1, 1.0, false)      # seated (QA: floated 0.97 m)
	for k in 6:
		var p := c + Vector3(_rng.randf_range(-8, 4), 0, _rng.randf_range(-11, 11))
		if absf(p.z - c.z) < 5.0 and p.x > c.x - 6.0:
			continue
		_rock(Vector3(p.x, _y(p.x, p.z) - 0.4, p.z), Vector3.ONE * _rng.randf_range(1.6, 3.0), _rng.randf() * TAU, 0.8, false)

func _build_sunken_garden() -> void:
	var c := SUNKEN
	var fy := SUNKEN_FLOOR
	# ruined columns around the edge
	var stone: Material = scenery._stone_mat(0.75)
	if stone is ShaderMaterial:
		stone = (stone as ShaderMaterial).duplicate()
		stone.set_shader_parameter("use_vertex_color", false)
		stone.set_shader_parameter("albedo", Color(0.74, 0.71, 0.68))
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		var p := Vector3(c.x + cos(a) * (SUNKEN_R - 1.6), fy, c.z + sin(a) * (SUNKEN_R - 1.6))
		var col := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.42
		cy.bottom_radius = 0.5
		cy.height = 3.6 - (i % 3) * 1.0
		cy.radial_segments = 14
		col.mesh = cy
		col.material_override = stone
		col.position = p + Vector3(0, cy.height * 0.5, 0)
		col.rotation = Vector3(_rng.randf_range(-0.05, 0.05), 0, _rng.randf_range(-0.05, 0.05))
		add_child(col)
		scenery._add_cylinder(p, 0.5, cy.height)
	# central fountain basin with water
	var basin := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 2.4
	bm.bottom_radius = 2.6
	bm.height = 0.7
	bm.radial_segments = 24
	basin.mesh = bm
	basin.material_override = stone
	basin.position = Vector3(c.x, fy + 0.35, c.z)
	add_child(basin)
	scenery._add_cylinder(Vector3(c.x, fy, c.z), 2.5, 0.7)
	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 2.15
	wm.bottom_radius = 2.15
	wm.height = 0.05
	wm.radial_segments = 24
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.3, 0.7, 0.75, 0.85)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.05
	wm.material = wmat
	water.mesh = wm
	water.position = Vector3(c.x, fy + 0.62, c.z)
	add_child(water)
	var statue := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.25
	sc.bottom_radius = 0.35
	sc.height = 1.6
	statue.mesh = sc
	statue.material_override = stone
	statue.position = Vector3(c.x, fy + 1.4, c.z)
	add_child(statue)
	_lantern(Vector3(c.x, fy + 2.4, c.z), Color(1.0, 0.8, 0.5), true)
	# flower beds and glowing blooms
	var fm := scenery._flower_mat()
	for i in 160:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(3.0, SUNKEN_R - 1.0)
		var x := c.x + cos(a) * r
		var z := c.z + sin(a) * r
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(1.0, 1.6)), Vector3(x, _y(x, z) - 0.02, z))
		scenery._add_inst("flower", WorldMeshes.flower(), fm, xf, scenery._flower_colour(), 80.0, false, 32.0)
	for i in 8:
		var a := _rng.randf() * TAU
		var x := c.x + cos(a) * 6.0
		var z := c.z + sin(a) * 6.0
		_glow_mushroom(Vector3(x, _y(x, z), z), 1.6, Color(1.0, 0.6, 0.85))
	# stair planks down the hidden ramp + a hedge hiding the top
	var steps := 9
	for i in steps:
		var t := (i + 0.5) / steps
		var p := STAIR_A.lerp(STAIR_B, t)
		var mi := MeshInstance3D.new()
		mi.mesh = WorldMeshes.box(Vector3(2.4, 0.18, 0.55), WorldMeshes.mat(Color(0.62, 0.6, 0.56)))
		mi.position = Vector3(p.x, _y(p.x, p.y) + 0.06, p.y)
		mi.rotation.y = atan2((STAIR_B - STAIR_A).x, (STAIR_B - STAIR_A).y)
		add_child(mi)
	var dir := (STAIR_B - STAIR_A).normalized()
	for k in 5:
		var p := STAIR_B + dir * 3.2 + Vector2(-dir.y, dir.x) * (k - 2) * 1.6
		var bm2 := MeshInstance3D.new()
		bm2.mesh = WorldMeshes.bush(k % 3)
		bm2.material_override = scenery._bush_material_plain()
		bm2.position = Vector3(p.x, _y(p.x, p.y) - 0.15, p.y)
		bm2.scale = Vector3(2.0, 1.6, 2.0)
		add_child(bm2)
