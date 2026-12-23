class_name ProgressionPanel
extends UiPanel
## HUD panel "codex" / "accomplishments" (SPEC v24). Hosts CodexView and AccomplishmentsView as two tabs until
## the v18 character hub embeds the views directly. data: {tab: "codex"|"accomplishments", category, section}

var _tabs: HBoxContainer
var _codex: CodexView
var _acc: AccomplishmentsView
var _tab := "codex"

func _init() -> void:
	super()
	title = "Codex & Accomplishments"
	window_size = Vector2(1120, 680)

func _build() -> void:
	_tabs = UiStyle.hbox(UiStyle.SP_1)
	win.body.add_child(_tabs)
	_codex = CodexView.new()
	win.body.add_child(_codex)
	_acc = AccomplishmentsView.new()
	win.body.add_child(_acc)

func open(p_data: Dictionary) -> void:
	var t := String(p_data.get("tab", ""))
	if t == "": t = "accomplishments" if panel_name == "accomplishments" else "codex"
	_tab = t
	super(p_data)

func refresh() -> void:
	if _tabs == null: return
	UiStyle.clear(_tabs)
	for t in [["codex", "Unlock Codex"], ["accomplishments", "Accomplishments"]]:
		var b := UiStyle.button(String(t[1]), "TabButton")
		b.toggle_mode = true
		b.button_pressed = _tab == t[0]
		b.add_theme_font_size_override("font_size", UiStyle.type_size(UiStyle.BODY))
		var id := String(t[0])
		b.pressed.connect(func():
			_tab = id
			UiStyle.sfx("ui_tab")
			refresh.call_deferred())
		_tabs.add_child(b)
	_codex.visible = _tab == "codex"
	_acc.visible = _tab == "accomplishments"
	if data.has("category") and _tab == "codex": _codex.set_category(String(data.category))
	elif _tab == "codex": _codex.refresh()
	if data.has("section") and _tab == "accomplishments": _acc.set_section(String(data.section))
	elif _tab == "accomplishments": _acc.refresh()
	data.erase("category")
	data.erase("section")
