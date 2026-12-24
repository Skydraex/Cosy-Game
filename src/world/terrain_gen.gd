class_name TerrainGen
extends RefCounted
## Deterministic valley heightfield (seeded by Layout.SEED).
## Heights are sampled on a regular 1 m grid covering -EXTENT..EXTENT on X and Z; the render mesh,
## the collision and height_at() all use exactly these samples and the same triangulation, so
## objects placed with height_at() sit precisely on the visible surface.
##
## Per-sample masks (Color): r = dirt path, g = forest, b = meadow, a = quarry.

const CELL := 1.0
const EXTENT := 448.0                       # SPEC v31: mesh spans -448..448 (rim beyond the walls at +-400)
const N := 897                              # samples per side (EXTENT*2/CELL + 1)
const CHUNK := 64                           # cells per chunk side (65 samples -> Jolt-friendly 2^n+1)
const CHUNKS := 14                          # chunks per side

const VILLAGE_FLAT := 80.0                  # flat radius used for the village (>= Layout.VILLAGE_RADIUS)
const VILLAGE_BLEND := 20.0
const PLOT_MARGIN := 4.0                    # flat margin around each plot square
const PLOT_BLEND := 12.0
const PATH_HALF_WIDTH := 1.9

## The south street climbs to the village gate: the ground rises STREET_RISE over the steps at z = STEPS_Z..+1.4 (WorldVillage dresses them).
const STEPS_Z := 48.0
const STREET_RISE := 0.48
const STREET_RISE_LEN := 2.4      # v20: 0.48 m over 2.4 m (peak ~17 deg), so mounts ride the slope beside the steps
## v0.2.2 village terraces + lanes (ENV_BRIEF §3.3/§4): beyond the plaza two roads climb onto terraces, each through a
## bank with stone steps (WorldVillage dresses them), and are lined with cottages on flat pads.
## [road key, bank start (m along the road), bank length, rise (m), lane start, lane end]
const LANES := [["meadow", 13.0, 5.5, 1.2, 19.5, 46.0], ["quarry", 11.0, 10.5, 2.0, 22.5, 45.0]]     # bank lengths keep the road under ~19 deg (mounts, SPEC v20)
## Lane cottages: [model, width, depth] (measured from the GLBs), used in turn.
const LANE_HOUSES := [["cottage_stone", 8.5, 7.6], ["cottage_round", 7.5, 8.2], ["cottage_thatch", 8.3, 7.4], ["cottage_tall", 9.0, 7.8]]
## Kept clear of lane cottages: [centre, radius] (windmill, trading post, plaza buildings' backs, picnic lawn).
const LANE_KEEP := [[Vector2(38.8, -9.7), 8.5], [Vector2(31.0, 20.0), 8.5], [Vector2(19.7, -6.4), 7.0], [Vector2(13.3, 18.6), 8.5],
	[Vector2(0.0, -20.6), 8.0], [Vector2(22.0, 12.5), 3.5]]

const LAKE_DEPTH := 2.3
const RIVER_DEPTH := 1.4
const RIVER_HALF_WIDTH := 6.0

## Path network (waypoints, Catmull-Rom smoothed). Names are informative only.
const PATHS := {
	"west": [Vector2(-24.0, 5.0), Vector2(-40.0, 7.0), Vector2(-71.4, 9.6), Vector2(-113.5, 11.5), Vector2(-151.1, 15.1), Vector2(-169.0, 41.8), Vector2(-177.6, 82.5), Vector2(-177.7, 120.9), Vector2(-182.5, 150.0), Vector2(-200.6, 178.7)],
	"south": [Vector2(-1.0, 24.0), Vector2(-4.0, 40.0), Vector2(-9.3, 66.7), Vector2(-11.3, 108.8), Vector2(-11.7, 150.9), Vector2(-7.2, 193.1), Vector2(0.0, 230.7), Vector2(1.9, 251.8)],
	"forest": [Vector2(-17.0, -18.0), Vector2(-33.2, -38.6), Vector2(-70.6, -81.1), Vector2(-104.1, -122.8), Vector2(-139.4, -165.1), Vector2(-163.4, -197.6)],
	"quarry": [Vector2(17.0, -18.0), Vector2(38.8, -42.2), Vector2(87.1, -80.9), Vector2(137.2, -117.9), Vector2(182.0, -157.6), Vector2(203.2, -176.4)],
	"meadow": [Vector2(25.0, 6.0), Vector2(45.5, 14.5), Vector2(91.7, 47.3), Vector2(134.0, 96.2), Vector2(174.6, 148.6), Vector2(199.3, 180.2)],
}

var heights := PackedFloat32Array()
var masks := PackedColorArray()
var river_sd := PackedFloat32Array()        # signed distance to water edge (lake/river), metres; big when far
var path_dist := PackedFloat32Array()       # distance to nearest path centreline
var path_polylines: Array = []              # Array[PackedVector2Array] (smoothed)
var lane_rise := PackedFloat32Array()       # terrace height added inside the village pad
## Lane cottage slots: {model, role, front: Vector3, facing: Vector3, centre: Vector2, axis: Vector2, hw, hd, y}
var lane_slots: Array = []

