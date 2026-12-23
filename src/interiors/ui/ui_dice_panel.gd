extends UiPanel
## Lantern Dice at the tavern's games table (P30 polish). Rules: LanternDice (unchanged).
## The panel is a felt side card (AD r73); the seated table camera (InteriorsManager.table_view) shows you, the other players
## and the real dice landing on the baize. The card shows the result, a lantern whose flame grows with the pot, and portraits.

const STEP := 1.05
const ROLL_T := 0.7
const PLAYER_COLS := [Color("ffb04a"), Color("8fc1e3"), Color("c9a2e0"), Color("9fd18b")]

var game: LanternDice
var _plates: VBoxContainer
var _table: Control           # dice + flame drawing area
var _banner: Label
var _roll_btn: Button
var _bank_btn: Button
var _again_btn: Button
var _leave_btn: Button
var _timer := 0.0
var _roll_t := 0.0             # > 0 while the dice tumble
var _shown := Vector2i(6, 6)   # faces drawn while tumbling
var _flame_h := 0.0            # drawn flame height (eases toward the pot)
var _gusting := 0.0
var _pending: Callable         # applied when the tumble lands
var _opponents: Array = []
var _reported := false
var _t := 0.0

func _init() -> void:
	super()
	title = "Lantern Dice"
	window_size = Vector2(380, 660)
	dim_alpha = 0.0

func _ready() -> void:
	super()
	TableUi.dock_side(self, 390.0)

func _build() -> void:
	var col := UiStyle.vbox(10)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(col)
	_banner = Label.new()
	_banner.add_theme_font_override("font", UiStyle.font("bold"))
	_banner.add_theme_font_size_override("font_size", 26)
	_banner.add_theme_color_override("font_color", TableUi.CREAM)
	_banner.add_theme_color_override("font_outline_color", TableUi.FELT_DARK)
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_banner)
	_plates = VBoxContainer.new()
	_plates.add_theme_constant_override("separation", 6)
	col.add_child(_plates)
	# lantern (the pot) and the last roll
	_table = Control.new()
	_table.custom_minimum_size = Vector2(330, 210)
	_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_table.draw.connect(_draw_table)
	col.add_child(_table)
	var btns := UiStyle.hbox(10)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(btns)
	_roll_btn = TableUi.big_button("Roll", Color("e0743a"), 150)
	_roll_btn.pressed.connect(_on_roll)
	btns.add_child(_roll_btn)
	_bank_btn = TableUi.big_button("Bank", Color("c99a2e"), 150)
	_bank_btn.pressed.connect(_on_bank)
	btns.add_child(_bank_btn)
	_again_btn = TableUi.big_button("Play again", Color("5c9a4a"), 200)
	_again_btn.pressed.connect(func(): _new_game())
	btns.add_child(_again_btn)
	_leave_btn = Button.new()
	_leave_btn.text = "Leave the table"
	_leave_btn.flat = true
	_leave_btn.focus_mode = Control.FOCUS_NONE
	_leave_btn.add_theme_color_override("font_color", Color(TableUi.CREAM, 0.8))
	_leave_btn.pressed.connect(func(): close_requested.emit())
	col.add_child(_leave_btn)

func open(p_data: Dictionary) -> void:
	super(p_data)
	_new_game()

func _mgr() -> Node:
	return get_tree().get_first_node_in_group("interiors") if is_inside_tree() else null

func _new_game() -> void:
	game = LanternDice.new()
	_reported = false
	var me := String(GameState.profile.get("name", "You"))
	game.add_player("player", me if me != "" else "You", false)
	var m := _mgr()
	_opponents = m.dice_opponents() if m and m.has_method("dice_opponents") else []
	if _opponents.is_empty():
		_opponents = [{"id": "", "name": "Old Wick", "nerve": 15}]
	for o in _opponents:
		game.add_player(String(o.get("id", "")), String(o.get("name", "Villager")), true, int(o.get("nerve", 16)))
	_timer = STEP
	_roll_t = 0.0
	_flame_h = 0.0
	if m and m.has_method("dice_sit"): m.dice_sit(true)
	_update()
	_callout.call_deferred("Your turn!", TableUi.EMBER)

func _callout(text: String, col: Color) -> void:
	if _table and _table.is_inside_tree(): TableUi.callout(_table, text, col)

