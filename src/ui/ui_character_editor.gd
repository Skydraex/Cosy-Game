class_name UiCharacterEditor
extends HBoxContainer
## Character creator / wardrobe editor. Live 3D preview on the left, tabbed options on the right.
## Built generically from CharacterModel.OPTIONS (Player team), so new clothing shows up automatically.
## mode "create": Name tab + Create button.  mode "wardrobe": no name editing, Save button.
## Emits confirmed(name, appearance) / cancelled. The owner persists the result.

signal confirmed(name: String, appearance: Dictionary)
signal cancelled

const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")   # facecustom (preload: no class-cache dependency)
const BodyTypes := preload("res://assets/custom/characters/v2/body_types.gd")   # SPEC v25: Masculine / Feminine body (Character Body lead)
const MODEL_SCRIPT := "res://src/player/character_model.gd"
const COLOUR_WORDS := ["color", "colour", "tint", "palette"]
const FACE_TAB_COLOURS := ["skin", "eye_color"]   # shown on the Face tab (facecustom) instead of Colours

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
	left.size_flags_stretch_ratio = 0.9 if mode == "create" else 0.62   # wardrobe (AD r76): more room so the tabs fit one line
	left.add_theme_stylebox_override("panel", UiStyle.box(Color("fffbf2"), 26, Color("efdfc2"), 3, 6, 6))
	add_child(left)
	var lv := VBoxContainer.new()
	left.add_child(lv)
	preview = UiCharacterPreview.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.custom_minimum_size = Vector2(360, 420) if mode == "create" else Vector2(300, 300)   # wardrobe must fit 1280x720 (P41)
	lv.add_child(preview)
	var anims := UiStyle.hbox(10)
	anims.alignment = BoxContainer.ALIGNMENT_CENTER
	var idle := UiStyle.button("Idle", "")
	idle.pressed.connect(func(): preview.play_idle())
	var cheer := UiStyle.button("Cheer!", "")      # one accent colour per screen (AD r76): green for the main action only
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
	_tab_bar.add_theme_constant_override("h_separation", 2 if mode != "create" else 8)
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
	var rnd := UiStyle.button("Randomise all", "")
	rnd.pressed.connect(randomise_all)
	foot.add_child(rnd)
	foot.add_child(UiStyle.expander())
	var back := UiStyle.button("Back" if mode == "create" else "Cancel", "")
	back.pressed.connect(func(): cancelled.emit())
	foot.add_child(back)
	_confirm_btn = UiStyle.button("Create!" if mode == "create" else "Wear this look", "PrimaryButton", 170)
	_confirm_btn.pressed.connect(_on_confirm)
	foot.add_child(_confirm_btn)
	_build_tabs()
	_title.text = "Create your villager" if mode == "create" else "Choose your look"
	_title.visible = mode == "create"   # the wardrobe window already says "Wardrobe" (saves height for the outfit slots)
	preview.set_appearance(appearance)
	_select_tab("name" if mode == "create" else (String(_parts[0].key) if _parts.size() > 0 else "colours"))

## Rebuilds the current tab (after setup() loaded a new appearance, e.g. a saved outfit in the wardrobe).
func refresh_tab() -> void:
	if _current_tab != "": _select_tab(_current_tab)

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
		var can_hide: bool = _model_script != null and _model_script.get_script_constant_map().has("CREATOR_HIDDEN")
		for e in list:
			var eid := String(e.get("id", "")) if e is Dictionary else str(e)
			if can_hide and bool(_model_script.call("creator_hidden", key, eid)): continue   # e.g. straw hat until it is fixed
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
	if _face_enabled():
		_add_tab("face", "Face")
		_add_tab("makeup", "Makeup")
	_add_tab("colours", "Colours")

func _add_tab(key: String, text: String) -> void:
	var b := UiStyle.button(text, "TabButton")
	b.toggle_mode = true
	b.button_group = _tab_group
	if mode != "create":   # wardrobe: compact tabs so all of them sit on one line (AD r76)
		b.add_theme_font_size_override("font_size", UiStyle.SMALL)
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			var sb: StyleBox = b.get_theme_stylebox(st, "TabButton").duplicate()
			sb.content_margin_left = UiStyle.SP_2
			sb.content_margin_right = UiStyle.SP_2
			b.add_theme_stylebox_override(st, sb)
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
	if preview: preview.focus_face(key in ["face", "makeup"])
	if key == "name":
		_build_name_tab()
	elif key == "face":
		_build_face_tab()
	elif key == "makeup":
		_build_makeup_tab()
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

