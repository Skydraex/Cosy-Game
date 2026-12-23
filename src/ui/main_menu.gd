extends Node
## Main menu flow: Title -> Characters (select / create / delete) -> World (solo / host / join) -> Main.
## Loaded by scenes/main.gd (MENU_SCENE). Main calls show_message(text) for connection errors.

const START_KIT := "res://src/gameplay/starting_kit.gd"

var backdrop: UiMenuBackdrop
var layer: CanvasLayer
var root: Control
var screens := {}
var current := ""
var _loading: Control
var _loading_label: Label
var _char_list: VBoxContainer
var _char_preview: UiCharacterPreview
var _char_info: Label
var _char_play: Button
var _char_delete: Button
var _selected_char := ""
var _creator_holder: Control
var _world_mode := "solo"
var _world_body: VBoxContainer
var _world_hello: Label
var _mode_group := ButtonGroup.new()
var _selected_world := ""
var _new_world_edit: LineEdit
var _address_edit: LineEdit

func _ready() -> void:
	UiSettings.apply_all()
	var audio := "res://src/audio/audio.gd"
	if ResourceLoader.exists(audio):
		var a = load(audio)
		if a and a.has_method("music_auto"): a.call("music_auto")
	backdrop = UiMenuBackdrop.new()
	add_child(backdrop)
	layer = CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var vignette := TextureRect.new()
	vignette.texture = _vignette_tex()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vignette)
	_build_title()
	_build_chars()
	_build_creator_screen()
	_build_world()
	_build_settings()
	_build_loading()
	get_tree().node_added.connect(_on_node_added)
	UiStyle.juice_all(root)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_screen("title")

func _on_node_added(n: Node) -> void:
	UiStyle.maybe_juice(root, n)

func _vignette_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0.2, 0.1, 0.03, 0.42))
	g.set_offset(0, 0.45)
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.45)
	t.fill_to = Vector2(1.1, 1.1)
	return t

# ------------------------------------------------------------------ screens
func _screen(key: String) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = false
	root.add_child(c)
	screens[key] = c
	return c

func show_screen(key: String) -> void:
	var old: String = current
	current = key
	for k in screens:
		var s: Control = screens[k]
		if k == key:
			s.visible = true
			s.modulate.a = 0.0
			s.position = Vector2(0, 18)
			var tw := s.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(s, "modulate:a", 1.0, 0.28)
			tw.tween_property(s, "position", Vector2.ZERO, 0.32)
		elif k == old and s.visible:
			var tw2 := s.create_tween()
			tw2.tween_property(s, "modulate:a", 0.0, 0.15)
			tw2.tween_callback(s.hide)
		else:
			s.visible = false
	# backdrop camera frames differently per screen
	if backdrop:
		backdrop.orbit_speed = 0.035 if key == "title" else 0.018
	match key:
		"chars": _refresh_chars()
		"world": _refresh_world()
	_focus_first.call_deferred(screens[key])

func _focus_first(s: Control) -> void:
	var f := UiStyle.first_focusable(s)
	if f: f.grab_focus()

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and (_loading == null or not _loading.visible):
		match current:
			"chars", "settings": show_screen("title")
			"creator": show_screen("chars")
			"world": show_screen("chars")
			_: return
		get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ title
func _build_title() -> void:
	var s := _screen("title")
	var v := UiStyle.vbox(18)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	s.add_child(v)
	var logo := UiTitleLogo.new()
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(logo)
	v.add_child(UiStyle.spacer(26))
	var col := UiStyle.vbox(14)
	col.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.custom_minimum_size.x = 360
	v.add_child(col)
	var play := UiStyle.button("Play", "BigButton")
	play.pressed.connect(func(): show_screen("chars"))
	col.add_child(play)
	var settings := UiStyle.button("Settings", "BigCreamButton")
	settings.pressed.connect(func(): show_screen("settings"))
	col.add_child(settings)
	var quit := UiStyle.button("Quit", "BigCreamButton")
	quit.pressed.connect(func(): get_tree().quit())
	col.add_child(quit)
	v.add_child(UiStyle.spacer(70))
	var ver := UiStyle.label("v%s  •  Early build" % ProjectSettings.get_setting("application/config/version", "0.1"), 16, Color(1, 1, 1, 0.9), "bold")
	UiStyle.outlined(ver, Color(UiStyle.WOOD_DARK, 0.8), 5)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE, 24)
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	s.add_child(ver)
	var credit := UiStyle.label("Art: KayKit by Kay Lousberg (CC0)  •  Fonts: Fredoka & Nunito (OFL)", 15, Color(1, 1, 1, 0.85), "bold")
	UiStyle.outlined(credit, Color(UiStyle.WOOD_DARK, 0.8), 5)
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 24)
	credit.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	credit.grow_vertical = Control.GROW_DIRECTION_BEGIN
	s.add_child(credit)

