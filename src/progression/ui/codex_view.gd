class_name CodexView
extends VBoxContainer
## SPEC v24 Unlock Codex section (embeddable: the character hub adds it as a section; ProgressionPanel hosts it
## until then). Category chips + search on top, a grid of CodexCells, a one-line summary and a details strip.
## Locked cells show a padlock and their how-to-unlock in the tooltip; clicking an unlocked one equips or uses it.

signal action_done(id: String, kind: String)

var category := "all"
var _chips: HBoxContainer
var _search: LineEdit
var _grid: GridContainer
var _scroll: ScrollContainer
var _summary: Label
var _detail: Label
var _cells: Array = []
var _dirty := true

func _init() -> void:
	add_theme_constant_override("separation", UiStyle.SP_3)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(760, 480)

func _ready() -> void:
	var top := UiStyle.hbox(UiStyle.SP_3)
	add_child(top)
	_summary = UiStyle.label("", UiStyle.BODY, UiStyle.INK, "bold")
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_summary)
	top.add_child(UiStyle.expander())
	_search = LineEdit.new()
	_search.placeholder_text = "Search the codex"
	_search.custom_minimum_size = Vector2(260, 0)
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(_t: String): _rebuild())
	top.add_child(_search)
	_chips = UiStyle.hbox(UiStyle.SP_1)
	add_child(_chips)
	var inset := UiStyle.inset()
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(inset)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", UiStyle.SP_2)
	_grid.add_theme_constant_override("v_separation", UiStyle.SP_2)
	_scroll.add_child(_grid)
	_detail = UiStyle.label("Hover an entry to see how to unlock it. Click an unlocked one to equip or use it.", UiStyle.SMALL, UiStyle.INK_SOFT, "text")
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size.y = 40
	add_child(_detail)
	_scroll.resized.connect(_fit_columns)
	Codex.bus().changed.connect(_on_codex_changed)
	refresh()

func _exit_tree() -> void:
	if Codex.bus().changed.is_connected(_on_codex_changed): Codex.bus().changed.disconnect(_on_codex_changed)

func _on_codex_changed() -> void:
	if is_visible_in_tree(): _refresh_states()
	else: _dirty = true

func set_category(c: String) -> void:
	category = c if c != "" else "all"
	refresh()

## Rebuild chips and grid (call when the section is shown).
func refresh() -> void:
	if _chips == null: return
	UiStyle.clear(_chips)
	var cats := ["all"] + Codex.CATEGORIES
	for c in cats:
		var n := Codex.count("" if c == "all" else c)
		if c != "all" and n.y == 0 and c != "mount": continue
		var label := "All" if c == "all" else String(Codex.CATEGORY_NAMES.get(c, c))
		var b := UiStyle.button("%s %d/%d" % [label, n.x, n.y] if c != "mount" else label, "TabButton")
		b.toggle_mode = true
		b.button_pressed = c == category
		b.add_theme_font_size_override("font_size", UiStyle.type_size(UiStyle.SMALL))   # AD r77: tabs on the type scale, not caption
		b.pressed.connect(func():
			category = c
			UiStyle.sfx("ui_tab")
			refresh.call_deferred())
		_chips.add_child(b)
	_rebuild()

func _rebuild() -> void:
	_dirty = false
	UiStyle.clear(_grid)
	_cells.clear()
	var list := Codex.entries(category, _search.text if _search else "")
	# unlocked first inside each category keeps the grid feeling rewarding; stable otherwise
	var unl: Array = []
	var lck: Array = []
	for e in list:
		(unl if Codex.is_unlocked(String(e.id)) else lck).append(e)
	for e in unl + lck:
		var cell := CodexCell.new()
		cell.setup(e)
		cell.activated.connect(_activate)
		cell.hovered.connect(_show_detail)
		_grid.add_child(cell)
		_cells.append(cell)
	var n := Codex.count("" if category == "all" else category)
	_summary.text = "%s  ·  %d of %d unlocked" % ["Everything" if category == "all" else String(Codex.CATEGORY_NAMES.get(category, category)), n.x, n.y]
	if list.is_empty():
		var l := UiStyle.label("Nothing matches \u201c%s\u201d." % _search.text, UiStyle.BODY, UiStyle.INK_SOFT, "text")
		_grid.add_child(l)
	_fit_columns()

