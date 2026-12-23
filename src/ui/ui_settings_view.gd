class_name UiSettingsView
extends VBoxContainer
## Settings form (used by the main menu and the pause menu). Changes apply live and are
## written to user://settings.cfg when the view closes (call commit()).

signal done

var _tabs := ButtonGroup.new()
var _pages := {}
var _page_box: PanelContainer

func _ready() -> void:
	add_theme_constant_override("separation", 14)
	UiSettings.ensure_buses()
	var bar := UiStyle.hbox(8)
	add_child(bar)
	_page_box = PanelContainer.new()
	_page_box.theme_type_variation = "InsetPanel"
	_page_box.custom_minimum_size = Vector2(640, 330)
	add_child(_page_box)
	_add_page(bar, "audio", "Audio", _audio_page())
	_add_page(bar, "video", "Video", _video_page())
	_add_page(bar, "controls", "Controls", _controls_page())
	var foot := UiStyle.hbox(10)
	foot.add_child(UiStyle.expander())
	var ok := UiStyle.button("Done", "PrimaryButton", 160)
	ok.pressed.connect(func():
		commit()
		done.emit())
	foot.add_child(ok)
	add_child(foot)
	_show("audio")

func commit() -> void:
	UiSettings.save()

func _add_page(bar: HBoxContainer, key: String, text: String, page: Control) -> void:
	var b := UiStyle.button(text, "TabButton")
	b.toggle_mode = true
	b.button_group = _tabs
	b.pressed.connect(_show.bind(key))
	b.set_meta("page", key)
	bar.add_child(b)
	_pages[key] = page
	page.visible = false
	_page_box.add_child(page)

func _show(key: String) -> void:
	for k in _pages: _pages[k].visible = k == key
	for b in _tabs.get_buttons(): b.set_pressed_no_signal(b.get_meta("page") == key)

func _page() -> VBoxContainer:
	var v := UiStyle.vbox(14)
	return v

func _row(page: VBoxContainer, text: String, ctrl: Control, value_label: Label = null) -> void:
	var h := UiStyle.hbox(16)
	var l := UiStyle.label(text, 20, UiStyle.INK, "body")
	l.custom_minimum_size.x = 230
	h.add_child(l)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ctrl)
	if value_label:
		value_label.custom_minimum_size.x = 64
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(value_label)
	page.add_child(h)

func _slider(page: VBoxContainer, text: String, section: String, key: String, lo: float, hi: float, step: float, fmt: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(UiSettings.get_value(section, key))
	s.custom_minimum_size = Vector2(260, 30)
	var vl := UiStyle.label(fmt.call(s.value), 18, UiStyle.INK_SOFT, "bold")
	s.value_changed.connect(func(v: float):
		vl.text = fmt.call(v)
		UiSettings.set_value(section, key, v)
		if section == "audio": UiStyle.sfx("ui_click"))
	_row(page, text, s, vl)
	return s

func _toggle(page: VBoxContainer, text: String, section: String, key: String) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = bool(UiSettings.get_value(section, key))
	c.toggled.connect(func(on: bool): UiSettings.set_value(section, key, on))
	var holder := HBoxContainer.new()
	holder.add_child(c)
	_row(page, text, holder)
	return c

func _audio_page() -> Control:
	var p := _page()
	var pct := func(v: float) -> String: return "%d%%" % roundi(v * 100)
	_slider(p, "Master volume", "audio", "master", 0, 1, 0.01, pct)
	_slider(p, "Music", "audio", "music", 0, 1, 0.01, pct)
	_slider(p, "Sound effects", "audio", "sfx", 0, 1, 0.01, pct)
	_slider(p, "Ambience", "audio", "ambience", 0, 1, 0.01, pct)
	return p

func _video_page() -> Control:
	var p := _page()
	_toggle(p, "Fullscreen", "video", "fullscreen")
	_toggle(p, "V-Sync", "video", "vsync")
	# Graphics quality (Rendering, SPEC v26): Auto picks from the GPU; choosing a preset also sets its shadow quality
	var gq := OptionButton.new()
	gq.name = "GraphicsQuality"
	for n in ["Auto", "Low", "Medium", "High", "Ultra"]: gq.add_item(n)
	gq.selected = clampi(int(UiSettings.get_value("video", "quality")) + 1, 0, 4)
	gq.custom_minimum_size.x = 200
	var gqh := HBoxContainer.new()
	gqh.add_child(gq)
	_row(p, "Graphics quality", gqh)
	_slider(p, "Render scale", "video", "render_scale", 0.5, 1.0, 0.05, func(v: float) -> String: return "%d%%" % roundi(v * 100))
	var ob := OptionButton.new()
	for n in ["Off", "Low", "Medium", "High"]: ob.add_item(n)
	ob.selected = clampi(int(UiSettings.get_value("video", "shadows")), 0, 3)
	gq.item_selected.connect(func(i: int):
		var q := i - 1
		UiSettings.set_value("video", "quality", q)
		var rq: GDScript = load("res://src/render/render_quality.gd")
		var pr: int = q if q >= 0 else int(rq.detect_default())
		var shq: int = int((rq.get_preset(pr) as Dictionary).shadow_setting)
		UiSettings.set_value("video", "shadows", shq)
		ob.selected = shq
		UiSettings.save())
	ob.item_selected.connect(func(i: int): UiSettings.set_value("video", "shadows", i))
	var holder := HBoxContainer.new()
	ob.custom_minimum_size.x = 200
	holder.add_child(ob)
	_row(p, "Shadow quality", holder)
	# UI scale (P41): discrete steps, applied at once; every step is checked by tests/ui_overlap_test.gd
	var sc := OptionButton.new()
	sc.name = "UiScale"
	var cur := float(UiSettings.get_value("ui", "scale"))
	for i in UiSettings.UI_SCALES.size():
		var v: float = UiSettings.UI_SCALES[i]
		sc.add_item("%d%%" % roundi(v * 100.0))
		if absf(v - cur) < 0.01: sc.selected = i
	sc.item_selected.connect(func(i: int):
		UiSettings.set_value("ui", "scale", UiSettings.UI_SCALES[i])
		UiSettings.save())
	sc.custom_minimum_size.x = 200
	var sh := HBoxContainer.new()
	sh.add_child(sc)
	_row(p, "UI scale", sh)
	return p

func _controls_page() -> Control:
	var p := _page()
	_slider(p, "Mouse sensitivity", "controls", "mouse_sensitivity", 0.1, 3.0, 0.05, func(v: float) -> String: return "%.2fx" % v)
	_toggle(p, "Invert camera Y", "controls", "invert_y")
	# SPEC v30: Emotes specialist's ready-made rebind row ("Emote wheel (hold) [T] Change"), loaded by path
	var ek := "res://src/emotes/ui/emote_key_row.gd"
	if ResourceLoader.exists(ek):
		var sc = load(ek)
		if sc is GDScript and (sc as GDScript).can_instantiate():
			var row: Control = sc.new()
			row.name = "EmoteKeyRow"
			p.add_child(row)
	var keys := UiStyle.label("WASD move · Shift sprint · Space jump · E / Click interact · 1–9 hotbar · Tab character · K skills · B build · M map · T emotes (hold) · Enter chat · G wave · X sit", 16, UiStyle.INK_SOFT, "text")
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys.custom_minimum_size.x = 560
	p.add_child(UiStyle.spacer(6))
	p.add_child(keys)
	return p
