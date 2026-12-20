class_name UiWaterMeter
extends PanelContainer
## Watering-can water level, shown above the hotbar while a watering can is selected.
## Reads Farm.get_water() -> {level, capacity} (or water_level()/water_capacity()); capacity < 0 = unlimited.

const FARM := "/root/Main/WorldRoot/Farm"
var _bar: ProgressBar
var _label: Label
var _accum := 0.0

func _ready() -> void:
	add_theme_stylebox_override("panel", UiStyle.hud_box(0.93, 20))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UiStyle.hbox(8)
	add_child(h)
	var drop := UiDrop.new()
	drop.custom_minimum_size = Vector2(26, 30)
	h.add_child(drop)
	_bar = UiStyle.progress(UiStyle.SKY, 14)
	_bar.max_value = 1.0
	_bar.custom_minimum_size.x = 130
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_bar)
	_label = UiStyle.label("", 17, UiStyle.SKY_DARK, "bold")
	_label.custom_minimum_size.x = 56
	h.add_child(_label)
	visible = false
	Events.hotbar_selected.connect(func(_i, _id): _update())
	Events.inventory_changed.connect(_update)

func _process(delta: float) -> void:
	_accum += delta
	if _accum > 0.2:
		_accum = 0.0
		_update()

func _update() -> void:
	var it := Inventory.selected_item()
	var is_can := String(it.get("tool", "")) == "watering_can" or String(it.get("base_tool", "")) == "watering_can"
	visible = is_can
	if not is_can: return
	var w := _water(int(it.get("tier", 1)))
	var cap := int(w.capacity)
	if cap < 0:
		_bar.value = 1.0
		_label.text = "∞" if UiStyle.font("bold").has_char("∞".unicode_at(0)) else "Full"
	else:
		_bar.value = float(w.level) / maxf(1.0, float(cap))
		_label.text = "%d/%d" % [int(w.level), cap]

func _water(tier: int) -> Dictionary:
	var f := get_node_or_null(FARM)
	if f:
		if f.has_method("get_water"):
			var d = f.get_water()
			if d is Dictionary: return {"level": int(d.get("level", 0)), "capacity": int(d.get("capacity", 10))}
		if f.has_method("water_level") and f.has_method("water_capacity"):
			return {"level": int(f.water_level()), "capacity": int(f.water_capacity())}
	var caps := {1: 10, 2: 20, 3: 40, 4: 80, 5: -1}
	var c: int = caps.get(tier, 10)
	return {"level": c, "capacity": c}
