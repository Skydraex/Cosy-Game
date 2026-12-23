class_name UiInventoryPanel
extends UiPanel
## CHARACTER SCREEN (Tab; SPEC v18, owner P42). Everything about you in one place, built around a live preview:
##   left    Tools (one slot per tool kind: best owned tier, condition bar, tier tag) and Skills (all 8: level + progress)
##   centre  live character preview (renders only while the screen is open), name, total level, Well-Fed meter,
##           accessories, current outfit + saved outfits (one click to wear; pieces are edited only at a wardrobe)
##   right   currencies, the backpack (hotbar row + bag rows + locked pack-upgrade rows), discard bin, sort
## Backpack: drag & drop (merge / swap), right-click menu (use / to hotbar / split / discard), rich tooltips.
## K opens the same screen with the Skills section highlighted (ui_skills_panel.gd extends this class).

const TOOL_KINDS := [["axe", "Axe"], ["pickaxe", "Pickaxe"], ["hoe", "Hoe"], ["watering_can", "Watering Can"],
	["rod", "Fishing Rod"], ["net", "Bug Net"], ["hammer", "Hammer"]]
const TOOL_BASE_ICON := {"axe": "axe", "pickaxe": "pickaxe", "hoe": "hoe", "watering_can": "watering_can",
	"rod": "fishing_rod", "net": "bug_net", "hammer": "hammer"}
const LOCKED_ROWS := 2
const UPGRADE_HINT := "Pack upgrades at Pennywhistle Provisions"
const ACCESSORY_SLOTS := 4
## Extra hub pages delivered by other teams as embeddable views (SPEC v24, Progression): [key, tab label, script].
## A page only appears when its script exists and compiles; it is built the first time its tab is opened.
const HUB_PAGES := [["profile", "Profile", "res://src/social/profile/ui/ui_profile_view.gd"],
	["emotes", "Emotes", "res://src/emotes/ui/emote_editor_view.gd"],
	["codex", "Codex", "res://src/progression/ui/codex_view.gd"],
	["accomplishments", "Accomplishments", "res://src/progression/ui/accomplishments_view.gd"]]

var section := "backpack"          # "skills" highlights the skills block (K)
var _slots: Array[UiSlot] = []
var _tool_slots := {}               # kind -> UiSlot
var _skill_rows := {}               # skill -> {lvl, bar, row}
var _skills_card: PanelContainer
var _total_label: Label
var _preview: UiCharacterPreview
var _name_label: Label
var _sub_label: Label
var _fed_bar: ProgressBar
var _fed_label: Label
var _outfit_label: Label
var _outfit_btns: Array[Button] = []
var _coins_label: Label
var _tokens_label: Label
var _menu: PopupMenu
var _menu_index := -1
var _slot_px := 56
var _compact := false
var _accum := 0.0
var _pages := {}                    # key -> Control (the "overview" page is the three columns)
var _page_paths := {}               # key -> script path (not built yet)
var _tabs := {}                     # key -> Button
var _page := "overview"

func _init() -> void:
	super()
	title = "Character"
	add_to_group("ui_outfits_listeners")

func _ready() -> void:
	var view := get_viewport_rect().size
	_compact = view.x < 1500.0 or view.y < 840.0
	_slot_px = 50 if _compact else 58
	window_size = Vector2(minf(view.x - 48.0, 1440.0), 0)
	super._ready()

# ------------------------------------------------------------------ build
func _build() -> void:
	var cols := UiStyle.hbox(UiStyle.SP_4)
	cols.name = "Columns"
	win.body.add_child(cols)
	cols.add_child(_left_column())
	cols.add_child(_centre_column())
	cols.add_child(_right_column())
	_pages["overview"] = cols
	_build_tabs()
	_menu = PopupMenu.new()
	_menu.name = "SlotMenu"
	_menu.id_pressed.connect(_on_menu)
	add_child(_menu)
	Events.inventory_changed.connect(refresh)
	Events.hotbar_selected.connect(func(_i, _id): refresh())
	Events.xp_gained.connect(func(_s, _a, _t): _refresh_skills())
	Events.coins_changed.connect(func(_n): _refresh_currencies())

