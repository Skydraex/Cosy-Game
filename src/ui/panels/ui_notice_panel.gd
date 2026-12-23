class_name UiNoticePanel
extends UiPanel
## Notice board: parchment card showing data.text (BBCode allowed) and an optional data.title.

var _text: RichTextLabel

func _init() -> void:
	super()
	title = "Notice Board"
	window_size = Vector2(820, 560)

func _build() -> void:
	var paper := PanelContainer.new()
	var sb := UiStyle.box(Color("fdf3dc"), 10, Color("e5cfa4"), 2, 4, 26)
	paper.add_theme_stylebox_override("panel", sb)
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(paper)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(sc)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_size_override("normal_font_size", 19)
	_text.add_theme_font_size_override("bold_font_size", 21)
	_text.add_theme_color_override("default_color", UiStyle.INK)
	_text.add_theme_constant_override("line_separation", 6)
	sc.add_child(_text)
	var ok := UiStyle.button("Got it", "PrimaryButton", 180)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_END
	ok.pressed.connect(func(): close_requested.emit())
	win.body.add_child(ok)

func refresh() -> void:
	if _text == null: return
	set_title(String(data.get("title", "Notice Board")))
	var t := String(data.get("text", ""))
	if t == "":
		t = "[b]Welcome to Hearthvale![/b]\n\n• Open the Home Gate (the garden gate beside the west road, just outside the arch) with [E] to reach your own home plot - or press Go home on the map (M), then place soil, till, plant and water.\n• Chop trees in the western forest, mine in the north-east quarry.\n• Fish at the lake, catch bugs in the meadow.\n• Sell goods at the market stall and change clothes at the wardrobe."
	_text.text = t
