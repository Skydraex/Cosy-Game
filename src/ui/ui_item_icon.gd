class_name UiItemIcon
extends Control
## Draws an item's icon (res://assets/icons/<id>.png or the item's "icon" field).
## Falls back to a soft coloured rounded tile with the item's initials when no icon exists yet.

static var _tex_cache := {}

var item_id: String = "":
	set(v):
		item_id = v
		queue_redraw()
		tooltip_text = ""
var dim := false:
	set(v):
		dim = v
		queue_redraw()

func _init(id: String = "") -> void:
	item_id = id
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(48, 48)

static func icon_for(id: String) -> Texture2D:
	if id == "": return null
	if _tex_cache.has(id): return _tex_cache[id]
	var tex: Texture2D = null
	var candidates := ["res://assets/icons/%s.png" % id]
	var it: Dictionary = ItemDB.get_item(id)
	if String(it.get("icon", "")) != "": candidates.push_front(String(it.icon))
	for p in candidates:
		if ResourceLoader.exists(p):
			tex = load(p)
			if tex: break
	_tex_cache[id] = tex
	return tex

static func clear_cache() -> void:
	_tex_cache.clear()

static func initials(id: String) -> String:
	var n: String = ItemDB.display_name(id) if id != "" else ""
	var words := n.replace("_", " ").split(" ", false)
	if words.size() >= 2:
		return (words[0].left(1) + words[1].left(1)).to_upper()
	return n.left(2).capitalize()

func _draw() -> void:
	if item_id == "": return
	var r := Rect2(Vector2.ZERO, size)
	var tex := icon_for(item_id)
	var mod := Color(1, 1, 1, 0.45) if dim else Color.WHITE
	if tex:
		var s := minf(size.x, size.y)
		var rr := Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))
		draw_texture_rect(tex, rr, false, mod)
		return
	draw_fallback(self, item_id, r.grow(-size.x * 0.06), mod)

## Fallback tile drawing, also used by other widgets.
static func draw_fallback(ci: CanvasItem, id: String, r: Rect2, mod: Color = Color.WHITE) -> void:
	var cat: String = ItemDB.get_item(id).get("category", "resource")
	var col := UiStyle.category_color(cat)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col * mod
	sb.set_corner_radius_all(int(r.size.x * 0.26))
	sb.corner_detail = 8
	sb.border_color = col.darkened(0.25) * mod
	sb.border_width_bottom = maxi(2, int(r.size.y * 0.07))
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)
	# a soft highlight
	var hl := StyleBoxFlat.new()
	hl.bg_color = Color(1, 1, 1, 0.22 * mod.a)
	hl.set_corner_radius_all(int(r.size.x * 0.2))
	ci.draw_style_box(hl, Rect2(r.position + r.size * Vector2(0.12, 0.08), r.size * Vector2(0.76, 0.3)))
	var f := UiStyle.font("bold")
	var fs := int(r.size.y * 0.42)
	var txt := initials(id)
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pos := r.position + Vector2((r.size.x - tw.x) * 0.5, r.size.y * 0.5 + fs * 0.36)
	ci.draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(2, fs / 6), col.darkened(0.45) * mod)
	ci.draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, mod.a))