var _n_base := FastNoiseLite.new()
var _n_detail := FastNoiseLite.new()
var _n_ridge := FastNoiseLite.new()
var _n_rim := FastNoiseLite.new()
var _n_shape := FastNoiseLite.new()

func _init() -> void:
	_setup_noise(_n_base, 1, 0.0055, 2, FastNoiseLite.FRACTAL_FBM)     # v20: 2 octaves (4 made 0.4 m bumps every ~11 m)
	_setup_noise(_n_detail, 2, 0.045, 2, FastNoiseLite.FRACTAL_FBM)
	_setup_noise(_n_ridge, 3, 0.02, 3, FastNoiseLite.FRACTAL_RIDGED)
	_setup_noise(_n_rim, 4, 0.011, 4, FastNoiseLite.FRACTAL_FBM)
	_setup_noise(_n_shape, 5, 0.03, 2, FastNoiseLite.FRACTAL_FBM)

func _setup_noise(n: FastNoiseLite, s: int, f: float, oct: int, fractal: int) -> void:
	n.seed = Layout.SEED + s * 7919
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = f
	n.fractal_type = fractal
	n.fractal_octaves = oct

# ------------------------------------------------------------------------------------------ build
func generate() -> void:
	var total := N * N
	heights.resize(total)
	masks.resize(total)
	river_sd.resize(total)
	path_dist.resize(total)
	river_sd.fill(1.0e6)
	path_dist.fill(1.0e6)
	var tm := BootTimer.new()
	_build_paths()
	_raster_water()
	_build_lanes()
	tm.lap("terrain.paths+water+lanes")
	for iz in N:
		var z := -EXTENT + iz * CELL
		var row := iz * N
		for ix in N:
			var x := -EXTENT + ix * CELL
			var i := row + ix
			heights[i] = _height(x, z, river_sd[i], i)
			var pw := 1.0 - smoothstep(PATH_HALF_WIDTH - 0.6, PATH_HALF_WIDTH + 1.0, path_dist[i])
			# SPEC v33: no biome discs. g = tree cover (groves), b = flower/forage patches, a = rocky ground (cliff feet,
			# outcrops, boulder fields), so ground colour, grass density and decor follow the real geography.
			masks[i] = Color(pw, WorldPlacement.grove_at(x, z), WorldPlacement.patch_at(x, z) * 0.8, _rocky_w(x, z))
	tm.lap("terrain.heights+masks")
	_grade_paths()
	tm.lap("terrain.grade_paths")
	_smooth_walkable()
	tm.lap("terrain.smooth_walkable")
	_apply_pads()
	_build_climb()
	tm.lap("terrain.pads+climb")

## Boot-time profiling (--world-timing): prints "[world_t] <phase> <ms> ms <static MB> MB" per lap.
class BootTimer:
	var on := OS.get_cmdline_user_args().has("--world-timing")
	var t := Time.get_ticks_usec()
	func lap(label: String) -> void:
		if on:
			var now := Time.get_ticks_usec()
			print("[world_t] %-34s %7.0f ms  %5d MB" % [label, (now - t) / 1000.0, OS.get_static_memory_usage() / 1048576])
			t = now

func _build_paths() -> void:
	path_polylines.clear()
	for key in PATHS:
		var pts: Array = PATHS[key]
		var out := PackedVector2Array()
		for s in pts.size() - 1:
			var p0: Vector2 = pts[max(s - 1, 0)]
			var p1: Vector2 = pts[s]
			var p2: Vector2 = pts[s + 1]
			var p3: Vector2 = pts[min(s + 2, pts.size() - 1)]
			for k in 6:
				var t := k / 6.0
				out.append(_catmull(p0, p1, p2, p3, t))
		out.append(pts[pts.size() - 1])
		# gentle wobble so paths feel hand-trodden
		for j in range(1, out.size() - 1):
			var w := _n_shape.get_noise_2d(out[j].x * 3.0, out[j].y * 3.0) * 1.2
			var dir := (out[j + 1] - out[j - 1]).normalized()
			out[j] += Vector2(-dir.y, dir.x) * w
		path_polylines.append(out)
		for j in out.size() - 1:
			_raster_segment(path_dist, out[j], out[j + 1], PATH_HALF_WIDTH + 4.0, 0.0)

static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