# ------------------------------------------------------------------ turns
func _process(delta: float) -> void:
	_t += delta
	if game == null or not visible: return
	_gusting = maxf(0.0, _gusting - delta)
	_flame_h = move_toward(_flame_h, float(game.pot), delta * 40.0)
	if _roll_t > 0.0:
		_roll_t -= delta
		if int(_t * 18.0) % 2 == 0: _shown = Vector2i(randi_range(1, 6), randi_range(1, 6))
		if _roll_t <= 0.0 and _pending.is_valid():
			var cb := _pending
			_pending = Callable()
			cb.call()
	_table.queue_redraw()
	if _roll_t > 0.0 or game.is_over() or not bool(game.current().get("ai", false)): return
	_timer -= delta
	if _timer > 0.0: return
	_timer = STEP
	if game.ai_wants_roll(): _do_roll()
	else: _do_bank()

func _on_roll() -> void:
	if _roll_t > 0.0 or game.is_over() or bool(game.current().get("ai", false)): return
	_do_roll()

func _on_bank() -> void:
	if _roll_t > 0.0 or game.is_over() or bool(game.current().get("ai", false)) or game.pot <= 0: return
	_do_bank()

## Rolls happen at once in the rules, but the result is revealed when the tumble lands.
func _do_roll() -> void:
	var who := _name_of(game.turn)
	var who_id := String(game.current().id)
	var ev := game.roll()
	var faces := game.last_roll
	_roll_t = ROLL_T
	UiStyle.sfx("craft")
	var m := _mgr()
	if m and m.has_method("dice_show_roll"): m.dice_show_roll(faces.x, faces.y)
	_update()
	_pending = func():
		_shown = faces
		match ev:
			"roll": _callout("+%d" % (faces.x + faces.y), TableUi.EMBER)
			"gust":
				_gusting = 1.0
				_flame_h = 0.0
				_callout("Gust!", TableUi.GUST)
				if m and m.has_method("table_react"): m.table_react("gust", who_id)
			"lights_out":
				_gusting = 1.4
				_flame_h = 0.0
				_callout("Lights out!", Color("ff6b5a"))
				if m and m.has_method("table_react"): m.table_react("lights_out", who_id)
		_after_turn_change(who)
		_timer = STEP
		_update()

func _do_bank() -> void:
	var who := _name_of(game.turn)
	var who_id := String(game.current().id)
	var p := game.pot
	var ev := game.bank()
	UiStyle.sfx("buy")
	_callout("%s banks %d" % ["You" if who_id == "player" else who, p], TableUi.BRASS)
	var m := _mgr()
	if ev == "win":
		var won: bool = game.winner == 0
		_callout("You win!" if won else "%s wins!" % who, TableUi.BRASS if won else TableUi.CREAM)
		if m and m.has_method("table_flourish"): m.table_flourish(won)
		_finish(won)
	_after_turn_change(who)
	_timer = STEP
	_update()

func _after_turn_change(_who: String) -> void:
	if game.is_over(): return
	if not bool(game.current().get("ai", false)) and game.pot == 0:
		get_tree().create_timer(0.75).timeout.connect(func(): if is_inside_tree() and not game.is_over() and game.turn == 0: _callout("Your turn!", TableUi.EMBER))

func _name_of(i: int) -> String:
	return "You" if i == 0 else String(game.players[i].name)

func _finish(won: bool) -> void:
	if _reported: return
	_reported = true
	var m := _mgr()
	if m and m.has_method("dice_finished"):
		var ids: Array = []
		for o in _opponents:
			if String(o.get("id", "")) != "": ids.append(String(o.id))
		m.dice_finished(won, ids)

# ------------------------------------------------------------------ plates + buttons
func _update() -> void:
	if _plates == null or game == null: return
	UiStyle.clear(_plates)
	for i in game.players.size():
		_plates.add_child(_plate(i))
	var my_turn: bool = not game.is_over() and game.turn == 0 and _roll_t <= 0.0
	if game.is_over():
		_banner.text = "Game over"
	elif game.turn == 0:
		_banner.text = "Your turn"
	else:
		_banner.text = "%s is rolling..." % String(game.current().name)
	_roll_btn.visible = not game.is_over()
	_bank_btn.visible = not game.is_over()
	_again_btn.visible = game.is_over()
	_roll_btn.disabled = not my_turn
	_bank_btn.disabled = not my_turn or game.pot <= 0
	_bank_btn.text = "Bank %d" % game.pot if game.pot > 0 and game.turn == 0 else "Bank"

