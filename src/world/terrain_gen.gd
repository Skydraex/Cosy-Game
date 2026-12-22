class_name TerrainGen
extends RefCounted
## Deterministic valley heightfield (seeded by Layout.SEED).
## Heights are sampled on a regular 1 m grid covering -EXTENT..EXTENT on X and Z; the render mesh,
## the collision and height_at() all use exactly these samples and the same triangulation, so
## objects placed with height_at() sit precisely on the visible surface.
##
## Per-sample masks (Color): r = dirt path, g = forest, b = meadow, a = quarry.

const CELL := 1.0
const EXTENT := 224.0                       # mesh spans -224..224 (rim beyond the 200 m play area)
const N := 449                              # samples per side (EXTENT*2/CELL + 1)
const CHUNK := 64                           # cells per chunk side (65 samples -> Jolt-friendly 2^n+1)
const CHUNKS := 7                           # chunks per side

const VILLAGE_FLAT := 48.0                  # flat radius used for the village (>= Layout.VILLAGE_RADIUS)
const VILLAGE_BLEND := 20.0
const PLOT_MARGIN := 4.0                    # flat margin around each plot square
const PLOT_BLEND := 12.0
const PATH_HALF_WIDTH := 1.9

## The south street climbs to the village gate: the ground rises STREET_RISE over the steps at z = STEPS_Z..+1.4 (WorldVillage dresses them).
const STEPS_Z := 48.0
const STREET_RISE := 0.48
const LAKE_DEPTH := 2.3
const RIVER_DEPTH := 1.4
const RIVER_HALF_WIDTH := 6.0

## Path network (waypoints, Catmull-Rom smoothed). Names are informative only.
const PATHS := {
	"west": [Vector2(-24, 5), Vector2(-40, 7), Vector2(-56, 7.5), Vector2(-74, 7.5), Vector2(-90, 9), Vector2(-97, 24), Vector2(-99, 46), Vector2(-97, 66), Vector2(-95, 79)],
	"south": [Vector2(-1, 24), Vector2(-4, 40), Vector2(-7.5, 54), Vector2(-7.5, 72), Vector2(-7, 90), Vector2(-4, 108), Vector2(0, 124), Vector2(1, 133)],
	"forest": [Vector2(-17, -18), Vector2(-31, -36), Vector2(-47, -54), Vector2(-61, -72), Vector2(-76, -90), Vector2(-86, -104)],
	"quarry": [Vector2(17, -18), Vector2(34, -37), Vector2(56, -52), Vector2(78, -67), Vector2(97, -84), Vector2(106, -92)],
	"meadow": [Vector2(25, 6), Vector2(44, 14), Vector2(62, 32), Vector2(78, 56), Vector2(94, 80), Vector2(104, 94)],
}

var heights := PackedFloat32Array()
var masks := PackedColorArray()
var river_sd := PackedFloat32Array()        # signed distance to water edge (lake/river), metres; big when far
var path_dist := PackedFloat32Array()       # distance to nearest path centreline
var path_polylines: Array = []              # Array[PackedVector2Array] (smoothed)

var _n_base := FastNoiseLite.new()
var _n_detail := FastNoiseLite.new()
var _n_ridge := FastNoiseLite.new()
var _n_rim := FastNoiseLite.new()
var _n_shape := FastNoiseLite.new()

func _init() -> void:
	_setup_noise(_n_base, 1, 0.0055, 4, FastNoiseLite.FRACTAL_FBM)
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
	_build_paths()
	_raster_water()
	for iz in N:
		var z := -EXTENT + iz * CELL
		var row := iz * N
		for ix in N:
			var x := -EXTENT + ix * CELL
			var i := row + ix
			heights[i] = _height(x, z, river_sd[i])
			var pw := 1.0 - smoothstep(PATH_HALF_WIDTH - 0.6, PATH_HALF_WIDTH + 1.0, path_dist[i])
			masks[i] = Color(pw, _biome_w(x, z, Layout.FOREST, 1.1), _biome_w(x, z, Layout.MEADOW, 1.1), _biome_w(x, z, Layout.QUARRY, 1.25))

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
			var fade := smoothstep(150.0, 172.0, px)
			tmp[i] += fade * 30.0
			var hw := RIVER_HALF_WIDTH + 1.6 * _n_shape.get_noise_2d(px * 0.5, pz * 0.5)
			var sd := tmp[i] - hw
			if sd < river_sd[i]:
				river_sd[i] = sd
	# ponds
	for pd in WorldFeatures.PONDS:
		var c: Vector2 = pd[0]
		var rr: float = pd[1] + band
		for iz in range(clampi(int((c.y - rr + EXTENT) / CELL), 0, N - 1), clampi(int((c.y + rr + EXTENT) / CELL), 0, N - 1) + 1):
			for ix in range(clampi(int((c.x - rr + EXTENT) / CELL), 0, N - 1), clampi(int((c.x + rr + EXTENT) / CELL), 0, N - 1) + 1):
				var i := iz * N + ix
				var sd := WorldFeatures.pond_sd(-EXTENT + ix * CELL, -EXTENT + iz * CELL, _n_shape)
				if sd < river_sd[i]:
					river_sd[i] = sd

