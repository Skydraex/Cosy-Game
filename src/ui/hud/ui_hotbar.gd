class_name UiHotbar
extends VBoxContainer
## Bottom-centre hotbar: 9 slots with hotkeys, counts, selected glow and an item-name label that
## fades in whenever the selection changes. Click to select, drag to rearrange.

var _slots: Array[UiSlot] = []
var _name: Label
var _name_tw: Tween
var _last_id := "~"

func _ready() -> void:
	add_theme_constant_override("separation", UiStyle.SP_1)
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name = UiStyle.label("", UiStyle.BODY, Color("fffaf0"), "bold")
	UiStyle.outlined(_name, UiStyle.WOOD_DARK, 3)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.modulate.a = 0.0
	add_child(_name)
	var p := PanelContainer.new()
	var sb := UiStyle.hud_box(0.9, UiStyle.R_MD)
	sb.set_content_margin_all(UiStyle.SP_1 + 2)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(p)
	var h := UiStyle.hbox(UiStyle.SP_1)
	p.add_child(h)
	for i in Inventory.HOTBAR:
		var s := UiSlot.new("bag", i, UiStyle.SLOT)
		s.hotkey = str(i + 1)
		s.set_meta("tip_source", "hotbar")
		s.clicked.connect(_on_click)
		s.dropped_on.connect(_on_drop)
		s.focus_mode = Control.FOCUS_NONE
		_slots.append(s)
		h.add_child(s)
	Events.inventory_changed.connect(refresh)
	Events.hotbar_selected.connect(_on_selected)
	refresh()

func _on_drop(t: UiSlot, src: String, idx: int) -> void:
	if src == "bag": UiBag.move(idx, t.index)

func _on_click(s: UiSlot, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		UiBag.use_slot(s.index)
	else:
		Inventory.select(s.index)

func refresh() -> void:
	for s in _slots:
		var d: Dictionary = Inventory.slots[s.index]
		s.set_item(String(d.get("id", "")), int(d.get("qty", 0)))
		s.selected = s.index == Inventory.selected
	_show_name(Inventory.selected_id())

func _on_selected(index: int, id: String) -> void:
	for s in _slots: s.selected = s.index == index
	_show_name(id)

func _show_name(id: String) -> void:
	if id == _last_id: return
	_last_id = id
	_name.text = ItemDB.display_name(id) if id != "" else ""
	if _name_tw and _name_tw.is_valid(): _name_tw.kill()
	if id == "":
		_name.modulate.a = 0.0
		return
	_name_tw = create_tween()
	_name.modulate.a = 0.0
	_name.position.y += 0
	_name_tw.tween_property(_name, "modulate:a", 1.0, 0.15)
	_name_tw.tween_interval(1.8)
	_name_tw.tween_property(_name, "modulate:a", 0.0, 0.6)

func select_by_key(n: int) -> void:
	Inventory.select(n)
