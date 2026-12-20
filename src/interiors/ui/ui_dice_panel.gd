extends UiPanel
## Lantern Dice at the tavern's games table (DESIGN v13). The player sits in against the villagers at the table
## (or the house when the table is empty). Rules: LanternDice.

const STEP := 0.95

var game: LanternDice
var _rows: VBoxContainer
var _dice: Control
var _pot: Label
var _msg: Label
var _roll_btn: Button
var _bank_btn: Button
var _again_btn: Button
var _timer := 0.0
var _shake := 0.0
var _opponents: Array = []
var _reported := false

func _init() -> void:
	super()
	title = "Lantern Dice"
	window_size = Vector2(760, 600)
	dim_alpha = 0.12

func _build() -> void:
	var rules := UiStyle.label("Roll two dice to feed your flame. Bank it before a gust! A single 1 blows the flame out. Double 1 puts out your whole lantern. First to %d wins." % LanternDice.TARGET, 15, UiStyle.INK_SOFT)
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	win.body.add_child(rules)
	var h := UiStyle.hbox(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(h)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.custom_minimum_size = Vector2(360, 330)
	h.add_child(inset)
	_rows = UiStyle.vbox(8)
	inset.add_child(_rows)
	var card := UiStyle.card(14)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(card)
	var v := UiStyle.vbox(10)
	card.add_child(v)
	_dice = Control.new()
	_dice.custom_minimum_size = Vector2(260, 130)
	_dice.draw.connect(_draw_dice)
	v.add_child(_dice)
	_pot = UiStyle.label("", 24, UiStyle.GOLD_DARK, "bold")
	_pot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_pot)
	_msg = UiStyle.label("", 17, UiStyle.INK)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.custom_minimum_size = Vector2(260, 70)
	v.add_child(_msg)
	var btns := UiStyle.hbox(10)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(btns)
	_roll_btn = UiStyle.button("Roll", "PrimaryButton", 120)
	_roll_btn.pressed.connect(_on_roll)
	btns.add_child(_roll_btn)
	_bank_btn = UiStyle.button("Bank", "", 120)
	_bank_btn.pressed.connect(_on_bank)
	btns.add_child(_bank_btn)
	_again_btn = UiStyle.button("Play again", "PrimaryButton", 160)
	_again_btn.pressed.connect(func(): _new_game())
	btns.add_child(_again_btn)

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
		_opponents = [{"id": "", "name": "Old Wick (the house)", "nerve": 15}]
	for o in _opponents:
		game.add_player(String(o.get("id", "")), String(o.get("name", "Villager")), true, int(o.get("nerve", 16)))
	_say("Your roll. Feed the flame!")
	_timer = STEP
	if m and m.has_method("dice_sit"): m.dice_sit(true)
	_update()

func _process(delta: float) -> void:
	if game == null or not visible: return
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		_dice.queue_redraw()
	if game.is_over() or not bool(game.current().get("ai", false)): return
	_timer -= delta
	if _timer > 0.0: return
	_timer = STEP
	var who := String(game.current().name)
	if game.ai_wants_roll():
		_after(game.roll(), who)
	else:
		var p := game.pot
		_after(game.bank(), who, p)

func _on_roll() -> void:
	if game.is_over() or bool(game.current().get("ai", false)): return
	_after(game.roll(), "You")

func _on_bank() -> void:
	if game.is_over() or bool(game.current().get("ai", false)) or game.pot <= 0: return
	var p := game.pot
	_after(game.bank(), "You", p)

