class_name WorldCliffs
extends RefCounted
## World team, AD r84: skins the landform cliff faces with Props' cliff kit v3 so they read as cliffs, not ruins.
## Rules followed (team/inbox/world.md, AD round 84):
##  1. never on flat ground: the terrain face (WorldLandforms.face_height) is sculpted first; the kit only skins the steep part
##  2. bases buried 1.5 m in a talus apron (terrain) + a cliff_foot scree piece at every lower column
##  3. no flat top line: column tops stop 0.4-1.4 m under the crest/ledge (varied), so the grass lip rolls over them
##  4. no vertical ends: the band crest ramps down at the start and drops over 22 m at the end; columns shrink with it
##     and stop where the face is under 4.5 m
##  5. two tiers on faces over 14 m, with a 3.5 m grassy ledge between them; the tier height wanders along the band
##  7. columns turn +-4 deg and shift +-0.35 m in depth; 8a/8b alternate at random
## Kit facts (cliffs.json): face looks -Z, back plane z = 0, origin bottom centre, 6 m wide; stack the next piece
## (base_front_m - top_front_m) further back (+Z). The terrain face behind is ~6.3:1, the same batter as the kit.
## Collision stays the terrain's (climbable by slope, SPEC v36.1); the kit is visual only, its front 0.3 m proud.

const DIR := "res://assets/custom/environment/cliffs/"
const STEP := 9.5          # AD r99: far fewer, much bigger slabs (each column is a kit stack scaled ~2x wide, ~1.6x tall)
const PROUD := 1.2           # AD r93: columns stand out of the terrain face so the kit IS the face (no terrain between slabs)
const BURY := 1.5
const KIT := {
	"cliff_wall_4": [4.0, 2.8, 2.29], "cliff_wall_6": [6.0, 2.8, 1.63],
	"cliff_wall_8a": [8.0, 2.8, 1.5], "cliff_wall_8b": [8.0, 2.8, 1.5],
}

var sc: WorldScenery
var rng := RandomNumberGenerator.new()
var placed := 0

func build(scenery: WorldScenery) -> void:
	sc = scenery
	rng.seed = Layout.SEED + 84
	if sc._scene_parts(DIR + "cliff_wall_8a.glb", "nature").is_empty():
		push_warning("WorldCliffs: cliff kit missing, faces stay terrain-only")
		return
	WorldLandforms._prep()
	for k in WorldLandforms.BANDS:
		_band(k)
	waterfall()
	outcrops()

## Outcrops: columns all round the rim, facing out, backs buried under the flat top.
func outcrops() -> void:
	for i in WorldLandforms.OUTCROPS.size():
		var c: Vector2 = WorldLandforms.OUTCROPS[i][0]
		var r: float = WorldLandforms.OUTCROPS[i][1]
		var hh := WorldLandforms.outcrop_height(i)
		var n := maxi(4, int(ceil(TAU * r / 8.5)))
		var a0 := rng.randf() * TAU
		for k in n:
			var a := a0 + TAU * k / n
			var dir := Vector2(cos(a), sin(a))
			var foot := c + dir * WorldLandforms.outcrop_r(i, a)
			var yaw := atan2(-dir.x, -dir.y) + deg_to_rad(rng.randf_range(-5.0, 5.0))
			_column(foot - dir * (2.5 - PROUD), 0.0, hh, yaw, k % 2 == 0)

## AD r86: the waterfall hill's arc (WorldFeatures.falls_face_x / falls_top), skinned with columns facing the pool.
## The middle 9 m stays open for the water curtain and the cave mouth behind it.
func waterfall() -> void:
	var fx: float = WorldFeatures.FALLS.x
	var fz: float = WorldFeatures.FALLS.z
	var dz := -30.0
	while dz <= 30.0:
		if absf(dz) > 4.5:
			var top := WorldFeatures.falls_top(dz)
			if top >= 4.5:
				var n := Vector2(1.0, 0.024 * dz).normalized()        # arc normal, toward the pool (east)
				var foot := Vector2(WorldFeatures.falls_face_x(dz), fz + dz)
				var yaw := atan2(-n.x, -n.y) + deg_to_rad(rng.randf_range(-4.0, 4.0))
				_column(foot - n * (2.5 - PROUD), 0.0, top, yaw, true)
		dz += STEP

