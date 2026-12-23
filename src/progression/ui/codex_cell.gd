class_name CodexCell
extends Control
## One Unlock Codex grid cell: a square tile with the entry's icon (texture when there is one, otherwise a small
## drawn motif per category), its name under it, and a padlock badge while locked. Hover shows a tooltip with
## how to unlock it; clicking an unlocked cell emits `activated`.

signal activated(id: String)
signal hovered(id: String)

const SIZE := Vector2(112, 128)
const TILE := 72.0
const CAT_COLORS := {"title": Color("c9604b"), "flair": Color("8a6bb8"), "clothing": Color("5f9fc8"),
	"decoration": Color("c4925f"), "wallpaper": Color("6f9a8a"), "floor": Color("a07a52"), "recipe": Color("e0775e"),
	"emote": Color("e2a93b"), "mount": Color("74604f")}

var entry: Dictionary = {}
var unlocked := false
var equipped := false
var _tex: Texture2D
var _hover := false

func setup(e: Dictionary) -> void:
	entry = e
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var icon := String(e.get("icon", ""))
	_tex = null
	if icon != "" and ResourceLoader.exists(icon):
		_tex = load(icon) as Texture2D
	tooltip_text = String(e.get("name", ""))    # non-empty so _make_custom_tooltip runs
	refresh_state()
	mouse_entered.connect(func():
		_hover = true
		hovered.emit(String(entry.id))
		queue_redraw())
	mouse_exited.connect(func():
		_hover = false
		queue_redraw())

func refresh_state() -> void:
	var id := String(entry.get("id", ""))
	unlocked = Codex.is_unlocked(id)
	var cat := String(entry.get("category", ""))
	equipped = cat in Codex.EQUIP_SLOTS and Codex.equipped(cat) == id
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	var press: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT
	if e.is_action_pressed("ui_accept") or press:
		accept_event()
		if unlocked: activated.emit(String(entry.id))
		else: UiStyle.sfx("fail")

func _make_custom_tooltip(_t: String) -> Object:
	return CodexCell.tooltip_for(entry, unlocked, equipped)

static func tooltip_for(e: Dictionary, is_unlocked: bool, is_equipped: bool) -> Control:
	var p := UiStyle.panel(UiStyle.box(UiStyle.CREAM, UiStyle.R_SM, UiStyle.WOOD_LIGHT, 1, 3, UiStyle.SP_3))
	var v := UiStyle.vbox(UiStyle.SP_1)
	p.add_child(v)
	var head := UiStyle.hbox(UiStyle.SP_2)
	v.add_child(head)
	head.add_child(UiStyle.label(String(e.get("name", "")), UiStyle.BODY, UiStyle.INK, "bold"))
	var cat := String(e.get("category", ""))
	head.add_child(UiStyle.label(String(Codex.CATEGORY_NAMES.get(cat, cat)).trim_suffix("s"), UiStyle.CAPTION, UiStyle.INK_SOFT, "text"))
	var desc := String(e.get("desc", ""))
	if desc != "":
		var d := UiStyle.label(desc, UiStyle.SMALL, UiStyle.INK_SOFT, "text")
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = 280
		v.add_child(d)
	var how := UiStyle.label(("Unlocked" if is_unlocked else "Locked") + "  ·  " + String(e.get("how", "")), UiStyle.SMALL,
		UiStyle.LEAF_DARK if is_unlocked else UiStyle.BERRY_DARK, "body")
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.custom_minimum_size.x = 280
	v.add_child(how)
	var src := String(Codex.SOURCE_NAMES.get(String(e.get("source", "")), ""))
	var act := Codex.action_for(String(e.get("id", ""))) if is_unlocked else {}
	var foot := "Source: " + src if src != "" else ""
	if is_unlocked and String(act.get("label", "")) != "":
		foot += ("   ·   " if foot != "" else "") + ("Equipped" if is_equipped else "Click: " + String(act.label))
	if foot != "":
		v.add_child(UiStyle.label(foot, UiStyle.CAPTION, UiStyle.INK_SOFT, "text"))
	return p

# ------------------------------------------------------------------ drawing
func _draw() -> void:
	var cat := String(entry.get("category", ""))
	var col: Color = CAT_COLORS.get(cat, UiStyle.WOOD)
	var tile := Rect2(Vector2((size.x - TILE) * 0.5, 4), Vector2(TILE, TILE))
	var bg := Color("fffaf0") if unlocked else Color("efe5d2")
	var border := col.darkened(0.1) if equipped else (UiStyle.WOOD_LIGHT if _hover or has_focus() else UiStyle.LINE)
	draw_style_box(UiStyle.box(bg, UiStyle.R_SM, border, 2 if equipped or _hover or has_focus() else 1, 0, 0), tile)
	var inner := tile.grow(-10)
	var a := 1.0 if unlocked else 0.42
	if _tex:
		draw_texture_rect(_tex, inner, false, Color(1, 1, 1, a))
	else:
		_draw_motif(cat, inner, Color(col, a))
	if not unlocked:
		_draw_lock(Vector2(tile.end.x - 13, tile.end.y - 13))
	elif equipped:
		_draw_check(Vector2(tile.end.x - 13, tile.end.y - 13), col)
	# name, two lines max, centred
	var f := UiStyle.font("body")
	var fs := UiStyle.type_size(UiStyle.CAPTION)
	var nm := String(entry.get("name", ""))
	var y := tile.end.y + 4 + f.get_ascent(fs)
	draw_multiline_string(f, Vector2(2, y), nm, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, fs, 2,
		UiStyle.INK if unlocked else UiStyle.INK_SOFT)