## Writes min(distance - offset) into `field` for every sample within `band` of segment a-b.
func _raster_segment(field: PackedFloat32Array, a: Vector2, b: Vector2, band: float, offset: float) -> void:
	var x0 := clampi(int(floor((minf(a.x, b.x) - band + EXTENT) / CELL)), 0, N - 1)
	var x1 := clampi(int(ceil((maxf(a.x, b.x) + band + EXTENT) / CELL)), 0, N - 1)
	var z0 := clampi(int(floor((minf(a.y, b.y) - band + EXTENT) / CELL)), 0, N - 1)
	var z1 := clampi(int(ceil((maxf(a.y, b.y) + band + EXTENT) / CELL)), 0, N - 1)
	var ab := b - a
	var l2 := maxf(ab.length_squared(), 0.0001)
	for iz in range(z0, z1 + 1):
		var pz := -EXTENT + iz * CELL
		for ix in range(x0, x1 + 1):
			var px := -EXTENT + ix * CELL
			var t := clampf(((px - a.x) * ab.x + (pz - a.y) * ab.y) / l2, 0.0, 1.0)
			var dx := px - (a.x + ab.x * t)
			var dz := pz - (a.y + ab.y * t)
			var d := sqrt(dx * dx + dz * dz) - offset
			var i := iz * N + ix
			if d < field[i]:
				field[i] = d

## Signed distance to the water edge for lake + river (negative = under water).
func _raster_water() -> void:
	var lc: Vector3 = Layout.LAKE.center
	var lr: float = Layout.LAKE.radius
	var band := 46.0
	# lake (noisy radius)
	var x0 := clampi(int((lc.x - lr * 1.3 - band + EXTENT) / CELL), 0, N - 1)
	var x1 := clampi(int((lc.x + lr * 1.3 + band + EXTENT) / CELL), 0, N - 1)
	var z0 := clampi(int((lc.z - lr * 1.3 - band + EXTENT) / CELL), 0, N - 1)
	var z1 := clampi(int((lc.z + lr * 1.3 + band + EXTENT) / CELL), 0, N - 1)
	for iz in range(z0, z1 + 1):
		var pz := -EXTENT + iz * CELL
		for ix in range(x0, x1 + 1):
			var px := -EXTENT + ix * CELL
			var dx := px - lc.x
			var dz := pz - lc.z
			var d := sqrt(dx * dx + dz * dz)
			var ang := atan2(dz, dx)
			var r := lr * (1.0 + 0.13 * _n_shape.get_noise_2d(cos(ang) * 40.0, sin(ang) * 40.0) + 0.05 * sin(ang * 3.0 + 1.0))
			var sd := d - r
			var i := iz * N + ix
			if sd < river_sd[i]:
				river_sd[i] = sd
	# river (polyline, wobbly width)
	var tmp := PackedFloat32Array()
	tmp.resize(N * N)
	tmp.fill(1.0e6)
	var pts: Array = Layout.RIVER
	var poly := PackedVector2Array()
	for s in pts.size() - 1:
		var p0: Vector3 = pts[max(s - 1, 0)]
		var p1: Vector3 = pts[s]
		var p2: Vector3 = pts[s + 1]
		var p3: Vector3 = pts[min(s + 2, pts.size() - 1)]
		for k in 8:
			poly.append(_catmull(Vector2(p0.x, p0.z), Vector2(p1.x, p1.z), Vector2(p2.x, p2.z), Vector2(p3.x, p3.z), k / 8.0))
	var last: Vector3 = pts[pts.size() - 1]
	poly.append(Vector2(last.x, last.z))
	river_polyline = poly
	for j in poly.size() - 1:
		_raster_segment(tmp, poly[j], poly[j + 1], band, 0.0)
	for i in tmp.size():
		if tmp[i] < 1.0e5:
			var ix := i % N
			var iz := i / N
			var px := -EXTENT + ix * CELL
			var pz := -EXTENT + iz * CELL
			# the river disappears into the eastern rim (no gorge through the mountains)
			var fade := smoothstep(360.0, 400.0, px)
			tmp[i] += fade * 30.0
			var hw := RIVER_HALF_WIDTH + 1.6 * _n_shape.get_noise_2d(px * 0.5, pz * 0.5)
			var sd := tmp[i] - hw
			if sd < river_sd[i]:
				river_sd[i] = sd
	# SPEC v33 streams: narrow wobbly channels at water level
	stream_mask.resize(N * N)
	stream_mask.fill(0)
	for st in WorldFeatures.STREAMS:
		var sp := PackedVector2Array()
		for k in st.size() - 1:
			var q0: Vector2 = st[maxi(k - 1, 0)]
			var q1: Vector2 = st[k]
			var q2: Vector2 = st[k + 1]
			var q3: Vector2 = st[mini(k + 2, st.size() - 1)]
			for t in 8:
				sp.append(_catmull(q0, q1, q2, q3, t / 8.0))
		sp.append(st[st.size() - 1])
		var stmp := PackedFloat32Array()
		stmp.resize(N * N)
		stmp.fill(1.0e6)
		for j in sp.size() - 1:
			_raster_segment(stmp, sp[j], sp[j + 1], 22.0, 0.0)
		for i in stmp.size():
			if stmp[i] < 1.0e5:
				var px := -EXTENT + (i % N) * CELL
				var pz := -EXTENT + (i / N) * CELL
				var sd := stmp[i] - (WorldFeatures.STREAM_HW + 0.5 * _n_shape.get_noise_2d(px * 0.7, pz * 0.7))
				if sd < 0.5:
					stream_mask[i] = 1
				if sd < river_sd[i]:
					river_sd[i] = sd
	# ponds
	for pd in WorldFeatures.all_ponds():
		var c: Vector2 = pd[0]
		var rr: float = pd[1] + band
		for iz in range(clampi(int((c.y - rr + EXTENT) / CELL), 0, N - 1), clampi(int((c.y + rr + EXTENT) / CELL), 0, N - 1) + 1):
			for ix in range(clampi(int((c.x - rr + EXTENT) / CELL), 0, N - 1), clampi(int((c.x + rr + EXTENT) / CELL), 0, N - 1) + 1):
				var i := iz * N + ix
				var sd := WorldFeatures.pond_sd(-EXTENT + ix * CELL, -EXTENT + iz * CELL, _n_shape)
				if sd < river_sd[i]:
					river_sd[i] = sd