func _refresh_states() -> void:
	for c in _cells:
		if is_instance_valid(c): c.refresh_state()
	var n := Codex.count("" if category == "all" else category)
	_summary.text = "%s  ·  %d of %d unlocked" % ["Everything" if category == "all" else String(Codex.CATEGORY_NAMES.get(category, category)), n.x, n.y]

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree() and _dirty and _grid != null:
		refresh()

func _fit_columns() -> void:
	if _grid == null or _scroll == null: return
	var w := _scroll.size.x - 12.0
	if w <= 0: return
	_grid.columns = maxi(1, int((w + UiStyle.SP_2) / (CodexCell.SIZE.x + UiStyle.SP_2)))

func _show_detail(id: String) -> void:
	var e := Codex.get_entry(id)
	var u := Codex.is_unlocked(id)
	var act := Codex.action_for(id)
	var tail := ("  Click: %s." % act.label) if u and String(act.get("label", "")) != "" else ""
	_detail.text = "%s  ·  %s  %s%s" % [String(e.get("name", "")), "Unlocked." if u else "Locked.", String(e.get("how", "")), tail]

# ------------------------------------------------------------------ actions
func _activate(id: String) -> void:
	var act := Codex.action_for(id)
	var e := Codex.get_entry(id)
	var kind := String(act.get("kind", "none"))
	match kind:
		"equip":
			var cat := String(e.category)
			if Codex.equipped(cat) == id and String(e.source) != "default":
				Codex.unequip(cat)
				Events.toast.emit("%s removed." % ("Title" if cat == "title" else "Flair"), "info")
			elif Codex.equip(id):
				Events.toast.emit("%s equipped: %s" % ["Title" if cat == "title" else "Flair", String(e.name)], "good")
			UiStyle.sfx("ui_click")
		"recipe":
			var d: Dictionary = e.get("data", {})
			_open_panel("crafting", {"station": String(d.get("station", "workbench")), "select": String(e.get("recipe", ""))})
		"place" when String(e.category) in ["wallpaper", "floor"]:
			_open_panel("decor", {"select": String(e.get("item", id))})   # Housing: "Apply here" paints the room you stand in
		"place":
			var item := String(e.get("item", e.get("data", {}).get("buildable", id)))
			if item == "": item = String(e.get("data", {}).get("buildable", id))
			var d2: Dictionary = e.get("data", {})
			_open_panel("build", {"tab": String(d2.get("build_category", String(e.category))), "select": item})
		"emote":
			var em_id := String(e.get("data", {}).get("emote", "wave"))
			var em := get_tree().root.get_node_or_null("Main/WorldRoot/Emotes")    # SPEC v30 emote manager
			_close_panel()
			if em and em.has_method("play"):
				var why := String(em.play(em_id))
				if why != "": Events.toast.emit(why, "info")
			else:
				var me := Net.local_player()
				if me and me.has_method("emote"): me.emote(em_id)
		"wardrobe":
			Events.toast.emit("Build outfits with %s at a wardrobe or the tailor." % String(e.name), "info")
	action_done.emit(id, kind)

func _hud() -> Node:
	var n: Node = self
	while n and not n.has_method("open_panel"):
		n = n.get_parent()
	return n

func _open_panel(p: String, data: Dictionary) -> void:
	var h := _hud()
	if h: h.open_panel(p, data)
	else: Events.open_panel.emit(p, data)

func _close_panel() -> void:
	var h := _hud()
	if h and h.has_method("close_panel"): h.close_panel()
