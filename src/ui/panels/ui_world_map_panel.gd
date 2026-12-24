extends UiPanel
## World map (M). SPEC v16 (P38): the valley map with a soft lettered grid (columns A.. west->east, rows A.. north->south)
## so players can call out "Starfall Shower at K11" and meet there. Shows your current cell, area names and you.
## World events are NOT drawn: they are found by exploring and by word of mouth.

const MapGrid = preload("res://src/ui/ui_map_grid.gd")

var _map: MapView
var _cell_l: Label
var _place_l: Label
var _home_btn: Button

func _init() -> void:
	super()
	title = "Map of the Valley"
	window_size = Vector2(1010, 740)

func _build() -> void:
	var row := UiStyle.hbox(22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(row)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box(Color("fdf0d5"), 14, UiStyle.CREAM_3, 3, 4, 10))
	row.add_child(frame)
	_map = MapView.new()
	_map.custom_minimum_size = Vector2(600, 600)
	frame.add_child(_map)
	var side := UiStyle.vbox(12)
	side.custom_minimum_size = Vector2(300, 0)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(side)
	var card := UiStyle.card(16)
	side.add_child(card)
	var cv := UiStyle.vbox(4)
	card.add_child(cv)
	cv.add_child(UiStyle.label("You are at", 18, UiStyle.INK_SOFT, "body"))
	_cell_l = UiStyle.label("--", 64, UiStyle.WOOD_DARK, "bold")
	cv.add_child(_cell_l)
	_place_l = UiStyle.label("", 19, UiStyle.INK, "head")
	_place_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_place_l)
	var tip := UiStyle.label("Found something happening? Tell everyone where: \"Starfall Shower at K11!\"\n\n"
		+ "Read a cell as column then row: K along the top, 11 down the side.\n\nType /where in chat to see your cell, or /here to share it.",
		16, UiStyle.INK_SOFT, "text")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(280, 0)
	side.add_child(tip)
	side.add_child(UiStyle.expander())
	# SPEC v34: "Go home" from the map (1.5 s channel, cancels if you move); inside a plot it reads "Return to village"
	_home_btn = UiStyle.button("Go home", "PrimaryButton", 220)
	_home_btn.name = "GoHome"
	_home_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_home_btn.pressed.connect(func():
		var hm := get_tree().get_first_node_in_group("home_plots")
		close_requested.emit()
		if hm and hm.has_method("start_channel"): hm.start_channel.call_deferred())
	side.add_child(_home_btn)
	var close := UiStyle.button("Close", "", 160)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(func(): close_requested.emit())
	side.add_child(close)

func refresh() -> void:
	if _map == null: return
	var h := hud()
	var mm = h.get("minimap") if h else null
	_map.tex = mm.get("_tex") if mm else null
	_update_where()

func _process(_dt: float) -> void:
	if visible and is_inside_tree(): _update_where()

func _update_where() -> void:
	var w := MapGrid.where(get_tree())
	var hm := get_tree().get_first_node_in_group("home_plots")
	if _home_btn and hm and hm.has_method("channel_label") and _home_btn.text != String(hm.channel_label()):
		_home_btn.text = String(hm.channel_label())
	if _cell_l.text != String(w.cell): _cell_l.text = String(w.cell)
	var place := String(w.place)
	if bool(w.home): place += "\n(Home Gate, %s)" % w.cell
	if _place_l.text != place: _place_l.text = place
	_map.home = bool(w.home)
	_map.queue_redraw()


