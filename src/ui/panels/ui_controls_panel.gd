class_name UiControlsPanel
extends UiPanel
## Controls cheat-sheet. Shown automatically the first time you play (settings [ui] seen_controls).

const KEYS := [
	[["W", "A", "S", "D"], "Move"], [["Shift"], "Sprint"], [["Space"], "Jump"],
	[["E", "Click"], "Interact / use tool"], [["1", "–", "9"], "Pick hotbar slot"], [["Tab"], "Bag"],
	[["K"], "Skills"], [["B"], "Build on your plot"], [["Enter"], "Chat"],
	[["G"], "Wave"], [["X"], "Sit"], [["F"], "Fishing journal"], [["Q"], "Change bait (rod held)"],
	[["J"], "Quest journal"], [["N"], "Collection journal"], [["M"], "Map (grid)"], [["P"], "Photo mode"], [["Esc"], "Menu"], [["RMB"], "Orbit camera"],
]

const BUILD_KEYS := [
	[["LMB"], "Place / carry & drop"], [["R"], "Turn 90°"], [["Wheel"], "Fine turn (Shift = 1°)"],
	[["Ctrl"], "Aim: point at an object to move it"], [["Z"], "Grid ⇄ Free placement"], [["X", "RMB"], "Pick up"],
	[["Esc", "B"], "Leave build mode"],
]

func _init() -> void:
	super()
	title = "How to Play"
	window_size = Vector2(900, 0)

func _build() -> void:
	var intro := UiStyle.label("Welcome to the valley! Here's everything you need:", 19, UiStyle.INK_SOFT, "text")
	win.body.add_child(intro)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 12)
	win.body.add_child(grid)
	for k in KEYS:
		var row := UiStyle.hbox(6)
		row.custom_minimum_size.x = 380
		var keys := UiStyle.hbox(4)
		keys.custom_minimum_size.x = 170
		for cap in k[0]:
			if cap == "–":
				keys.add_child(UiStyle.label("–", 18, UiStyle.INK_SOFT, "bold"))
			else:
				keys.add_child(UiStyle.key_cap(cap, 17))
		row.add_child(keys)
		row.add_child(UiStyle.label(k[1], 19, UiStyle.INK, "body"))
		grid.add_child(row)
	win.body.add_child(UiStyle.label("Build mode", 20, UiStyle.INK, "head"))
	var bgrid := GridContainer.new()
	bgrid.columns = 2
	bgrid.add_theme_constant_override("h_separation", 40)
	bgrid.add_theme_constant_override("v_separation", 10)
	win.body.add_child(bgrid)
	for k in BUILD_KEYS:
		var brow := UiStyle.hbox(6)
		brow.custom_minimum_size.x = 380
		var bkeys := UiStyle.hbox(4)
		bkeys.custom_minimum_size.x = 170
		for cap in k[0]: bkeys.add_child(UiStyle.key_cap(cap, 16))
		brow.add_child(bkeys)
		brow.add_child(UiStyle.label(k[1], 18, UiStyle.INK, "body"))
		bgrid.add_child(brow)
	var ok := UiStyle.button("Let's go!", "PrimaryButton", 220)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ok.pressed.connect(func(): close_requested.emit())
	win.body.add_child(UiStyle.spacer(4))
	win.body.add_child(ok)

func refresh() -> void:
	UiSettings.set_value("ui", "seen_controls", true, false)
	UiSettings.save()
