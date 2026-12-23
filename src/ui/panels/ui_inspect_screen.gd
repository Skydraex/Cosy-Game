class_name UiInspectScreen
extends UiInventoryPanel
## SPEC v22 INSPECT, read-only, in the character screen's composition (data = {name}):
##   left    their skills (levels from the public card, progress hidden)
##   centre  live preview in their current outfit, name plate with title + flair
##   right   Social's profile view in "other" mode: bio, published gallery button, report
## Nothing here can change anything: no backpack, tools, currencies or outfit buttons. Data: Profiles.card_of / request_card
## (Social, src/social/profile/), appearance from Net.players. Social's own "inspect" panel can point here
## (HUD panel name "inspect_screen"); report still uses their flow.

const VIEW_PATH := "res://src/social/profile/ui/ui_profile_view.gd"
const BITS_PATH := "res://src/social/profile/ui/ui_profile_bits.gd"

var who := ""
var _lv_labels := {}
var _plate_holder: VBoxContainer
var _view: Control

func _init() -> void:
	super()
	title = "Profile"
	remove_from_group("ui_outfits_listeners")

func _build() -> void:
	var cols := UiStyle.hbox(UiStyle.SP_4)
	cols.name = "Columns"
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# never taller than the screen at the largest UI scale (P41): the whole body scrolls if a long bio needs it
	var outer := ScrollContainer.new()
	outer.name = "BodyScroll"
	outer.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.custom_minimum_size.y = minf(get_viewport_rect().size.y - 180.0, 560.0)
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(outer)
	outer.add_child(cols)
	# left: skills
	var sk := _card()
	sk.name = "Skills"
	sk.custom_minimum_size.x = 250
	cols.add_child(sk)
	var sv := UiStyle.vbox(UiStyle.SP_2)
	sk.add_child(sv)
	sv.add_child(_section_head("Skills"))
	for k in Skills.SKILLS:
		var row := UiStyle.hbox(UiStyle.SP_2)
		row.name = "Skill_" + k
		var badge := UiSkillBadge.new()
		badge.skill = k
		badge.custom_minimum_size = Vector2(UiStyle.ICON_MD, UiStyle.ICON_MD)
		row.add_child(badge)
		var nm := UiStyle.label(Skills.SKILLS[k].name, UiStyle.SMALL, UiStyle.INK, "body")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(nm)
		var lv := UiStyle.label("", UiStyle.SMALL, UiStyle.skill_color(k).darkened(0.35), "bold")
		lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(lv)
		_lv_labels[k] = lv
		sv.add_child(row)
	_total_label = UiStyle.label("", UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
	sv.add_child(_total_label)
	# centre: plate + preview
	var c := UiStyle.vbox(UiStyle.SP_2)
	c.name = "Centre"
	c.custom_minimum_size.x = 250
	cols.add_child(c)
	_plate_holder = UiStyle.vbox(0)
	c.add_child(_plate_holder)
	_preview = UiCharacterPreview.new()
	_preview.name = "Preview"
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.custom_minimum_size = Vector2(240, 220)
	c.add_child(_preview)
	# right: Social's profile view (bio, gallery, report)
	if ResourceLoader.exists(VIEW_PATH):
		var sc = load(VIEW_PATH)
		if sc is GDScript and (sc as GDScript).can_instantiate():
			_view = sc.new()
			_view.name = "ProfileView"
			_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			# scrolls instead of making the window taller than a 1280x720 (UI scale 125 %) screen (P41)
			var scr := ScrollContainer.new()
			scr.name = "ProfileScroll"
			scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO   # its own min width must not widen the window
			scr.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED   # height scrolls in BodyScroll (no bar over the text)
			scr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scr.custom_minimum_size = Vector2(420, 0)
			cols.add_child(scr)
			scr.add_child(_view)
			if _view.has_signal("gallery_requested"):
				_view.gallery_requested.connect(func(o): Events.open_panel.emit("gallery", {"owner": o}))
			if _view.has_signal("report_requested"):
				_view.report_requested.connect(func(o): Events.open_panel.emit("inspect", {"name": o}))   # Social's report flow

func open(p_data: Dictionary) -> void:
	who = String(p_data.get("name", ""))
	data = p_data
	set_title("%s's profile" % who if who != "" else "Profile")
	var m := _mgr()
	if m and m.has_method("request_card"): m.request_card(who)
	if m and m.has_signal("card_received") and not m.card_received.is_connected(_on_card):
		m.card_received.connect(_on_card)
	if _view and _view.has_method("setup"): _view.setup({"mode": "other", "name": who, "preview": false})
	refresh()
	if win: UiStyle.pop_in.call_deferred(win)

func _on_card(n: String) -> void:
	if n == who and is_inside_tree(): refresh()

func _mgr() -> Node:
	return get_tree().get_first_node_in_group("profiles") if is_inside_tree() else null

func refresh() -> void:
	if not is_inside_tree() or _lv_labels.is_empty(): return
	var m := _mgr()
	var card: Dictionary = m.card_of(who) if m and m.has_method("card_of") else {}
	var skills: Dictionary = card.get("skills", {})
	var sum := 0
	for k in _lv_labels:
		var l := int(skills.get(k, 0))
		sum += l
		(_lv_labels[k] as Label).text = ("Lv %d" % l) if l > 0 else "–"
	_total_label.text = "Total level %d" % sum if sum > 0 else "Waiting for their profile…"
	UiStyle.clear(_plate_holder)
	if ResourceLoader.exists(BITS_PATH) and not card.is_empty():
		_plate_holder.add_child(load(BITS_PATH).name_plate(card, UiStyle.HEADER))
	else:
		var nl := UiStyle.label(who, UiStyle.HEADER, UiStyle.INK, "head")
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_plate_holder.add_child(nl)
	_preview.set_appearance(_appearance_of(who))

static func _appearance_of(n: String) -> Dictionary:
	for pid in Net.players:
		var p: Dictionary = Net.players[pid]
		if String(p.get("name", "")) == n:
			var a = p.get("appearance", {})
			return a if a is Dictionary else {}
	return {}

func _process(_d: float) -> void:
	pass