var river_polyline := PackedVector2Array()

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

func _height(x: float, z: float, wsd: float) -> float:
	var n := _n_base.get_noise_2d(x, z)
	var dn := _n_detail.get_noise_2d(x, z)
	var h := 1.0 + n * 3.4 + dn * 0.3
	# meadow: soft, gentle rolls
	var mw := _biome_w(x, z, Layout.MEADOW, 1.15)
	if mw > 0.0:
		h = lerpf(h, 0.9 + n * 1.6 + dn * 0.15, mw)
	# forest: knolls and hollows
	var fw := _biome_w(x, z, Layout.FOREST, 1.2)
	if fw > 0.0:
		var r := 1.0 - absf(_n_ridge.get_noise_2d(x, z))
		h += fw * (r * r * 4.5 + n * 1.5)
	# quarry: flat-ish floor ringed by terraced cliffs, open towards the village
	var qc: Vector3 = Layout.QUARRY.center
	var qr: float = Layout.QUARRY.radius
	var qv := Vector2(x - qc.x, z - qc.z)
	var q := qv.length() / qr
	if q < 2.0:
		var to_village := Vector2(-qc.x, -qc.z).normalized()
		var a := qv.normalized().dot(to_village) if q > 0.01 else 0.0
		var open := smoothstep(0.35, 0.8, a)
		var rn := _n_ridge.get_noise_2d(x * 1.7, z * 1.7)
		var floor_h := 1.4 + dn * 0.25 + n * 0.4
		var wall := 17.0 * smoothstep(0.66, 0.98, q + rn * 0.05) * (1.0 - open) * (1.0 - smoothstep(1.35, 1.9, q))
		wall += absf(rn) * 2.0 * smoothstep(0.7, 1.0, q) * (1.0 - open)
		var t := wall / 3.4
		wall = (floor(t) + smoothstep(0.25, 0.75, t - floor(t))) * 3.4
		var hq := floor_h + wall
		var wq := 1.0 - smoothstep(1.3, 1.95, q)
		h = lerpf(h, hq, wq)
	# mountain rim (rounded square)
	var ax := absf(x)
	var az := absf(z)
	var dd := pow(pow(ax, 6.0) + pow(az, 6.0), 1.0 / 6.0)
	var rn2 := _n_rim.get_noise_2d(x, z)
	var rw := smoothstep(148.0, 218.0, dd + rn2 * 14.0)
	if rw > 0.0:
		var ridge := 1.0 - absf(_n_ridge.get_noise_2d(x * 0.5, z * 0.5))
		h += rw * (30.0 + rn2 * 10.0 + ridge * ridge * 9.0) + maxf(dd - 208.0, 0.0) * 0.9
	# never dip to water level by accident
	h = _smax(h, 0.15, 0.6)
	# lake + river carve
	if wsd < 60.0:
		var target: float
		if wsd < 0.0:
			var maxd := LAKE_DEPTH if _lake_dist(x, z) < Layout.LAKE.radius * 1.25 else RIVER_DEPTH
			if WorldFeatures.pond_sd(x, z, _n_shape) < 0.5:
				maxd = 1.3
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
	# paths sit in a shallow worn dip (ENV_BRIEF: sunk 0.1-0.2 m); the flat play areas below override it
	var pd := path_dist[_idx(x, z)]
	if pd < PATH_HALF_WIDTH + 2.2 and wsd > 3.0:
		h -= 0.16 * (1.0 - smoothstep(PATH_HALF_WIDTH - 0.4, PATH_HALF_WIDTH + 2.2, pd))
	# flat play areas (exactly 0)
	var f := _flat_w(x, z)
	if f > 0.0:
		var pad := STREET_RISE * smoothstep(STEPS_Z, STEPS_Z + 1.4, z) * (1.0 - smoothstep(12.0, 22.0, absf(x + 6.0)))
		h = lerpf(h, pad, f)
	return h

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
