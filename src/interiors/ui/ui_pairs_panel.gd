extends UiPanel
## Lantern Pairs at a tavern table (DESIGN v13): card matching against a villager at the table, or the house.

const STEP := 0.85
const COLS := 4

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
	window_size = Vector2(700, 660)
	dim_alpha = 0.12

func _build() -> void:
	var rules := UiStyle.label("Turn over two cards. A pair is yours and you go again. Most pairs wins.", 15, UiStyle.INK_SOFT)
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	win.body.add_child(rules)
	_score = UiStyle.label("", 20, UiStyle.INK, "bold")
	win.body.add_child(_score)
	var c := CenterContainer.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(c)
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	c.add_child(_grid)
	var foot := UiStyle.hbox(10)
	win.body.add_child(foot)
	_msg = UiStyle.label("", 17, UiStyle.INK)
	_msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(_msg)
	_again = UiStyle.button("Deal again", "PrimaryButton", 150)
	_again.pressed.connect(func(): _new_game())
	foot.add_child(_again)

func open(p_data: Dictionary) -> void:
	super(p_data)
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
	_opp = ops[0] if not ops.is_empty() else {"id": "", "name": "Old Wick (the house)", "wits": 0.5}
	game.add_player(String(_opp.get("id", "")), String(_opp.get("name", "Villager")), true, float(_opp.get("wits", 0.6)))
	_msg.text = "Your turn."
	_timer = STEP
	_miss_t = 0.0
	_rebuild()

func _rebuild() -> void:
	UiStyle.clear(_grid)
	for i in game.cards.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(96, 96)
		b.focus_mode = Control.FOCUS_NONE
		var up: bool = game.is_face_up(i)
		var mine: bool = game.taken[i] == 0
		var theirs: bool = game.taken[i] > 0
		var face: Color = UiStyle.CREAM if up else UiStyle.BERRY
		var border: Color = UiStyle.GOLD_DARK if mine else (UiStyle.SKY_DARK if theirs else UiStyle.WOOD_DARK)
		var sb := UiStyle.box(face, 12, border, 4 if (mine or theirs) else 3)
		for st in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(st, sb)
		if up:
			var ic := UiItemIcon.new(String(game.cards[i]))
			ic.show_bundle_badge = false
			ic.set_anchors_preset(Control.PRESET_FULL_RECT)
			ic.offset_left = 14; ic.offset_top = 14; ic.offset_right = -14; ic.offset_bottom = -14
			ic.dim = theirs
			b.add_child(ic)
		else:
			var l := UiStyle.label("*", 40, UiStyle.CREAM, "bold")      # painted lantern-star card back
			l.set_anchors_preset(Control.PRESET_FULL_RECT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(l)
		b.disabled = up or bool(game.current().get("ai", false)) or game.second != -1
		b.pressed.connect(func(): _on_card(i))
		_grid.add_child(b)
	_score.text = "%s  %d      %s  %d" % [String(game.players[0].name), int(game.players[0].pairs), String(game.players[1].name), int(game.players[1].pairs)]
	_again.visible = game.is_over()

func _on_card(i: int) -> void:
	if bool(game.current().get("ai", false)): return
	_after(game.flip(i), "You")

func _after(ev: String, who: String) -> void:
	match ev:
		"first": pass
		"match":
			_msg.text = "%s found a pair!%s" % [who, "" if game.is_over() else " Go again."]
			UiStyle.sfx("buy")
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
	if pick >= 0: _after(game.flip(pick), String(game.current().name))
