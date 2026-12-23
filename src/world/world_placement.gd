class_name WorldPlacement
extends RefCounted
## World team, SPEC v33: exploration placement of every gatherable on map 1. No forest, quarry, meadow or lake zones.
##  - Trees: natural groves, copses and lone trees all over the map, plus path and stream edges. Never on rock faces,
##    boulder fields or glide lanes.
##  - Rock: only where rock belongs: cliff feet, outcrop rims, boulder fields, river and lake banks, the waterfall.
##    Better ore sits where it is harder to reach: cliff ledges, crests and outcrop tops (climb), the waterfall, far out.
##  - Forage, flowers, herbs, fibre and bugs: small patches dotted everywhere.
##  - Fishing: along all the water (lake, river, ponds, falls pool).
##  - No hotspots: no 100 m cell holds more than 15% of a kind (kinds under 7 nodes: at most 1 per cell).
## Tiers spread outward: low tiers common everywhere, higher tiers rarer and further from the village (SPEC v20).
## Counts are World's proposal from the v33 heatmaps; Content tunes COUNTS (team/review/world_800m_v33_heatmaps.png).

const COUNTS := {
	"tree_birch": 45, "tree_oak": 35, "tree_maple": 22, "tree_elder": 12, "tree_starwood": 6,
	"rock_stone": 30, "rock_copper": 25, "rock_iron": 17, "rock_gold": 9, "rock_crystal": 7, "rock_starstone": 4,
	"berry_bush": 30, "mushroom": 30, "flower": 36, "herb": 26, "fiber": 28, "bug": 24, "moonpetal": 6,
}
## Distance from the village (m) where a kind starts / is fully allowed (tier spread)
const RING := {
	"tree_birch": [0.0, 0.0], "tree_oak": [0.0, 0.0], "tree_maple": [130.0, 200.0], "tree_elder": [190.0, 260.0],
	"tree_starwood": [250.0, 320.0],
	"rock_stone": [0.0, 0.0], "rock_copper": [0.0, 0.0], "rock_iron": [170.0, 230.0], "rock_gold": [220.0, 280.0],
	"rock_crystal": [200.0, 260.0], "rock_starstone": [290.0, 330.0],
}
const CAP_FRAC := 0.15
const MIN_GAP := {"tree": 12.0, "rock": 9.0, "forage": 7.0, "bug": 14.0}
const GROVES := 80

var sp: WorldSpawns
var gen: TerrainGen
var rng := RandomNumberGenerator.new()
var _groves: Array = []           # [Vector2 centre, radius]
var _patches: Array = []          # forage patch centres [Vector2, radius]
var _cells := {}                  # kind -> {Vector2i: count}
var stats := {}                   # kind -> [placed, cells used, max cell share]

func _init(spawns: WorldSpawns) -> void:
	sp = spawns
	gen = spawns.gen
	rng.seed = Layout.SEED + 33

func run() -> void:
	for k in WorldSpawns.KINDS:
		sp.points[k] = []
	_make_groves()
	_make_patches()
	# hard-to-reach first (they need the few special spots), then the common kinds
	for kind in ["rock_starstone", "rock_crystal", "rock_gold", "rock_iron", "rock_copper", "rock_stone"]:
		_place(kind, int(COUNTS[kind]), "rock")
	# starwood keeps two in the hidden glade (lore)
	_scatter_disc("tree_starwood", 2, WorldSpawns.GLADE_CENTER, 4.0, WorldSpawns.GLADE_RADIUS * 0.8)
	for kind in ["tree_starwood", "tree_elder", "tree_maple", "tree_oak", "tree_birch"]:
		_place(kind, int(COUNTS[kind]) - (2 if kind == "tree_starwood" else 0), "tree")
	for kind in ["berry_bush", "mushroom", "flower", "herb", "fiber"]:
		_place(kind, int(COUNTS[kind]), "forage")
	_place("bug", int(COUNTS["bug"]), "bug")
	_scatter_disc("moonpetal", int(COUNTS["moonpetal"]), WorldSpawns.GLADE_CENTER, 2.0, WorldSpawns.GLADE_RADIUS - 1.0)
	sp._fish_lake(6)                     # the lake is one water body, not a fishing zone: spots mostly along river + ponds
	sp._fish_river(18)
	sp._fish_extra()
	for k in WorldSpawns.KINDS:
		var c: Dictionary = _cell_counts(sp.points[k])
		var mx := 0
		for v in c.values():
			mx = maxi(mx, v)
		stats[k] = [sp.points[k].size(), c.size(), float(mx) / maxf(1.0, sp.points[k].size())]

