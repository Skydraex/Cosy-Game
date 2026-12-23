class_name UiBuildReticle
extends CanvasLayer
## Build mode aim reticle (owner P57): CTRL shows a small reticle where you are pointing (screen centre while the
## camera has the mouse, the mouse position otherwise) and a name card under it for the object it is on.
## Driven by BuildMode: set_active(on), set_target(name, hint, can_act), set_screen_point(p). Layer 9: under the HUD (10).

var active := false
var _dot: Control
var _card: PanelContainer
var _name: Label
var _hint: Label
var _point := Vector2.ZERO
var _has_target := false

func _ready() -> void:
	layer = 9
	name = "BuildReticle"
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_dot = Reticle.new()
	_dot.name = "Reticle"
	_dot.custom_minimum_size = Vector2(28, 28)
	_dot.size = Vector2(28, 28)
	root.add_child(_dot)
	_card = PanelContainer.new()
	_card.name = "TargetCard"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", UiStyle.hud_card())
	root.add_child(_card)
	var v := UiStyle.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(v)
	_name = UiStyle.label("", UiStyle.BODY, UiStyle.INK, "head")
	_name.name = "TargetName"
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_name)
	_hint = UiStyle.label("", UiStyle.CAPTION, UiStyle.INK_SOFT, "bold")
	_hint.name = "TargetHint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_hint)
	set_active(false)

func set_active(on: bool) -> void:
	active = on
	visible = on
	if not on: set_target("", "", false)

func set_screen_point(p: Vector2) -> void:
	_point = p
	if _dot == null: return
	_dot.position = p - _dot.size * 0.5
	_card.reset_size()
	_card.position = Vector2(p.x - _card.size.x * 0.5, p.y + 24.0)

func set_target(n: String, hint: String, can_act: bool) -> void:
	_has_target = n != ""
	if _name == null: return
	_name.text = n
	_hint.text = hint
	_card.visible = _has_target
	(_dot as Reticle).on_target = _has_target
	(_dot as Reticle).blocked = _has_target and not can_act
	_dot.queue_redraw()
	set_screen_point(_point)

func target_name() -> String:
	return _name.text if _has_target and _name else ""

class Reticle extends Control:
	var on_target := false
	var blocked := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		var col := UiStyle.BERRY if blocked else (UiStyle.GOLD if on_target else Color("fffaf0"))
		var r := 9.0 if on_target else 7.0
		draw_arc(c, r + 1.0, 0, TAU, 32, Color(0.1, 0.06, 0.03, 0.55), 3.0, true)
		draw_arc(c, r, 0, TAU, 32, col, 1.6, true)
		draw_circle(c, 1.8, col)
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * (r + 3.0), c + d * (r + 7.0), col, 1.6, true)