func _draw_lock(c: Vector2) -> void:
	draw_circle(c, 11.0, UiStyle.WOOD_DARK)
	draw_circle(c, 10.0, Color("6b4a30"))
	var body := Rect2(c + Vector2(-5.5, -1.5), Vector2(11, 8))
	draw_arc(c + Vector2(0, -2), 3.8, PI, TAU, 12, UiStyle.CREAM, 1.8, true)
	draw_rect(body, UiStyle.CREAM)
	draw_circle(body.get_center() + Vector2(0, -0.5), 1.3, Color("6b4a30"))

func _draw_check(c: Vector2, col: Color) -> void:
	draw_circle(c, 10.0, col)
	draw_polyline(PackedVector2Array([c + Vector2(-4.5, 0), c + Vector2(-1, 3.5), c + Vector2(5, -3.5)]), Color.WHITE, 2.2, true)

func _draw_motif(cat: String, r: Rect2, col: Color) -> void:
	var c := r.get_center()
	var data: Dictionary = entry.get("data", {}) if entry.get("data") is Dictionary else {}
	match cat:
		"title":   # a small banner ribbon
			var w := r.size.x * 0.9
			var band := Rect2(c - Vector2(w * 0.5, 9), Vector2(w, 18))
			draw_colored_polygon(PackedVector2Array([band.position + Vector2(-6, 4), band.position, band.position + Vector2(0, 18), band.position + Vector2(-6, 22), band.position + Vector2(-2, 13)]), col.darkened(0.25))
			draw_colored_polygon(PackedVector2Array([Vector2(band.end.x + 6, band.position.y + 4), Vector2(band.end.x, band.position.y), Vector2(band.end.x, band.end.y), Vector2(band.end.x + 6, band.end.y + 4), Vector2(band.end.x + 2, band.position.y + 13)]), col.darkened(0.25))
			draw_rect(band, col)
			draw_line(band.position + Vector2(4, 6), Vector2(band.end.x - 4, band.position.y + 6), Color(1, 1, 1, col.a * 0.8), 2.0)
			draw_line(band.position + Vector2(8, 12), Vector2(band.end.x - 12, band.position.y + 12), Color(1, 1, 1, col.a * 0.55), 2.0)
		"flair":   # a nameplate frame in the flair colour
			var fc := Color(String(data.get("color", "#8a6bb8")))
			fc.a = col.a
			var plate := Rect2(c - Vector2(r.size.x * 0.46, 11), Vector2(r.size.x * 0.92, 22))
			draw_style_box(UiStyle.box(Color(1, 1, 1, 0.0), UiStyle.R_SM, fc, 2, 0, 0), plate)
			draw_line(plate.position + Vector2(12, 11), Vector2(plate.end.x - 12, plate.position.y + 11), Color(fc, fc.a * 0.6), 3.0)
			draw_circle(plate.position + Vector2(0, 11), 6.0, fc)
			draw_circle(Vector2(plate.end.x, plate.position.y + 11), 6.0, fc)
		"wallpaper", "floor":
			var sw := Color(String(data.get("swatch", "#cccccc")))
			sw.a = col.a
			draw_rect(r, sw)
			if cat == "wallpaper":
				var x := r.position.x + 6
				while x < r.end.x:
					draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(1, 1, 1, 0.35 * col.a), 3.0)
					x += 12
			else:
				for i in 4:
					for j in 4:
						if (i + j) % 2 == 0:
							draw_rect(Rect2(r.position + Vector2(i, j) * r.size / 4.0, r.size / 4.0), Color(0, 0, 0, 0.12 * col.a))
			draw_rect(r, Color(0, 0, 0, 0.2 * col.a), false, 1.0)
		"clothing":   # a hanger
			draw_arc(c + Vector2(0, -14), 5.0, PI, TAU * 0.95, 10, col, 2.5, true)
			draw_polyline(PackedVector2Array([c + Vector2(0, -9), c + Vector2(-22, 10), c + Vector2(22, 10), c + Vector2(0, -9)]), col, 3.0, true)
		"emote":   # a speech bubble with a smile
			draw_circle(c + Vector2(0, -2), 18.0, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 12), c + Vector2(-14, 22), c + Vector2(2, 14)]), col)
			draw_arc(c + Vector2(0, -2), 8.0, 0.3, PI - 0.3, 10, Color.WHITE, 2.2, true)
		"mount":   # a horseshoe
			draw_arc(c, 16.0, PI * 0.65, PI * 2.35, 24, col, 6.0, true)
		_:
			draw_rect(r.grow(-6), col)
