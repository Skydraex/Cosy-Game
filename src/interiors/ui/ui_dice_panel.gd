extends UiPanel
## Lantern Dice at the tavern's games table (P30 polish). Rules: LanternDice (unchanged).
## The panel is a felt side card (AD r73); the seated table camera (InteriorsManager.table_view) shows you, the other players
## and the real dice landing on the baize. The card shows the result, a lantern whose flame grows with the pot, and portraits.

const STEP := 1.05
const TablePortraits := preload("res://src/interiors/ui/table_portraits.gd")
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
var _state: Label              # AD r77: state words ("Gust!", "Your turn!") get their own line
var _state_tw: Tween
var _disp: Array = []          # animated score per player (bars ease toward the real score)
var _bars: Array = []
var _puff := 0.0               # 1 -> 0 after a gust: the lantern flame is snuffed, smokes, relights
var _puff_level := 0.0
var _bump := 0.0               # flare after points go into the pot
var _last_pot := 0
var _fx: Control               # overlay over the whole card for the win flourish
var _sparks: Array = []        # [pos, vel, col, life, size, spin]

func _init() -> void:
	super()
	title = "Lantern Dice"
	window_size = Vector2(324, 560)     # AD r77: ~85% of the r73 card
	dim_alpha = 0.0

func _ready() -> void:
	super()
	TableUi.dock_side(self, 332.0)
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fx.draw.connect(_draw_fx)
	win.card.add_child(_fx)
	win.card.move_child(_fx, 0)     # AD r82: confetti falls on the felt behind the lantern, dice and buttons, never over them

func _build() -> void:
	var col := UiStyle.vbox(8)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(col)
	_banner = Label.new()
	_banner.add_theme_font_override("font", UiStyle.font("bold"))
	_banner.add_theme_font_size_override("font_size", 22)
	_banner.add_theme_color_override("font_color", TableUi.CREAM)
	_banner.add_theme_color_override("font_outline_color", TableUi.FELT_DARK)
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_banner)
	_plates = VBoxContainer.new()
	_plates.add_theme_constant_override("separation", 5)
	col.add_child(_plates)
	_state = Label.new()
	_state.add_theme_font_override("font", UiStyle.font("bold"))
	_state.add_theme_font_size_override("font_size", 30)
	_state.add_theme_color_override("font_outline_color", TableUi.WALNUT)
	_state.add_theme_constant_override("outline_size", 10)
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_state.custom_minimum_size = Vector2(0, 42)
	_state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_state)
	# lantern (the pot) and the last roll
	_table = Control.new()
	_table.custom_minimum_size = Vector2(270, 180)
	_table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_table.draw.connect(_draw_table)
	col.add_child(_table)
	var btns := UiStyle.hbox(10)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(btns)
	_roll_btn = TableUi.big_button("Roll", Color("e0743a"), 124, 54, 22)
	_roll_btn.pressed.connect(_on_roll)
	btns.add_child(_roll_btn)
	_bank_btn = TableUi.big_button("Bank", Color("c99a2e"), 124, 54, 22)
	_bank_btn.pressed.connect(_on_bank)
	btns.add_child(_bank_btn)
	_again_btn = TableUi.big_button("Play again", Color("5c9a4a"), 180, 54, 22)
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
	_puff = 0.0
	_bump = 0.0
	_last_pot = 0
	_sparks.clear()
	_disp.clear()
	for i in game.players.size(): _disp.append(0.0)
	if m and m.has_method("dice_sit"): m.dice_sit(true)
	_update()
	_callout.call_deferred("Your turn!", TableUi.EMBER)

