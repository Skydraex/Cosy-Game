class_name UiCharacterEditor
extends HBoxContainer
## Character creator / wardrobe editor. Live 3D preview on the left, tabbed options on the right.
## Built generically from CharacterModel.OPTIONS (Player team), so new clothing shows up automatically.
## mode "create": Name tab + Create button.  mode "wardrobe": no name editing, Save button.
## Emits confirmed(name, appearance) / cancelled. The owner persists the result.

signal confirmed(name: String, appearance: Dictionary)
signal cancelled

const MODEL_SCRIPT := "res://src/player/character_model.gd"
const COLOUR_WORDS := ["color", "colour", "tint", "palette"]

var mode := "create"
var char_name := ""
var appearance: Dictionary = {}
var taken_names := PackedStringArray()
var ignore_name := ""

var preview: UiCharacterPreview
var _parts: Array = []     # [{key, label, options:[{id,label}]}]
var _colours: Array = []   # [{key, label, palette:[...]}]
var _tab_bar: HFlowContainer
var _content: ScrollContainer
var _content_box: VBoxContainer
var _tab_group := ButtonGroup.new()
var _current_tab := ""
var _name_edit: LineEdit
var _name_error: Label
var _confirm_btn: Button
var _title: Label
var _model_script: Script

func _init(p_mode: String = "create") -> void:
	mode = p_mode

func _ready() -> void:
	add_theme_constant_override("separation", 24)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	if ResourceLoader.exists(MODEL_SCRIPT):
		_model_script = load(MODEL_SCRIPT)
	_parse_options()
	if appearance.is_empty():
		appearance = _default_appearance()
	# ---- left: preview card
	var left := PanelContainer.new()
	left.theme_type_variation = "CardPanel"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.9
	left.add_theme_stylebox_override("panel", UiStyle.box(Color("fffbf2"), 26, Color("efdfc2"), 3, 6, 6))
	add_child(left)
	var lv := VBoxContainer.new()
	left.add_child(lv)
	preview = UiCharacterPreview.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size = Vector2(360, 420)
	lv.add_child(preview)
	var anims := UiStyle.hbox(10)
	anims.alignment = BoxContainer.ALIGNMENT_CENTER
	var idle := UiStyle.button("Idle", "")
	idle.pressed.connect(func(): preview.play_idle())
	var cheer := UiStyle.button("Cheer!", "AccentButton")
	cheer.pressed.connect(func(): preview.cheer())
	anims.add_child(idle)
	anims.add_child(cheer)
	lv.add_child(anims)
	lv.add_child(UiStyle.spacer(4))
	# ---- right: options card
	var right := PanelContainer.new()
	right.theme_type_variation = "CardPanel"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", UiStyle.box(Color("fffbf2"), 26, Color("efdfc2"), 3, 6, 22))
	add_child(right)
	var rv := UiStyle.vbox(14)
	right.add_child(rv)
	_title = UiStyle.label("", 30, UiStyle.INK, "head")
	rv.add_child(_title)
	_tab_bar = HFlowContainer.new()
	_tab_bar.add_theme_constant_override("h_separation", 8)
	_tab_bar.add_theme_constant_override("v_separation", 8)
	rv.add_child(_tab_bar)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(inset)
	_content = ScrollContainer.new()
	_content.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.add_child(_content)
	_content_box = UiStyle.vbox(12)
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(_content_box)
	# footer
	var foot := UiStyle.hbox(12)
	rv.add_child(foot)
	var rnd := UiStyle.button("Randomise all", "SkyButton")
	rnd.pressed.connect(randomise_all)
	foot.add_child(rnd)
	foot.add_child(UiStyle.expander())
	var back := UiStyle.button("Back" if mode == "create" else "Cancel", "")
	back.pressed.connect(func(): cancelled.emit())
	foot.add_child(back)
	_confirm_btn = UiStyle.button("Create!" if mode == "create" else "Save outfit", "PrimaryButton", 170)
	_confirm_btn.pressed.connect(_on_confirm)
	foot.add_child(_confirm_btn)
	_build_tabs()
	_title.text = "Create your villager" if mode == "create" else "Choose your look"
	preview.set_appearance(appearance)
	_select_tab("name" if mode == "create" else (String(_parts[0].key) if _parts.size() > 0 else "colours"))

## Load the editor with an existing character (wardrobe / editing).
func setup(p_name: String, p_appearance: Dictionary) -> void:
	char_name = p_name
	if not p_appearance.is_empty():
		appearance = p_appearance.duplicate(true)
	if preview: preview.set_appearance(appearance)

# ------------------------------------------------------------------ options parsing
func _options() -> Dictionary:
	if _model_script == null: return {}
	for m in _model_script.get_script_method_list():
		if m.name == "get_options":
			var got = _model_script.call("get_options")
			if got is Dictionary: return got
	var consts: Dictionary = _model_script.get_script_constant_map()
	var o = consts.get("OPTIONS", {})
	return o if o is Dictionary else {}

