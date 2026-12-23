extends HBoxContainer
## Profile view (SPEC v22), embeddable: the UI Lead's character screen can host it as its "Profile" section.
##   var v = preload("res://src/social/profile/ui/ui_profile_view.gd").new(); v.setup({"mode": "self"})
##   v.setup({"mode": "other", "name": "Mira"})       # read-only (inspect)
## Left: live character preview + name plate (title + flair). Right: bio, title/flair pickers (self) or skills + bio
## + Gallery / Report (other). Signals let the host panel react.

signal gallery_requested(who_owner: String)
signal report_requested(who_owner: String)

const BITS := preload("res://src/social/profile/ui/ui_profile_bits.gd")
const UNLOCKS := preload("res://src/social/profile/profile_unlocks.gd")
const TF := preload("res://src/social/text_filter.gd")

var mode := "self"
var who := ""
var show_preview := true
var _left: VBoxContainer
var _right: VBoxContainer
var _plate_box: Control
var _bio_edit: TextEdit
var _bio_count: Label
var _bio_msg: Label
var _preview: Control
var _built := false

func setup(opts: Dictionary) -> void:
	mode = String(opts.get("mode", "self"))
	who = String(opts.get("name", ""))
	show_preview = bool(opts.get("preview", true))
	if is_inside_tree(): rebuild()

func _ready() -> void:
	add_theme_constant_override("separation", UiStyle.SP_5)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var m = BITS.mgr(self)
	if m:
		m.profile_changed.connect(_on_changed)
		m.card_received.connect(func(n: String):
			if n == _owner(): rebuild())
	rebuild()

func _owner() -> String:
	var m = BITS.mgr(self)
	if mode == "self": return m.my_name() if m else String(GameState.profile.get("name", ""))
	return who

func _card() -> Dictionary:
	var m = BITS.mgr(self)
	return m.card_of(_owner()) if m else {}

func _on_changed() -> void:
	if mode == "self" and is_visible_in_tree(): _refresh_plate()

func rebuild() -> void:
	UiStyle.clear(self)
	_built = true
	var card := _card()
	_left = UiStyle.vbox(UiStyle.SP_3)
	_left.custom_minimum_size.x = 300
	add_child(_left)
	if show_preview:
		_preview = BITS.preview(BITS.appearance_of(_owner()), Vector2(300, 360))
		_left.add_child(_preview)
	_plate_box = UiStyle.vbox(0)
	_left.add_child(_plate_box)
	_refresh_plate()
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(520, 420)
	add_child(scroll)
	_right = UiStyle.vbox(UiStyle.SP_4)
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_right)
	if card.is_empty():
		_right.add_child(UiStyle.label("Fetching %s's profile..." % _owner(), UiStyle.BODY, UiStyle.INK_SOFT, "text"))
		return
	if mode == "self": _build_self(card)
	else: _build_other(card)

func _refresh_plate() -> void:
	if _plate_box == null: return
	UiStyle.clear(_plate_box)
	_plate_box.add_child(BITS.name_plate(_card()))

# ------------------------------------------------------------------ read-only (inspect)
func _build_other(card: Dictionary) -> void:
	_right.add_child(BITS.section("About"))
	var bio := String(card.get("bio", ""))
	var bl := UiStyle.label(bio if bio != "" else "%s hasn't written a bio yet." % _owner(), UiStyle.BODY,
		UiStyle.INK if bio != "" else UiStyle.INK_SOFT, "text")
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.custom_minimum_size.x = 480
	_right.add_child(bl)
	_right.add_child(BITS.section("Skills  ·  total %d" % int(card.get("total", 0))))
	_right.add_child(BITS.skills_grid(card.get("skills", {})))
	var row := UiStyle.hbox(UiStyle.SP_3)
	var n := (card.get("photos", []) as Array).size()
	var gal := UiStyle.button("Gallery (%d)" % n, "PrimaryButton")
	gal.name = "GalleryButton"
	gal.disabled = n == 0
	gal.tooltip_text = "" if n else "%s hasn't published any photos yet." % _owner()
	gal.pressed.connect(func(): gallery_requested.emit(_owner()))
	row.add_child(gal)
	row.add_child(UiStyle.expander())
	var rep := UiStyle.button("Report", "GhostButton")
	rep.name = "ReportButton"
	rep.pressed.connect(func(): report_requested.emit(_owner()))
	row.add_child(rep)
	_right.add_child(row)

