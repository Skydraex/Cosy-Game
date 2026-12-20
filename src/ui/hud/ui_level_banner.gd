class_name UiLevelBanner
extends Control
## Big celebratory "Level up!" ribbon with a skill badge and confetti burst; removes itself.

var skill := "woodcutting"
var level := 2
var _t := 0.0
var _confetti: Array = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(640, 170)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cols := [UiStyle.GOLD, UiStyle.LEAF, UiStyle.SKY, UiStyle.BERRY, UiStyle.PLUM, Color.WHITE]
	for i in 46:
		var a := rng.randf_range(-PI * 0.95, -PI * 0.05)
		var sp := rng.randf_range(180, 420)
		_confetti.append({"p": Vector2(320, 90), "v": Vector2(cos(a), sin(a)) * sp, "c": cols[i % cols.size()],
			"r": rng.randf() * TAU, "w": rng.randf_range(-8, 8), "s": rng.randf_range(5, 10)})

func _process(delta: float) -> void:
	_t += delta
	for c in _confetti:
		c.v.y += 520 * delta
		c.v *= 0.985
		c.p += c.v * delta
		c.r += c.w * delta
	queue_redraw()
	if _t > 3.6: queue_free()

func _draw() -> void:
	var appear := clampf(_t / 0.35, 0.0, 1.0)
	var fade := clampf((3.6 - _t) / 0.5, 0.0, 1.0)
	var a := minf(appear, fade)
	var s := UiTitleLogo._ease_back(appear)
	var c := size * 0.5
	draw_set_transform(c, 0.0, Vector2(s, s))
	var col := UiStyle.skill_color(skill)
	# ribbon tails
	for side in [-1, 1]:
		var tail := PackedVector2Array([Vector2(side * 230, -18), Vector2(side * 300, -18), Vector2(side * 280, 8), Vector2(side * 300, 34), Vector2(side * 230, 34)])
		draw_colored_polygon(tail, Color(UiStyle.WOOD_DARK, a))
	var sb := UiStyle.lip_box(Color(UiStyle.WOOD, a), Color(UiStyle.WOOD_DARK, a), 18, 7)
	sb.shadow_color = Color(0, 0, 0, 0.25 * a)
	sb.shadow_size = 10
	draw_style_box(sb, Rect2(Vector2(-250, -36), Vector2(500, 84)))
	var f := UiStyle.font("bold")
	var line1 := "%s Level %d!" % [String(Skills.SKILLS.get(skill, {}).get("name", skill)), level]
	var fs := 38
	var w := f.get_string_size(line1, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := Vector2(-w * 0.5 + 28, 16)
	draw_string_outline(f, p, line1, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 8, Color(UiStyle.WOOD_DARK, a))
	draw_string(f, p, line1, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UiStyle.CREAM, a))
	# badge
	var bc := Vector2(-w * 0.5 - 14, 4)
	draw_circle(bc + Vector2(0, 3), 40, Color(col.darkened(0.35), a))
	draw_circle(bc, 40, Color(col, a))
	draw_circle(bc, 33, Color(col.lightened(0.2), a))
	var tex := UiItemIcon.icon_for(UiStyle.SKILL_ICON_ITEMS.get(skill, ""))
	if tex:
		draw_texture_rect(tex, Rect2(bc - Vector2(26, 26), Vector2(52, 52)), false, Color(1, 1, 1, a))
	else:
		var ini := String(Skills.SKILLS.get(skill, {}).get("name", skill)).left(1)
		var iw := f.get_string_size(ini, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		draw_string_outline(f, bc + Vector2(-iw * 0.5, 14), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, 8, Color(col.darkened(0.45), a))
		draw_string(f, bc + Vector2(-iw * 0.5, 14), ini, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, a))
	var sub := "Keep it up!"
	var sf := UiStyle.font("head")
	var sw := sf.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	draw_string_outline(sf, Vector2(-sw * 0.5, 76), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(UiStyle.WOOD_DARK, a))
	draw_string(sf, Vector2(-sw * 0.5, 76), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, a))
	draw_set_transform(Vector2.ZERO)
	for cf in _confetti:
		draw_set_transform(cf.p, cf.r, Vector2.ONE)
		draw_rect(Rect2(-cf.s * 0.5, -cf.s * 0.3, cf.s, cf.s * 0.6), Color(cf.c, a))
	draw_set_transform(Vector2.ZERO)