func _parse_options() -> void:
	_parts.clear()
	_colours.clear()
	var o := _options()
	var part_src = null
	var col_src = null
	for k in ["parts", "categories", "slots", "clothing"]:
		if o.get(k) is Dictionary or o.get(k) is Array: part_src = o[k]
	for k in ["colors", "colours", "palettes", "colour_slots", "color_slots"]:
		if o.get(k) is Dictionary or o.get(k) is Array: col_src = o[k]
	if part_src != null or col_src != null:
		_add_all(part_src, false)
		_add_all(col_src, true)
	else:
		_add_all(o, false)

func _add_all(src, colours: bool) -> void:
	if src is Dictionary:
		for key in src: _add_entry(String(key), src[key], colours)
	elif src is Array:
		for e in src:
			if e is Dictionary and e.has("id"): _add_entry(String(e.id), e, colours)

func _add_entry(key: String, v, force_colour: bool) -> void:
	var label := key.replace("_", " ").capitalize()
	var list = v
	if v is Dictionary:
		label = String(v.get("label", v.get("name", label)))
		for lk in ["options", "items", "choices", "palette", "colors", "colours", "values"]:
			if v.get(lk) is Array:
				list = v[lk]
				if lk in ["palette", "colors", "colours"]: force_colour = true
				break
	if not (list is Array) or list.is_empty(): return
	var first = list[0]
	var is_colour: bool = force_colour or first is Color or (first is String and String(first).begins_with("#")) \
		or (first is Dictionary and (first.has("color") or first.has("colour")) and not first.has("id"))
	if not is_colour:
		for w in COLOUR_WORDS:
			if key.to_lower().contains(w) and not (first is Dictionary and first.has("id")): is_colour = true
	if is_colour:
		_colours.append({"key": key, "label": label, "palette": list})
	else:
		var opts := []
		for e in list:
			if e is Dictionary:
				opts.append({"id": e.get("id", e.get("label", "")), "label": String(e.get("label", e.get("name", str(e.get("id", "")))))})
			else:
				opts.append({"id": e, "label": str(e).replace("_", " ").capitalize()})
		_parts.append({"key": key, "label": label, "options": opts})

func _default_appearance() -> Dictionary:
	if _model_script:
		for m in _model_script.get_script_method_list():
			if m.name == "default_appearance":
				var d = _model_script.call("default_appearance")
				if d is Dictionary: return d
	var d := {}
	for p in _parts: d[p.key] = p.options[0].id
	for c in _colours: d[c.key] = _colour_value(c, 0)
	return d

static func colour_of(entry) -> Color:
	if entry is Color: return entry
	if entry is String: return Color.from_string(entry, Color.MAGENTA)
	if entry is Dictionary:
		var c = entry.get("color", entry.get("colour", entry.get("value", "")))
		return colour_of(c)
	return Color.MAGENTA

func _colour_value(c: Dictionary, idx: int):
	var cur = appearance.get(c.key, null)
	var entry = c.palette[idx]
	if cur is int or cur is float: return idx
	if cur is String:
		return entry if entry is String else colour_of(entry).to_html(false)
	if cur is Color: return colour_of(entry)
	if entry is Dictionary: return idx
	return entry

func _colour_index(c: Dictionary) -> int:
	var cur = appearance.get(c.key, null)
	if cur == null: return -1
	if cur is int or cur is float: return int(cur)
	var want := colour_of(cur)
	for i in c.palette.size():
		if colour_of(c.palette[i]).is_equal_approx(want): return i
	return -1

# ------------------------------------------------------------------ tabs
func _build_tabs() -> void:
	UiStyle.clear(_tab_bar)
	if mode == "create": _add_tab("name", "Name")
	for p in _parts: _add_tab(p.key, p.label)
	_add_tab("colours", "Colours")

func _add_tab(key: String, text: String) -> void:
	var b := UiStyle.button(text, "TabButton")
	b.toggle_mode = true
	b.button_group = _tab_group
	b.set_meta("tab", key)
	b.pressed.connect(_select_tab.bind(key))
	_tab_bar.add_child(b)

func _select_tab(key: String) -> void:
	_current_tab = key
	for b in _tab_bar.get_children():
		if b is Button: b.set_pressed_no_signal(b.get_meta("tab", "") == key)
	for c in _content_box.get_children():
		_content_box.remove_child(c)
		c.queue_free()
	if key == "name":
		_build_name_tab()
	elif key == "colours":
		_build_colour_tab()
	else:
		for p in _parts:
			if p.key == key: _build_part_tab(p)
	_content.scroll_vertical = 0

func _section(text: String) -> Label:
	var l := UiStyle.label(text, 20, UiStyle.INK, "head")
	_content_box.add_child(l)
	return l