## SPEC v25 (Character Body lead): the Body tab is "Body type: Masculine / Feminine" + "Build: Slim / Sturdy / Elder".
## appearance.body = "<build>" (feminine) or "<build>_m" (masculine); old saves are feminine at their build.
func _build_body_tab(p: Dictionary) -> void:
	var cur := String(appearance.get("body", "slim"))
	var ids: Array = p.options.map(func(o): return String(o.id))
	_section("Body type")
	var tg := GridContainer.new()
	tg.columns = 2
	tg.add_theme_constant_override("h_separation", 10)
	var tgroup := ButtonGroup.new()
	for t in BodyTypes.TYPES:
		if not ids.has(BodyTypes.body_id(BodyTypes.base_build(cur), t)): continue
		var b := Button.new()
		b.theme_type_variation = "RowButton"
		b.text = BodyTypes.TYPE_LABELS[t]
		b.toggle_mode = true
		b.button_group = tgroup
		b.custom_minimum_size = Vector2(150, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = BodyTypes.type_of(cur) == t
		var tt: String = t
		b.pressed.connect(func():
			appearance = BodyTypes.switch_type(appearance, tt)
			_normalize_face()
			preview.set_appearance(appearance)
			_select_tab(p.key))
		tg.add_child(b)
	_content_box.add_child(tg)
	_section("Build")
	var bg := GridContainer.new()
	bg.columns = 3
	bg.add_theme_constant_override("h_separation", 10)
	var bgroup := ButtonGroup.new()
	for build in BodyTypes.PLAYER_BUILDS:
		var bid := BodyTypes.body_id(build, BodyTypes.type_of(cur))
		if not ids.has(bid): continue
		var b := Button.new()
		b.theme_type_variation = "RowButton"
		b.text = BodyTypes.BUILD_LABELS.get(build, build.capitalize())
		b.toggle_mode = true
		b.button_group = bgroup
		b.custom_minimum_size = Vector2(120, 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.button_pressed = cur == bid
		b.pressed.connect(func(): _set_value("body", bid))
		bg.add_child(b)
	_content_box.add_child(bg)
	var tip := UiStyle.label("Every outfit comes in a version made for each body type.", 16, UiStyle.INK_SOFT, "text")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_content_box.add_child(tip)

func _build_part_tab(p: Dictionary) -> void:
	if p.key == "body" and p.options.any(func(o): return BodyTypes.is_masc(String(o.id))):
		_build_body_tab(p)
		return
	_section(p.label)
	if p.options.is_empty(): return
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var group := ButtonGroup.new()
	var cur = appearance.get(p.key, null)
	if cur == null and p.options.size() > 0: cur = p.options[0].id
	var body := String(appearance.get("body", "slim"))
	for o in p.options:
		# SPEC v25: a feminine cut still waiting for its designed masculine counterpart is not offered on a masculine body
		if p.key in BodyTypes.GARMENT_CATEGORIES and str(o.id) != str(cur) and not BodyTypes.offered(p.key, str(o.id), body): continue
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
			if _face_enabled() and String(c.key) in FACE_TAB_COLOURS: continue
			_content_box.add_child(UiStyle.spacer(4))
			_colour_row(c)
	if p.key == "hair" and _face_enabled():
		_build_hair_two_tone()

func _build_colour_tab() -> void:
	if _colours.is_empty():
		_section("Colours")
		var l := UiStyle.label("Colour options will appear here once the wardrobe is stocked.", 17, UiStyle.INK_SOFT, "text")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content_box.add_child(l)
		return
	for c in _colours:
		if _face_enabled() and String(c.key) in FACE_TAB_COLOURS: continue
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
	if key == "body": _normalize_face()           # switching to/from the child body re-applies the child defaults
	preview.set_appearance(appearance)

## facecustom (AD round 65): children get no makeup unless the player adds it on the child body themselves.
func _normalize_face() -> void:
	if not _face_enabled(): return
	appearance["face"] = FaceStyle.sanitize(appearance.get("face", {}), FaceStyle.is_child_look(appearance))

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
	_normalize_face()
	preview.set_appearance(appearance)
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

# ------------------------------------------------------------------ Face / Makeup tabs (facecustom: kits/facestyle/face_style.gd)
func _face_enabled() -> bool:
	return _model_script != null and _model_script.get_script_constant_map().has("HUMANOID_SKIN") \
		and bool(_model_script.call("humanoid_available"))

func _face() -> Dictionary:
	var f = appearance.get("face", null)
	if not (f is Dictionary):
		f = FaceStyle.sanitize({})
		appearance["face"] = f
	return f

func _set_face(key: String, v) -> void:
	var f := _face()
	f[key] = v
	if FaceStyle.is_child_look(appearance) and key in FaceStyle.MAKEUP_KEYS: f["child_makeup"] = true   # the player chose makeup for this child
	f["preset"] = ""
	preview.set_appearance(appearance)

func _sub(text: String) -> void:
	_content_box.add_child(UiStyle.spacer(2))
	_content_box.add_child(UiStyle.label(text, 18, UiStyle.INK, "head"))

func _choice_grid(key: String, cols: int = 4, ids: Array = []) -> void:
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var group := ButtonGroup.new()
	var cur := String(_face().get(key, ""))
	for o in FaceStyle.OPTIONS[key]:
		if not ids.is_empty() and not o[0] in ids: continue
		var b := Button.new()
		b.theme_type_variation = "RowButton"
		b.text = o[1]
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(108, 46)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.button_pressed = cur == o[0]
		var id: String = o[0]
		b.pressed.connect(func(): _set_face(key, id))
		grid.add_child(b)
	_content_box.add_child(grid)

## Swatch row. get_cur() -> current hex ("" = auto); pick(hex). auto_label adds an "Auto" chip first.
func _swatches(list: Array, get_cur: Callable, pick: Callable, auto_label: String = "") -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	var cur := String(get_cur.call())
	if auto_label != "":
		var a := UiStyle.button(auto_label, "")
		a.toggle_mode = true
		a.button_pressed = cur == ""
		a.custom_minimum_size = Vector2(0, 40)
		a.pressed.connect(func():
			pick.call("")
			for s in flow.get_children():
				if s is UiSwatch: s.selected = false
				elif s is Button: s.button_pressed = true)
		flow.add_child(a)
	for e in list:
		var sw := UiSwatch.new()
		sw.custom_minimum_size = Vector2(48, 48)
		sw.color = Color.html(e[0])
		sw.tooltip_text = e[1]
		sw.selected = cur != "" and Color.html(cur).is_equal_approx(sw.color)
		var hex: String = e[0]
		sw.pressed.connect(func():
			pick.call(hex)
			for s in flow.get_children():
				if s is UiSwatch: s.selected = s == sw
				elif s is Button: s.button_pressed = false)
		flow.add_child(sw)
	_content_box.add_child(flow)

func _face_swatches(key: String, list: Array, auto_label: String = "") -> void:
	_swatches(list, func(): return _face().get(key, ""), func(h): _set_face(key, h), auto_label)

func _slider(text: String, key: String, lo: float = 0.0, hi: float = 1.0) -> void:
	var row := UiStyle.hbox(12)
	var l := UiStyle.label(text, 16, UiStyle.INK_SOFT, "text")
	l.custom_minimum_size = Vector2(120, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01
	s.value = float(_face().get(key, 0.0))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(v): _set_face(key, v))
	row.add_child(s)
	_content_box.add_child(row)

func _build_face_tab() -> void:
	var f := _face()
	_section("Start from a look")
	var pg := GridContainer.new()
	pg.columns = 4
	pg.add_theme_constant_override("h_separation", 8)
	pg.add_theme_constant_override("v_separation", 8)
	for p in BodyTypes.face_presets(String(appearance.get("body", "slim"))):   # masculine faces first on a masculine body
		var b := UiStyle.button(p.label, "AccentButton" if f.get("preset", "") == p.id else "")
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var id: String = p.id
		b.pressed.connect(func():
			appearance = BodyTypes.with_face_preset(appearance, id)
			preview.set_appearance(appearance)
			_select_tab("face"))
		pg.add_child(b)
	_content_box.add_child(pg)
	var rnd := UiStyle.button("Randomise face", "SkyButton")
	rnd.pressed.connect(func():
		var nf := FaceStyle.random_face(FaceStyle.is_masc_look(appearance))
		for k in ["hair_pattern", "hair_color2", "hair_blend"]: nf[k] = f.get(k, nf[k])
		nf["child_makeup"] = false
		appearance["face"] = FaceStyle.sanitize(nf, FaceStyle.is_child_look(appearance))
		appearance["skin"] = FaceStyle.random_skin()
		appearance["eye_color"] = FaceStyle.EYE_COLOURS.pick_random()[0]
		preview.set_appearance(appearance)
		_select_tab("face"))
	_content_box.add_child(rnd)
	_section("Skin tone")
	var skin_get := func(): return String(appearance.get("skin", ""))
	var skin_set := func(h):
		appearance["skin"] = h
		_face()["preset"] = ""
		preview.set_appearance(appearance)
	_swatches(FaceStyle.SKIN_TONES, skin_get, skin_set)
	_sub("Fantasy")
	_swatches(FaceStyle.SKIN_FANTASY, skin_get, skin_set)
	_section("Eyes")
	_choice_grid("eye_shape")
	_slider("Eye size", "eye_size", -1.0, 1.0)
	_sub("Eye colour")
	_swatches(FaceStyle.EYE_COLOURS, func(): return String(appearance.get("eye_color", "")), func(h):
		appearance["eye_color"] = h
		preview.set_appearance(appearance))
	var het := CheckButton.new()
	het.text = "Two different eye colours"
	het.button_pressed = String(f.get("eye_color2", "")) != ""
	het.toggled.connect(func(on):
		_set_face("eye_color2", FaceStyle.EYE_COLOURS[13][0] if on else "")
		_select_tab("face"))
	_content_box.add_child(het)
	if String(f.get("eye_color2", "")) != "":
		_sub("Second eye")
		_face_swatches("eye_color2", FaceStyle.EYE_COLOURS)
	_sub("Pupils")
	_choice_grid("pupil_style", 5)
	_slider("Pupil size", "pupil")
	_slider("Sparkle", "sparkle")
	_section("Brows")
	_choice_grid("brow")
	_sub("Brow colour")
	_face_swatches("brow_color", FaceStyle.HAIR_COLOURS.slice(0, 24), "Match hair")
	_slider("Thickness", "brow_thick")
	_slider("Strength", "brow_opacity")
	_section("Lashes")
	_choice_grid("lashes")
	_section("Facial hair")          # SPEC v25 (Face Artist): stubble / beard shadow, any body
	_choice_grid("stubble", 4)
	_slider("Stubble", "stubble_amt")
	_face_swatches("stubble_color", FaceStyle.HAIR_COLOURS.slice(0, 24), "Match hair")
	_section("Freckles & marks")
	_choice_grid("freckles", 5)
	_slider("Freckles", "freckle_amt")
	_sub("Beauty mark")
	_choice_grid("mark")
	_section("Expression")
	_choice_grid("expression", 3)
	# face / nose / mouth shapes appear when the head carries the eye/face kit's shape keys
	for fam in FaceStyle.SK_FAMILIES:
		if preview.model and FaceStyle.has_shape_family(preview.model, FaceStyle.SK_FAMILIES[fam]):
			_section({"face_shape": "Face shape", "nose": "Nose", "mouth": "Mouth"}[fam])
			_choice_grid(fam)

func _build_makeup_tab() -> void:
	var f := _face()
	_section("Eyeshadow")
	_choice_grid("shadow")
	_face_swatches("shadow_color", FaceStyle.SHADOW_COLOURS)
	if String(f.get("shadow", "")) in ["cut_crease", "halo", "gradient"]:
		_sub("Second colour")
		_face_swatches("shadow_color2", FaceStyle.SHADOW_COLOURS)
	_slider("Amount", "shadow_amt")
	_slider("Shimmer", "shimmer")
	_section("Eyeliner")
	_choice_grid("liner", 3)
	_face_swatches("liner_color", FaceStyle.LINER_COLOURS)
	_slider("Thickness", "liner_thick")
	_sub("Lash colour")
	_face_swatches("lash_color", FaceStyle.LINER_COLOURS, "Match liner")
	_section("Lips")
	var lip_get := func(): return String(_face().get("lip_color", "")) if float(_face().get("lip_amt", 0.0)) > 0.0 else ""
	var lip_pick := func(h):
		if h == "":
			_set_face("lip_amt", 0.0)
		else:
			if float(_face().get("lip_amt", 0.0)) <= 0.0: _face()["lip_amt"] = 0.6
			_set_face("lip_color", h)
		_select_tab("makeup")
	_swatches(FaceStyle.LIP_COLOURS, lip_get, lip_pick, "Bare")
	_slider("Colour", "lip_amt")
	_slider("Matte → Gloss", "lip_gloss")
	_choice_grid("lip_style")
	_section("Blush")
	_choice_grid("blush", 5)
	_face_swatches("blush_color", FaceStyle.BLUSH_COLOURS, "Natural")
	_slider("Amount", "blush_amt")
	_section("Face paint")
	_choice_grid("paint")
	_face_swatches("paint_color", FaceStyle.SHADOW_COLOURS + FaceStyle.LIP_COLOURS.slice(20, 24))
	var clear := UiStyle.button("Clear makeup", "")
	clear.pressed.connect(func():
		var d := FaceStyle.default_face()
		var cur := _face()
		for k in ["shadow", "liner", "lip_amt", "blush", "blush_amt", "paint", "shimmer"]: cur[k] = d[k]
		cur["liner"] = "tight"
		cur["preset"] = ""
		cur["child_makeup"] = false
		_normalize_face()
		preview.set_appearance(appearance)
		_select_tab("makeup"))
	_content_box.add_child(UiStyle.spacer(6))
	_content_box.add_child(clear)

func _build_hair_two_tone() -> void:
	_content_box.add_child(UiStyle.spacer(4))
	_sub("Two-tone")
	_choice_grid("hair_pattern", 3)
	_face_swatches("hair_color2", FaceStyle.HAIR_COLOURS)
	_slider("Blend", "hair_blend")