## The state line: pops the word in on its own row (never over the lantern or the dice).
func _callout(text: String, col: Color) -> void:
	if _state == null: return
	_state.text = text
	_state.add_theme_color_override("font_color", col)
	_state.pivot_offset = _state.size * 0.5
	_state.scale = Vector2(0.55, 0.55)
	_state.modulate.a = 1.0
	if _state_tw: _state_tw.kill()
	_state_tw = _state.create_tween()
	_state_tw.tween_property(_state, "scale", Vector2(1.08, 1.08), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_state_tw.tween_property(_state, "scale", Vector2.ONE, 0.1)
	_state_tw.tween_interval(1.6)
	_state_tw.tween_property(_state, "modulate:a", 0.55, 0.4)

# ------------------------------------------------------------------ turns
func _process(delta: float) -> void:
	_t += delta
	if game == null or not visible: return
	_gusting = maxf(0.0, _gusting - delta)
	_puff = maxf(0.0, _puff - delta / 1.6)
	_bump = maxf(0.0, _bump - delta * 2.2)
	if game.pot > _last_pot and _roll_t <= 0.0: _bump = 1.0
	if _roll_t <= 0.0: _last_pot = game.pot
	_flame_h = move_toward(_flame_h, float(game.pot), delta * 40.0)
	for i in mini(_disp.size(), game.players.size()):
		_disp[i] = move_toward(float(_disp[i]), float(game.players[i].score), delta * 30.0)
	for b in _bars:
		if is_instance_valid(b): (b as Control).queue_redraw()
	_tick_sparks(delta)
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
	if who_id == "player" and m and m.has_method("player_table_react"): m.player_table_react("roll")
	if m and m.has_method("dice_show_roll"): m.dice_show_roll(faces.x, faces.y)
	_update()
	_pending = func():
		_shown = faces
		match ev:
			"roll": _callout("+%d" % (faces.x + faces.y), TableUi.EMBER)
			"gust":
				_gusting = 1.0
				_puff_level = clampf(_flame_h / 30.0, 0.15, 1.0)
				_puff = 1.0
				_flame_h = 0.0
				_callout("Gust!", TableUi.GUST)
				if m and m.has_method("table_react"): m.table_react("gust", who_id)
				if who_id == "player" and m and m.has_method("player_table_react"): m.player_table_react("gust")
			"lights_out":
				_gusting = 1.4
				_puff_level = clampf(_flame_h / 30.0, 0.15, 1.0)
				_puff = 1.0
				_flame_h = 0.0
				_callout("Lights out!", Color("ff6b5a"))
				if m and m.has_method("table_react"): m.table_react("lights_out", who_id)
				if who_id == "player" and m and m.has_method("player_table_react"): m.player_table_react("gust")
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
		_callout("Lantern lit!" if won else "So close!", TableUi.BRASS if won else TableUi.CREAM)
		if m and m.has_method("table_flourish"): m.table_flourish(won)
		_flourish(won)
		_finish(won)
	elif who_id == "player" and m and m.has_method("player_table_react"):
		m.player_table_react("bank")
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
	_bars.clear()
	for i in game.players.size():
		_plates.add_child(_plate(i))
	var my_turn: bool = not game.is_over() and game.turn == 0 and _roll_t <= 0.0
	if game.is_over():
		_banner.text = "You win!" if game.winner == 0 else "%s wins" % _name_of(game.winner)
	elif game.turn == 0:
		_banner.text = "Roll or bank?" if game.pot > 0 else "Your roll"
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
	med.custom_minimum_size = Vector2(40, 40)
	var pid := String(p.id)
	var pcol := Color(StoryDB.PORTRAIT_COLORS.get(pid, "#9a6a43")) if pid != "player" else Color("3f7f86")
	var initial := "" if pid == "player" else String(p.name).substr(0, 1)
	var fkey := _face_key(pid)
	med.draw.connect(func(): TableUi.draw_medallion(med, Vector2(20, 20), 17.0, pcol, initial, active, TablePortraits.cached(fkey)))
	if pid != "" and TablePortraits.cached(fkey) == null:
		TablePortraits.request(self, fkey, TablePortraits.appearance_for(pid), func(_tex): if is_instance_valid(med): med.queue_redraw())
	h.add_child(med)
	var v := UiStyle.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var top := UiStyle.hbox(6)
	v.add_child(top)
	var nm := UiStyle.label(("You" if i == 0 else String(p.name)), 16, UiStyle.INK, "bold")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.clip_text = true
	top.add_child(nm)
	if game.winner == i:     # AD r80: on the name row, never over the score bar
		top.add_child(UiStyle.label("Winner!", 14, UiStyle.GOLD_DARK, "bold"))
	var score := int(p.score)
	top.add_child(UiStyle.label("%d / %d" % [score, LanternDice.TARGET], 16, UiStyle.INK, "bold"))
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 16)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.draw.connect(func():
		var shown: float = float(_disp[i]) if i < _disp.size() else float(score)
		var ghost: float = float(score + game.pot) if (active and game.pot > 0) else 0.0
		TableUi.draw_score_bar(bar, Rect2(Vector2.ZERO, Vector2(bar.size.x - 18.0, bar.size.y)), shown, minf(ghost, LanternDice.TARGET), LanternDice.TARGET, col, _t))
	v.add_child(bar)
	_bars.append(bar)
	return pc

