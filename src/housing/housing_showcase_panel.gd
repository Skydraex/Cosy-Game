class_name HousingShowcasePanel
extends UiPanel
## SPEC v24: choose which caught fish / bug species live in a showcase (HUD panel "showcase", registered by Housing).
## The person who placed it (or the plot owner) ticks species they have caught, up to the showcase's slots, then Save.
## Visitors get a read-only view of what's inside. Species you haven't caught yet show as a locked silhouette.
## data: {plot_id, uid, variant, kind: "fish"|"bug", slots, name, can_edit}

const HOUSING := "/root/Main/WorldRoot/Housing"

var _chosen: Array = []
var _grid: GridContainer
var _count: Label
var _save: Button
var _hint: Label

func _init() -> void:
	super()
	title = "Showcase"
	window_size = Vector2(980, 620)

func open(p_data: Dictionary) -> void:
	data = p_data
	var h := get_node_or_null(HOUSING)
	_chosen = h.showcase_species(int(data.get("plot_id", -1)), String(data.get("uid", ""))) if h else []
	set_title(String(data.get("name", "Showcase")))
	super(p_data)

func _build() -> void:
	var top := UiStyle.hbox(10)
	win.body.add_child(top)
	_hint = UiStyle.label("", 16, UiStyle.INK_SOFT, "text")
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_hint)
	_count = UiStyle.label("", 18, UiStyle.LEAF_DARK, "bold")
	top.add_child(_count)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, 400)
	inset.add_child(sc)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(_grid)
	var foot := UiStyle.hbox(10)
	win.body.add_child(foot)
	foot.add_child(UiStyle.expander())
	_save = UiStyle.button("Save", "PrimaryButton")
	_save.pressed.connect(_on_save)
	foot.add_child(_save)

func _all_species() -> Array:
	var out := []
	if String(data.get("kind", "fish")) == "fish":
		for id in FishingSpecies.ids(): out.append(String(id))
	else:
		for it in ItemDB.by_category("bug"): out.append(String(it.id))
	return out

func refresh() -> void:
	if _grid == null: return
	var edit := bool(data.get("can_edit", false))
	var slots := int(data.get("slots", 1))
	var kind := String(data.get("kind", "fish"))
	_count.text = "%d / %d kinds" % [_chosen.size(), slots]
	_save.visible = edit
	_hint.text = ("Tick the %s you've caught to show them here. Nothing is used up." % ("fish" if kind == "fish" else "bugs")) if edit \
		else "Have a look at what lives here."
	UiStyle.clear(_grid)
	var caught: Array = HousingManager.caught_species(kind) if edit else []
	var list: Array = _all_species() if edit else _chosen
	if list.is_empty():
		_grid.add_child(UiStyle.label("Empty for now.", 18, UiStyle.INK_SOFT, "text"))
	for id in list:
		_grid.add_child(_card(String(id), edit, id in caught or not edit, slots))

func _card(id: String, edit: bool, known: bool, slots: int) -> Control:
	var inside := id in _chosen
	var b := Button.new()
	b.theme_type_variation = "RowButton"
	b.custom_minimum_size = Vector2(168, 150)
	b.toggle_mode = edit
	b.button_pressed = inside
	b.disabled = edit and (not known or (not inside and _chosen.size() >= slots))
	var v := UiStyle.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	b.add_child(v)
	var ic := UiItemIcon.new(id)
	ic.custom_minimum_size = Vector2(72, 72)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.dim = not known
	v.add_child(ic)
	var nm := ItemDB.display_name(id) if known else "???"
	var l := UiStyle.label(nm, 16, UiStyle.INK if known else UiStyle.INK_SOFT, "head")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	if edit:
		var s := UiStyle.label("In the display" if inside else ("Catch one first" if not known else ""), 14,
			UiStyle.LEAF_DARK if inside else UiStyle.BERRY_DARK, "bold")
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(s)
		b.toggled.connect(func(on: bool):
			if on and not id in _chosen and _chosen.size() < slots: _chosen.append(id)
			elif not on: _chosen.erase(id)
			refresh())
	return b

func _on_save() -> void:
	var h := get_node_or_null(HOUSING)
	if h: h.set_showcase(int(data.get("plot_id", -1)), String(data.get("uid", "")), _chosen.duplicate())
	close_requested.emit()