var river_polyline := PackedVector2Array()
var stream_mask := PackedByteArray()    # 1 = stream bed (shallow)

# ------------------------------------------------------------------------------------------ height
func _biome_w(x: float, z: float, b: Dictionary, k: float) -> float:
	var c: Vector3 = b.center
	var r: float = b.radius
	var d := Vector2(x - c.x, z - c.z).length()
	return 1.0 - smoothstep(r * 0.55, r * k, d)

static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)

static func _smax(a: float, b: float, k: float) -> float:
	return -_smin(-a, -b, k)

func _height(x: float, z: float, wsd: float, i := -1) -> float:
	var n := _n_base.get_noise_2d(x, z)
	var dn := _n_detail.get_noise_2d(x, z)
	var h := 1.0 + n * 3.4 + dn * 0.08
	# SPEC v33: no meadow / forest / quarry discs. Gentle landscape character only, so it reads as real geography:
	# a damper, flatter south-west lowland, rounded knolls in the rockier north, soft rolls on the sunny south-east.
	var damp := clampf(1.0 - Vector2(x + 200.0, z - 200.0).length() / 330.0, 0.0, 1.0)
	var rocky := clampf((-z - 60.0) / 300.0, 0.0, 1.0)
	var sunny := clampf(1.0 - Vector2(x - 220.0, z - 120.0).length() / 330.0, 0.0, 1.0)
	h = lerpf(h, 0.9 + n * 1.6 + dn * 0.05, sunny * 0.8)
	h -= damp * 0.5
	if rocky > 0.0:
		var r := _n_shape.get_noise_2d(x * 0.6, z * 0.6) * 0.5 + 0.5
		h += rocky * (r * r * 4.0 + n * 1.2)
	# groves sit on slightly raised, knolly ground (trees on little rises read well)
	var gw := WorldPlacement.grove_at(x, z)
	if gw > 0.05:
		var r2 := _n_shape.get_noise_2d(x * 0.6 + 31.0, z * 0.6) * 0.5 + 0.5
		h += gw * r2 * r2 * 1.6
	# mountain rim (rounded square)
	var ax := absf(x)
	var az := absf(z)
	var dd := pow(pow(ax, 6.0) + pow(az, 6.0), 1.0 / 6.0)
	var rn2 := _n_rim.get_noise_2d(x, z)
	var rw := smoothstep(352.0, 440.0, dd + rn2 * 14.0)
	if rw > 0.0:
		var ridge := 1.0 - absf(_n_ridge.get_noise_2d(x * 0.5, z * 0.5))
		h += rw * (30.0 + rn2 * 10.0 + ridge * ridge * 9.0) + maxf(dd - 428.0, 0.0) * 0.9
	# never dip to water level by accident
	h = _smax(h, 0.15, 0.6)
	# lake + river carve
	if wsd < 60.0:
		var target: float
		if wsd < 0.0:
			var maxd := LAKE_DEPTH if _lake_dist(x, z) < Layout.LAKE.radius * 1.25 else RIVER_DEPTH
			if WorldFeatures.pond_sd(x, z, _n_shape) < 0.5:
				maxd = 1.3
			if i >= 0 and stream_mask.size() > i and stream_mask[i] == 1:
				maxd = WorldFeatures.STREAM_DEPTH
			# gentle first metres in the lake (wading shelf, wide turquoise shallows); rivers and ponds keep the steeper bed
			var fall := 0.16 if maxd == LAKE_DEPTH else 0.35
			target = Layout.WATER_Y - 0.05 - maxd * (1.0 - exp(wsd * fall))
			h = target
		else:
			var steep := lerpf(0.07, 0.012, rw)        # soft, wide banks where the river meets the rim (no gorge walls)
			target = Layout.WATER_Y - 0.05 + wsd * 0.2 + pow(maxf(wsd - 7.0, 0.0), 2.0) * steep
			h = _smin(h, target, 0.8)
	# landmarks & secrets (glade, tunnel, waterfall cliff + cave, sunken garden)
	h = WorldFeatures.shape(x, z, h)
	# SPEC v32: ridges, bluffs and escarpments for climbing and gliding (deliberate landforms, walkable ramp up each)
	h = WorldLandforms.shape(x, z, h)
	# flat play areas (exactly 0)
	var f := _flat_w(x, z) * (smoothstep(1.0, 6.0, wsd) if wsd < 6.0 else 1.0)
	if f > 0.0:
		var pad := STREET_RISE * smoothstep(STEPS_Z, STEPS_Z + STREET_RISE_LEN, z) * (1.0 - smoothstep(12.0, 22.0, absf(x + 6.0)))
		if i >= 0 and lane_rise.size() > i:
			pad += lane_rise[i]
		h = lerpf(h, pad, f)
	return h