# ---- hub tabs (Character / Codex / Accomplishments) in the window header
func _build_tabs() -> void:
	var avail := [["overview", "Character", ""], ["skills", "Skills", ""]]
	for pg in HUB_PAGES:
		if ResourceLoader.exists(pg[2]):
			var sc = load(pg[2])
			if sc is GDScript and (sc as GDScript).can_instantiate():
				avail.append(pg)
				_page_paths[pg[0]] = pg[2]
	var group := ButtonGroup.new()
	var row := UiStyle.hbox(UiStyle.SP_1)
	row.name = "HubTabs"
	win.header_right.add_child(row)
	for pg in avail:
		var b := UiStyle.button(String(pg[1]), "TabButton")
		b.name = "Tab_" + String(pg[0])
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(show_page.bind(String(pg[0])))
		_tabs[pg[0]] = b
		row.add_child(b)
	(_tabs["overview"] as Button).set_pressed_no_signal(true)

## Shows one hub page ("overview", "codex", "accomplishments"); other teams' views are built on first use.
func show_page(key: String) -> void:
	if key == "skills" and not _pages.has("skills"):
		var sp := _skills_page()
		win.body.add_child(sp)
		_pages["skills"] = sp
	if not _pages.has(key):
		if not _page_paths.has(key): key = "overview"
		else:
			var v: Control = load(_page_paths[key]).new()
			v.name = "Page_" + key
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.size_flags_vertical = Control.SIZE_EXPAND_FILL
			win.body.add_child(v)
			if v.has_method("setup"): v.setup({"mode": "self", "preview": false})   # Social's profile view (SPEC v22)
			if v.has_signal("gallery_requested"):
				v.gallery_requested.connect(func(o): Events.open_panel.emit("gallery", {"owner": o}))
			_pages[key] = v
	_page = key
	for k in _pages: (_pages[k] as Control).visible = k == key
	if _tabs.has(key): (_tabs[key] as Button).set_pressed_no_signal(true)
	if key != "overview":
		var pg: Object = _pages[key]
		if pg.has_method("refresh"): pg.refresh()
		elif pg.has_method("rebuild"): pg.rebuild()