# ------------------------------------------------------------------ layout helpers
func _make_groves() -> void:
	_groves = static_groves()

func _make_patches() -> void:
	_patches = static_patches()

## Groves and flower/forage patches are fixed for the map (seeded), so the terrain masks (forest floor under groves,
## flowers in patches), the decorative scenery and the gatherables all agree.
static var _sg: Array = []
static var _spat: Array = []
static var _sgrid := PackedFloat32Array()
static var _spgrid := PackedFloat32Array()

static func static_groves() -> Array:
	if _sg.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = Layout.SEED + 331
		while _sg.size() < GROVES:
			var c := Vector2(r.randf_range(-380, 380), r.randf_range(-380, 380))
			if c.length() < TerrainGen.VILLAGE_FLAT + 15.0:
				continue
			_sg.append([c, r.randf_range(14.0, 34.0)])
	return _sg

static func static_patches() -> Array:
	if _spat.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = Layout.SEED + 332
		while _spat.size() < 60:
			var c := Vector2(r.randf_range(-380, 380), r.randf_range(-380, 380))
			if c.length() < TerrainGen.VILLAGE_FLAT + 10.0:
				continue
			_spat.append([c, r.randf_range(8.0, 15.0)])
	return _spat

static func _sstamp(list: Array, gauss: bool) -> PackedFloat32Array:
	var f := PackedFloat32Array()
	f.resize(GN * GN)
	f.fill(0.0)
	for g in list:
		var c: Vector2 = g[0]
		var r: float = g[1]
		var reach := r * (3.0 if gauss else 1.0)
		var i0 := clampi(int((c.x - reach + 400.0) / GC), 0, GN - 1)
		var i1 := clampi(int((c.x + reach + 400.0) / GC), 0, GN - 1)
		var j0 := clampi(int((c.y - reach + 400.0) / GC), 0, GN - 1)
		var j1 := clampi(int((c.y + reach + 400.0) / GC), 0, GN - 1)
		for j in range(j0, j1 + 1):
			for ii in range(i0, i1 + 1):
				var k := j * GN + ii
				var d2 := Vector2(-400.0 + (ii + 0.5) * GC, -400.0 + (j + 0.5) * GC).distance_squared_to(c)
				if gauss:
					f[k] += exp(-d2 / (2.0 * r * r))
				elif d2 < r * r:
					f[k] = maxf(f[k], 1.0 - smoothstep(r * 0.6, r, sqrt(d2)))
	return f

