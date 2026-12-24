class_name WorldLandforms
extends RefCounted
## World team, SPEC v32: deliberate high ground for gliding and climbing on the 800 m map (never noise).
## Each band is a ridge along a polyline:
##  - Valley side (toward the village): a cliff face built from stacked slabs (3.5 m risers with narrow ledges), which
##    is climbable rock (`climbable_at`).
##  - Back side: a steep but even slope.
##  - Walkable route up (AD r78): every band rises from its first point along a ~15 deg ramp, so you can walk onto
##    the crest. The far end drops as a short cliff.
## The crest is a flat top WIDTH m each side of the line, used for perches and lookouts.
## Heights are metres above the valley floor.

const RAMP_SLOPE := 0.26          # rise per metre along the ramp (~14.6 deg, under the 17 deg road cap)
const END_LEN := 22.0             # the far end of a band drops over this many metres
const SLAB := 3.5                 # cliff slab height (one riser + ledge)

## name: [points (Vector2, the first point is the ramp foot), crest height, crest half-width, cliff face width]
const BANDS := {
	"north_ridge": [[Vector2(-150, -332), Vector2(-60, -302), Vector2(40, -330), Vector2(140, -322)], 32.0, 9.0, 10.0],
	"west_bluffs": [[Vector2(-345, 165), Vector2(-340, 120), Vector2(-350, 40), Vector2(-332, -60)], 25.0, 8.0, 8.0],
	"quarry_rim": [[Vector2(170, -262), Vector2(230, -292), Vector2(300, -252)], 20.0, 7.0, 7.0],
	"east_escarpment": [[Vector2(330, 232), Vector2(342, 140), Vector2(360, 60), Vector2(342, -40)], 36.0, 9.0, 12.0],
}

## Perches and lookouts on the crests (World places the props; Glider/Quests read these). [band, point, faces toward]
const PERCHES := {
	"folly_perch": [Vector2(40, -325), Vector2(0, 0)],              # north ridge: looks back over the village
	"escarpment_lookout": [Vector2(352, 60), Vector2(0, 0)],        # east escarpment: looks back over the meadow and village
	"bluff_bench": [Vector2(-345, 40), Vector2(-240, 60)],          # west bluffs: cliffside bench over the west fields
	"quarry_rim_perch": [Vector2(230, -287), Vector2(212, -183)],   # over the quarry bowl
}

## SPEC v33: rocky outcrops spread over the map (rock where rock belongs, no quarry zone): [centre, radius]. A low dome
## with a steep rock rim (climbable, ore on top for those who climb). Height ~0.55 x radius.
const OUTCROPS := [[Vector2(-125, -95), 12.0], [Vector2(150, -45), 10.0], [Vector2(-70, 175), 9.0], [Vector2(120, 235), 11.0],
	[Vector2(-255, -150), 13.0], [Vector2(265, -125), 14.0], [Vector2(-205, 65), 10.0], [Vector2(55, -175), 11.0],
	[Vector2(285, 275), 9.0], [Vector2(-300, -260), 12.0], [Vector2(200, 40), 8.0], [Vector2(-150, 300), 10.0],
	[Vector2(0, -140), 9.0], [Vector2(-150, -25), 8.0], [Vector2(115, 115), 8.0], [Vector2(-115, 130), 7.0]]
## Boulder fields (flat ground strewn with Props cliff_boulder pieces; low-tier rock nodes): [centre, radius]
const BOULDER_FIELDS := [[Vector2(-60, -130), 18.0], [Vector2(-120, -245), 30.0], [Vector2(175, 95), 26.0],
	[Vector2(-310, 300), 24.0], [Vector2(40, 330), 22.0]]

## Boot perf: 32 m cell -> indices of the outcrops / boulder fields touching it (the tests below ran over all of them
## for every one of the 805k terrain samples).
static var _oidx := {}
static var _fidx := {}

