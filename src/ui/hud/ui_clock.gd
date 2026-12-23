class_name UiClock
extends PanelContainer
## Top-right clock: sun/moon dial showing the time of day, the part of the day (Morning/Afternoon/...) and the time (SPEC v17: no day counter), plus a coin pill.

var _dial: UiDial
var _day: Label
var _time: Label
var _coins: Label
var _shown_coins := 0.0
var _coin_tw: Tween

func _ready() -> void:
	add_theme_stylebox_override("panel", UiStyle.hud_box(0.93, 22))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UiStyle.hbox(12)
	add_child(h)
	_dial = UiDial.new()
	_dial.custom_minimum_size = Vector2(72, 72)
	h.add_child(_dial)
	_weather_holder = h
	var v := UiStyle.vbox(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	_day = UiStyle.label("Morning", 17, UiStyle.INK_SOFT, "bold")
	v.add_child(_day)
	_time = UiStyle.label("6:30 am", 28, UiStyle.INK, "head")
	_time.custom_minimum_size.x = 118
	v.add_child(_time)
	var coin_row := UiStyle.hbox(4)
	var ci := UiModeIcon.new()
	ci.kind = "coin"
	ci.ring = false
	ci.custom_minimum_size = Vector2(22, 22)
	ci.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin_row.add_child(ci)
	_coins = UiStyle.label("0", 19, UiStyle.WOOD_DARK, "bold")
	coin_row.add_child(_coins)
	v.add_child(coin_row)
	Events.time_changed.connect(func(_d, _m): _update_time())
	Events.coins_changed.connect(_on_coins)
	_shown_coins = Inventory.coins
	_coins.text = UiStyle.format_num(Inventory.coins)
	_update_time()
	_add_weather_badge.call_deferred()

var _weather_holder: HBoxContainer

## Weather team's WeatherBadge (icon + forecast tooltip) at the end of the clock row, if present.
func _add_weather_badge() -> void:
	var p := "res://src/weather/weather_badge.gd"
	if not ResourceLoader.exists(p): return
	var s = load(p)
	if s == null or not s.can_instantiate(): return
	var b: Control = s.new()
	b.custom_minimum_size = Vector2(40, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_weather_holder.add_child(b)
	_wbadge = b
	_wbadge.visible = _badge_has_icon()

var _wbadge: Control
var _wcheck := 0.0

func _update_time() -> void:
	_day.text = GameState.part_of_day()
	_time.text = GameState.clock_text()
	_dial.hour = GameState.hour_float()

func _process(d: float) -> void:
	_dial.hour = GameState.hour_float()
	# AD r76: no empty circle when there is no weather system to show (the badge appears once Weather exists)
	_wcheck -= d
	if _wbadge and _wcheck <= 0.0:
		_wcheck = 1.0
		_wbadge.visible = _badge_has_icon()

## AD r78: the badge shows only when it really has a weather icon to draw (never an empty circle).
func _badge_has_icon() -> bool:
	if _wbadge == null or get_tree().get_first_node_in_group("weather") == null: return false
	var t = _wbadge.get("_tex")
	return t is Texture2D

func _on_coins(n: int) -> void:
	if _coin_tw and _coin_tw.is_valid(): _coin_tw.kill()
	_coin_tw = create_tween()
	_coin_tw.tween_method(_set_shown, _shown_coins, float(n), 0.5)
	_coins.pivot_offset = _coins.size * 0.5
	var t2 := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_coins.scale = Vector2(1.25, 1.25)
	t2.tween_property(_coins, "scale", Vector2.ONE, 0.35)

func _set_shown(v: float) -> void:
	_shown_coins = v
	_coins.text = UiStyle.format_num(roundi(v))