func _band(key: String) -> void:
	var b: Array = WorldLandforms.BANDS[key]
	var pts: Array = b[0]
	var hgt: float = b[1]
	var w: float = b[2]
	var total: float = WorldLandforms._lens[key]
	var s := STEP * 0.5
	while s < total:
		var pn: Array = _point_at(pts, s)
		var p: Vector2 = pn[0]
		var n: Vector2 = pn[1]                          # unit normal toward the valley (village side)
		var crest := WorldLandforms._crest(s, total, hgt)
		if crest >= 4.5:
			# AD r95: same broken top and forward/back face line as the terrain (WorldLandforms.jag / face_off)
			var top := crest - WorldLandforms.jag(key, s, crest)
			var we := w + WorldLandforms.face_off(key, s)
			var L: Array = WorldLandforms.face_layout(crest, s, top)
			var yaw := atan2(-n.x, -n.y) + deg_to_rad(rng.randf_range(-6.0, 6.0))
			var depth := rng.randf_range(-0.35, 0.35)
			var ledge_top := float(L[3]) - WorldLandforms.LEDGE_DROP
			if float(L[3]) > 0.0:
				_column(p + n * (we + float(L[2]) - 2.5 + PROUD + depth), 0.0, ledge_top, yaw, true)
				if top - float(L[3]) > 1.5:
					_column(p + n * (we + float(L[0]) - 2.5 + PROUD + depth * 0.5), float(L[3]) - 0.4, top, yaw + deg_to_rad(rng.randf_range(-4.0, 4.0)), false)
				# shrubs and flowers on the sloped grassy ledge
				if rng.randf() < 0.6:
					var lp := p + n * (we + (float(L[0]) + float(L[1])) * 0.5 + PROUD)
					var items := ["bush_round", "bush_small", "flowers_wild", "bush_flowering"]
					sc.village.decor(items[rng.randi() % items.size()], Vector3(lp.x, sc.gen.height_at(lp.x, lp.y), lp.y), rng.randf() * TAU, false, null, rng.randf_range(0.9, 1.4))
			else:
				_column(p + n * (we + float(L[2]) - 2.5 + PROUD + depth), 0.0, top, yaw, true)
		s += STEP

## Point and valley-side unit normal at arc length s along the band polyline.
func _point_at(pts: Array, s: float) -> Array:
	var acc := 0.0
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var c: Vector2 = pts[i]
		var l := a.distance_to(c)
		if acc + l >= s or i == pts.size() - 1:
			var t := clampf((s - acc) / l, 0.0, 1.0)
			var q := a.lerp(c, t)
			var d := (c - a).normalized()
			var n := Vector2(-d.y, d.x)
			if n.dot(-q) < 0.0:
				n = -n
			return [q, n]
		acc += l
	return [pts[0], Vector2.ZERO]

## One column of stacked wall pieces from (terrain) height `from_h` to just under `to_h`, back plane at `at`.
func _column(at: Vector2, from_h: float, to_h: float, yaw: float, with_foot: bool) -> void:
	# ground at the FOOT (in front of the face), not at the back plane 2.5 m into the slope (that is ~15 m up the face)
	var out := Vector2(-sin(yaw), -cos(yaw))
	var fp := at + out * (2.8 + 0.3)
	var ground := sc.gen.height_at(fp.x, fp.y)
	var base := ground - BURY if from_h <= 0.0 else from_h - 0.8
	var top := to_h - rng.randf_range(0.3, 1.0)
	if top - base < 3.0:
		return
	var basis := Basis(Vector3.UP, yaw)
	# AD r99: big slabs, not rows of 1-2 m blocks: each column's pieces are stretched ~2x wide and ~1.6x tall (blocks
	# become 3-8 m slabs with long vertical joints); a few columns lean a little so the joints don't line up
	var sx := rng.randf_range(1.5, 2.3)      # at 9.5 m spacing the narrower columns leave dark vertical cracks between slabs
	var sy := rng.randf_range(1.45, 1.9)
	var lean := Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-3.0, 2.0)))
	var origin := Vector3(at.x, base, at.y)
	# AD r99: about one column in five is a single sheer slab (one wall_8 stretched over the whole tier)
	if rng.randf() < 0.2 and top - base > 6.0:
		var tall := basis * lean * Basis.from_scale(Vector3(sx, (top - base) / 8.0, 1.0))
		_put("cliff_wall_8b", Transform3D(tall, origin))
	else:
		_stack(origin, basis, lean, sx, sy, base, top)
	_foot_dressing(at, fp, out, ground, yaw, basis, with_foot)