func _after(ev: String, who: String, banked := 0) -> void:
	var you := who == "You"
	match ev:
		"roll":
			_shake = 0.35
			_say("%s rolled %d and %d. The flame grows to %d." % [who, game.last_roll.x, game.last_roll.y, game.pot])
			_show_3d()
		"gust":
			_shake = 0.35
			_say("%s rolled %d and %d. A gust! The flame is out." % [who, game.last_roll.x, game.last_roll.y])
			_show_3d()
		"lights_out":
			_shake = 0.35
			_say("Double ones! Lights out: %s lantern is dark again." % ("your" if you else who + "'s"))
			_show_3d()
		"bank":
			_say("%s banked %d." % [who, banked])
		"win":
			_say("%s the table! %s" % ["You win" if you else who + " wins", "Well played." if you else "Another round?"])
			_finish(you)
	UiStyle.sfx("ui_click" if ev in ["bank", "win"] else "craft")
	_timer = STEP
	_update()

func _show_3d() -> void:
	var m := _mgr()
	if m and m.has_method("dice_show_roll"): m.dice_show_roll(game.last_roll.x, game.last_roll.y)

func _finish(won: bool) -> void:
	if _reported: return
	_reported = true
	var m := _mgr()
	if m and m.has_method("dice_finished"):
		var ids: Array = []
		for o in _opponents:
			if String(o.get("id", "")) != "": ids.append(String(o.id))
		m.dice_finished(won, ids)

func _say(t: String) -> void:
	if _msg: _msg.text = t

func _update() -> void:
	if _rows == null or game == null: return
	UiStyle.clear(_rows)
	for i in game.players.size():
		var p: Dictionary = game.players[i]
		var mine: bool = i == game.turn and not game.is_over()
		var row := UiStyle.vbox(2)
		var h := UiStyle.hbox(8)
		var nm := UiStyle.label(("> " if mine else "") + String(p.name), 18, UiStyle.INK if mine else UiStyle.INK_SOFT, "bold" if mine else "body")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		h.add_child(nm)
		h.add_child(UiStyle.label("%d / %d" % [int(p.score), LanternDice.TARGET], 18, UiStyle.INK, "bold"))
		row.add_child(h)
		var bar := UiStyle.progress(UiStyle.GOLD if i == 0 else UiStyle.SKY, 12)
		bar.max_value = LanternDice.TARGET
		bar.value = mini(int(p.score), LanternDice.TARGET)
		row.add_child(bar)
		_rows.add_child(row)
	var my_turn: bool = not game.is_over() and not bool(game.current().get("ai", false))
	_pot.text = "Flame: %d" % game.pot
	_roll_btn.visible = not game.is_over()
	_bank_btn.visible = not game.is_over()
	_again_btn.visible = game.is_over()
	_roll_btn.disabled = not my_turn
	_bank_btn.disabled = not my_turn or game.pot <= 0
	_dice.queue_redraw()

func _draw_dice() -> void:
	if game == null: return
	var vals := [game.last_roll.x, game.last_roll.y]
	for i in 2:
		var jit := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 10.0 * (_shake / 0.35) if _shake > 0.0 else Vector2.ZERO
		var c := Vector2(_dice.size.x * 0.5 + (i * 2 - 1) * 62.0, _dice.size.y * 0.5) + jit
		var r := Rect2(c - Vector2(44, 44), Vector2(88, 88))
		var sb := UiStyle.box(UiStyle.CREAM, 16, UiStyle.WOOD_DARK, 3)
		_dice.draw_style_box(UiStyle.box(UiStyle.SHADOW, 16), Rect2(r.position + Vector2(0, 5), r.size))
		_dice.draw_style_box(sb, r)
		var v: int = vals[i] if _shake <= 0.0 or vals[i] == 0 else randi_range(1, 6)
		var pip := UiStyle.BERRY_DARK if v == 1 else UiStyle.INK
		for pp in _pips(v):
			_dice.draw_circle(c + pp * 24.0, 7.5, pip)

static func _pips(v: int) -> Array:
	match v:
		1: return [Vector2.ZERO]
		2: return [Vector2(-1, -1), Vector2(1, 1)]
		3: return [Vector2(-1, -1), Vector2.ZERO, Vector2(1, 1)]
		4: return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
		5: return [Vector2(-1, -1), Vector2(1, -1), Vector2.ZERO, Vector2(-1, 1), Vector2(1, 1)]
		6: return [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]
	return []