func _plate(i: int) -> Control:
	var p: Dictionary = game.players[i]
	var active: bool = i == game.turn and not game.is_over()
	var col: Color = PLAYER_COLS[i % PLAYER_COLS.size()]
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", TableUi.plate_box(active, col))
	var h := UiStyle.hbox(10)
	pc.add_child(h)
	var med := Control.new()
	med.custom_minimum_size = Vector2(44, 44)
	var pid := String(p.id)
	var pcol := Color(StoryDB.PORTRAIT_COLORS.get(pid, "#9a6a43")) if pid != "player" else Color("3f7f86")
	var initial := "" if pid == "player" else String(p.name).substr(0, 1)
	med.draw.connect(func(): TableUi.draw_medallion(med, Vector2(22, 22), 18.0, pcol, initial, active))
	h.add_child(med)
	var v := UiStyle.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var top := UiStyle.hbox(6)
	v.add_child(top)
	var nm := UiStyle.label(("You" if i == 0 else String(p.name)), 18, UiStyle.INK, "bold")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	top.add_child(nm)
	var score := int(p.score)
	top.add_child(UiStyle.label("%d / %d" % [score, LanternDice.TARGET], 18, UiStyle.INK, "bold"))
	var pips := Control.new()
	pips.custom_minimum_size = Vector2(150, 22)
	pips.draw.connect(func():
		for k in 10:
			var fill := clampf((score - k * 5) / 5.0, 0.0, 1.0)
			TableUi.draw_lantern(pips, Vector2(8 + k * 15.0, 11), 18.0, fill, col))
	v.add_child(pips)
	if game.winner == i:
		v.add_child(UiStyle.label("winner!", 15, UiStyle.GOLD_DARK, "bold"))
	return pc

# ------------------------------------------------------------------ the table drawing: dice + flame
func _draw_table() -> void:
	if game == null: return
	var sz := _table.size
	var tumble: bool = _roll_t > 0.0
	var k := clampf(_roll_t / ROLL_T, 0.0, 1.0)
	# the pot: a lantern whose flame grows toward a full lantern at 30
	TableUi.draw_lantern_flame(_table, Vector2(sz.x * 0.3, sz.y * 0.48), minf(sz.y * 0.82, 170.0), clampf(_flame_h / 30.0, 0.0, 1.0) if (game.pot > 0 or _flame_h > 0.5) else 0.0, clampf(_gusting, 0.0, 1.0), _t)
	var f := UiStyle.font("bold")
	var pot_txt := "Flame %d" % game.pot if game.pot > 0 else ("Blown out!" if _gusting > 0.0 else "No flame yet")
	_table.draw_string(f, Vector2(sz.x * 0.3 - 80, sz.y - 6), pot_txt, HORIZONTAL_ALIGNMENT_CENTER, 160, 18, TableUi.CREAM)
	# the last roll (the real dice land on the table; this repeats the result for reading)
	var vals := [_shown.x, _shown.y] if tumble else ([game.last_roll.x, game.last_roll.y] if game.last_roll != Vector2i.ZERO else [0, 0])
	for i in 2:
		var hop: float = absf(sin(k * PI * 3.0)) * 18.0 * k if tumble else 0.0
		var c := Vector2(sz.x * 0.72, sz.y * 0.3 + i * 74.0 - hop)
		var spin: float = (k * 7.0 + i) * (1.0 if i == 0 else -1.0) if tumble else (0.05 if i == 0 else -0.07)
		_table.draw_set_transform(c, spin, Vector2.ONE)
		var r := Rect2(Vector2(-30, -30), Vector2(60, 60))
		_table.draw_style_box(UiStyle.box(Color(0, 0, 0, 0.28), 14), Rect2(r.position + Vector2(3, 6), r.size))
		_table.draw_style_box(UiStyle.box(Color("fff3d6") if i == 0 else Color("f2cf7a"), 14, TableUi.WALNUT, 3), r)
		var v: int = int(vals[i])
		var pip := Color("b44c38") if v == 1 else Color("4a3426")
		for pp in _pips(v): _table.draw_circle(pp * 15.0, 5.5 if v != 1 else 8.0, pip)
		_table.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if not tumble and v == 1 and _gusting > 0.0:
			_table.draw_arc(c, 40.0, 0.0, TAU, 28, Color(TableUi.GUST, _gusting * 0.8), 4.0)
	if not tumble and game.last_roll != Vector2i.ZERO and game.last_event == "roll":
		_table.draw_string(f, Vector2(sz.x * 0.72 - 40, sz.y * 0.3 + 128), "+%d" % (game.last_roll.x + game.last_roll.y), HORIZONTAL_ALIGNMENT_CENTER, 80, 22, TableUi.EMBER)
	_table.draw_string(UiStyle.font("body"), Vector2(0, 14), "first to %d" % LanternDice.TARGET, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 14, Color(TableUi.CREAM, 0.65))

static func _pips(v: int) -> Array:
	match v:
		1: return [Vector2.ZERO]
		2: return [Vector2(-1, -1), Vector2(1, 1)]
		3: return [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)]
		4: return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
		5: return [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)]
		6: return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]
	return []