# ------------------------------------------------------------------ the table drawing: dice + flame
func _draw_table() -> void:
	if game == null: return
	var sz := _table.size
	var tumble: bool = _roll_t > 0.0
	var k := clampf(_roll_t / ROLL_T, 0.0, 1.0)
	# the pot: a lantern whose flame grows toward a full lantern at 30
	var lvl := _puff_level if _puff > 0.0 else clampf(_flame_h / 30.0, 0.0, 1.0)
	if game.is_over() and game.winner == 0: lvl = 1.0      # the winner's lantern blazes
	TableUi.draw_pot_lantern(_table, Vector2(sz.x * 0.3, sz.y * 0.5), minf(sz.y * 0.9, 170.0), lvl, _puff, _bump, _t)
	var f := UiStyle.font("bold")
	var pot_txt := "Flame %d" % game.pot if game.pot > 0 else ("Blown out!" if _gusting > 0.0 else "No flame yet")
	if game.is_over(): pot_txt = "" if game.winner == 0 else "Out for tonight"
	_table.draw_string(f, Vector2(sz.x * 0.3 - 80, sz.y - 2), pot_txt, HORIZONTAL_ALIGNMENT_CENTER, 160, 16, TableUi.CREAM)
	# the last roll (the real dice land on the table; this repeats the result for reading)
	var vals := faces_to_draw()
	for i in 2:
		var hop: float = absf(sin(k * PI * 3.0)) * 18.0 * k if tumble else 0.0
		var c := Vector2(sz.x * 0.74, sz.y * 0.3 + i * 64.0 - hop)
		var spin: float = (k * 7.0 + i) * (1.0 if i == 0 else -1.0) if tumble else (0.05 if i == 0 else -0.07)
		_table.draw_set_transform(c, spin, Vector2.ONE)
		var r := Rect2(Vector2(-26, -26), Vector2(52, 52))
		_table.draw_style_box(UiStyle.box(Color(0, 0, 0, 0.28), 14), Rect2(r.position + Vector2(3, 6), r.size))
		_table.draw_style_box(UiStyle.box(Color("fff3d6") if i == 0 else Color("f2cf7a"), 14, TableUi.WALNUT, 3), r)
		var v: int = int(vals[i])
		var pip := Color("b44c38") if v == 1 else Color("4a3426")
		for pp in _pips(v): _table.draw_circle(pp * 13.0, 4.8 if v != 1 else 7.0, pip)
		_table.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if not tumble and v == 1 and _gusting > 0.0:
			_table.draw_arc(c, 35.0, 0.0, TAU, 28, Color(TableUi.GUST, _gusting * 0.8), 4.0)
	if not tumble and game.last_roll != Vector2i.ZERO and game.last_event == "roll":
		_table.draw_string(f, Vector2(sz.x * 0.74 - 40, sz.y * 0.3 + 112), "+%d" % (game.last_roll.x + game.last_roll.y), HORIZONTAL_ALIGNMENT_CENTER, 80, 20, TableUi.EMBER)

## The two faces the card shows (each 1..6, never blank): tumbling faces while rolling, the last roll after one, and
## before the first roll the faces resting on the table dice.
func faces_to_draw() -> Array:
	if _roll_t > 0.0: return [clampi(_shown.x, 1, 6), clampi(_shown.y, 1, 6)]
	if game and game.last_roll != Vector2i.ZERO: return [clampi(game.last_roll.x, 1, 6), clampi(game.last_roll.y, 1, 6)]
	var m := _mgr()
	var rest: Array = m.dice_faces() if m and m.has_method("dice_faces") else []
	if rest.size() == 2: return [clampi(int(rest[0]), 1, 6), clampi(int(rest[1]), 1, 6)]
	return [clampi(_shown.x, 1, 6), clampi(_shown.y, 1, 6)]