func _stack(origin: Vector3, basis: Basis, lean: Basis, sx: float, sy: float, base: float, top: float) -> void:
	var sb := basis * lean * Basis.from_scale(Vector3(sx, sy, 1.0))
	var back := 0.0
	var y := 0.0
	while true:
		# QA v3: never overshoot the terrain top (kit tops without collision stood above the crest where trees grow);
		# the last piece is the biggest that still fits
		var left := (top - (base + y)) / sy
		var piece := ""
		if left >= 8.0:
			piece = "cliff_wall_8a" if rng.randf() < 0.5 else "cliff_wall_8b"
		elif left >= 6.0:
			piece = "cliff_wall_6"
		elif left >= 4.0:
			piece = "cliff_wall_4"
		else:
			# cap: one wall_4 squashed to fit exactly up to the top (no bare band, no overshoot)
			var rem := top - (base + y)
			if rem > 1.2:
				var cb := basis * lean * Basis.from_scale(Vector3(sx, rem / 4.0, 1.0))
				_put("cliff_wall_4", Transform3D(cb, origin + basis * Vector3(0, y, back)))
			break
		var spec: Array = KIT[piece]
		_put(piece, Transform3D(sb, origin + basis * Vector3(0, y, back)))
		back += float(spec[1]) - float(spec[2])
		y += float(spec[0]) * sy

func _foot_dressing(at: Vector2, fp: Vector2, out: Vector2, ground: float, yaw: float, basis: Basis, with_foot: bool) -> void:
	if with_foot and ground > Layout.WATER_Y + 0.4:          # no scree slabs floating at the waterline
		_put("cliff_foot", Transform3D(basis, Vector3(at.x, ground - 0.7, at.y)))
		# AD r93: kit scree and kit boulders at the foot (not the white code boulders)
		var sp := fp + out * rng.randf_range(0.8, 2.2) + Vector2(out.y, -out.x) * rng.randf_range(-2.0, 2.0)
		_put("cliff_scree", Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.4, 0.4)), Vector3(sp.x, _low(sp, 1.8) - 0.12, sp.y)))
		var sp2 := fp + out * rng.randf_range(2.0, 3.6) + Vector2(out.y, -out.x) * rng.randf_range(-2.5, 2.5)
		_put("cliff_scree", Transform3D(Basis(Vector3.UP, yaw + PI + rng.randf_range(-0.5, 0.5)), Vector3(sp2.x, _low(sp2, 1.8) - 0.12, sp2.y)))
		if rng.randf() < 0.45:
			var bp := fp + out * rng.randf_range(1.5, 3.5) + Vector2(out.y, -out.x) * rng.randf_range(-2.5, 2.5)
			var bs := rng.randf_range(0.6, 1.15)
			_put("cliff_boulder", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * bs), Vector3(bp.x, _low(bp, 1.2 * bs) - 0.25 * bs, bp.y)))

## QA v4c: lowest terrain under a footprint (5 samples), so foot rocks on a slope never hang over the downhill side.
func _low(p: Vector2, r: float) -> float:
	var h := sc.gen.height_at(p.x, p.y)
	for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		h = minf(h, sc.gen.height_at(p.x + d.x, p.y + d.y))
	return h

func _put(piece: String, xf: Transform3D) -> void:
	var parts: Array = sc._scene_parts(DIR + piece + ".glb", "nature")
	for i in parts.size():
		sc._add_inst("cliff:%s:%d" % [piece, i], parts[i][0], null, xf * (parts[i][1] as Transform3D), Color(1, 1, 1, 1), 0.0, true, 64.0)
	placed += 1