# ------------------------------------------------------------------------------------------ lanes + terraces
## Point and unit direction at arc length `s` along a road polyline: [Vector2, Vector2].
func road_at(key: String, s: float) -> Array:
	var poly: PackedVector2Array = path_polylines[PATHS.keys().find(key)]
	var acc := 0.0
	for j in poly.size() - 1:
		var seg := poly[j + 1] - poly[j]
		var l := seg.length()
		if acc + l >= s or j == poly.size() - 2:
			var t := clampf((s - acc) / maxf(l, 0.001), 0.0, 1.0)
			return [poly[j] + seg * t, seg / maxf(l, 0.001)]
		acc += l
	return [poly[poly.size() - 1], Vector2.RIGHT]

func _dist_to_poly(poly: PackedVector2Array, p: Vector2) -> float:
	var best := 1.0e9
	for j in poly.size() - 1:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, poly[j], poly[j + 1]).distance_to(p))
	return best

## Terrace field (rise beyond each lane's bank, fading out 16-26 m to the side of the road) and the lane cottage slots.
func _build_lanes() -> void:
	lane_rise.resize(N * N)
	lane_rise.fill(0.0)
	var best_d := PackedFloat32Array()
	best_d.resize(N * N)
	best_d.fill(1.0e6)
	var band := 26.0
	for lane in LANES:
		var poly: PackedVector2Array = path_polylines[PATHS.keys().find(String(lane[0]))]
		var s0: float = lane[1]
		var bl: float = lane[2]
		var rise: float = lane[3]
		var acc := 0.0
		for j in poly.size() - 1:
			var a := poly[j]
			var b := poly[j + 1]
			var ab := b - a
			var l := ab.length()
			if acc > float(lane[5]) + 30.0:
				break
			var x0 := clampi(int(floor((minf(a.x, b.x) - band + EXTENT) / CELL)), 0, N - 1)
			var x1 := clampi(int(ceil((maxf(a.x, b.x) + band + EXTENT) / CELL)), 0, N - 1)
			var z0 := clampi(int(floor((minf(a.y, b.y) - band + EXTENT) / CELL)), 0, N - 1)
			var z1 := clampi(int(ceil((maxf(a.y, b.y) + band + EXTENT) / CELL)), 0, N - 1)
			for iz in range(z0, z1 + 1):
				var pz := -EXTENT + iz * CELL
				for ix in range(x0, x1 + 1):
					var px := -EXTENT + ix * CELL
					var t := clampf(((px - a.x) * ab.x + (pz - a.y) * ab.y) / maxf(l * l, 0.0001), 0.0, 1.0)
					var d := Vector2(px - (a.x + ab.x * t), pz - (a.y + ab.y * t)).length()
					var k := iz * N + ix
					if d < best_d[k]:
						best_d[k] = d
						var sv := acc + t * l
						lane_rise[k] = rise * smoothstep(s0, s0 + bl, sv) * (1.0 - smoothstep(16.0, 26.0, d))
			acc += l
	# cottage slots: both sides of each lane, setback 4.5-5.5 m, 2.0-3.5 m gaps, models in turn
	lane_slots.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = Layout.SEED + 77
	var hk := 0
	var role_n := 7
	for lane in LANES:
		var key := String(lane[0])
		for side: float in [1.0, -1.0]:
			var cur: float = lane[4]
			while cur < float(lane[5]):
				var spec: Array = LANE_HOUSES[hk % LANE_HOUSES.size()]
				var w: float = spec[1]
				var dpt: float = spec[2]
				var rp: Array = road_at(key, cur + w * 0.5)
				var p: Vector2 = rp[0]
				var dir: Vector2 = rp[1]
				var n := Vector2(-dir.y, dir.x) * side
				var front := p + n * rng.randf_range(4.5, 5.5)
				var centre := front + n * dpt * 0.5
				var axis := dir
				if _slot_ok(key, centre, axis, w * 0.5, dpt * 0.5):
					lane_slots.append({"model": spec[0], "role": "home_%d" % role_n, "front": Vector3(front.x, 0, front.y),
						"facing": Vector3(-n.x, 0, -n.y), "centre": centre, "axis": axis, "hw": w * 0.5, "hd": dpt * 0.5, "y": 0.0})
					role_n += 1
					hk += 1
					cur += w + rng.randf_range(2.0, 3.5)
				else:
					cur += 2.0

