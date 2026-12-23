class_name UiCollectionPanel
extends UiPanel
const SeasonCalendar = preload("res://src/events/season_calendar.gd")   # SPEC v17 dates
## Collection Journal (key N, or Pause → Collection journal): every fish, bug, crop, forage find, gem, ore, curio
## and dish this character has discovered, with completion %, rarity stars and milestone markers.

var _cat := "fish"
var _tabs: HBoxContainer
var _grid: GridContainer
var _total_bar: ProgressBar
var _total_label: Label
var _cat_label: Label
var _miles: HBoxContainer

func _init() -> void:
	super()
	title = "Collection Journal"
	window_size = Vector2(1100, 0)

func _build() -> void:
	var top := UiStyle.hbox(12)
	win.body.add_child(top)
	_total_label = UiStyle.label("", 19, UiStyle.INK, "head")
	top.add_child(_total_label)
	_total_bar = UiStyle.progress(UiStyle.GOLD, 16)
	_total_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_total_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_total_bar.max_value = 100
	top.add_child(_total_bar)
	_miles = UiStyle.hbox(6)
	top.add_child(_miles)
	_tabs = UiStyle.hbox(6)
	win.body.add_child(_tabs)
	_cat_label = UiStyle.label("", 16, UiStyle.INK_SOFT, "text")
	win.body.add_child(_cat_label)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	win.body.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(1020, 400)
	inset.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(_grid)
	Events.item_gained.connect(func(_id: String, _n: int):
		if is_inside_tree(): refresh.call_deferred())

func refresh() -> void:
	if _grid == null: return
	var all := UiCollection.progress()
	var pct := UiCollection.percent()
	_total_label.text = "Discovered %d / %d  (%d%%)" % [all.found, all.total, pct]
	_total_bar.value = pct
	UiStyle.clear(_miles)
	for m in UiCollection.MILESTONES:
		var ml := UiStyle.label("%s %d%%" % ["★" if pct >= m else "☆", m], 15, UiStyle.GOLD_DARK if pct >= m else UiStyle.INK_SOFT, "bold")
		_miles.add_child(ml)
	UiStyle.clear(_tabs)
	var cats := []
	for c in UiCollection.CATEGORIES:
		if UiCollection.progress(c).total > 0: cats.append(c)
	if not _cat in cats and cats.size() > 0: _cat = cats[0]
	for c in cats:
		var p := UiCollection.progress(c)
		var b := UiStyle.button("%s %d/%d" % [UiStyle.CATEGORY_NAMES.get(c, String(c).capitalize()), p.found, p.total], "TabButton")
		b.toggle_mode = true
		b.button_pressed = c == _cat
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(func():
			_cat = c
			UiStyle.sfx("ui_tab")
			refresh.call_deferred())
		_tabs.add_child(b)
	UiStyle.clear(_grid)
	if cats.is_empty():
		_cat_label.text = "Nothing to collect yet."
		return
	var cp := UiCollection.progress(_cat)
	_cat_label.text = "%s: %d%% complete. Things you haven't found yet show as ???." % [UiStyle.CATEGORY_NAMES.get(_cat, _cat.capitalize()), UiCollection.percent(_cat)] if cp.total > 0 else ""
	var d := UiCollection.data()
	for it in UiCollection.items_in(_cat):
		_grid.add_child(_card(it, d.get(String(it.id), {})))

func _card(it: Dictionary, e: Dictionary) -> Control:
	var have := not e.is_empty()
	var card := UiStyle.card(8)
	card.custom_minimum_size = Vector2(245, 0)
	var h := UiStyle.hbox(10)
	card.add_child(h)
	var ic := UiItemIcon.new(String(it.id))
	ic.custom_minimum_size = Vector2(52, 52)
	ic.show_bundle_badge = have
	if not have: ic.modulate = Color(0.25, 0.2, 0.15, 0.55)
	h.add_child(ic)
	var v := UiStyle.vbox(0)
	h.add_child(v)
	var nm := UiStyle.label(String(it.get("name", it.id)) if have else "???", 17, UiStyle.INK if have else UiStyle.INK_SOFT, "bold")
	nm.clip_text = true
	nm.custom_minimum_size.x = 165
	v.add_child(nm)
	var n := UiCollection.stars(it)
	v.add_child(UiStyle.label("★".repeat(n) + "☆".repeat(5 - n), 14, UiStyle.GOLD_DARK if have else Color(UiStyle.INK_SOFT, 0.6), "bold"))
	if have:
		var first_on := SeasonCalendar.date_label(float(e.get("at", 0)))      # SPEC v17: a real date, or nothing
		v.add_child(UiStyle.label("Found %s%s" % [UiStyle.format_num(int(e.get("n", 0))), ("  •  first on %s" % first_on) if first_on != "" else ""], 13, UiStyle.INK_SOFT, "text"))
	return card