# ------------------------------------------------------------------ characters
func _page_frame(s: Control, title: String, min_size: Vector2) -> UiWindow:
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]: m.add_theme_constant_override("margin_" + side, 70)
	m.add_theme_constant_override("margin_top", 46)
	m.add_theme_constant_override("margin_bottom", 40)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.add_child(m)
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(c)
	var w := UiWindow.new(title, true, min_size)
	c.add_child(w)
	return w

func _build_chars() -> void:
	var s := _screen("chars")
	var w := _page_frame(s, "Your Villagers", Vector2(1180, 700))
	w.close_requested.connect(func(): show_screen("title"))
	var h := UiStyle.hbox(22)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	w.body.add_child(h)
	# list
	var left := UiStyle.vbox(12)
	left.custom_minimum_size.x = 420
	h.add_child(left)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inset.add_child(sc)
	_char_list = UiStyle.vbox(10)
	_char_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_char_list)
	var new_btn := UiStyle.button("+  New villager", "AccentButton")
	new_btn.pressed.connect(open_creator)
	left.add_child(new_btn)
	# preview + actions
	var right := UiStyle.vbox(12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	var pv := PanelContainer.new()
	pv.add_theme_stylebox_override("panel", UiStyle.box(Color("fffbf2"), 24, Color("efdfc2"), 3, 0, 6))
	pv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(pv)
	_char_preview = UiCharacterPreview.new()
	_char_preview.custom_minimum_size = Vector2(420, 400)
	pv.add_child(_char_preview)
	_char_info = UiStyle.label("", 18, UiStyle.INK_SOFT, "text")
	_char_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(_char_info)
	var acts := UiStyle.hbox(12)
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	right.add_child(acts)
	_char_delete = UiStyle.button("Delete", "DangerButton", 130)
	_char_delete.pressed.connect(_confirm_delete)
	acts.add_child(_char_delete)
	_char_play = UiStyle.button("Play", "PrimaryButton", 240)
	_char_play.pressed.connect(_choose_character)
	acts.add_child(_char_play)

func _read_char(name: String) -> Dictionary:
	var p := "user://characters/%s.json" % name.validate_filename()
	if not FileAccess.file_exists(p): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	return d if d is Dictionary else {}

func _refresh_chars() -> void:
	UiStyle.clear(_char_list)
	var names := GameState.list_characters()
	var group := ButtonGroup.new()
	if names.is_empty():
		var empty := UiStyle.label("No villagers yet!\nCreate one to start your life in the valley.", 19, UiStyle.INK_SOFT, "text")
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size = Vector2(360, 120)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_char_list.add_child(empty)
		_select_char("")
		return
	var first := ""
	for n in names:
		var d := _read_char(n)
		var b := Button.new()
		b.theme_type_variation = "RowButton"
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(0, 74)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var inner := UiStyle.vbox(0)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
		inner.offset_left = 18
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		var nl := UiStyle.label(n, 22, UiStyle.INK, "head")
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(nl)
		var sub := UiStyle.label(_char_summary(d), 15, UiStyle.INK_SOFT, "text")
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(sub)
		b.add_child(inner)
		b.set_meta("char", n)
		b.pressed.connect(_select_char.bind(n))
		b.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.double_click: _choose_character())
		_char_list.add_child(b)
		if first == "": first = n
	var pick := _selected_char if _selected_char in names else first
	_select_char(pick)

func _char_summary(d: Dictionary) -> String:
	var skills: Dictionary = d.get("skills", {})
	var total := 0
	for k in Skills.SKILLS:
		var xp := int(skills.get(k, 0))
		var l := 1
		while l < Skills.MAX_LEVEL and xp >= Skills.xp_for_level(l + 1): l += 1
		total += l
	var coins := int(d.get("inventory", {}).get("coins", 0))
	return "Total level %d  •  %s coins" % [total, UiStyle.format_num(coins)]

