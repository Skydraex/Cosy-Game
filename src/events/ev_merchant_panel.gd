extends Control
## The Wandering Wagon shop window (Events team fallback panel; styled to match the UI team's
## cream/wood look). Buying is client-side (inventories and coins are client-owned).
## Per-player purchase limits are remembered per event uid in GameState.world.events.bought.

const FONT_BOLD := "res://src/ui/fonts/fredoka-latin-700-normal.woff2"
const FONT_HEAD := "res://src/ui/fonts/fredoka-latin-600-normal.woff2"
const FONT_BODY := "res://src/ui/fonts/fredoka-latin-500-normal.woff2"
const CREAM := Color("fff7e8")
const CREAM_2 := Color("f6ead3")
const INK := Color("4a3426")
const INK_SOFT := Color("7d6450")
const WOOD := Color("9a6a43")
const PINK := Color("e98bb5")
const GOLD := Color("f3bb45")
const LEAF := Color("72b04f")

var ev: Node
var stock: Array = []
var _rows: VBoxContainer
var _coins: Label
var _note: Label

func setup(event_node: Node, s: Array) -> void:
	ev = event_node
	stock = s

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.16, 0.11, 0.07, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.set_corner_radius_all(28)
	sb.border_color = PINK.darkened(0.1)
	sb.set_border_width_all(5)
	sb.border_width_bottom = 9
	sb.shadow_color = Color(0.24, 0.14, 0.06, 0.35)
	sb.shadow_size = 18
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 18
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(620, 0)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tv)
	tv.add_child(_lbl("The Wandering Wagon", 32, INK, FONT_BOLD))
	tv.add_child(_lbl("Madame Saffi Lanternwick: \"Spices, seeds and secrets, darlings - today only!\"", 16, INK_SOFT, FONT_BODY))
	_coins = _lbl("", 22, WOOD, FONT_BOLD)
	head.add_child(_coins)
	var close_b := _button("x", Color("e2725b"))
	close_b.custom_minimum_size = Vector2(44, 44)
	close_b.pressed.connect(close)
	head.add_child(close_b)
	var d: float = ev.discount() if ev and ev.has_method("discount") else 0.0
	_note = _lbl("Friends shopping together: %d%% off!" % int(round(d * 100)) if d > 0.0 else "Tip: visit with friends - Saffi gives a discount for each extra visitor.", 15, LEAF.darkened(0.2) if d > 0.0 else INK_SOFT, FONT_HEAD)
	vb.add_child(_note)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 380)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_rows)
	_refresh()
	panel.reset_size()
	panel.position = (get_viewport().get_visible_rect().size - panel.size) * 0.5
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.85, 0.85)
	panel.modulate.a = 0.0
	var tw := panel.create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "modulate:a", 1.0, 0.2)
	_lock(true)

func _on_dim_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		close()

func _lock(on: bool) -> void:
	var me := Net.local_player()
	if me and me.has_method("set_input_locked"): me.set_input_locked(on)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED
	Events.ui_panel_toggled.emit("merchant", on)

func close() -> void:
	if not is_inside_tree() or is_queued_for_deletion(): return
	_lock(false)
	queue_free()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func _bought() -> Dictionary:
	var evs: Dictionary = GameState.world.get("events", {})
	if not evs.has("bought"): evs["bought"] = {}
	var key := "%s:%s" % [ev.uid if ev else "", GameState.profile.get("name", "")]
	if not evs.bought.has(key): evs.bought[key] = {}
	return evs.bought[key]

func price_of(entry: Dictionary) -> int:
	var d: float = ev.discount() if ev and is_instance_valid(ev) and ev.has_method("discount") else 0.0
	return maxi(1, int(round(float(entry.price) * (1.0 - d))))

func _refresh() -> void:
	_coins.text = "%d coins  " % Inventory.coins
	for c in _rows.get_children(): c.queue_free()
	var bought := _bought()
	for entry in stock:
		var it := ItemDB.get_item(String(entry.id))
		if it.is_empty(): continue
		var left := int(entry.qty) - int(bought.get(entry.id, 0))
		var row := PanelContainer.new()
		var rs := StyleBoxFlat.new()
		rs.bg_color = CREAM_2
		rs.set_corner_radius_all(16)
		rs.content_margin_left = 10
		rs.content_margin_right = 12
		rs.content_margin_top = 6
		rs.content_margin_bottom = 6
		row.add_theme_stylebox_override("panel", rs)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)
		hb.add_child(_icon(it))
		var nv := VBoxContainer.new()
		nv.add_theme_constant_override("separation", -3)
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.add_child(_lbl(String(it.name), 20, INK, FONT_HEAD))
		var desc := _lbl(String(it.get("desc", "")), 13, INK_SOFT, FONT_BODY)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(300, 0)
		nv.add_child(desc)
		hb.add_child(nv)
		hb.add_child(_lbl("%d left" % left if left > 0 else "sold out", 15, INK_SOFT, FONT_BODY))
		var price := price_of(entry)
		var b := _button("%d" % price, GOLD if left > 0 and Inventory.coins >= price else Color("cbbba0"))
		b.custom_minimum_size = Vector2(96, 42)
		b.disabled = left <= 0
		b.pressed.connect(_buy.bind(entry))
		hb.add_child(b)
		_rows.add_child(row)

func _icon(it: Dictionary) -> Control:
	var p := String(it.get("icon", ""))
	if p != "" and ResourceLoader.exists(p):
		var tr := TextureRect.new()
		tr.texture = load(p)
		tr.custom_minimum_size = Vector2(52, 52)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return tr
	var c := Panel.new()
	c.custom_minimum_size = Vector2(52, 52)
	var sb := StyleBoxFlat.new()
	var cols := {"seed": LEAF, "resource": WOOD, "forage": PINK, "fish": Color("6fb6dc"), "ore": Color("9aa3b8")}
	sb.bg_color = cols.get(String(it.get("category", "")), GOLD)
	sb.set_corner_radius_all(14)
	c.add_theme_stylebox_override("panel", sb)
	var l := _lbl(String(it.name).substr(0, 2), 20, Color.WHITE, FONT_BOLD)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	c.add_child(l)
	return c

func _buy(entry: Dictionary) -> void:
	var bought := _bought()
	if int(bought.get(entry.id, 0)) >= int(entry.qty): return
	var price := price_of(entry)
	if not Inventory.spend(price):
		Events.toast.emit("Not enough coins for that.", "warn")
		_sfx("fail")
		return
	var left := Inventory.add(String(entry.id), 1)
	if left > 0:
		Inventory.add_coins(price)   # bag full: refund
		return
	bought[entry.id] = int(bought.get(entry.id, 0)) + 1
	_sfx("coin")
	_refresh()

func _sfx(s: String) -> void:
	var p := "res://src/gameplay/sfx.gd"
	if ResourceLoader.exists(p):
		var sx = load(p)
		if sx and sx.has_method("play"): sx.play(s)

static func _lbl(text: String, size: int, color: Color, font_path: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if ResourceLoader.exists(font_path): l.add_theme_font_override("font", load(font_path))
	return l

static func _button(text: String, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col if st == "normal" else (col.lightened(0.12) if st == "hover" else (col.darkened(0.12) if st == "pressed" else Color("d9ccb4")))
		sb.set_corner_radius_all(14)
		sb.border_width_bottom = 4
		sb.border_color = col.darkened(0.3)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_font_size_override("font_size", 20)
	if ResourceLoader.exists(FONT_BOLD): b.add_theme_font_override("font", load(FONT_BOLD))
	return b