# ------------------------------------------------------------------ own profile (editable)
func _build_self(card: Dictionary) -> void:
	var m = BITS.mgr(self)
	_right.add_child(BITS.section("About me"))
	_bio_edit = TextEdit.new()
	_bio_edit.name = "BioEdit"
	_bio_edit.text = String(card.get("bio", ""))
	_bio_edit.placeholder_text = "A few words about your villager: favourite spots, what you grow, what you're collecting..."
	_bio_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_bio_edit.custom_minimum_size = Vector2(480, 120)
	_bio_edit.text_changed.connect(_on_bio_typed)
	_right.add_child(_bio_edit)
	var brow := UiStyle.hbox(UiStyle.SP_3)
	_bio_count = UiStyle.label("", UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
	brow.add_child(_bio_count)
	brow.add_child(UiStyle.expander())
	var save := UiStyle.button("Save bio", "PrimaryButton")
	save.name = "SaveBio"
	save.pressed.connect(_save_bio)
	brow.add_child(save)
	_right.add_child(brow)
	_bio_msg = BITS.message_label()
	_right.add_child(_bio_msg)
	var hint := UiStyle.label("Keep it cozy: no real names, addresses, numbers, links or handles.", UiStyle.CAPTION, UiStyle.INK_SOFT, "text")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_right.add_child(hint)
	_on_bio_typed()
	_right.add_child(BITS.section("Title"))
	_right.add_child(_picker("title", card))
	_right.add_child(BITS.section("Name flair"))
	_right.add_child(_picker("flair", card))
	_right.add_child(BITS.section("Gallery"))
	var grow := UiStyle.hbox(UiStyle.SP_3)
	var st = m.store if m else null
	var info := "%d photos  ·  %d public" % [st.photo_count(), st.published_count()] if st else ""
	grow.add_child(UiStyle.label(info, UiStyle.SMALL, UiStyle.INK_SOFT, "text"))
	grow.add_child(UiStyle.expander())
	var gb := UiStyle.button("Open my gallery", "WoodButton")
	gb.name = "GalleryButton"
	gb.pressed.connect(func(): gallery_requested.emit(_owner()))
	grow.add_child(gb)
	_right.add_child(grow)

func _on_bio_typed() -> void:
	if _bio_count == null: return
	var n := TF.clean(_bio_edit.text, "bio").length()
	_bio_count.text = "%d / %d" % [n, TF.LIMITS.bio]
	_bio_count.add_theme_color_override("font_color", UiStyle.BERRY_DARK if n > TF.LIMITS.bio else UiStyle.INK_SOFT)

func _save_bio() -> void:
	var m = BITS.mgr(self)
	if m == null: return
	var r: Dictionary = m.set_bio(_bio_edit.text)
	if r.ok:
		_bio_edit.text = String(r.get("text", ""))
		BITS.set_msg(_bio_msg, "Saved!", true)
		UiStyle.sfx("ui_click")
	else:
		BITS.set_msg(_bio_msg, String(r.message))

func _picker(kind: String, card: Dictionary) -> Control:
	var m = BITS.mgr(self)
	var flow := HFlowContainer.new()
	flow.name = "Pick_" + kind
	flow.add_theme_constant_override("h_separation", UiStyle.SP_2)
	flow.add_theme_constant_override("v_separation", UiStyle.SP_2)
	var current := String(card.get(kind, ""))
	var locked_shown := 0
	for e in UNLOCKS.list(kind):
		var id := String(e.id)
		var have: bool = m.is_unlocked(kind, id) if m else false
		if not have:
			locked_shown += 1
			if locked_shown > 12: continue        # keep the list short: the Codex lists everything
		var label := String(e.text) if kind == "title" else String(e.name)
		var b := UiStyle.button(label, "RowButton")
		b.name = id
		b.toggle_mode = true
		b.button_pressed = id == current
		b.disabled = not have
		b.tooltip_text = String(e.desc) + ("" if have else "\n" + String(e.how))
		if kind == "flair":
			var look := UNLOCKS.flair_look(id)
			var tex = preload("res://src/social/profile/flair_art.gd").icon(String(look.icon))
			if tex: b.icon = tex
			b.expand_icon = false
			b.add_theme_constant_override("icon_max_width", 22)
		if not have: b.modulate = Color(1, 1, 1, 0.55)
		b.pressed.connect(func():
			var ok: bool = (m.set_title(id) if kind == "title" else m.set_flair(id)) if m else false
			for c in flow.get_children(): (c as Button).set_pressed_no_signal(c.name == (id if ok else current))
			if ok: current = id)
		flow.add_child(b)
	return flow
