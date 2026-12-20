class_name WeatherBadge
extends Control
## Drop-in HUD widget for the UI team: a round weather icon (with a soft cross-fade when the weather
## changes) and a tooltip "Light rain — Tomorrow: Clear skies". Put it next to the clock:
##   var b := WeatherBadge.new(); b.custom_minimum_size = Vector2(44, 44); clock_row.add_child(b)
## It finds the Weather node itself and keeps itself up to date.

@export var show_label := false     # also draw the state name to the right of the icon
var _tex: Texture2D
var _old_tex: Texture2D
var _fade := 1.0
var _path := ""
var _weather: Node
var _bob := 0.0
var _label: Label

func _ready() -> void:
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(44, 44)
	mouse_filter = Control.MOUSE_FILTER_PASS
	if show_label:
		_label = Label.new()
		_label.position = Vector2(custom_minimum_size.x + 6, custom_minimum_size.y * 0.5 - 12)
		add_child(_label)
	_refresh()

func _find() -> Node:
	if _weather == null or not is_instance_valid(_weather):
		_weather = get_tree().get_first_node_in_group("weather")
	return _weather

func _process(delta: float) -> void:
	_bob += delta
	if _fade < 1.0:
		_fade = minf(1.0, _fade + delta * 1.5)
	_refresh()
	queue_redraw()

func _refresh() -> void:
	var w := _find()
	if w == null or not w.has_method("icon_path"):
		return
	var p: String = w.icon_path()
	if p != _path and ResourceLoader.exists(p):
		_path = p
		_old_tex = _tex
		_tex = load(p)
		_fade = 0.0 if _old_tex else 1.0
		var tip: String = w.label()
		if w.has_method("headline"):
			tip += "  ·  Tomorrow: " + w.label(w.headline(GameState.day() + 1))
		tooltip_text = tip
		if _label:
			_label.text = w.label()

func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 0.0:
		s = custom_minimum_size.x
	var r := Rect2(Vector2.ZERO, Vector2(s, s))
	# soft cream disc behind the icon
	draw_circle(r.get_center(), s * 0.5, Color(1.0, 0.97, 0.9, 0.85))
	draw_arc(r.get_center(), s * 0.5 - 1.0, 0, TAU, 40, Color(0.55, 0.42, 0.3, 0.55), 2.0, true)
	var inner := r.grow(-s * 0.1)
	inner.position.y += sin(_bob * 1.6) * s * 0.015
	if _old_tex and _fade < 1.0:
		draw_texture_rect(_old_tex, inner, false, Color(1, 1, 1, 1.0 - _fade))
	if _tex:
		draw_texture_rect(_tex, inner, false, Color(1, 1, 1, _fade))