## The square map: valley texture, grid, edge letters, area names, the village, you.
class MapView extends Control:
	var tex: Texture2D
	var home := false
	const EDGE := 26.0      # margin for the letters

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _map_rect() -> Rect2:
		var s := minf(size.x, size.y) - EDGE * 2.0
		return Rect2(Vector2(EDGE, EDGE), Vector2(s, s))

	func _to_map(p: Vector3, r: Rect2) -> Vector2:
		var half := Layout.WORLD_HALF
		return r.position + Vector2((p.x + half) / (half * 2.0), (p.z + half) / (half * 2.0)) * r.size

	func _draw() -> void:
		var r := _map_rect()
		if tex: draw_texture_rect(tex, r, false)
		else: draw_rect(r, Color("a9d08a"))
		var n := MapGrid.CELLS
		var cs := r.size.x / float(n)
		var f := UiStyle.font("bold")
		# soft grid: thin cream lines, every 5th a touch stronger
		for i in n + 1:
			var a := 0.34 if i % 5 == 0 else 0.18
			var x := r.position.x + i * cs
			var y := r.position.y + i * cs
			draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(UiStyle.CREAM, a), 1.0)
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(UiStyle.CREAM, a), 1.0)
		# the player's cell (or the Home Gate's while at home)
		var me := Net.local_player()
		var pos: Vector3 = me.global_position if me else Vector3(Layout.SPAWN)
		if home: pos = MapGrid.home_gate_position(get_tree())
		var ci := MapGrid.cell_index(pos)
		var cell_r := Rect2(r.position + Vector2(ci.x, ci.y) * cs, Vector2(cs, cs))
		draw_rect(cell_r, Color(UiStyle.GOLD, 0.22))
		draw_rect(cell_r, Color(UiStyle.GOLD, 0.95), false, 2.0)
		# edge labels: letters across, numbers down (AD r97), current column / row highlighted
		for i in n:
			var L := MapGrid.letter(i)
			var R := MapGrid.row_label(i)
			var cx := r.position.x + (i + 0.5) * cs
			var cy := r.position.y + (i + 0.5) * cs
			var col_c := UiStyle.GOLD_DARK if i == ci.x else UiStyle.INK_SOFT
			var row_c := UiStyle.GOLD_DARK if i == ci.y else UiStyle.INK_SOFT
			for yy in [r.position.y - 7.0, r.end.y + 19.0]:
				draw_string(f, Vector2(cx - 9, yy), L, HORIZONTAL_ALIGNMENT_CENTER, 18, 15, col_c)   # 18 px: wide letters (W, M) fit
			for xx in [r.position.x - 24.0, r.end.x + 3.0]:
				draw_string(f, Vector2(xx, cy + 5), R, HORIZONTAL_ALIGNMENT_CENTER, 21, 13, row_c)
		# area names
		var areas := [[Layout.VILLAGE, "Hearthvale"], [Layout.FOREST.center, "Whisperwood"], [Layout.QUARRY.center, "Copperback Quarry"],
			[Layout.LAKE.center, "Mirror Lake"], [Layout.MEADOW.center, "Sunpatch Meadow"]]
		var fh := UiStyle.font("head")
		for a in areas:
			var mp := _to_map(a[0], r)
			var w := fh.get_string_size(String(a[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			draw_string_outline(fh, mp + Vector2(-w * 0.5, -10), String(a[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 6, Color(UiStyle.WOOD_DARK, 0.85))
			draw_string(fh, mp + Vector2(-w * 0.5, -10), String(a[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiStyle.CREAM)
		var v := _to_map(Layout.VILLAGE, r)
		draw_circle(v, 7.0, UiStyle.CREAM)
		draw_circle(v, 5.0, UiStyle.BERRY)
		var g := _to_map(MapGrid.home_gate_position(get_tree()), r)
		draw_circle(g, 5.0, UiStyle.CREAM)
		draw_circle(g, 3.5, UiStyle.GOLD_DARK)
		# you: arrow (or a pulsing ring at the Home Gate while you're on your plot)
		var p := _to_map(pos, r)
		if home or not MapGrid.in_valley(pos):
			draw_arc(p, 9.0, 0, TAU, 24, UiStyle.BERRY, 3.0, true)
			return
		var heading := 0.0
		var cam := get_viewport().get_camera_3d()
		if cam:
			var fw := -cam.global_transform.basis.z
			heading = atan2(fw.x, -fw.z)
		var fwd := Vector2(sin(heading), -cos(heading))
		var side := Vector2(-fwd.y, fwd.x)
		var pts := PackedVector2Array([p + fwd * 12, p - fwd * 7 + side * 8, p - fwd * 2.5, p - fwd * 7 - side * 8])
		var outline := PackedVector2Array()
		for q in pts: outline.append(p + (q - p) * 1.35)
		draw_colored_polygon(outline, Color.WHITE)
		draw_colored_polygon(pts, UiStyle.BERRY)
