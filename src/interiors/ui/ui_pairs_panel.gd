extends UiPanel
## Lantern Pairs at a tavern table (DESIGN v13): card matching against a villager at the table, or the house.

const STEP := 0.85
const COLS := 4
const CARD := Vector2(68, 68)     # UI P41: the whole card stays <= ~620 px tall, so it fits at 125 % UI scale (1280x720 logical)

var game: LanternPairs
var _grid: GridContainer
var _score: Label
var _msg: Label
var _again: Button
var _timer := 0.0
var _miss_t := 0.0
var _opp: Dictionary = {}
var _reported := false

func _init() -> void:
	super()
	title = "Lantern Pairs"
	window_size = Vector2(400, 600)
	dim_alpha = 0.0

func _ready() -> void:
	super()
	TableUi.dock_side(self, 410.0)

var _flip_pos := -1

func _build() -> void:
	var row := UiStyle.vbox(8)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(row)
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_child(_grid)
	var side := UiStyle.vbox(6)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(side)
	_score = Label.new()
	_score.add_theme_font_override("font", UiStyle.font("bold"))
	_score.add_theme_font_size_override("font_size", 18)
	_score.add_theme_color_override("font_color", TableUi.CREAM)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER     # AD r80: centre the text block under the grid
	side.add_child(_score)
	_msg = Label.new()
	_msg.add_theme_font_override("font", UiStyle.font("body"))
	_msg.add_theme_font_size_override("font_size", 16)
	_msg.add_theme_color_override("font_color", Color(TableUi.CREAM, 0.9))
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_msg)
	var rules := Label.new()
	rules.text = "Turn two cards. A pair is yours, go again. Most pairs wins."
	rules.add_theme_font_size_override("font_size", 13)
	rules.add_theme_color_override("font_color", Color(TableUi.CREAM, 0.65))
	rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(rules)
	side.add_child(UiStyle.expander())
	_again = TableUi.big_button("Deal again", Color("5c9a4a"), 170, 50, 20)
	_again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_again.pressed.connect(func(): _new_game())
	side.add_child(_again)
	var leave := Button.new()
	leave.text = "Leave the table"
	leave.flat = true
	leave.focus_mode = Control.FOCUS_NONE
	leave.add_theme_color_override("font_color", Color(TableUi.CREAM, 0.8))
	leave.pressed.connect(func(): close_requested.emit())
	side.add_child(leave)

func open(p_data: Dictionary) -> void:
	super(p_data)
	var m := _mgr()
	if m and m.has_method("pairs_sit"): m.pairs_sit(true)
	_new_game()

func _mgr() -> Node:
	return get_tree().get_first_node_in_group("interiors") if is_inside_tree() else null

func _new_game() -> void:
	game = LanternPairs.new(8)
	_reported = false
	var me := String(GameState.profile.get("name", "You"))
	game.add_player("player", me if me != "" else "You", false)
	var m := _mgr()
	var ops: Array = m.pairs_opponents() if m and m.has_method("pairs_opponents") else []
	_opp = ops[0] if not ops.is_empty() else {"id": "", "name": "Old Wick", "wits": 0.5}
	game.add_player(String(_opp.get("id", "")), String(_opp.get("name", "Villager")), true, float(_opp.get("wits", 0.6)))
	_msg.text = "Your turn."
	_timer = STEP
	_miss_t = 0.0
	_rebuild()

