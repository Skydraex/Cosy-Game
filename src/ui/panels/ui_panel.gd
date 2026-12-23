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
	_shown_rev = _rev
	_shown_data = data.hash()
	_shown_ms = Time.get_ticks_msec()

## Called by the HUD each time the panel is (re)opened.
## P72 (Performance): reopening used to rebuild the whole panel every time (build ~215 ms, collection ~200 ms, crafting ~120 ms
## on the studio box). Now it refreshes only when something it could show has changed since it was last drawn: different open
## data, a game event (bag, coins, XP, level, new day, plot, build mode, any toast), or a minute has passed.
## A subclass that needs a refresh on every open sets `refresh_every_open = true`.
var refresh_every_open := false
var _shown_rev := -1
var _shown_data := 0
var _shown_ms := -1000000
static var _rev := 0
static var _ev_hooked := false
static var _rev_sink: RefCounted = null
const _STALE_MS := 60000
const _BUMP_SIGNALS := ["inventory_changed", "coins_changed", "item_gained", "xp_gained", "level_up", "new_day",
	"plot_claimed", "build_mode_changed", "world_ready", "local_player_spawned", "toast", "player_spawned", "player_despawned"]

static func mark_all_dirty() -> void:
	_rev += 1

func _hook_events() -> void:
	if _ev_hooked: return
	var ev := get_tree().root.get_node_or_null("Events") if is_inside_tree() else null
	if ev == null: return
	_ev_hooked = true
	_rev_sink = _Bump.new()                 # kept: a signal does not hold its target alive
	var bump: RefCounted = _rev_sink
	for sig in ev.get_signal_list():
		var nm := String(sig.name)
		if nm in _BUMP_SIGNALS:
			var n := (sig.args as Array).size()
			if n <= 3: ev.connect(nm, Callable(bump, "b%d" % n))

## Signal sink for _hook_events: one method per argument count (Events signals carry 0-3 arguments).
class _Bump extends RefCounted:
	func b0() -> void: UiPanel._rev += 1
	func b1(_a) -> void: UiPanel._rev += 1
	func b2(_a, _b) -> void: UiPanel._rev += 1
	func b3(_a, _b, _c) -> void: UiPanel._rev += 1

func open(p_data: Dictionary) -> void:
	data = p_data
	_hook_events()
	var dh := p_data.hash()
	var now := Time.get_ticks_msec()
	if _built and (refresh_every_open or _shown_rev != _rev or dh != _shown_data or now - _shown_ms > _STALE_MS):
		refresh()
		_shown_rev = _rev
		_shown_data = dh
		_shown_ms = now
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
