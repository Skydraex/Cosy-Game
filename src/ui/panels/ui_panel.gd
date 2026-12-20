class_name UiPanel
extends Control
## Base for in-game panels opened by the HUD's panel manager. Full-screen soft dim + a centred
## UiWindow. Subclasses override _build() (create widgets into `win.body`) and refresh().

signal close_requested

var panel_name := ""
var data: Dictionary = {}
var win: UiWindow
var dim_alpha := 0.32
var window_size := Vector2(900, 600)
var title := ""
var _built := false

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(UiStyle.DIM, dim_alpha)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: close_requested.emit())
	add_child(dim)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	win = UiWindow.new(title, true, window_size)
	win.close_requested.connect(func(): close_requested.emit())
	c.add_child(win)
	_build()
	_built = true
	refresh()

## Called by the HUD each time the panel is (re)opened.
func open(p_data: Dictionary) -> void:
	data = p_data
	if _built: refresh()
	if win:
		UiStyle.pop_in.call_deferred(win, 0.24, 0.94)
	_focus_first.call_deferred()

func _focus_first() -> void:
	var f: Control = UiStyle.first_focusable(win.body) if win else null
	if f: f.grab_focus()

func _build() -> void:
	pass

func refresh() -> void:
	pass

func set_title(t: String) -> void:
	title = t
	if win: win.title = t

## Helpers for subclasses
func hud() -> Node:
	var n: Node = self
	while n and not n.has_method("open_panel"):
		n = n.get_parent()
	return n

func coins_pill() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiStyle.box(Color("fff1cc"), 30, UiStyle.GOLD, 2, 0, 6))
	var h := UiStyle.hbox(6)
	var icon := UiModeIcon.new()
	icon.kind = "coin"
	icon.ring = false
	icon.custom_minimum_size = Vector2(26, 26)
	h.add_child(icon)
	var l := UiStyle.label(UiStyle.format_num(Inventory.coins), 20, UiStyle.WOOD_DARK, "bold")
	l.name = "Amount"
	h.add_child(l)
	p.add_child(h)
	var upd := func(n: int):
		if is_instance_valid(l): l.text = UiStyle.format_num(n)
	Events.coins_changed.connect(upd)
	p.tree_exiting.connect(func():
		if Events.coins_changed.is_connected(upd): Events.coins_changed.disconnect(upd))
	return p