func _select_char(n: String) -> void:
	_selected_char = n
	for b in _char_list.get_children():
		if b is Button: b.set_pressed_no_signal(b.get_meta("char", "") == n)
	_char_play.disabled = n == ""
	_char_delete.disabled = n == ""
	_char_play.text = "Play as %s" % n.get_slice(" ", 0) if n != "" else "Play"
	if n == "":
		_char_info.text = ""
		_char_preview.set_appearance({})
		return
	var d := _read_char(n)
	_char_preview.set_appearance(d.get("profile", {}).get("appearance", {}))
	_char_info.text = _char_summary(d)

func _confirm_delete() -> void:
	if _selected_char == "": return
	var name := _selected_char
	var d := UiDialog.open(root, "Say goodbye?", "Delete %s for good? Their bag, coins and skills will be lost. This can't be undone." % name,
		[["Keep", ""], ["Delete", "DangerButton"]])
	var i: int = await d.chosen
	if i == 1:
		GameState.delete_character(name)
		_selected_char = ""
		_refresh_chars()

func _choose_character() -> void:
	if _selected_char == "": return
	if GameState.load_character(_selected_char):
		show_screen("world")
	else:
		show_message("Couldn't load %s's save file." % _selected_char)

# ------------------------------------------------------------------ creator
func _build_creator_screen() -> void:
	var s := _screen("creator")
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]: m.add_theme_constant_override("margin_" + side, 70)
	m.add_theme_constant_override("margin_top", 46)
	m.add_theme_constant_override("margin_bottom", 40)
	s.add_child(m)
	var w := UiWindow.new("New Villager", true)
	m.add_child(w)
	w.close_requested.connect(func(): show_screen("chars"))
	_creator_holder = w.body

func open_creator() -> void:
	UiStyle.clear(_creator_holder)
	var ed := UiCharacterEditor.new("create")
	ed.taken_names = GameState.list_characters()
	ed.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_creator_holder.add_child(ed)
	ed.cancelled.connect(func(): show_screen("chars"))
	ed.confirmed.connect(_on_created)
	show_screen("creator")

func _on_created(n: String, appearance: Dictionary) -> void:
	GameState.profile = {"name": n, "appearance": appearance}
	GameState.last_position = Vector3.ZERO
	Inventory.clear()
	Skills.reset()
	if ResourceLoader.exists(START_KIT):
		var kit = load(START_KIT)
		if kit and kit.has_method("give"): kit.give()
	GameState.save_character()
	_selected_char = n
	show_screen("world")

# ------------------------------------------------------------------ world (solo / host / join)
func _build_world() -> void:
	var s := _screen("world")
	var w := _page_frame(s, "Into the Valley", Vector2(1180, 700))
	w.close_requested.connect(func(): show_screen("chars"))
	_world_hello = UiStyle.label("", 26, UiStyle.INK, "head")
	w.body.add_child(_world_hello)
	var h := UiStyle.hbox(22)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	w.body.add_child(h)
	var modes := UiStyle.vbox(14)
	modes.custom_minimum_size.x = 380
	h.add_child(modes)
	_mode_card(modes, "solo", "Play solo", "Your own private valley.", UiStyle.LEAF)
	_mode_card(modes, "host", "Host co-op", "Open your valley so friends can join you.", UiStyle.GOLD)
	_mode_card(modes, "join", "Join a friend", "Visit a friend's valley by address.", UiStyle.SKY)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(inset)
	_world_body = UiStyle.vbox(12)
	inset.add_child(_world_body)

func _mode_card(parent: VBoxContainer, key: String, title: String, desc: String, col: Color) -> void:
	var b := Button.new()
	b.theme_type_variation = "RowButton"
	b.toggle_mode = true
	b.button_group = _mode_group
	b.custom_minimum_size = Vector2(0, 112)
	b.set_meta("mode", key)
	var inner := UiStyle.hbox(16)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
	b.add_child(inner)
	var dot := UiModeIcon.new()
	dot.kind = key
	dot.color = col
	dot.custom_minimum_size = Vector2(64, 64)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(dot)
	var tv := UiStyle.vbox(2)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tl := UiStyle.label(title, 24, UiStyle.INK, "head")
	var dl := UiStyle.label(desc, 16, UiStyle.INK_SOFT, "text")
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(tl)
	tv.add_child(dl)
	for c in [tl, dl]: c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(tv)
	b.pressed.connect(_set_mode.bind(key))
	parent.add_child(b)