func _slot_ok(key: String, c: Vector2, ax: Vector2, hw: float, hd: float) -> bool:
	if c.length() < 26.0 or c.length() > 62.0:
		return false
	var ay := ax.orthogonal()
	var corners := [c + ax * hw + ay * hd, c - ax * hw + ay * hd, c + ax * hw - ay * hd, c - ax * hw - ay * hd, c]
	for q in corners:
		var qv: Vector2 = q
		if absf(qv.x) > 395.0 or absf(qv.y) > 395.0:
			return false
		if river_sd[_idx(qv.x, qv.y)] < 6.0:
			return false
		for kp in LANE_KEEP:
			if qv.distance_to(kp[0]) < float(kp[1]):
				return false
		for k2 in PATHS:
			if k2 == key:
				continue
			if _dist_to_poly(path_polylines[PATHS.keys().find(k2)], qv) < 4.5:
				return false
	for sl in lane_slots:
		if (sl.centre as Vector2).distance_to(c) < hw + float(sl.hw) + 1.5:
			return false
	return true

# ------------------------------------------------------------------------------------------ v20 smooth ground
## Paths: each road gets a smooth elevation profile along its spline (natural height averaged over ~24 m, slope capped at
## 0.3 = 17 deg), and the ground within 7.5 m of the centreline blends to it (full on the road, soft shoulders).
func _grade_paths() -> void:
	var best := PackedFloat32Array()
	best.resize(N * N)
	best.fill(1.0e6)
	var target := PackedFloat32Array()
	target.resize(N * N)
	var band := 7.5
	for poly in path_polylines:
		var pl: PackedVector2Array = poly
		var m := pl.size()
		var prof := PackedFloat32Array()
		prof.resize(m)
		var cum := PackedFloat32Array()
		cum.resize(m)
		for k in m:
			prof[k] = heights[_idx(pl[k].x, pl[k].y)]
			cum[k] = 0.0 if k == 0 else cum[k - 1] + pl[k].distance_to(pl[k - 1])
		for it in 6:      # moving average (~ +-12 m)
			var nxt := prof.duplicate()
			for k in m:
				var acc := 0.0
				var wsum := 0.0
				for q in range(maxi(0, k - 3), mini(m, k + 4)):
					acc += prof[q]
					wsum += 1.0
				nxt[k] = acc / wsum
			prof = nxt
		for it in 2:      # cap the slope both ways
			for k in range(1, m):
				var dl := maxf(cum[k] - cum[k - 1], 0.01)
				prof[k] = clampf(prof[k], prof[k - 1] - dl * 0.3, prof[k - 1] + dl * 0.3)
			for k in range(m - 2, -1, -1):
				var dl2 := maxf(cum[k + 1] - cum[k], 0.01)
				prof[k] = clampf(prof[k], prof[k + 1] - dl2 * 0.3, prof[k + 1] + dl2 * 0.3)
		for j in m - 1:
			var a := pl[j]
			var b := pl[j + 1]
			var ab := b - a
			var l2 := maxf(ab.length_squared(), 0.0001)
			var x0 := clampi(int(floor((minf(a.x, b.x) - band + EXTENT) / CELL)), 0, N - 1)
			var x1 := clampi(int(ceil((maxf(a.x, b.x) + band + EXTENT) / CELL)), 0, N - 1)
			var z0 := clampi(int(floor((minf(a.y, b.y) - band + EXTENT) / CELL)), 0, N - 1)
			var z1 := clampi(int(ceil((maxf(a.y, b.y) + band + EXTENT) / CELL)), 0, N - 1)
			for iz in range(z0, z1 + 1):
				var pz := -EXTENT + iz * CELL
				for ix in range(x0, x1 + 1):
					var px := -EXTENT + ix * CELL
					var t := clampf(((px - a.x) * ab.x + (pz - a.y) * ab.y) / l2, 0.0, 1.0)
					var d := Vector2(px - (a.x + ab.x * t), pz - (a.y + ab.y * t)).length()
					var k2 := iz * N + ix
					if d < best[k2]:
						best[k2] = d
						target[k2] = lerpf(prof[j], prof[j + 1], t)
	for k in N * N:
		var d: float = best[k]
		if d > band or river_sd[k] < 2.5:
			continue
		var ix := k % N
		var iz := k / N
		var x := -EXTENT + ix * CELL
		var z := -EXTENT + iz * CELL
		if WorldFeatures.in_hard_reserved(x, z):
			continue
		var w := 1.0 - smoothstep(PATH_HALF_WIDTH + 0.3, band, d)
		w *= 1.0 - _flat_w(x, z)          # the village pad is already level
		heights[k] = lerpf(heights[k], target[k], w)

