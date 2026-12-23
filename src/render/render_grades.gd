class_name RenderGrades
extends RefCounted
## Colour-grading LUTs per time of day and for rain (SPEC v26, Rendering & Lighting).
## Each mood is a small set of storybook grade controls baked into a 16x16x16 LUT strip (256 x 16 px, red across a slice,
## green down, blue = slice). The final world grade pass (src/world/shaders/grade.gdshader) blends two time-of-day LUTs and
## the rain LUT. An artist can override any mood by dropping a 256x16 PNG strip at res://assets/render/luts/<mood>.png.
## Chiaroscuro: every mood splits warm highlights from cool (lilac / blue) shade, so lit areas glow warm against soft
## cool shadow. Kept gentle: the grade pass mixes the LUT in at RenderDirector.LUT_AMOUNT.

const N := 16
const MOODS := ["dawn", "day", "golden", "dusk", "night", "rain"]

## shadow / high: multipliers for dark and bright tones (split toning). sat: saturation. con: contrast around mid grey.
## lift: added to blacks (never crushed). warm_keep: keeps warm bright hues (lanterns, windows, fire) saturated.
const GRADES := {
	"dawn":   {"shadow": Color(0.96, 0.94, 1.07), "high": Color(1.05, 0.99, 0.95), "sat": 1.04, "con": 1.00, "lift": Color(0.020, 0.012, 0.030), "warm_keep": 0.2},
	"day":    {"shadow": Color(0.97, 0.99, 1.04), "high": Color(1.02, 1.00, 0.97), "sat": 1.05, "con": 1.03, "lift": Color(0.008, 0.008, 0.016), "warm_keep": 0.0},
	"golden": {"shadow": Color(0.93, 0.97, 1.09), "high": Color(1.07, 1.00, 0.89), "sat": 1.07, "con": 1.06, "lift": Color(0.010, 0.010, 0.024), "warm_keep": 0.3},
	"dusk":   {"shadow": Color(0.95, 0.92, 1.09), "high": Color(1.05, 0.97, 0.92), "sat": 0.98, "con": 1.04, "lift": Color(0.016, 0.010, 0.030), "warm_keep": 0.5},
	"night":  {"shadow": Color(0.93, 0.97, 1.10), "high": Color(1.06, 0.98, 0.87), "sat": 0.94, "con": 1.05, "lift": Color(0.008, 0.012, 0.030), "warm_keep": 0.9},
	"rain":   {"shadow": Color(0.97, 0.99, 1.04), "high": Color(0.99, 1.00, 1.01), "sat": 0.86, "con": 0.97, "lift": Color(0.020, 0.024, 0.032), "warm_keep": 0.6},
}

## Time-of-day keys: hour -> mood. Between two keys the grade pass blends their LUTs.
const KEYS := [[0.0, "night"], [4.8, "night"], [5.8, "dawn"], [7.6, "day"], [16.4, "day"], [17.9, "golden"], [19.2, "dusk"], [20.4, "night"], [24.0, "night"]]

static var _cache: Dictionary = {}

static func lut(mood: String) -> Texture2D:
	if _cache.has(mood): return _cache[mood]
	var tex: Texture2D = null
	var path := "res://assets/render/luts/%s.png" % mood
	if ResourceLoader.exists(path):
		tex = load(path)
	if tex == null:
		tex = ImageTexture.create_from_image(bake(GRADES.get(mood, GRADES.day)))
	_cache[mood] = tex
	return tex

static func identity() -> Texture2D:
	if _cache.has("_identity"): return _cache["_identity"]
	var t := ImageTexture.create_from_image(bake({}))
	_cache["_identity"] = t
	return t

## Returns [mood_a, mood_b, t] for an hour.
static func moods_at(h: float) -> Array:
	h = fposmod(h, 24.0)
	for i in KEYS.size() - 1:
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if h >= float(a[0]) and h <= float(b[0]):
			var t := (h - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			return [String(a[1]), String(b[1]), t * t * (3.0 - 2.0 * t)]
	return ["night", "night", 0.0]

static func bake(g: Dictionary) -> Image:
	var img := Image.create_empty(N * N, N, false, Image.FORMAT_RGB8)
	for b in N:
		for gg in N:
			for r in N:
				var c := Color(float(r) / (N - 1), float(gg) / (N - 1), float(b) / (N - 1))
				img.set_pixel(b * N + r, gg, grade(c, g) if not g.is_empty() else c)
	return img

static func _luma(c: Color) -> float:
	return c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722

## One colour through a mood's grade (display-referred sRGB in, sRGB out).
static func grade(c: Color, g: Dictionary) -> Color:
	var shadow: Color = g.get("shadow", Color.WHITE)
	var high: Color = g.get("high", Color.WHITE)
	var sat: float = g.get("sat", 1.0)
	var con: float = g.get("con", 1.0)
	var lift: Color = g.get("lift", Color.BLACK)
	var warm_keep: float = g.get("warm_keep", 0.0)
	var l := _luma(c)
	# soft S contrast around mid grey (toe and shoulder stay soft: storybook, never harsh)
	var lc := clampf(l + (l - 0.5) * (con - 1.0) * 4.0 * l * (1.0 - l), 0.0, 1.0)   # bell-weighted: black and white stay put
	var k := lc / maxf(l, 0.0001) if l > 0.0001 else 1.0
	var o := Color(c.r * k, c.g * k, c.b * k)
	# split toning: cool shade, warm light (chiaroscuro), luminance kept
	var w := smoothstep(0.12, 0.78, l)
	var tint := Color(lerpf(shadow.r, high.r, w), lerpf(shadow.g, high.g, w), lerpf(shadow.b, high.b, w))
	var tl := _luma(tint)
	o = Color(o.r * tint.r / tl, o.g * tint.g / tl, o.b * tint.b / tl)
	# saturation; warm bright hues (lantern / window / fire light) keep their colour at night
	var lo := _luma(o)
	var warm := clampf((c.r - c.b) * 2.0, 0.0, 1.0) * smoothstep(0.35, 0.8, l)
	var s := lerpf(sat, maxf(sat, 1.04), warm * warm_keep)
	o = Color(lo + (o.r - lo) * s, lo + (o.g - lo) * s, lo + (o.b - lo) * s)
	# lifted blacks (soft, coloured), fading out by mid tones
	var lf := 1.0 - smoothstep(0.0, 0.5, l)
	o = Color(o.r + lift.r * lf, o.g + lift.g * lf, o.b + lift.b * lf)
	return Color(clampf(o.r, 0.0, 1.0), clampf(o.g, 0.0, 1.0), clampf(o.b, 0.0, 1.0))