func _set_mode(key: String) -> void:
	_world_mode = key
	for b in _mode_group.get_buttons(): b.set_pressed_no_signal(b.get_meta("mode") == key)
	for c in _world_body.get_children():
		_world_body.remove_child(c)
		c.queue_free()
	if key == "join":
		_build_join()
	else:
		_build_world_picker(key == "host")

func _refresh_world() -> void:
	_world_hello.text = "Where to, %s?" % String(GameState.profile.get("name", "friend"))
	_set_mode(_world_mode)

func _build_world_picker(hosting: bool) -> void:
	if hosting:
		var info := PanelContainer.new()
		info.add_theme_stylebox_override("panel", UiStyle.box(Color("fff4d4"), 14, UiStyle.GOLD, 2, 0, 12))
		var iv := UiStyle.vbox(4)
		info.add_child(iv)
		iv.add_child(UiStyle.label("Friends on your network can join with:", 17, UiStyle.INK, "body"))
		var ips := lan_addresses()
		var addr_text := "  or  ".join(ips) if ips.size() > 0 else "this computer's IP address"
		var al := UiStyle.label("%s   •   port %d" % [addr_text, Net.DEFAULT_PORT], 20, UiStyle.WOOD_DARK, "bold")
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		iv.add_child(al)
		iv.add_child(UiStyle.label("Playing over the internet? Forward UDP port %d on your router." % Net.DEFAULT_PORT, 15, UiStyle.INK_SOFT, "text"))
		_world_body.add_child(info)
	_world_body.add_child(UiStyle.label("Choose a valley", 22, UiStyle.INK, "head"))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_world_body.add_child(sc)
	var list := UiStyle.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(list)
	var group := ButtonGroup.new()
	var worlds := GameState.list_worlds()
	var new_row := UiStyle.hbox(10)
	_new_world_edit = LineEdit.new()
	_new_world_edit.placeholder_text = "New valley name"
	_new_world_edit.max_length = 24
	_new_world_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_new_world_edit.text = _suggest_world_name(worlds)
	_new_world_edit.focus_entered.connect(func(): _pick_world("", list))
	_new_world_edit.text_submitted.connect(func(_t): _start_world(hosting))
	for wname in worlds:
		var b := Button.new()
		b.theme_type_variation = "RowButton"
		b.toggle_mode = true
		b.button_group = group
		b.text = wname
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 54)
		b.set_meta("world", wname)
		b.pressed.connect(_pick_world.bind(wname, list))
		b.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.double_click: _start_world(hosting))
		list.add_child(b)
	if worlds.is_empty():
		var l := UiStyle.label("No saved valleys yet — name a new one below.", 17, UiStyle.INK_SOFT, "text")
		list.add_child(l)
	var nl := UiStyle.label("New valley", 18, UiStyle.INK, "head")
	_world_body.add_child(nl)
	new_row.add_child(_new_world_edit)
	_world_body.add_child(new_row)
	var go := UiStyle.button("Start hosting" if hosting else "Start playing", "PrimaryButton", 260)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	go.pressed.connect(_start_world.bind(hosting))
	_world_body.add_child(go)
	_selected_world = ""
	if worlds.size() > 0:
		_pick_world(worlds[0], list)

func _suggest_world_name(worlds: PackedStringArray) -> String:
	var base := "%s's Valley" % String(GameState.profile.get("name", "My")).get_slice(" ", 0)
	var n := base
	var i := 2
	while n in worlds:
		n = "%s %d" % [base, i]
		i += 1
	return n

func _pick_world(wname: String, list: Control) -> void:
	_selected_world = wname
	for b in list.get_children():
		if b is Button: b.set_pressed_no_signal(b.get_meta("world", "") == wname)

func _start_world(hosting: bool) -> void:
	var load_existing := _selected_world != ""
	var wname := _selected_world
	if not load_existing:
		wname = _new_world_edit.text.strip_edges()
		if wname == "" or wname.validate_filename() != wname:
			show_message("Please give your new valley a name (letters, numbers and spaces).")
			return
		if wname in GameState.list_worlds():
			load_existing = true
	show_loading("Waking up %s…" % wname if load_existing else "Growing %s…" % wname)
	await _two_frames()
	var main := get_node_or_null("/root/Main")
	if main and main.has_method("start_host"):
		main.start_host(hosting, wname, load_existing)
	else:
		hide_loading()
		show_message("Couldn't start the world (Main is missing).")