## Two light box-blur passes over walkable ground (not cliffs, quarry walls, the mountain rim, water banks or secret
## features): removes the last small bumps without changing the shape of the land.
func _smooth_walkable() -> void:
	var wgt := PackedFloat32Array()
	wgt.resize(N * N)
	for k in N * N:
		var ix := k % N
		var iz := k / N
		var x := -EXTENT + ix * CELL
		var z := -EXTENT + iz * CELL
		var w := 1.0
		if absf(x) > 335.0 or absf(z) > 335.0:
			var dd := pow(pow(absf(x), 6.0) + pow(absf(z), 6.0), 1.0 / 6.0)
			w = 1.0 - smoothstep(340.0, 352.0, dd)
		w *= 1.0 - smoothstep(0.25, 0.5, masks[k].a)          # quarry
		w *= smoothstep(1.5, 4.0, river_sd[k])                 # banks keep their shape
		if w > 0.0 and WorldFeatures.in_reserved(x, z, 2.0):
			w = 0.0
		if w > 0.0 and WorldLandforms.climbable_at(x, z):
			w = 0.0                                             # keep the cliff slabs crisp
		wgt[k] = w
	for it in 2:
		var src := heights.duplicate()
		for iz in range(1, N - 1):
			for ix in range(1, N - 1):
				var k := iz * N + ix
				var w: float = wgt[k]
				if w <= 0.0:
					continue
				var avg := (src[k] * 4.0 + src[k - 1] + src[k + 1] + src[k - N] + src[k + N]) / 8.0
				heights[k] = lerpf(src[k], avg, w)

## Flattens each cottage's footprint (+3 m soft margin) to the ground height at its centre; records it as the slot's y.
func _apply_pads() -> void:
	for sl in lane_slots:
		var c: Vector2 = sl.centre
		var y := heights[_idx(c.x, c.y)]
		sl.y = y
		sl.front = Vector3((sl.front as Vector3).x, y, (sl.front as Vector3).z)
		var ax: Vector2 = sl.axis
		var ay := ax.orthogonal()
		var hw: float = sl.hw
		var hd: float = sl.hd
		var r := maxf(hw, hd) + 7.0
		for iz in range(clampi(int((c.y - r + EXTENT) / CELL), 0, N - 1), clampi(int((c.y + r + EXTENT) / CELL), 0, N - 1) + 1):
			for ix in range(clampi(int((c.x - r + EXTENT) / CELL), 0, N - 1), clampi(int((c.x + r + EXTENT) / CELL), 0, N - 1) + 1):
				var q := Vector2(-EXTENT + ix * CELL, -EXTENT + iz * CELL) - c
				var ox := maxf(absf(q.dot(ax)) - (hw + 0.6), 0.0)
				var oz := maxf(absf(q.dot(ay)) - (hd + 0.6), 0.0)
				var w := 1.0 - smoothstep(0.0, 6.0, Vector2(ox, oz).length())
				if w > 0.0:
					var k := iz * N + ix
					heights[k] = lerpf(heights[k], y, w)

## True inside a lane cottage footprint (+margin): spawns and scenery keep out.
func in_lane_slot(x: float, z: float, margin := 0.0) -> bool:
	for sl in lane_slots:
		var q := Vector2(x, z) - (sl.centre as Vector2)
		var ax: Vector2 = sl.axis
		if absf(q.dot(ax)) < float(sl.hw) + margin and absf(q.dot(ax.orthogonal())) < float(sl.hd) + margin:
			return true
	return false

func _lake_dist(x: float, z: float) -> float:
	var lc: Vector3 = Layout.LAKE.center
	return Vector2(x - lc.x, z - lc.z).length()

func _flat_w(x: float, z: float) -> float:
	var dv := Vector2(x - Layout.VILLAGE.x, z - Layout.VILLAGE.z).length()
	var w := 1.0 - smoothstep(VILLAGE_FLAT, VILLAGE_FLAT + VILLAGE_BLEND, dv)
	if w >= 1.0:
		return 1.0
	var half := Layout.PLOT_SIZE * 0.5 + PLOT_MARGIN
	for c in Layout.PLOTS:
		var ex := maxf(absf(x - c.x) - half, 0.0)
		var ez := maxf(absf(z - c.z) - half, 0.0)
		var e := sqrt(ex * ex + ez * ez)
		if e < PLOT_BLEND:
			w = maxf(w, 1.0 - smoothstep(0.0, PLOT_BLEND, e))
	return w