static func _pips(v: int) -> Array:
	match v:
		1: return [Vector2.ZERO]
		2: return [Vector2(-1, -1), Vector2(1, 1)]
		3: return [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)]
		4: return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
		5: return [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)]
		6: return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]
	return []

func _face_key(pid: String) -> String:
	return "player:%d" % hash(GameState.profile.get("appearance", {})) if pid == "player" else pid

# ------------------------------------------------------------------ win flourish (AD r77)
## Over the card: a gold burst of sparks and lantern confetti from the lantern, the banner shimmers, the lantern flares.
func _flourish(won: bool) -> void:
	UiStyle.sfx("level" if won else "coin")
	_bump = 1.0
	if _fx == null or _table == null: return
	var origin := _table.get_global_rect().position - _fx.get_global_rect().position + Vector2(_table.size.x * 0.3, _table.size.y * 0.35)
	var cols := [TableUi.BRASS, TableUi.EMBER, Color("fff3d6"), Color("ffd36b"), PLAYER_COLS[1], PLAYER_COLS[2]] if won else [TableUi.CREAM, TableUi.BRASS]
	for k in (64 if won else 22):
		var a := randf_range(-PI * 0.9, -PI * 0.1)
		var sp := randf_range(140.0, 330.0) if won else randf_range(80.0, 200.0)
		_sparks.append([origin, Vector2(cos(a), sin(a)) * sp, cols[k % cols.size()], randf_range(1.6, 2.8), randf_range(3.0, 7.0), randf_range(-8.0, 8.0)])
	if won:     # lantern confetti drifting down from under the score plates (AD r80: never over the names)
		var top_y := _plates_bottom()
		for k in 36:
			var p0 := Vector2(randf_range(0.0, _fx.size.x), top_y + randf_range(-10.0, 20.0))
			_sparks.append([p0, Vector2(randf_range(-40.0, 40.0), randf_range(20.0, 90.0)), cols[k % cols.size()], randf_range(2.2, 3.4), randf_range(3.0, 6.0), randf_range(-5.0, 5.0)])
	if won and _banner:
		_banner.text = "You win!"
		_banner.pivot_offset = _banner.size * 0.5
		var tw := _banner.create_tween().set_loops(3)
		tw.tween_property(_banner, "scale", Vector2(1.12, 1.12), 0.18).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_banner, "modulate", Color(1.25, 1.1, 0.7), 0.18)
		tw.tween_property(_banner, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(_banner, "modulate", Color.WHITE, 0.22)

func _tick_sparks(delta: float) -> void:
	if _sparks.is_empty(): return
	for s in _sparks:
		s[1] = (s[1] as Vector2) * (1.0 - delta * 1.2) + Vector2(0, 240.0 * delta)
		s[0] = (s[0] as Vector2) + (s[1] as Vector2) * delta
		s[3] = float(s[3]) - delta
	_sparks = _sparks.filter(func(s): return float(s[3]) > 0.0)
	if _fx: _fx.queue_redraw()

func _plates_bottom() -> float:
	if _plates == null or _fx == null: return 0.0
	return _plates.get_global_rect().end.y - _fx.get_global_rect().position.y + 6.0

func _draw_fx() -> void:
	var top_y := _plates_bottom()
	for s in _sparks:
		var life: float = clampf(float(s[3]), 0.0, 1.0)
		var p: Vector2 = s[0]
		if p.y < top_y: continue     # the plates stay readable
		var col: Color = s[2]
		var sz: float = s[4]
		_fx.draw_set_transform(p, float(s[5]) * _t, Vector2.ONE)
		if int(sz * 10.0) % 3 == 0:
			_fx.draw_circle(Vector2.ZERO, sz * 0.6, Color(col, life))
			_fx.draw_circle(Vector2.ZERO, sz * 1.6, Color(col, life * 0.25))
		else:
			_fx.draw_rect(Rect2(Vector2(-sz, -sz * 0.45), Vector2(sz * 2.0, sz * 0.9)), Color(col, life))
	_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
