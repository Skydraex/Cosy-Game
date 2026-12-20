extends CanvasLayer
## Small "tackle" chip above the hotbar while a rod is in hand: rod tier, equipped bait + count,
## and the [Q] change-bait hint. Refreshes on inventory / hotbar changes.

var manager: Node
var _chip: PanelContainer
var _rod_l: Label
var _bait_l: Label
var _dot: Control
var _bait_color := Color.WHITE
var _shown := false

func _ready() -> void:
	layer = 11
	_chip = UiStyle.panel(UiStyle.hud_box(0.94, 18))
	var sb := _chip.get_theme_stylebox("panel") as StyleBoxFlat
	sb.content_margin_left = 16
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chip)
	var h := UiStyle.hbox(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	_chip.add_child(h)
	_rod_l = UiStyle.label("Rod", 17, UiStyle.INK, "bold")
	h.add_child(_rod_l)
	var sep := ColorRect.new()
	sep.color = UiStyle.CREAM_3
	sep.custom_minimum_size = Vector2(2, 22)
	h.add_child(sep)
	_dot = Control.new()
	_dot.custom_minimum_size = Vector2(18, 18)
	_dot.draw.connect(func() -> void:
		_dot.draw_circle(Vector2(9, 10), 8.0, _bait_color.darkened(0.3))
		_dot.draw_circle(Vector2(9, 9), 7.0, _bait_color)
		_dot.draw_circle(Vector2(7, 7), 2.2, Color(1, 1, 1, 0.6)))
	h.add_child(_dot)
	_bait_l = UiStyle.label("No bait", 17, UiStyle.INK, "body")
	h.add_child(_bait_l)
	h.add_child(UiStyle.key_cap("Q", 15))
	h.add_child(UiStyle.label("Bait", 15, UiStyle.INK_SOFT, "text"))
	_chip.visible = false
	Events.inventory_changed.connect(refresh)
	Events.hotbar_selected.connect(func(_i, _id): refresh())
	get_viewport().size_changed.connect(_layout)
	refresh.call_deferred()

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	_chip.reset_size()
	# UI team: share the watering-can meter's spot (centre+125, bottom-126); they're never shown together.
	_chip.position = Vector2(vs.x / 2.0 + 125.0, vs.y - 126.0 - _chip.size.y * 0.5)

func refresh() -> void:
	if manager == null: return
	var show: bool = manager.holding_rod() or manager.session != null
	if show:
		var rod: Dictionary = manager.usable_rod()
		if rod.is_empty():
			_rod_l.text = "Rod too advanced"
		else:
			_rod_l.text = "%s Rod" % FishingSpecies.RODS.get(rod.id, {}).get("name", "Worn")
			_rod_l.add_theme_color_override("font_color", FishingSpecies.RARITY_COLORS[clampi(int(rod.tier), 1, 5)].darkened(0.35))
		var b: String = manager.equipped_bait()
		if b == "":
			_bait_l.text = "No bait"
			_bait_color = UiStyle.CREAM_3
		else:
			_bait_l.text = "%s  x%d" % [ItemDB.display_name(b), Inventory.count(b)]
			_bait_color = FishingSpecies.bait(b).get("color", Color.WHITE)
		_dot.queue_redraw()
	if show != _shown:
		_shown = show
		_chip.visible = true
		var tw := create_tween()
		if show:
			_chip.modulate.a = 0.0
			tw.tween_property(_chip, "modulate:a", 1.0, 0.18)
		else:
			tw.tween_property(_chip, "modulate:a", 0.0, 0.18)
			tw.tween_callback(func() -> void: _chip.visible = _shown)
	_layout.call_deferred()