func _rebuild() -> void:
	UiStyle.clear(_grid)
	for i in game.cards.size():
		var b := Button.new()
		b.custom_minimum_size = CARD
		b.focus_mode = Control.FOCUS_NONE
		var up: bool = game.is_face_up(i)
		var mine: bool = game.taken[i] == 0
		var theirs: bool = game.taken[i] > 0
		var face: Color = TableUi.CREAM if up else Color("b8553f")
		var border: Color = TableUi.BRASS if mine else (Color("8fc1e3") if theirs else TableUi.WALNUT)
		var sb := UiStyle.box(face, 12, border, 5 if (mine or theirs) else 3, 4)
		if mine or theirs:
			sb.shadow_color = Color(border, 0.6)
			sb.shadow_size = 8
		for st in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(st, sb)
		if not up:
			var hov := UiStyle.box(Color("c9654d"), 12, TableUi.BRASS, 3, 4)
			b.add_theme_stylebox_override("hover", hov)
		if up:
			var ic := UiItemIcon.new(String(game.cards[i]))
			ic.show_bundle_badge = false
			ic.set_anchors_preset(Control.PRESET_FULL_RECT)
			ic.offset_left = 9; ic.offset_top = 9; ic.offset_right = -9; ic.offset_bottom = -9
			ic.dim = theirs
			b.add_child(ic)
		else:
			# painted card back: a brass lantern on the berry ground
			var back := Control.new()
			back.set_anchors_preset(Control.PRESET_FULL_RECT)
			back.mouse_filter = Control.MOUSE_FILTER_IGNORE
			back.draw.connect(func():
				var c := back.size * 0.5
				back.draw_rect(Rect2(Vector2(7, 7), back.size - Vector2(14, 14)), Color(TableUi.BRASS, 0.55), false, 2.0)
				TableUi.draw_lantern(back, c, 36.0, 0.85, Color("ffcf6a")))
			b.add_child(back)
		b.disabled = up or bool(game.current().get("ai", false)) or game.second != -1
		b.pressed.connect(func(): _on_card(i))
		_grid.add_child(b)
		if i == _flip_pos:      # the card just turned: a quick flip
			b.pivot_offset = CARD * 0.5
			b.scale = Vector2(0.05, 1.0)
			b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flip_pos = -1
	var turn_txt := "" if game.is_over() else ("Your turn" if game.turn == 0 else "%s's turn" % String(game.players[game.turn].name))
	_score.text = "%s\nYou %d  ·  %s %d" % [turn_txt if turn_txt != "" else "Game over", int(game.players[0].pairs), String(game.players[1].name), int(game.players[1].pairs)]
	_again.visible = game.is_over()

func _on_card(i: int) -> void:
	if bool(game.current().get("ai", false)): return
	_flip_pos = i
	_after(game.flip(i), "You")

func _after(ev: String, who: String) -> void:
	match ev:
		"first": pass
		"match":
			_msg.text = "%s found a pair!%s" % [who, "" if game.is_over() else " Go again."]
			UiStyle.sfx("buy")
			TableUi.callout(win, "Pair!", TableUi.BRASS, 40)
			if who == "You":
				var m := _mgr()
				if m and m.has_method("table_react"): m.table_react("match")
		"miss":
			_msg.text = "No match."
			_miss_t = 1.1
			UiStyle.sfx("ui_click")
	_timer = STEP
	_rebuild()
	if game.is_over(): _finish()

func _finish() -> void:
	var w := game.winner()
	_msg.text = "A draw. Well matched!" if w == -1 else ("You win the table!" if w == 0 else "%s wins this one." % String(game.players[w].name))
	var mm := _mgr()
	if mm and mm.has_method("table_flourish"): mm.table_flourish(w == 0)
	if _reported: return
	_reported = true
	var m := _mgr()
	if m and m.has_method("table_game_finished"):
		m.table_game_finished(w == 0, [String(_opp.id)] if String(_opp.get("id", "")) != "" else [], "pairs")

func _process(delta: float) -> void:
	if game == null or not visible or game.is_over(): return
	if _miss_t > 0.0:
		_miss_t -= delta
		if _miss_t <= 0.0:
			game.clear_miss()
			_msg.text = "Your turn." if not bool(game.current().get("ai", false)) else "%s is thinking..." % String(game.current().name)
			_timer = STEP
			_rebuild()
		return
	if not bool(game.current().get("ai", false)): return
	_timer -= delta
	if _timer > 0.0: return
	var pick := game.ai_pick()
	if pick >= 0:
		_flip_pos = pick
		_after(game.flip(pick), String(game.current().name))