static func _index() -> void:
	if not _oidx.is_empty():
		return
	for i in OUTCROPS.size():
		_stamp_idx(_oidx, OUTCROPS[i][0], float(OUTCROPS[i][1]) + 6.0, i)
	for i in BOULDER_FIELDS.size():
		_stamp_idx(_fidx, BOULDER_FIELDS[i][0], float(BOULDER_FIELDS[i][1]) + 6.0, i)
	if _oidx.is_empty():
		_oidx[Vector2i(99999, 99999)] = []

static func _stamp_idx(idx: Dictionary, c: Vector2, r: float, i: int) -> void:
	for cz in range(floori((c.y - r) / 32.0), floori((c.y + r) / 32.0) + 1):
		for cx in range(floori((c.x - r) / 32.0), floori((c.x + r) / 32.0) + 1):
			var k := Vector2i(cx, cz)
			if not idx.has(k):
				idx[k] = []
			idx[k].append(i)

static func _near_outcrops(x: float, z: float) -> Array:
	_index()
	return _oidx.get(Vector2i(floori(x / 32.0), floori(z / 32.0)), [])

static func _near_fields(x: float, z: float) -> Array:
	_index()
	return _fidx.get(Vector2i(floori(x / 32.0), floori(z / 32.0)), [])

## AD r84 rules for outcrops too: a flat grassy top and a steep (~6.3:1) rock face the cliff kit skins, with a lumpy
## outline (radius varies +-8% around the rim). Height ~0.55 x radius.
static func outcrop_r(i: int, ang: float) -> float:
	var r: float = OUTCROPS[i][1]
	return r * (1.0 + 0.08 * sin(ang * 3.0 + r) + 0.04 * sin(ang * 7.0 + r * 1.7))

static func outcrop_height(i: int) -> float:
	return float(OUTCROPS[i][1]) * 0.55