func _build_join() -> void:
	_world_body.add_child(UiStyle.label("Join a friend's valley", 22, UiStyle.INK, "head"))
	var tip := UiStyle.label("Ask your friend to choose \"Host co-op\" — their screen shows the address to type here.", 17, UiStyle.INK_SOFT, "text")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_world_body.add_child(tip)
	_world_body.add_child(UiStyle.spacer(6))
	_address_edit = LineEdit.new()
	_address_edit.placeholder_text = "e.g. 192.168.1.20"
	_address_edit.text = str(UiSettings.cfg().get_value("net", "last_address", ""))
	_address_edit.text_submitted.connect(func(_t): _join())
	_world_body.add_child(_address_edit)
	_world_body.add_child(UiStyle.label("Port %d is used automatically." % Net.DEFAULT_PORT, 15, UiStyle.INK_SOFT, "text"))
	_world_body.add_child(UiStyle.expander())
	var go := UiStyle.button("Join", "SkyButton", 220)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	go.pressed.connect(_join)
	_world_body.add_child(go)

func _join() -> void:
	var addr := _address_edit.text.strip_edges()
	if addr == "":
		show_message("Type your friend's address first.")
		return
	UiSettings.cfg().set_value("net", "last_address", addr)
	UiSettings.save()
	show_loading("Knocking on %s's door…" % addr)
	await _two_frames()
	var main := get_node_or_null("/root/Main")
	if main and main.has_method("start_join"):
		main.start_join(addr)

func _two_frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

static func lan_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if a.contains(":") or a.begins_with("127.") or a.begins_with("169.254."): continue
		if a.begins_with("192.168.") or a.begins_with("10.") or _is_172_private(a):
			out.insert(0, a)
		else:
			out.append(a)
	return out

static func _is_172_private(a: String) -> bool:
	if not a.begins_with("172."): return false
	var second := a.get_slice(".", 1).to_int()
	return second >= 16 and second <= 31

# ------------------------------------------------------------------ settings
func _build_settings() -> void:
	var s := _screen("settings")
	var w := _page_frame(s, "Settings", Vector2(720, 0))
	w.close_requested.connect(func():
		UiSettings.save()
		show_screen("title"))
	var view := UiSettingsView.new()
	view.done.connect(func(): show_screen("title"))
	w.body.add_child(view)

# ------------------------------------------------------------------ loading + messages
func _build_loading() -> void:
	_loading = Control.new()
	_loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.mouse_filter = Control.MOUSE_FILTER_STOP
	_loading.visible = false
	_loading.z_index = 40
	root.add_child(_loading)
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.09, 0.06, 0.55)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(bg)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading.add_child(c)
	var card := PanelContainer.new()
	card.theme_type_variation = "WindowPanel"
	card.custom_minimum_size = Vector2(460, 0)
	c.add_child(card)
	var v := UiStyle.vbox(14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	var spin := UiSpinner.new()
	spin.custom_minimum_size = Vector2(90, 90)
	spin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(spin)
	_loading_label = UiStyle.label("Loading…", 24, UiStyle.INK, "head")
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_loading_label)
	var tip := UiStyle.label(_random_tip(), 16, UiStyle.INK_SOFT, "text")
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size.x = 400
	tip.name = "Tip"
	v.add_child(tip)

func _random_tip() -> String:
	return [
		"Tip: open the Home Gate by the west road, or press Go home on the map (M), to reach your own home plot.",
		"Tip: press B on your plot to open the build menu.",
		"Tip: cooked food is worth far more than raw crops at the market.",
		"Tip: hold Shift to sprint between biomes.",
		"Tip: the quarry to the north-east hides copper, iron and gold.",
		"Tip: press G to wave at your friends!",
	].pick_random()

func show_loading(text: String) -> void:
	_loading_label.text = text
	var tip: Label = _loading.find_child("Tip", true, false)
	if tip: tip.text = _random_tip()
	_loading.visible = true
	_loading.modulate.a = 0.0
	_loading.create_tween().tween_property(_loading, "modulate:a", 1.0, 0.18)

func hide_loading() -> void:
	if _loading: _loading.visible = false

## Called by /root/Main for connection failures / session-ended reasons.
func show_message(text: String) -> void:
	if not is_node_ready():
		await ready
	hide_loading()
	if text.strip_edges() == "": return
	UiDialog.open(root, "Hmm…", text, [["OK", "PrimaryButton"]])
