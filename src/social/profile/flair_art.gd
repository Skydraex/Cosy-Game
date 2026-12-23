extends RefCounted
## Procedural flair icons (SPEC v22): small, crisp shapes drawn once into textures and cached, used on 3D nameplates
## (Sprite3D) and in UI (TextureRect). Shapes: leaf, heart, flame, flower, star, lantern, moon. Plus a nameplate plate
## (rounded frame) for "frame" flairs.

const SIZE := 64
const COLORS := {
	"leaf": [Color("7cc15a"), Color("2f5a1e")], "heart": [Color("ef7b74"), Color("7a2f25")],
	"flame": [Color("ffa53d"), Color("8a3a10")], "flower": [Color("f59ac4"), Color("8a3360")],
	"star": [Color("ffd45c"), Color("7a5a10")], "lantern": [Color("ffc35a"), Color("6b4210")],
	"moon": [Color("c9bdff"), Color("352a66")],
}

static var _cache: Dictionary = {}

static func icon(shape: String) -> Texture2D:
	if shape == "" or not COLORS.has(shape): return null
	if _cache.has(shape): return _cache[shape]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var fill: Color = COLORS[shape][0]
	var line: Color = COLORS[shape][1]
	for y in SIZE:
		for x in SIZE:
			# 3x3 supersampling: coverage of the shape and of the slightly larger outline
			var inner := 0.0
			var outer := 0.0
			var accent := 0.0
			for sy in 3:
				for sx in 3:
					var u := ((x + (sx + 0.5) / 3.0) / SIZE) * 2.0 - 1.0
					var v := ((y + (sy + 0.5) / 3.0) / SIZE) * 2.0 - 1.0
					var dd := _dist(shape, u, v)
					if dd <= 0.0: inner += 1.0
					if dd <= 0.09: outer += 1.0
					if shape == "flower" and u * u + v * v < 0.07: accent += 1.0
					if shape == "lantern" and absf(u) < 0.2 and v > -0.25 and v < 0.35: accent += 1.0
			inner /= 9.0
			outer /= 9.0
			accent /= 9.0
			var c := line
			c.a = outer
			c = c.lerp(fill, inner)
			if accent > 0.0: c = c.lerp(Color("fff3b0"), accent * inner)
			c.a = maxf(outer, inner)
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_cache[shape] = t
	return t

## Rounded plate behind framed nameplates (9-slice friendly, white so it can be tinted).
static func plate() -> Texture2D:
	if _cache.has("@plate"): return _cache["@plate"]
	var w := 256
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var dx := maxf(0.0, absf(x + 0.5 - w * 0.5) - (w * 0.5 - 20.0))
			var dy := maxf(0.0, absf(y + 0.5 - h * 0.5) - (h * 0.5 - 20.0))
			var d := sqrt(dx * dx + dy * dy) - 18.0
			var a := clampf(0.5 - d, 0.0, 1.0)
			var ring := clampf(1.0 - absf(d + 3.0) / 2.0, 0.0, 1.0)
			var c := Color(0.12, 0.08, 0.04, 0.55 * a).lerp(Color(1, 1, 1, a), ring)
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_cache["@plate"] = t
	return t

## Signed-ish distance (negative inside) in [-1, 1] space, y down.
static func _dist(shape: String, u: float, v: float) -> float:
	match shape:
		"heart":
			var x := u * 1.25
			var y := -(v * 1.25) + 0.25
			var q := x * x + y * y - 1.0
			return (q * q * q - x * x * y * y * y) * 0.6
		"moon":
			var a := Vector2(u, v).length() - 0.78
			var b := Vector2(u - 0.38, v + 0.2).length() - 0.62
			return maxf(a, -b)
		"leaf":
			var r := Vector2(u, v).rotated(-PI / 4.0)
			var a2 := Vector2(r.x - 0.55, r.y).length() - 0.95
			var b2 := Vector2(r.x + 0.55, r.y).length() - 0.95
			var stem := maxf(absf(r.y) - 0.05, absf(r.x) - 0.95)
			return minf(maxf(a2, b2), stem)
		"flame":
			var base := Vector2(u, v - 0.3).length() - 0.55
			var tri := _poly(u, v, [Vector2(0.0, -0.95), Vector2(0.53, 0.2), Vector2(-0.53, 0.2)])
			return minf(base, tri)
		"star":
			return _star(u, v)
		"flower":
			var best := 9.0
			for i in 5:
				var ang := TAU * i / 5.0 - PI / 2.0
				best = minf(best, Vector2(u - cos(ang) * 0.45, v - sin(ang) * 0.45).length() - 0.38)
			return minf(best, Vector2(u, v).length() - 0.3)
		"lantern":
			var body := Vector2(maxf(absf(u) - 0.38, 0.0), maxf(absf(v - 0.12) - 0.5, 0.0)).length() - 0.16
			var cap := maxf(absf(u) - 0.42, absf(v + 0.62) - 0.1)
			var ring := absf(Vector2(u, v + 0.82).length() - 0.14) - 0.05
			return minf(minf(body, cap), ring)
	return 1.0

static func _star(u: float, v: float) -> float:
	var pts: Array = []
	for i in 10:
		var ang := TAU * i / 10.0 - PI / 2.0
		var r := 0.92 if i % 2 == 0 else 0.4
		pts.append(Vector2(cos(ang) * r, sin(ang) * r + 0.06))
	return _poly(u, v, pts)

## -1 inside the polygon, else the distance to its edge.
static func _poly(u: float, v: float, pts: Array) -> float:
	var p := Vector2(u, v)
	if Geometry2D.is_point_in_polygon(p, PackedVector2Array(pts)): return -1.0
	var best := 9.0
	for i in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)))
	return best