static func outcrop_h(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := 0.0
	for oi in _near_outcrops(x, z):
		var c: Vector2 = OUTCROPS[oi][0]
		var d := p.distance_to(c)
		var re := outcrop_r(oi, atan2(z - c.y, x - c.x))
		if d < re:
			var hh := outcrop_height(oi)
			var r_top := re - hh / 6.3
			var v := hh if d <= r_top else hh - (d - r_top) * 6.3
			h = maxf(h, v)
	return h

static func in_outcrop_rim(x: float, z: float, pad := 0.0) -> bool:
	var p := Vector2(x, z)
	for oi in _near_outcrops(x, z):
		var o: Array = OUTCROPS[oi]
		var d := p.distance_to(o[0])
		if d > float(o[1]) * 0.5 - pad and d < float(o[1]) + pad:
			return true
	return false

static func outcrop_top(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for oi in _near_outcrops(x, z):
		var o: Array = OUTCROPS[oi]
		if p.distance_to(o[0]) < float(o[1]) * 0.45:
			return true
	return false

static func in_boulder_field(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for bi in _near_fields(x, z):
		var b: Array = BOULDER_FIELDS[bi]
		if p.distance_to(b[0]) < float(b[1]):
			return true
	return false

static var _bbox := {}
static var _lens := {}

static func _prep() -> void:
	if not _bbox.is_empty():
		return
	for k in BANDS:
		var b: Array = BANDS[k]
		var pts: Array = b[0]
		var r: float = float(b[2]) + float(b[1]) * 2.6 + 4.0     # crest + back slope reach
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var total := 0.0
		for i in pts.size():
			var p: Vector2 = pts[i]
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y))
			if i > 0:
				total += p.distance_to(pts[i - 1])
		_bbox[k] = Rect2(lo - Vector2(r, r), hi - lo + Vector2(r, r) * 2.0)
		_lens[k] = total

## [distance, arc length s at the closest point, valley side (true when the point is on the village side)]
static func _closest(pts: Array, p: Vector2) -> Array:
	var best := INF
	var best_s := 0.0
	var best_valley := false
	var acc := 0.0
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var ab := b - a
		var l := ab.length()
		var t := clampf((p - a).dot(ab) / (l * l), 0.0, 1.0)
		var q := a + ab * t
		var d := p.distance_to(q)
		if d < best:
			best = d
			best_s = acc + t * l
			# valley side = nearer the village (origin) than the ridge line; smooth across corners
			best_valley = p.length() < q.length()
		acc += l
	return [best, best_s, best_valley]

## Crest height along the band at arc length s: walkable ramp up from the first point, short cliff drop at the far end.
static func _crest(s: float, total: float, hgt: float) -> float:
	var up := maxf(s, 0.0) * RAMP_SLOPE
	# smooth-min into the crest height: the ramp rounds over onto the top instead of kinking
	var k := 3.0
	var t := clampf(0.5 + 0.5 * (hgt - up) / k, 0.0, 1.0)
	var top := lerpf(hgt, up, t) - k * t * (1.0 - t)
	var end := 1.0 - smoothstep(total - END_LEN, total, s)
	return maxf(top, 0.0) * end

## Terrain height with the bands applied (called from TerrainGen._height after WorldFeatures.shape).
static func shape(x: float, z: float, h: float) -> float:
	_prep()
	var p := Vector2(x, z)
	h += outcrop_h(x, z)
	for k in BANDS:
		if not (_bbox[k] as Rect2).has_point(p):
			continue
		var b: Array = BANDS[k]
		var c: Array = _closest(b[0], p)
		var crest := _crest(c[1], _lens[k], b[1])
		if crest <= 0.05:
			continue
		var d: float = c[0]
		var top := crest - jag(k, c[1], crest)
		var w: float = float(b[2]) + (face_off(k, c[1]) if c[2] else 0.0)
		var hb: float
		if d <= w:
			hb = top
		elif c[2]:
			# AD r84/r95: steep tiered face the cliff kit skins, broken top, face line stepping forward and back
			hb = face_height(crest, d - w, c[1], top)
		else:
			# back slope: even, about 30 deg, into the rim
			hb = top * (1.0 - smoothstep(w, w + top * 2.5, d))
		h = maxf(h, hb)
	return h

## AD r84 face profile (valley side), measured from the crest edge (e = d - w, metres outward):
##  upper face (~81 deg) from the crest down to the tier ledge, a 3.5 m grassy ledge falling 0.6 m, lower face to the
##  foot, then a ~30 deg talus apron (2.2 m high, 5 m out) that buries the base of the kit columns.
## Faces under 14 m have one tier. The tier height wanders along the band (s) so the face height varies.
const FACE_GRAD := 6.3
const LEDGE_W := 5.0          # 5 m so the ledge keeps flat (grassy) terrain cells between the two steep tiers
const TALUS_H := 2.2
const TALUS_W := 5.0

## AD r95: no dam. The top edge breaks in 5 m steps (one per kit column, very different heights) and the face line steps
## forward and back along the band. Terrain and kit (WorldCliffs) read the same two functions, so no bare face shows.
const JAG_STEP := 5.0
const LEDGE_DROP := 1.8         # sloped grassy ledge (falls 1.8 m over its width)

static func jag(key: String, s: float, crest: float) -> float:
	if crest < 6.0:
		return 0.0
	var cell := floorf(s / JAG_STEP)
	var t := s / JAG_STEP - cell
	var h0 := _hash01(key, cell)
	var h1 := _hash01(key, cell + 1.0)
	var hv := lerpf(h0, h1, smoothstep(0.82, 1.0, t))      # mostly flat-topped steps with short rounded joins
	# AD r102: deeper steps plus a slow 60 m rise-and-fall, so no stretch of the top reads level
	var wave := 0.5 + 0.5 * sin(s * 0.105 + float(key.hash() % 50))
	return crest * (0.42 * pow(hv, 1.2) + 0.16 * wave)

static func _hash01(key: String, c: float) -> float:
	return fposmod(sin(c * 12.9898 + float(key.hash() % 1000) * 0.731) * 43758.5453, 1.0)

static func face_off(key: String, s: float) -> float:
	var k := float(key.hash() % 97)
	return 2.6 * sin(s * 0.045 + k) + 1.5 * sin(s * 0.117 + k * 1.7)

static func tier_h(crest: float, s: float) -> float:
	if crest < 14.0:
		return 0.0
	return crest * (0.42 + 0.1 * sin(s * 0.045))

## [upper face foot e, ledge outer e, lower face foot e, ledge height] for a crest height at arc length s
static func face_layout(crest: float, s: float, top := -1.0) -> Array:
	var tp := crest if top < 0.0 else top
	var t := tier_h(crest, s)
	if t <= 0.0 or tp - t < 2.5:
		var e_foot := tp / FACE_GRAD
		if t > 0.0:
			e_foot = (tp - t) / FACE_GRAD + LEDGE_W + (t - LEDGE_DROP) / FACE_GRAD
			return [maxf(tp - t, 0.0) / FACE_GRAD, maxf(tp - t, 0.0) / FACE_GRAD + LEDGE_W, e_foot, t]
		return [e_foot, e_foot, e_foot, 0.0]
	var e1 := (tp - t) / FACE_GRAD
	var e2 := e1 + LEDGE_W
	var e3 := e2 + (t - LEDGE_DROP) / FACE_GRAD
	return [e1, e2, e3, t]

static func face_height(crest: float, e: float, s: float, top := -1.0) -> float:
	var tp := crest if top < 0.0 else top
	var L := face_layout(crest, s, tp)
	var h: float
	if float(L[3]) <= 0.0:
		h = tp * (1.0 - clampf(e / float(L[0]), 0.0, 1.0))
	elif e < float(L[0]):
		h = tp - e * FACE_GRAD
	elif e < float(L[1]):
		h = float(L[3]) - LEDGE_DROP * smoothstep(float(L[0]), float(L[1]), e)
	else:
		h = maxf(0.0, float(L[3]) - LEDGE_DROP - (e - float(L[1])) * FACE_GRAD)
	# talus apron at the foot (scree slope; also hides where the kit meets the lawn)
	var ef := float(L[2])
	if e > ef - 1.5:
		h = maxf(h, TALUS_H * (1.0 - smoothstep(ef - 1.0, ef + TALUS_W, e)))
	return h

## Climbable rock: the valley cliff faces and the far-end drops (not crests, ramps or back slopes).
## For the Climbing/Systems teams; the Lookdev cliff kit pieces carry the same flag on their colliders.
static func climbable_at(x: float, z: float) -> bool:
	_prep()
	var p := Vector2(x, z)
	if in_outcrop_rim(x, z):
		return true
	for k in BANDS:
		if not (_bbox[k] as Rect2).has_point(p):
			continue
		var b: Array = BANDS[k]
		var c: Array = _closest(b[0], p)
		var crest := _crest(c[1], _lens[k], b[1])
		if crest < 4.0:
			continue
		var w: float = float(b[2]) + (face_off(k, c[1]) if c[2] else 0.0)
		var f: float = float(face_layout(crest, c[1], crest - jag(k, c[1], crest))[2])
		if c[2] and c[0] > w - 0.5 and c[0] < w + f + 0.3:
			return true
		if c[1] > float(_lens[k]) - END_LEN and c[0] <= w + f:
			return true
	return false

## 0..1 weight of a cliff face here: TerrainGen keeps its smoothing pass off the slabs.
static func face_w(x: float, z: float) -> float:
	return 1.0 if climbable_at(x, z) else 0.0

## Crest top position (y = crest height) for a perch or lookout.
static func perch(name: String) -> Vector3:
	var p: Vector2 = PERCHES[name][0]
	return Vector3(p.x, shape(p.x, p.y, 0.0), p.y)

## Glide lanes (SPEC v32): the first 45 m from each perch toward what it faces is kept clear of trees and tall props.
static func in_glide_lane(x: float, z: float, clear := 0.0) -> bool:
	var p := Vector2(x, z)
	for k in PERCHES:
		var a: Vector2 = PERCHES[k][0]
		var dir := ((PERCHES[k][1] as Vector2) - a).normalized()
		var t := (p - a).dot(dir)
		if t < -6.0 or t > 45.0:
			continue
		if absf((p - a).dot(Vector2(-dir.y, dir.x))) < 8.0 + t * 0.15 + clear:
			return true
	return false
