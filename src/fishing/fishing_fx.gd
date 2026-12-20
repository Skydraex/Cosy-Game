class_name FishingFx
extends RefCounted
## Thin wrappers so fishing feedback goes through one place: sounds (Audio team's manager if it
## offers play_sfx, else Gameplay's procedural Sfx), water ripples/splashes/popups (GameplayFx),
## and a few drawing helpers for the 2D overlays (stars).

## Audio-team names without a procedural Sfx twin.
const SFX_FALLBACK := {"plop": "bite", "jump": "splash", "catch_rare": "catch", "pool": "sparkle"}

static func _audio() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return null
	return tree.root.get_node_or_null("/root/Main/WorldRoot/Audio")

## name: cast, splash, bite, reel, catch, fail, sparkle, ... (Sfx names). pos: Vector3/Node3D/null.
static func sound(name: String, pos = null, volume_db := 0.0, pitch := 1.0) -> void:
	var a := _audio()
	if a and a.has_method("play_sfx"):
		a.play_sfx("fishing_" + name, pos, volume_db, pitch)
		return
	Sfx.play(SFX_FALLBACK.get(name, name), pos, volume_db, pitch)

static func ripple(pos: Vector3, radius := 1.2, secs := 1.4, alpha := 0.55) -> void:
	GameplayFx.ripple(pos, radius, secs, alpha)

static func splash(pos: Vector3, amount := 10, scale := 0.8) -> void:
	GameplayFx.burst(pos, "splash", Color(0.86, 0.96, 1.0, 0.9), amount, scale)

static func sparkle(pos: Vector3, color := Color("ffe08a"), amount := 12, scale := 1.0) -> void:
	GameplayFx.burst(pos, "sparkle", color, amount, scale)

static func popup(pos: Vector3, text: String, color := Color("ffd36b"), size := 120, rise := 0.5) -> void:
	GameplayFx.popup(pos, text, color, size, rise)

## Five-point star polygon for Control._draw (font-independent rating stars).
static func star_points(c: Vector2, r: float, inner := 0.45) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + i * PI / 5.0
		var rr := r if i % 2 == 0 else r * inner
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	return pts

static func draw_stars(ci: CanvasItem, left_center: Vector2, n: int, of: int, r: float, on: Color, off: Color, gap := 4.0) -> float:
	var x := left_center.x
	for i in of:
		var c := Vector2(x + r, left_center.y)
		ci.draw_colored_polygon(star_points(c + Vector2(0, 1.5), r), Color(0, 0, 0, 0.12))
		ci.draw_colored_polygon(star_points(c, r), on if i < n else off)
		x += r * 2.0 + gap
	return x - left_center.x

## A Control that draws n of `of` stars (for use inside containers).
static func stars_control(n: int, of := 5, r := 10.0, on := Color("f3bb45"), off := Color("ead8b8")) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(of * (r * 2.0 + 4.0), r * 2.0 + 4.0)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var w := of * (r * 2.0 + 4.0) - 4.0
		draw_stars(c, Vector2((c.size.x - w) / 2.0, c.size.y / 2.0), n, of, r, on, off))
	return c
