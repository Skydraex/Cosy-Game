extends Control
const _CD = preload("res://src/content/content_defs.gd")
const _CT = preload("res://src/content/content_tonics.gd")
## Tracking-tonic buff chips (SPEC v19): icon + remaining time, sitting just above the LEFT end of the hotbar
## (the water meter uses the right end; the item-name label is centred), so nothing overlaps. Positioned from the
## hotbar's real rect every 0.25 s, drawn in one _draw (no per-frame layout). Hidden when no tonic is active.

const CHIP_W := 92.0
const CHIP_H := 30.0
const GAP := 6.0
var _t := 0.0
var _font: Font
var _sb: StyleBoxFlat
var _icons: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = UiStyle.font("bold")
	_sb = StyleBoxFlat.new()
	_sb.bg_color = Color(UiStyle.CREAM, 0.92)
	_sb.border_color = Color(UiStyle.CREAM_3, 1.0)
	_sb.set_border_width_all(1)
	_sb.set_corner_radius_all(4)
	visible = false

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var fams := _CT.families()
	visible = not fams.is_empty()
	if not visible:
		return
	size = Vector2(fams.size() * (CHIP_W + GAP) - GAP, CHIP_H)
	var hud := get_node_or_null("/root/Main/WorldRoot/HUD")
	var hb: Control = hud.get("hotbar") if hud else null
	var panel: Control = null
	if hb:
		for c in hb.get_children():
			if c is PanelContainer:
				panel = c
	var parent_rect := (get_parent() as Control).get_global_rect() if get_parent() is Control else Rect2()
	if panel:
		var r := panel.get_global_rect()
		global_position = Vector2(r.position.x, r.position.y - CHIP_H - 10.0)
	else:
		global_position = Vector2(parent_rect.size.x * 0.5 - 380.0, parent_rect.size.y - 150.0)
	queue_redraw()

## Rect of the strip in global coordinates (tests: overlap check).
func strip_rect() -> Rect2:
	return get_global_rect()

func _draw() -> void:
	var x := 0.0
	for fam in _CT.families():
		var f: Dictionary = _CD.FAMILIES[fam]
		var item := String(_CT.active[fam].item)
		var col: Color = _CD.MARKER_COLORS.get(String(f.icon), UiStyle.GOLD)
		var r := Rect2(x, 0, CHIP_W, CHIP_H)
		draw_style_box(_sb, r)
		var tex := _icon(item)
		if tex:
			draw_texture_rect(tex, Rect2(x + 4, 3, CHIP_H - 6, CHIP_H - 6), false)
		else:
			draw_circle(Vector2(x + CHIP_H * 0.5, CHIP_H * 0.5), 9.0, col.darkened(0.25))
		var left := _CT.seconds_left(fam)
		var t := "%d:%02d" % [int(left) / 60, int(left) % 60]
		var fs := 15
		var ts := _font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(_font, Vector2(x + CHIP_W - ts.x - 8, CHIP_H * 0.5 + (_font.get_ascent(fs) - _font.get_descent(fs)) * 0.5),
			t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.INK)
		# remaining-time line along the bottom edge
		var frac := clampf(left / maxf(1.0, float(_CT.active[fam].total)), 0.0, 1.0)
		draw_rect(Rect2(x + 3, CHIP_H - 3, (CHIP_W - 6) * frac, 2), col.darkened(0.2))
		x += CHIP_W + GAP

func _icon(item: String) -> Texture2D:
	if not _icons.has(item):
		var p := String(ItemDB.get_item(item).get("icon", ""))
		_icons[item] = load(p) if p != "" and ResourceLoader.exists(p) else null
	return _icons[item]
