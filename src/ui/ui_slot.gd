class_name UiSlot
extends Button
## One item slot (bag, hotbar, chest, shop, character-screen tools). Draws a crisp cream tile (4 px radius), the item icon (or fallback),
## a stack count, an optional hotkey number and selection glow. Supports drag & drop between slots.
## Owner listens to: clicked(slot, mouse_button), dropped_on(slot, from_source, from_index).

signal clicked(slot: UiSlot, button: int)
signal dropped_on(slot: UiSlot, from_source: String, from_index: int)

var source := "bag"     # "bag" | "chest" | "shop" | ...
var index := -1
var item_id := ""
var qty := 0
var hotkey := ""
var selected := false:
	set(v):
		if v == selected: return
		selected = v
		_animate_select()
		queue_redraw()
var draggable := true
var accepts_drop := true
var dim := false
var show_price := 0       # shop: price tag under the icon
var locked := false       # draws a padlock badge (level-gated)
var _icon: UiItemIcon
var _pop := 0.0

func _init(p_source: String = "bag", p_index: int = -1, p_size: float = 72.0) -> void:
	source = p_source
	index = p_index
	custom_minimum_size = Vector2(p_size, p_size)
	focus_mode = Control.FOCUS_ALL
	theme_type_variation = "SlotButton"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_mask = MOUSE_BUTTON_MASK_LEFT
	set_meta("no_juice", true)
	_icon = UiItemIcon.new()
	_icon.custom_minimum_size = Vector2.ZERO
	_icon.clip_contents = true
	add_child(_icon)
	resized.connect(_layout)
	_layout.call_deferred()
	gui_input.connect(_on_gui_input)
	mouse_entered.connect(func(): queue_redraw())
	mouse_exited.connect(func(): queue_redraw())

func _layout() -> void:
	var pad := roundf(size.x * 0.14)
	_icon.position = Vector2(pad, pad)
	_icon.size = size - Vector2(pad * 2, pad * 2)
	pivot_offset = size * 0.5

func set_item(id: String, n: int) -> void:
	var changed := id != item_id or n != qty
	var gained := id == item_id and n > qty
	item_id = id
	qty = n
	_icon.item_id = id
	_icon.dim = dim
	if id != "":
		var it := ItemDB.get_item(id)
		tooltip_text = _tooltip(it)
	else:
		tooltip_text = ""
	if changed and gained: bump()
	queue_redraw()

func _tooltip(it: Dictionary) -> String:
	# Rich tooltip is built in _make_custom_tooltip; return non-empty so it shows.
	return String(it.get("name", item_id))

func _make_custom_tooltip(_for_text: String) -> Object:
	if item_id == "": return null
	if has_meta("owned") and not bool(get_meta("owned")): return null   # character screen: tool kind not owned yet
	return UiItemTooltip.make(item_id, qty, String(get_meta("tip_source", source)))

## Gained-item feedback: a brief flash of the frame (no scaling: a slot never grows into its neighbours, P41).
var _flash := 0.0

func bump() -> void:
	_flash = 1.0
	var tw := create_tween()
	tw.tween_property(self, "_flash", 0.0, 0.35)
	tw.parallel().tween_method(func(_v): queue_redraw(), 0.0, 1.0, 0.35)

func _animate_select() -> void:
	queue_redraw()

func _on_gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			clicked.emit(self, MOUSE_BUTTON_RIGHT)
			accept_event()

func _pressed() -> void:
	clicked.emit(self, MOUSE_BUTTON_LEFT)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if selected or _flash > 0.01:
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.set_corner_radius_all(UiStyle.R_SM)
		ring.border_color = Color(UiStyle.GOLD_DARK, 1.0 if selected else _flash)
		ring.set_border_width_all(2)
		ring.anti_aliasing_size = 0.6
		draw_style_box(ring, r)
		if selected:
			draw_rect(Rect2(r.position + Vector2(3, 3), r.size - Vector2(6, 6)), Color(UiStyle.GOLD, 0.10))
	if qty > 1 or (qty == 1 and item_id != "" and int(ItemDB.get_item(item_id).get("stack", 99)) > 1 and source != "shop"):
		var f := UiStyle.font("bold")
		var fs := clampi(int(size.y * 0.22), 11, 16)
		var t := str(qty)
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := Vector2(size.x - tw - 4.0, size.y - 4.0)
		draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(UiStyle.WOOD_DARK.darkened(0.3), 0.9))
		draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("fffaf0"))
	if hotkey != "":
		var f2 := UiStyle.font("bold")
		var fs2 := clampi(int(size.y * 0.18), 10, 13)
		var p2 := Vector2(4.0, 3.0 + fs2 * 0.8)
		draw_string(f2, p2, hotkey, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(UiStyle.INK_SOFT, 0.85))
	if locked:
		var u := size.x / 64.0
		var lc := Vector2(11, size.y - 12) * Vector2(u, 1.0)
		draw_rect(Rect2(lc + Vector2(-8, -8) * u, Vector2(16, 16) * u), UiStyle.BERRY_DARK)
		draw_arc(lc + Vector2(0, -3) * u, 3.5 * u, PI, TAU, 10, Color("fffaf0"), 1.6 * u, true)
		draw_rect(Rect2(lc + Vector2(-4.5, -3) * u, Vector2(9, 7) * u), Color("fffaf0"))
	if show_price > 0:
		var f3 := UiStyle.font("bold")
		var fs3 := int(size.y * 0.2)
		var t3 := str(show_price)
		var w3 := f3.get_string_size(t3, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3).x
		var p3 := Vector2((size.x - w3) * 0.5 + 6, size.y - 6)
		draw_circle(Vector2(p3.x - 9, p3.y - fs3 * 0.35), fs3 * 0.38, UiStyle.GOLD)
		draw_string_outline(f3, p3, t3, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3, 3, Color(UiStyle.WOOD_DARK.darkened(0.3), 0.9))
		draw_string(f3, p3, t3, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3, Color("fffaf0"))

# ------------------------------------------------------------------ drag & drop
func _get_drag_data(_at: Vector2) -> Variant:
	if not draggable or item_id == "": return null
	var prev := Control.new()
	var ic := UiItemIcon.new(item_id)
	ic.size = custom_minimum_size * 0.8
	ic.position = -ic.size * 0.5
	ic.modulate = Color(1, 1, 1, 0.9)
	prev.add_child(ic)
	set_drag_preview(prev)
	return {"ui_slot": true, "source": source, "index": index, "id": item_id, "qty": qty}

func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return accepts_drop and data is Dictionary and data.get("ui_slot", false)

func _drop_data(_at: Vector2, data: Variant) -> void:
	dropped_on.emit(self, String(data.source), int(data.index))