func _build_name_tab() -> void:
	_section("What should the valley call you?")
	var row := UiStyle.hbox(10)
	_name_edit = LineEdit.new()
	_name_edit.max_length = 20
	_name_edit.placeholder_text = "Your name"
	_name_edit.text = char_name
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_changed.connect(func(t):
		char_name = t
		_validate())
	_name_edit.text_submitted.connect(func(_t): _on_confirm())
	row.add_child(_name_edit)
	var dice := UiStyle.button("Random name", "AccentButton")
	dice.pressed.connect(func():
		var taken := taken_names
		for _i in 10:
			char_name = UiNames.random_name()
			if UiNames.validate(char_name, taken, ignore_name) == "": break
		_name_edit.text = char_name
		_validate())
	row.add_child(dice)
	_content_box.add_child(row)
	_name_error = UiStyle.label("", 16, UiStyle.BERRY_DARK, "text")
	_content_box.add_child(_name_error)
	var tip := UiStyle.label("Up to 20 letters. Friends see this name above your head in co-op.", 16, UiStyle.INK_SOFT, "text")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_box.add_child(tip)
	_validate()
	if is_inside_tree(): _focus_name.call_deferred()

func _validate() -> bool:
	var err := UiNames.validate(char_name, taken_names, ignore_name) if mode == "create" else ""
	if _name_error and is_instance_valid(_name_error):
		_name_error.text = err if char_name != "" else ""
	return err == ""

func _build_part_tab(p: Dictionary) -> void:
	_section(p.label)
	if p.options.is_empty(): return
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var group := ButtonGroup.new()
	var cur = appearance.get(p.key, null)
	if cur == null and p.options.size() > 0: cur = p.options[0].id
	for o in p.options:
		var b := Button.new()
		b.theme_type_variation = "RowButton"
		b.text = o.label
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(150, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.button_pressed = cur != null and str(cur) == str(o.id)
		b.pressed.connect(func(): _set_value(p.key, o.id))
		grid.add_child(b)
	_content_box.add_child(grid)
	# related colour slots right under the part (e.g. "top" -> "top_color")
	for c in _colours:
		var ck: String = String(c.key).to_lower()
		var pk: String = String(p.key).to_lower()
		if ck.begins_with(pk) or ck.contains(pk.trim_suffix("s")):
			_content_box.add_child(UiStyle.spacer(4))
			_colour_row(c)

func _build_colour_tab() -> void:
	if _colours.is_empty():
		_section("Colours")
		var l := UiStyle.label("Colour options will appear here once the wardrobe is stocked.", 17, UiStyle.INK_SOFT, "text")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content_box.add_child(l)
		return
	for c in _colours:
		_colour_row(c)

func _colour_row(c: Dictionary) -> void:
	_content_box.add_child(UiStyle.label(c.label, 18, UiStyle.INK, "head"))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	var sel := _colour_index(c)
	for i in c.palette.size():
		var sw := UiSwatch.new()
		sw.color = colour_of(c.palette[i])
		sw.selected = i == sel
		sw.tooltip_text = String(c.palette[i].get("label", c.palette[i].get("name", ""))) if c.palette[i] is Dictionary else ""
		sw.pressed.connect(func():
			_set_value(c.key, _colour_value(c, i))
			for s in flow.get_children(): s.selected = s == sw)
		flow.add_child(sw)
	_content_box.add_child(flow)

func _set_value(key: String, v) -> void:
	appearance[key] = v
	preview.set_appearance(appearance)

func randomise_all() -> void:
	var done := false
	if _model_script:
		for m in _model_script.get_script_method_list():
			if m.name == "random_appearance":
				var d = _model_script.call("random_appearance")
				if d is Dictionary:
					appearance = d
					done = true
	if not done:
		for p in _parts:
			if p.options.size() > 0: appearance[p.key] = p.options.pick_random().id
		for c in _colours:
			appearance[c.key] = _colour_value(c, randi() % c.palette.size())
	if mode == "create" and char_name.strip_edges() == "":
		char_name = UiNames.random_name()
	preview.set_appearance(appearance)
	preview.cheer()
	_select_tab(_current_tab)

func _on_confirm() -> void:
	if mode == "create" and not _validate():
		_select_tab("name")
		if char_name.strip_edges() == "" and _name_error: _name_error.text = "Your character needs a name."
		_shake(_confirm_btn)
		return
	var final := preview.get_appearance() if preview.has_character_model() else appearance
	if final.is_empty(): final = appearance
	confirmed.emit(char_name.strip_edges(), final.duplicate(true))

func _shake(c: Control) -> void:
	var x := c.position.x
	var tw := c.create_tween()
	for i in 4:
		tw.tween_property(c, "position:x", x + (8 if i % 2 == 0 else -8), 0.05)
	tw.tween_property(c, "position:x", x, 0.05)

func _focus_name() -> void:
	if is_instance_valid(_name_edit) and _name_edit.is_inside_tree(): _name_edit.grab_focus()
