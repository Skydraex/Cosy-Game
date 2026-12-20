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

## Bundle badge (SPEC v9): shown while the item is still needed by an unlocked, unfilled bundle slot.
var show_bundle_badge := true:
	set(v):
		show_bundle_badge = v
		queue_redraw()
var _bundles_hooked: Node = null

func _init(id: String = "") -> void:
	item_id = id
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(48, 48)

func _enter_tree() -> void:
	_hook_bundles()

func _exit_tree() -> void:
	if _bundles_hooked != null and is_instance_valid(_bundles_hooked) and _bundles_hooked.is_connected("bundles_changed", queue_redraw):
		_bundles_hooked.disconnect("bundles_changed", queue_redraw)
	_bundles_hooked = null

func _hook_bundles() -> void:
	if _bundles_hooked != null and is_instance_valid(_bundles_hooked): return
	var b := get_tree().get_first_node_in_group("bundles")
	if b != null and b.has_signal("bundles_changed"):
		b.connect("bundles_changed", queue_redraw)
		_bundles_hooked = b

## True while `id` is still wanted by one of the local character's unlocked, unfinished bundles.
static func bundle_needed(id: String) -> bool:
	if id == "": return false
	var t := Engine.get_main_loop() as SceneTree
	var b := t.get_first_node_in_group("bundles") if t else null
	return b != null and b.has_method("is_item_needed") and bool(b.is_item_needed(id))

## Names of the bundles that still want `id` (for tooltips and the sell confirm).
static func bundle_names(id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var t := Engine.get_main_loop() as SceneTree
	var b := t.get_first_node_in_group("bundles") if t else null
	if b == null or not b.has_method("slots_needing"): return out
	for e in b.slots_needing(id):
		var bid := String(e.get("bundle", "")) if e is Dictionary else ""
		var nm := bid
		if b.has_method("get_bundle"):
			var bd = b.get_bundle(bid)
			if bd is Dictionary: nm = String(bd.get("name", bid))
		if nm != "" and not nm in out: out.append(nm)
	return out

## Shared icon decorator: every item-icon draw calls this after drawing the icon into `r`.
## Draws a small basket badge in the top-right corner while the item is needed for a bundle.
static func decorate(ci: CanvasItem, id: String, r: Rect2, mod: Color = Color.WHITE) -> void:
	_wear_bar(ci, id, r, mod)
	if not bundle_needed(id): return
	var u := maxf(r.size.x, 24.0) / 48.0
	var c := r.position + Vector2(r.size.x - 8.0 * u, 8.0 * u)
	var a := mod.a
	ci.draw_circle(c, 9.5 * u, Color(UiStyle.WOOD_DARK, a))
	ci.draw_circle(c, 8.0 * u, Color(UiStyle.GOLD, a))
	# little basket: handle arc + body
	ci.draw_arc(c + Vector2(0, -0.5) * u, 3.6 * u, PI, TAU, 10, Color(UiStyle.WOOD_DARK, a), 1.5 * u, true)
	ci.draw_rect(Rect2(c + Vector2(-4.4, -0.5) * u, Vector2(8.8, 4.6) * u), Color(UiStyle.WOOD_DARK, a))
	ci.draw_rect(Rect2(c + Vector2(-3.2, 0.7) * u, Vector2(6.4, 1.2) * u), Color(1, 1, 1, 0.85 * a))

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
	else:
		draw_fallback(self, item_id, r.grow(-size.x * 0.06), mod)
	if show_bundle_badge:
		if _bundles_hooked == null and is_inside_tree(): _hook_bundles()
		decorate(self, item_id, r, mod)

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

## v13 interiors hook: condition bar under a tool's icon once it has any wear (green -> amber -> red; tools never break).
static func _wear_bar(ci: CanvasItem, id: String, r: Rect2, mod: Color) -> void:
	# not ToolWear.is_tool(id): on a class that name resolves to Script.is_tool() (0 arguments) and errors on every draw
	if id == "" or String(ItemDB.get_item(id).get("category", "")) != "tool" or ToolWear.uses(id) <= 0: return
	var c := ToolWear.condition(id)
	var u := maxf(r.size.x, 24.0) / 48.0
	var w := r.size.x - 10.0 * u
	var bar := Rect2(r.position + Vector2(5.0 * u, r.size.y - 8.0 * u), Vector2(w, 5.0 * u))
	ci.draw_rect(bar.grow(1.0 * u), Color(UiStyle.WOOD_DARK, 0.9 * mod.a))
	var col := Color("7ccf5a") if c >= ToolWear.WORN else (Color("f2b441") if c >= ToolWear.BAD else Color("e2564a"))
	ci.draw_rect(Rect2(bar.position, Vector2(maxf(w * c, 1.5 * u), bar.size.y)), Color(col, mod.a))