# ------------------------------------------------------------------------------------------ queries
## Exact surface height (same triangulation as the mesh: each cell split along its (0,0)-(1,1) diagonal).
func height_at(x: float, z: float) -> float:
	var fx := clampf((x + EXTENT) / CELL, 0.0, N - 1.001)
	var fz := clampf((z + EXTENT) / CELL, 0.0, N - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * N + ix
	var h00 := heights[i]
	var h11 := heights[i + N + 1]
	if tx >= tz:
		var h10 := heights[i + 1]
		return h00 + (h10 - h00) * tx + (h11 - h10) * tz
	var h01 := heights[i + N]
	return h00 + (h11 - h01) * tx + (h01 - h00) * tz

## SPEC v36.1 (owner): the natural landscape is climbable by default: any terrain sample at 50 deg or steeper (cliffs, rock
## shelves, outcrop rims, steep hill and mountain slopes up to the soft boundary, gorge walls). Under 50 deg you just walk.
## Opt-outs on terrain: water (lake, river, streams, ponds, banks under water) and the waterfall curtain.
## (Buildings, walls, fences, trees, props, bridges and piers are never climbable; that is the colliders' side.)
## The climb probe reads `climbable_at` (a lookup, no maths per frame).
var climb := PackedByteArray()
const CLIMB_MIN_GRAD := 1.19          # tan(50 deg)

func _build_climb() -> void:
	climb.resize(N * N)
	climb.fill(0)
	var fx := Vector2(WorldFeatures.FALLS.x, WorldFeatures.FALLS.z)
	for iz in range(1, N - 1):
		for ix in range(1, N - 1):
			var k := iz * N + ix
			var gx := (heights[k + 1] - heights[k - 1]) * 0.5 / CELL
			var gz := (heights[k + N] - heights[k - N]) * 0.5 / CELL
			if gx * gx + gz * gz < CLIMB_MIN_GRAD * CLIMB_MIN_GRAD:
				continue
			if river_sd[k] < 0.5 or heights[k] < Layout.WATER_Y + 0.2:
				continue
			var x := -EXTENT + ix * CELL
			var z := -EXTENT + iz * CELL
			if absf(z - fx.y) < 4.8 and absf(x - fx.x) < 2.5:   # SPEC v36.1: only the water curtain itself is opted out
				continue
			climb[k] = 1

func climbable_at(x: float, z: float) -> bool:
	return climb.size() == N * N and climb[_idx(x, z)] == 1

var _rocky := PackedFloat32Array()

## 0..1 rocky ground (outcrops, boulder fields), stamped once on a 4 m grid.
func _rocky_w(x: float, z: float) -> float:
	if _rocky.is_empty():
		_rocky.resize(200 * 200)
		_rocky.fill(0.0)
		var shapes: Array = []
		for o in WorldLandforms.OUTCROPS:
			shapes.append([o[0], float(o[1]) * 0.9, float(o[1]) + 5.0, 1.0])
		for b in WorldLandforms.BOULDER_FIELDS:
			shapes.append([b[0], float(b[1]) * 0.6, float(b[1]) + 4.0, 0.7])
		for sh in shapes:
			var c: Vector2 = sh[0]
			var r1: float = sh[2]
			for j in range(clampi(int((c.y - r1 + 400.0) / 4.0), 0, 199), clampi(int((c.y + r1 + 400.0) / 4.0), 0, 199) + 1):
				for i in range(clampi(int((c.x - r1 + 400.0) / 4.0), 0, 199), clampi(int((c.x + r1 + 400.0) / 4.0), 0, 199) + 1):
					var d := Vector2(-400.0 + (i + 0.5) * 4.0, -400.0 + (j + 0.5) * 4.0).distance_to(c)
					var k := j * 200 + i
					_rocky[k] = maxf(_rocky[k], float(sh[3]) * (1.0 - smoothstep(float(sh[1]), r1, d)))
	var fx := clampf((x + 400.0) / 4.0 - 0.5, 0.0, 198.999)
	var fz := clampf((z + 400.0) / 4.0 - 0.5, 0.0, 198.999)
	var i0 := int(fx)
	var j0 := int(fz)
	var a := lerpf(_rocky[j0 * 200 + i0], _rocky[j0 * 200 + i0 + 1], fx - i0)
	var b := lerpf(_rocky[(j0 + 1) * 200 + i0], _rocky[(j0 + 1) * 200 + i0 + 1], fx - i0)
	return lerpf(a, b, fz - j0)

func normal_at(x: float, z: float) -> Vector3:
	var e := 0.75
	var hx := height_at(x + e, z) - height_at(x - e, z)
	var hz := height_at(x, z + e) - height_at(x, z - e)
	return Vector3(-hx, 2.0 * e, -hz).normalized()

func _idx(x: float, z: float) -> int:
	var ix := clampi(int(round((x + EXTENT) / CELL)), 0, N - 1)
	var iz := clampi(int(round((z + EXTENT) / CELL)), 0, N - 1)
	return iz * N + ix

func mask_at(x: float, z: float) -> Color:
	return masks[_idx(x, z)]

func water_sd_at(x: float, z: float) -> float:
	return river_sd[_idx(x, z)]

func path_dist_at(x: float, z: float) -> float:
	return path_dist[_idx(x, z)]

func is_water(x: float, z: float) -> bool:
	return absf(x) < EXTENT and absf(z) < EXTENT and height_at(x, z) < Layout.WATER_Y

func flat_w(x: float, z: float) -> float:
	return _flat_w(x, z)

## Unit direction the river flows at (x,z) (zero away from the river).
func flow_at(x: float, z: float) -> Vector2:
	var best := 1.0e9
	var dir := Vector2.ZERO
	var p := Vector2(x, z)
	for j in river_polyline.size() - 1:
		var a := river_polyline[j]
		var b := river_polyline[j + 1]
		var ab := b - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		var d := p.distance_squared_to(a + ab * t)
		if d < best:
			best = d
			dir = ab.normalized()
	var lake_fade := smoothstep(Layout.LAKE.radius * 0.8, Layout.LAKE.radius * 1.3, _lake_dist(x, z))
	return dir * lake_fade if best < 400.0 else Vector2.ZERO