static func _bilerp(f: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf((x + 400.0) / GC - 0.5, 0.0, GN - 1.001)
	var fz := clampf((z + 400.0) / GC - 0.5, 0.0, GN - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var a := lerpf(f[j * GN + i], f[j * GN + i + 1], tx)
	var b := lerpf(f[(j + 1) * GN + i], f[(j + 1) * GN + i + 1], tx)
	return lerpf(a, b, tz)

## 0..1 tree cover here (groves), smooth; used by TerrainGen's forest-floor mask and the decorative trees.
static func grove_at(x: float, z: float) -> float:
	if _sgrid.is_empty():
		_sgrid = _sstamp(static_groves(), true)
	return clampf(_bilerp(_sgrid, x, z), 0.0, 1.0)

## 0..1 flower/forage patch here; used by TerrainGen's meadow mask (flowers, lush grass).
static func patch_at(x: float, z: float) -> float:
	if _spgrid.is_empty():
		_spgrid = _sstamp(static_patches(), false)
	return _bilerp(_spgrid, x, z)

func _ring_w(kind: String, x: float, z: float) -> float:
	if not RING.has(kind):
		return 1.0
	var r: Array = RING[kind]
	if float(r[1]) <= 0.0:
		return 1.0
	return smoothstep(float(r[0]), float(r[1]), Vector2(x, z).length())

# ------------------------------------------------------------------ feature grid (4 m), computed once
const GC := 4.0
const GN := 200                   # 200 x 200 cells over -400..400
enum {F_FOOT = 1, F_ROCK = 2, F_OTOP = 4, F_ORIM = 8, F_FIELD = 16, F_BANK = 32, F_FALLS = 64, F_HIGH = 128, F_NOTREE = 256}
var _flags := PackedInt32Array()
var _grove := PackedFloat32Array()
var _patch := PackedFloat32Array()
var _edge := PackedFloat32Array()     # path/stream edge bonus for trees; water margin for herbs/fibre (bit packed below)
var _wet := PackedByteArray()

func _cx(i: int) -> float:
	return -400.0 + (i % GN + 0.5) * GC

func _cz(i: int) -> float:
	return -400.0 + (i / GN + 0.5) * GC

func _build_grid() -> void:
	var n := GN * GN
	_flags.resize(n)
	_grove.resize(n)
	_patch.resize(n)
	_edge.resize(n)
	_wet.resize(n)
	_grove.fill(0.0)
	_patch.fill(0.0)
	# rock faces (bands, outcrops), not every steep slope (v36.1); computed once, then "foot" = rock within 2 cells (8 m)
	var rock := PackedByteArray()
	rock.resize(n)
	for i in n:
		rock[i] = 1 if WorldLandforms.climbable_at(_cx(i), _cz(i)) else 0
	for i in n:
		var x := _cx(i)
		var z := _cz(i)
		var f := 0
		var on_rock := rock[i] == 1
		if on_rock:
			f |= F_ROCK
		var foot := on_rock
		if not foot:
			var ci := i % GN
			var cj := i / GN
			for dj in range(-2, 3):
				for di in range(-2, 3):
					var ii := ci + di
					var jj := cj + dj
					if ii >= 0 and jj >= 0 and ii < GN and jj < GN and rock[jj * GN + ii] == 1:
						foot = true
		if foot:
			f |= F_FOOT
		if WorldLandforms.outcrop_top(x, z):
			f |= F_OTOP
		if WorldLandforms.in_outcrop_rim(x, z, 3.0):
			f |= F_ORIM
		if WorldLandforms.in_boulder_field(x, z):
			f |= F_FIELD
		var wsd := gen.water_sd_at(x, z)
		if wsd >= 2.5 and wsd <= 7.0:
			f |= F_BANK
		if Vector2(x - WorldFeatures.FALLS.x, z - WorldFeatures.FALLS.z).length() < 30.0:
			f |= F_FALLS
		if foot and gen.height_at(x, z) > 9.0:
			f |= F_HIGH
		if on_rock or (f & F_FIELD) or WorldLandforms.outcrop_h(x, z) > 0.5 or WorldLandforms.in_glide_lane(x, z, 2.0):
			f |= F_NOTREE
		_flags[i] = f
		var pd := gen.path_dist_at(x, z)
		_edge[i] = (0.25 if pd > 5.0 and pd < 12.0 else 0.0) + (0.35 if wsd > 4.0 and wsd < 14.0 else 0.0)
		_wet[i] = 1 if wsd > 2.5 and wsd < 8.0 else 0
	grove_at(0, 0)
	patch_at(0, 0)
	_grove = _sgrid
	_patch = _spgrid

func _rock_w(kind: String, f: int) -> float:
	var foot := float((f & F_FOOT) != 0)
	var rim := float((f & F_ORIM) != 0)
	var top := float((f & F_OTOP) != 0)
	var field := float((f & F_FIELD) != 0)
	var bank := float((f & F_BANK) != 0)
	var falls := float((f & F_FALLS) != 0)
	var high := float((f & F_HIGH) != 0)
	match kind:
		"rock_stone", "rock_copper":
			return 0.5 * foot + 3.5 * rim + 1.6 * field + 0.8 * bank + 1.0 * falls
		"rock_iron":
			return 1.2 * foot + 1.4 * maxf(rim, top) + 0.6 * field
		"rock_gold":
			return 2.0 * high + 0.8 * top + 0.4 * foot
		"rock_crystal":
			return 2.0 * high + 2.5 * falls + 0.6 * top
		"rock_starstone":
			return 2.5 * high + 0.5 * top
	return 0.0

func _weight_i(kind: String, group: String, i: int) -> float:
	var f := _flags[i]
	var w := 0.0
	match group:
		"rock":
			w = _rock_w(kind, f)
		"tree":
			w = 0.0 if f & F_NOTREE else 0.07 + minf(_grove[i], 1.2) + _edge[i]
		"forage", "bug":
			if f & (F_ROCK | F_FIELD):
				return 0.0
			w = _patch[i]
			if kind == "mushroom" and w == 0.0:
				w = 0.6 * minf(_grove[i], 1.0)
			if kind in ["herb", "fiber"] and w == 0.0 and _wet[i] == 1:
				w = 0.6
			if group == "bug":
				w += 0.15
	if w <= 0.0:
		return 0.0
	var x := _cx(i)
	var z := _cz(i)
	var d := Vector2(x, z).length()
	if d < TerrainGen.VILLAGE_FLAT + 4.0:
		return 0.0
	w *= _ring_w(kind, x, z)
	if kind in ["tree_birch", "rock_copper"]:
		w *= 1.0 - 0.5 * smoothstep(280.0, 380.0, d)          # the lowest tiers thin out at the edge
	if kind in ["rock_stone", "rock_copper"]:
		w *= 1.0 + 2.0 * (1.0 - smoothstep(130.0, 260.0, d))   # new players find stone nearer home
	return w

# ------------------------------------------------------------------ sampler
## Weighted pick over the feature grid, with minimum spacing and a per-100 m-cell cap (no hotspots).
func _place(kind: String, count: int, group: String) -> void:
	if count <= 0:
		return
	if _flags.is_empty():
		_build_grid()
	var cum := PackedFloat32Array()
	cum.resize(GN * GN)
	var tot := 0.0
	for i in GN * GN:
		tot += _weight_i(kind, group, i)
		cum[i] = tot
	if tot <= 0.0:
		push_warning("WorldPlacement: nowhere for %s" % kind)
		return
	var arr: Array = sp.points[kind]
	var clear: float = WorldSpawns.CLEAR[kind]
	var gap: float = MIN_GAP[group]
	var cap := maxi(1, int(CAP_FRAC * count))
	var cells: Dictionary = {}
	var placed := 0
	var is_rock := group == "rock"
	for t in count * 300:
		if placed >= count:
			break
		var i := cum.bsearch(rng.randf() * tot)
		i = clampi(i, 0, GN * GN - 1)
		var x := _cx(i) + rng.randf_range(-GC * 0.5, GC * 0.5)
		var z := _cz(i) + rng.randf_range(-GC * 0.5, GC * 0.5)
		var c := Vector2i(floori((x + 400.0) / 100.0), floori((z + 400.0) / 100.0))
		if int(cells.get(c, 0)) >= cap:
			continue
		# rock may sit on rock faces/tops (that is the point); everything else needs walkable ground
		var nmin := 0.82 if is_rock else 0.85        # Content P65: rock nodes only at feet, ledges and crests (<= ~35 deg), never on a face
		if not sp.land_ok(x, z, nmin) or sp.is_occupied(x, z, clear):
			continue
		var crowded := false
		for q in arr:
			if Vector2(q.x - x, q.z - z).length() < gap:
				crowded = true
				break
		if crowded:
			continue
		var p := Vector3(x, gen.height_at(x, z), z)
		arr.append(p)
		sp.occupy(x, p.y, z, clear)
		cells[c] = int(cells.get(c, 0)) + 1
		placed += 1
	if placed < count:
		push_warning("WorldPlacement: %s placed %d of %d" % [kind, placed, count])

func _scatter_disc(kind: String, count: int, center: Vector3, rmin: float, rmax: float) -> void:
	var arr: Array = sp.points[kind]
	var clear: float = WorldSpawns.CLEAR[kind]
	var placed := 0
	for t in count * 400:
		if placed >= count:
			break
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf_range(rmin * rmin / (rmax * rmax), 1.0)) * rmax
		var x := center.x + cos(a) * r
		var z := center.z + sin(a) * r
		if not sp.land_ok(x, z, 0.84) or sp.is_occupied(x, z, clear):
			continue
		var p := Vector3(x, gen.height_at(x, z), z)
		arr.append(p)
		sp.occupy(x, p.y, z, clear)
		placed += 1

func _cell_counts(pts: Array) -> Dictionary:
	var c := {}
	for p in pts:
		var k := Vector2i(floori((p.x + 400.0) / 100.0), floori((p.z + 400.0) / 100.0))
		c[k] = int(c.get(k, 0)) + 1
	return c

func report() -> String:
	var out := PackedStringArray()
	for k in WorldSpawns.KINDS:
		var s: Array = stats.get(k, [0, 0, 0.0])
		out.append("%s %d nodes, %d cells, max cell %.0f%%" % [k, s[0], s[1], float(s[2]) * 100.0])
	return "\n".join(out)