func _section_head(text: String, sub: String = "") -> HBoxContainer:
	var h := UiStyle.hbox(UiStyle.SP_2)
	var l := UiStyle.label(text, UiStyle.HEADER, UiStyle.INK, "head")
	h.add_child(l)
	if sub != "":
		var s := UiStyle.label(sub, UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
		s.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(s)
	return h

func _card() -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "CardPanel"
	return p

# ---- left: tools + skills
func _left_column() -> Control:
	var v := UiStyle.vbox(UiStyle.SP_3)
	v.name = "Left"
	v.custom_minimum_size.x = 300 if _compact else 340
	v.add_child(_section_head("Tools", "best of each kind"))
	var rack := GridContainer.new()
	rack.name = "ToolRack"
	rack.columns = 4 if _compact else 5
	rack.add_theme_constant_override("h_separation", UiStyle.SP_2)
	rack.add_theme_constant_override("v_separation", UiStyle.SP_2)
	v.add_child(rack)
	for k in TOOL_KINDS:
		var s := UiSlot.new("tool", -1, _slot_px)
		s.name = "Tool_" + String(k[0])
		s.draggable = false
		s.accepts_drop = false
		s.set_meta("kind", k[0])
		s.set_meta("kind_name", k[1])
		s.clicked.connect(_on_tool_click)
		_tool_slots[k[0]] = s
		rack.add_child(s)
	_skills_card = _card()
	_skills_card.name = "Skills"
	_skills_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_skills_card)
	var sv := UiStyle.vbox(UiStyle.SP_1)
	_skills_card.add_child(sv)
	var head := _section_head("Skills")
	head.add_child(UiStyle.expander())
	_total_label = UiStyle.label("", UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
	_total_label.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(_total_label)
	sv.add_child(head)
	for k in Skills.SKILLS:
		sv.add_child(_skill_row(k))
	return v

func _skill_row(k: String) -> Control:
	var col := UiStyle.skill_color(k)
	var row := VBoxContainer.new()
	row.name = "Skill_" + k
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var top := UiStyle.hbox(UiStyle.SP_2)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(top)
	var badge := UiSkillBadge.new()
	badge.skill = k
	badge.custom_minimum_size = Vector2(UiStyle.ICON_MD, UiStyle.ICON_MD) if not _compact else Vector2(24, 24)
	top.add_child(badge)
	var nm := UiStyle.label(Skills.SKILLS[k].name, UiStyle.SMALL, UiStyle.INK, "body")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(nm)
	var lvl := UiStyle.label("", UiStyle.SMALL, col.darkened(0.35), "bold")
	lvl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lvl.custom_minimum_size.x = 48
	lvl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(lvl)
	var bar := UiStyle.progress(col, 4)
	bar.max_value = 1.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", int(badge.custom_minimum_size.x) + UiStyle.SP_2)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(bar)
	row.add_child(m)
	_skill_rows[k] = {"lvl": lvl, "bar": bar, "row": row}
	return row

# ---- centre: preview + name + outfits
func _centre_column() -> Control:
	var v := UiStyle.vbox(UiStyle.SP_2)
	v.name = "Centre"
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.custom_minimum_size.x = 250 if _compact else 300
	var plate := UiStyle.vbox(0)
	plate.name = "NamePlate"
	v.add_child(plate)
	_name_label = UiStyle.label("", UiStyle.HEADER, UiStyle.INK, "head")
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(_name_label)
	_sub_label = UiStyle.label("", UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(_sub_label)
	_preview = UiCharacterPreview.new()
	_preview.name = "Preview"
	_preview.show_pedestal = true
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.custom_minimum_size = Vector2(240, 250 if _compact else 330)
	v.add_child(_preview)
	# Well-Fed meter (Hearthvale has no energy bar: food grants Well-Fed instead)
	var fed := UiStyle.hbox(UiStyle.SP_2)
	fed.name = "WellFed"
	v.add_child(fed)
	_fed_label = UiStyle.label("", UiStyle.CAPTION, UiStyle.INK_SOFT, "bold")
	_fed_label.custom_minimum_size.x = 112
	fed.add_child(_fed_label)
	_fed_bar = UiStyle.progress(UiStyle.GOLD, 6)
	_fed_bar.max_value = 1.0
	_fed_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fed_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fed.add_child(_fed_bar)
	# accessories
	var acc := UiStyle.hbox(UiStyle.SP_2)
	acc.name = "Accessories"
	v.add_child(acc)
	var al := UiStyle.label("Accessories", UiStyle.CAPTION, UiStyle.INK_SOFT, "bold")
	al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	al.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	acc.add_child(al)
	for i in ACCESSORY_SLOTS:
		var s := UiSlot.new("accessory", i, 36)
		s.name = "Accessory_%d" % i
		s.draggable = false
		s.accepts_drop = false
		s.focus_mode = Control.FOCUS_NONE
		s.tooltip_text = "Accessory slot (empty)"
		acc.add_child(s)
	# outfits
	var oc := _card()
	oc.name = "Outfits"
	v.add_child(oc)
	var ov := UiStyle.vbox(UiStyle.SP_2)
	oc.add_child(ov)
	var oh := UiStyle.hbox(UiStyle.SP_2)
	ov.add_child(oh)
	var ol := UiStyle.label("Outfit", UiStyle.BODY, UiStyle.INK, "head")
	oh.add_child(ol)
	_outfit_label = UiStyle.label("", UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
	_outfit_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outfit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_outfit_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_outfit_label.clip_text = true
	_outfit_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	oh.add_child(_outfit_label)
	var og := GridContainer.new()
	og.name = "SavedOutfits"
	og.columns = 3
	og.add_theme_constant_override("h_separation", UiStyle.SP_1)
	og.add_theme_constant_override("v_separation", UiStyle.SP_1)
	ov.add_child(og)
	for i in UiOutfits.MAX:
		var b := UiStyle.button("", "RowButton")
		b.name = "Outfit_%d" % i
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 30)
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_font_size_override("font_size", UiStyle.CAPTION)
		b.add_theme_stylebox_override("normal", _outfit_style(false))
		b.add_theme_stylebox_override("hover", _outfit_style(false, true))
		b.add_theme_stylebox_override("pressed", _outfit_style(true))
		b.add_theme_stylebox_override("hover_pressed", _outfit_style(true))
		b.add_theme_stylebox_override("disabled", _outfit_style(false))
		b.pressed.connect(_on_outfit.bind(i))
		_outfit_btns.append(b)
		og.add_child(b)
	return v

func _outfit_style(on: bool, hover := false) -> StyleBoxFlat:
	var s := UiStyle.box(Color("fbefd2") if on else (Color("fdf6e8") if hover else Color("f8eedb")), UiStyle.R_SM,
		UiStyle.GOLD_DARK if on else (UiStyle.WOOD_LIGHT if hover else UiStyle.LINE), 2 if on else 1, 0, 4)
	s.content_margin_left = UiStyle.SP_2
	s.content_margin_right = UiStyle.SP_2
	return s

# ---- right: currencies + backpack
func _right_column() -> Control:
	var v := UiStyle.vbox(UiStyle.SP_2)
	v.name = "Right"
	var head := _section_head("Backpack")
	head.add_child(UiStyle.expander())
	head.add_child(_currency("coin", UiStyle.GOLD, "Coins"))
	head.add_child(_currency("token", UiStyle.PLUM, "Hearth Tokens (earned by helping neighbours)"))
	v.add_child(head)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	v.add_child(inset)
	var gv := UiStyle.vbox(UiStyle.SP_1)
	inset.add_child(gv)
	# hotbar row, set apart from the bag rows
	var hot := GridContainer.new()
	hot.name = "HotbarRow"
	hot.columns = Inventory.HOTBAR
	hot.add_theme_constant_override("h_separation", UiStyle.SP_1)
	gv.add_child(hot)
	for i in Inventory.HOTBAR:
		hot.add_child(_make_slot(i, str(i + 1)))
	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", UiStyle.SP_1)
	gv.add_child(sep)
	var grid := GridContainer.new()
	grid.name = "BagGrid"
	grid.columns = Inventory.HOTBAR
	grid.add_theme_constant_override("h_separation", UiStyle.SP_1)
	grid.add_theme_constant_override("v_separation", UiStyle.SP_1)
	gv.add_child(grid)
	for i in range(Inventory.HOTBAR, Inventory.SIZE):
		grid.add_child(_make_slot(i, ""))
	gv.add_child(_locked_block())
	var foot := UiStyle.hbox(UiStyle.SP_2)
	foot.name = "Footer"
	v.add_child(foot)
	var hint := UiStyle.label("Drag to move  ·  Right-click for options", UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.clip_text = true
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot.add_child(hint)
	var bin := DiscardBin.new()
	bin.name = "DiscardBin"
	bin.custom_minimum_size = Vector2(36, 36)
	bin.tooltip_text = "Discard: drop an item here"
	bin.dropped.connect(_ask_discard)
	foot.add_child(bin)
	var sort := UiStyle.button("Sort", "WoodButton")
	sort.name = "Sort"
	sort.tooltip_text = "Sort the bag rows (the hotbar stays as it is)"
	sort.pressed.connect(func(): UiBag.sort())
	foot.add_child(sort)
	return v

func _currency(kind: String, col: Color, tip: String) -> Control:
	var h := UiStyle.hbox(UiStyle.SP_1)
	h.tooltip_text = tip
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	var ic := CurrencyIcon.new()
	ic.color = col
	ic.custom_minimum_size = Vector2(UiStyle.ICON_SM, UiStyle.ICON_SM)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var l := UiStyle.label("0", UiStyle.BODY, UiStyle.WOOD_DARK, "bold")
	l.name = "Amount"
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	if kind == "coin": _coins_label = l
	else: _tokens_label = l
	return h

## AD r76: ONE locked block for all not-yet-bought bag rows (the hint is said once).
func _locked_block() -> Control:
	var p := PanelContainer.new()
	p.name = "LockedRows"
	p.set_meta("rows", LOCKED_ROWS)
	var sb := UiStyle.box(Color(UiStyle.CREAM_3, 0.35), UiStyle.R_SM, Color(UiStyle.LINE, 0.9), 1, 0, 0)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(0, _slot_px * LOCKED_ROWS + UiStyle.SP_1 * (LOCKED_ROWS - 1))
	p.tooltip_text = "%d locked backpack rows (%d slots). %s." % [LOCKED_ROWS, LOCKED_ROWS * Inventory.HOTBAR, UPGRADE_HINT]
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var h := UiStyle.hbox(UiStyle.SP_2)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var lock := LockIcon.new()
	lock.custom_minimum_size = Vector2(16, 18)
	lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(lock)
	var l := UiStyle.label("%d more rows  ·  %s" % [LOCKED_ROWS, UPGRADE_HINT], UiStyle.SMALL, UiStyle.INK_SOFT, "body")
	l.name = "Hint"
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	return p

func _make_slot(i: int, key: String) -> UiSlot:
	var s := UiSlot.new("bag", i, _slot_px)
	s.name = "Slot_%d" % i
	s.hotkey = key
	s.clicked.connect(_on_click)
	s.dropped_on.connect(_on_drop)
	_slots.append(s)
	return s

# ------------------------------------------------------------------ open / refresh
func open(p_data: Dictionary) -> void:
	super.open(p_data)
	section = String(p_data.get("section", "backpack"))
	if _preview: _preview.set_appearance(UiOutfits.current_appearance())
	show_page(section if section in ["skills", "profile", "emotes", "codex", "accomplishments"] else "overview")
	if _page == "emotes" and p_data.has("wheel") and (_pages["emotes"] as Object).has_method("select_wheel"):
		_pages["emotes"].select_wheel(int(p_data.wheel))
	if _page == "skills": _select_skill(_detail_skill)

func _flash_skills() -> void:
	if _skills_card == null: return
	var hl := UiStyle.box(Color("fffaf0"), UiStyle.R_MD, UiStyle.GOLD_DARK, 2, 0, 12)
	_skills_card.add_theme_stylebox_override("panel", hl)
	var tw := _skills_card.create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(func():
		if is_instance_valid(_skills_card): _skills_card.remove_theme_stylebox_override("panel"))

func refresh() -> void:
	if not is_inside_tree() or _slots.is_empty(): return
	for s in _slots:
		var d: Dictionary = Inventory.slots[s.index]
		s.set_item(String(d.get("id", "")), int(d.get("qty", 0)))
		s.selected = s.index == Inventory.selected
	_refresh_tools()
	_refresh_skills()
	_refresh_currencies()
	_refresh_identity()
	_refresh_outfits()

func _refresh_tools() -> void:
	for k in _tool_slots:
		var s: UiSlot = _tool_slots[k]
		var best := Inventory.best_tool(k)
		var id := String(best.get("id", ""))
		s.dim = id == ""
		s.set_item(id if id != "" else String(TOOL_BASE_ICON.get(k, "")), 1)
		s.hotkey = ("T%d" % int(best.get("tier", 1))) if id != "" else ""
		s.set_meta("owned", id != "")
		s.set_meta("bag_index", _bag_index_of(id))
		s.qty = 0
		if id == "": s.tooltip_text = "%s: none yet" % String(s.get_meta("kind_name"))
		s.queue_redraw()

func _bag_index_of(id: String) -> int:
	if id == "": return -1
	for i in Inventory.SIZE:
		if String(Inventory.slots[i].get("id", "")) == id: return i
	return -1

func _refresh_skills() -> void:
	if _total_label == null: return
	var sum := 0
	for k in _skill_rows:
		var r: Dictionary = _skill_rows[k]
		var lvl := Skills.level(k)
		sum += lvl
		(r.lvl as Label).text = "Lv %d" % lvl
		(r.bar as ProgressBar).value = 1.0 if lvl >= Skills.MAX_LEVEL else Skills.progress(k)
		var xp := int(Skills.xp.get(k, 0))
		var tip := "%s  ·  level %d\n%s XP" % [Skills.SKILLS[k].name, lvl, UiStyle.format_num(xp)]
		if lvl < Skills.MAX_LEVEL:
			tip += "  ·  %s to level %d" % [UiStyle.format_num(Skills.xp_for_level(lvl + 1) - xp), lvl + 1]
		else:
			tip += "  ·  mastered"
		(r.row as Control).tooltip_text = tip
	_total_label.text = "Total level %d" % sum

func _refresh_currencies() -> void:
	if not is_inside_tree(): return      # cached while closed: refreshed on open
	if _coins_label: _coins_label.text = UiStyle.format_num(Inventory.coins)
	if _tokens_label:
		var soc := get_tree().get_first_node_in_group("social")
		_tokens_label.text = UiStyle.format_num(int(soc.tokens()) if soc and soc.has_method("tokens") else 0)

func _refresh_identity() -> void:
	if _name_label == null: return
	_name_label.text = String(GameState.profile.get("name", ""))
	var soc := get_tree().get_first_node_in_group("social")
	var t := String(soc.title()) if soc and soc.has_method("title") else ""
	var sum := 0
	for k in Skills.SKILLS: sum += Skills.level(k)
	_sub_label.text = ("%s  ·  " % t if t != "" else "") + "Total level %d" % sum
	_update_fed()

func _update_fed() -> void:
	if _fed_bar == null: return
	var left := GameplayBuffs.well_fed_seconds_left()
	_fed_bar.value = clampf(left / 1200.0, 0.0, 1.0)
	_fed_label.text = ("Well-Fed %d:%02d" % [left / 60, left % 60]) if left > 0 else "Not Well-Fed"
	_fed_label.tooltip_text = "Eat a meal: gathering is 25% faster while Well-Fed."

func _process(delta: float) -> void:
	_accum += delta
	if _accum >= 1.0:
		_accum = 0.0
		_update_fed()

func _refresh_outfits() -> void:
	if _outfit_btns.is_empty(): return
	var worn := UiOutfits.worn_index()
	for i in _outfit_btns.size():
		var b := _outfit_btns[i]
		var s := UiOutfits.get_slot(i)
		if s.is_empty():
			b.text = "Empty"
			b.disabled = true
			b.tooltip_text = "Empty outfit slot. Save outfits at a wardrobe (your home or the tailor)."
			b.set_pressed_no_signal(false)
		else:
			b.text = String(s.get("name", ""))
			b.disabled = false
			b.tooltip_text = "Wear \"%s\"" % b.text
			b.set_pressed_no_signal(i == worn)
	_outfit_label.text = String(UiOutfits.get_slot(worn).get("name", "")) if worn >= 0 else "Custom look"
	_outfit_label.tooltip_text = "Build and save outfits at a wardrobe; wear any saved outfit from here."

func _on_outfits_changed() -> void:
	_refresh_outfits()

func _on_outfit(i: int) -> void:
	if UiOutfits.wear(i) and _preview:
		_preview.set_appearance(UiOutfits.current_appearance())
	_refresh_outfits()

# ------------------------------------------------------------------ slot actions
func _on_tool_click(s: UiSlot, _button: int) -> void:
	var idx := int(s.get_meta("bag_index", -1))
	if idx >= 0: UiBag.use_slot(idx)

func _on_click(s: UiSlot, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		_open_menu(s)
		return
	if s.index < Inventory.HOTBAR:
		Inventory.select(s.index)

func _on_drop(s: UiSlot, from_source: String, from_index: int) -> void:
	if from_source == "bag":
		UiBag.move(from_index, s.index)
	elif from_source == "chest":
		var f := UiBag.farm()
		var uid := String(data.get("chest_uid", ""))
		if f and uid != "" and f.has_method("chest_take"):
			f.chest_take(uid, from_index, -1)

enum { M_USE, M_HOTBAR, M_BAG, M_SPLIT, M_DISCARD }

func _open_menu(s: UiSlot) -> void:
	var d: Dictionary = Inventory.slots[s.index]
	if d.is_empty(): return
	_menu_index = s.index
	_menu.clear()
	var it := ItemDB.get_item(String(d.id))
	var cat := String(it.get("category", ""))
	var use := "Use"
	if cat == "food" or int(it.get("energy", 0)) > 0: use = "Eat"
	elif cat in ["furniture", "building", "decor", "soil"]: use = "Place"
	elif cat in ["tool", "seed"]: use = "Equip"
	_menu.add_item(use, M_USE)
	if s.index >= Inventory.HOTBAR: _menu.add_item("Move to hotbar", M_HOTBAR)
	else: _menu.add_item("Move to backpack", M_BAG)
	if int(d.qty) > 1:
		_menu.add_item("Split stack", M_SPLIT)
		_menu.set_item_disabled(_menu.get_item_index(M_SPLIT), UiBag.first_empty(Inventory.HOTBAR) < 0 and UiBag.first_empty(0) < 0)
	_menu.add_separator()
	_menu.add_item("Discard…", M_DISCARD)
	_menu.set_item_disabled(_menu.get_item_index(M_DISCARD), not UiBag.can_discard(String(d.id)))
	_menu.reset_size()
	var at := s.get_global_rect()
	_menu.position = Vector2i(at.position + at.size * 0.6)
	_menu.popup()

func _on_menu(id: int) -> void:
	var i := _menu_index
	if i < 0 or Inventory.slots[i].is_empty(): return
	match id:
		M_USE:
			if UiBag.use_slot(i): close_requested.emit()
		M_HOTBAR:
			var t := UiBag.first_empty(0, Inventory.HOTBAR)
			UiBag.move(i, t if t >= 0 else Inventory.selected)
		M_BAG:
			var t2 := UiBag.first_empty(Inventory.HOTBAR)
			if t2 >= 0: UiBag.move(i, t2)
			else: Events.toast.emit("Your backpack is full.", "warn")
		M_SPLIT:
			UiBag.split(i)
		M_DISCARD:
			_ask_discard(i)

func _ask_discard(i: int) -> void:
	if i < 0 or i >= Inventory.SIZE or Inventory.slots[i].is_empty(): return
	var d: Dictionary = Inventory.slots[i]
	if not UiBag.can_discard(String(d.id)):
		Events.toast.emit("%s can't be thrown away." % ItemDB.display_name(String(d.id)), "warn")
		return
	var what := ("%d × %s" % [int(d.qty), ItemDB.display_name(String(d.id))]) if int(d.qty) > 1 else ItemDB.display_name(String(d.id))
	var dlg := UiDialog.open(self, "Discard item?", "Throw away %s? This can't be undone." % what, [["Keep", ""], ["Discard", "DangerButton"]])
	var choice: int = await dlg.chosen
	if choice == 1 and not Inventory.slots[i].is_empty() and String(Inventory.slots[i].id) == String(d.id):
		Inventory.remove_at(i, int(Inventory.slots[i].qty))

# ------------------------------------------------------------------ Skills page (K): every skill in detail
const SKILL_HOW := {
	"woodcutting": "Chop trees with an axe. Bigger trees and better axes give more.",
	"mining": "Break rocks and ore veins with a pickaxe.",
	"foraging": "Pick wild plants, berries and mushrooms.",
	"fishing": "Cast into water and land fish; pools hold better catches.",
	"bug_catching": "Sweep bugs up with a net.",
	"farming": "Till, plant, water and harvest crops.",
	"building": "Place and craft things for your home and plot.",
	"cooking": "Cook meals at a stove or cooking station.",
}
var _detail_skill := "woodcutting"
var _detail_box: VBoxContainer
var _skill_list_btns := {}

func _skills_page() -> Control:
	var h := UiStyle.hbox(UiStyle.SP_4)
	h.name = "Page_skills"
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := UiStyle.vbox(UiStyle.SP_1)
	list.name = "SkillList"
	list.custom_minimum_size.x = 300
	h.add_child(list)
	var group := ButtonGroup.new()
	for k in Skills.SKILLS:
		var b := UiStyle.button("", "RowButton")
		b.name = "SkillTab_" + k
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 40)
		b.pressed.connect(_select_skill.bind(k))
		_skill_list_btns[k] = b
		list.add_child(b)
	var card := _card()
	card.name = "SkillDetail"
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(card)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(sc)
	_detail_box = UiStyle.vbox(UiStyle.SP_3)
	_detail_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_detail_box)
	return h

func _select_skill(k: String) -> void:
	if not Skills.SKILLS.has(k): k = "woodcutting"
	_detail_skill = k
	if _detail_box == null: return
	for sk in _skill_list_btns:
		var b: Button = _skill_list_btns[sk]
		b.text = "%s    Lv %d" % [Skills.SKILLS[sk].name, Skills.level(sk)]
		b.set_pressed_no_signal(sk == k)
	UiStyle.clear(_detail_box)
	var col := UiStyle.skill_color(k)
	var lvl := Skills.level(k)
	var xp := int(Skills.xp.get(k, 0))
	var head := UiStyle.hbox(UiStyle.SP_3)
	var badge := UiSkillBadge.new()
	badge.skill = k
	badge.custom_minimum_size = Vector2(56, 56)
	head.add_child(badge)
	var hv := UiStyle.vbox(0)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_child(UiStyle.label(Skills.SKILLS[k].name, UiStyle.TITLE, UiStyle.INK, "head"))
	hv.add_child(UiStyle.label("Level %d of %d" % [lvl, Skills.MAX_LEVEL], UiStyle.BODY, col.darkened(0.35), "bold"))
	head.add_child(hv)
	_detail_box.add_child(head)
	var bar := UiStyle.progress(col, 8)
	bar.max_value = 1.0
	bar.value = 1.0 if lvl >= Skills.MAX_LEVEL else Skills.progress(k)
	_detail_box.add_child(bar)
	var xpl := "%s XP" % UiStyle.format_num(xp)
	if lvl < Skills.MAX_LEVEL:
		xpl += "  ·  %s XP to level %d" % [UiStyle.format_num(Skills.xp_for_level(lvl + 1) - xp), lvl + 1]
	else:
		xpl += "  ·  mastered"
	_detail_box.add_child(UiStyle.label(xpl, UiStyle.SMALL, UiStyle.INK_SOFT, "text"))
	_detail_box.add_child(HSeparator.new())
	_detail_box.add_child(UiStyle.label("How to train", UiStyle.HEADER, UiStyle.INK, "head"))
	var how := UiStyle.label(String(SKILL_HOW.get(k, "")), UiStyle.BODY, UiStyle.INK_SOFT, "text")
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(how)
	_detail_box.add_child(UiStyle.label("Unlocks", UiStyle.HEADER, UiStyle.INK, "head"))
	var unlocks: Array = []
	for it in ItemDB.all():
		if String(it.get("skill", "")) == k and int(it.get("level", 0)) > 1:
			unlocks.append(it)
	unlocks.sort_custom(func(a, b): return int(a.level) < int(b.level) or (int(a.level) == int(b.level) and String(a.name) < String(b.name)))
	if unlocks.is_empty():
		_detail_box.add_child(UiStyle.label("Nothing level-gated yet.", UiStyle.SMALL, UiStyle.INK_SOFT, "text"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", UiStyle.SP_4)
	grid.add_theme_constant_override("v_separation", UiStyle.SP_1)
	_detail_box.add_child(grid)
	for it in unlocks.slice(0, 24):
		var row := UiStyle.hbox(UiStyle.SP_2)
		var ic := UiItemIcon.new(String(it.id))
		ic.custom_minimum_size = Vector2(UiStyle.ICON_MD, UiStyle.ICON_MD)
		row.add_child(ic)
		var met := lvl >= int(it.level)
		var nl := UiStyle.label(String(it.get("name", it.id)), UiStyle.SMALL, UiStyle.INK if met else UiStyle.INK_SOFT, "body")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(nl)
		var ll := UiStyle.label(("Lv %d" % int(it.level)) + ("  ·  unlocked" if met else ""), UiStyle.CAPTION, UiStyle.LEAF_DARK if met else UiStyle.INK_SOFT, "bold")
		ll.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(ll)
		row.custom_minimum_size.x = 300
		grid.add_child(row)

# ------------------------------------------------------------------ small drawn widgets
class CurrencyIcon extends Control:
	var color := Color("e2a93b")
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, color.darkened(0.3))
		draw_circle(c, r - 1.5, color)
		draw_arc(c, r * 0.55, 0, TAU, 24, Color(1, 1, 1, 0.45), 1.5, true)

class LockIcon extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var col := Color(UiStyle.INK_SOFT, 0.9)
		var w := size.x
		var h := size.y
		draw_arc(Vector2(w * 0.5, h * 0.42), w * 0.3, PI, TAU, 16, col, 2.0, true)
		draw_line(Vector2(w * 0.2, h * 0.42), Vector2(w * 0.2, h * 0.5), col, 2.0)
		draw_line(Vector2(w * 0.8, h * 0.42), Vector2(w * 0.8, h * 0.5), col, 2.0)
		draw_rect(Rect2(Vector2(0, h * 0.48), Vector2(w, h * 0.52)), col)

## Bin that accepts bag items dragged onto it.
class DiscardBin extends Button:
	signal dropped(index: int)
	func _init() -> void:
		theme_type_variation = "GhostButton"
		focus_mode = Control.FOCUS_NONE
		set_meta("no_juice", true)
	func _can_drop_data(_at: Vector2, d: Variant) -> bool:
		return d is Dictionary and d.get("ui_slot", false) and String(d.get("source", "")) == "bag"
	func _drop_data(_at: Vector2, d: Variant) -> void:
		dropped.emit(int(d.index))
	func _draw() -> void:
		var col := UiStyle.BERRY_DARK if is_hovered() else UiStyle.INK_SOFT
		var c := size * 0.5
		var u := minf(size.x, size.y) / 24.0
		draw_rect(Rect2(c + Vector2(-6, -4) * u, Vector2(12, 13) * u), col, false, 1.6 * u)
		draw_line(c + Vector2(-8, -6) * u, c + Vector2(8, -6) * u, col, 1.8 * u)
		draw_line(c + Vector2(-2.5, -8) * u, c + Vector2(2.5, -8) * u, col, 1.8 * u)
		for x in [-2.5, 0.0, 2.5]:
			draw_line(c + Vector2(x, -1.5) * u, c + Vector2(x, 6.5) * u, col, 1.2 * u)
