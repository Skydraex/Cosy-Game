class_name UiVisitBoardPanel
extends UiPanel
## Visiting Board (SPEC v12) and friends list. Events.open_panel("visiting_board", {}) from the board in a home plot,
## or open_panel("friends", {}) / Pause → Friends for the friends tab.
##
## Travel is done by the Home-plots system. This panel looks for a node in group "home_plots" and calls, if present:
##   can_visit(owner_name: String) -> bool      (missing = allowed)
##   visit(owner_name: String)                  travel to that player's plot
##   go_home()                                  back to your own plot
##   current_plot_owner() -> String             whose plot you are standing in ("" = the valley)
##   visit_block_reason(owner_name) -> String   why a visit is refused ("" = allowed), shown under the name
##   leave()                                    back to the valley
##   current_pid() / visit_policy(pid) / set_visit_policy("everyone"|"friends"|"nobody")   owner's rule, on your own plot
## and redraws on its `plots_changed` signal (optional) and on Net.players_changed.

const Friends := preload("res://src/ui/ui_friends.gd")

var _tab := "board"
var _tabs: HBoxContainer
var _list: VBoxContainer
var _add_row: HBoxContainer
var _name_edit: LineEdit
var _status: Label
var _policy_row: HBoxContainer
const POLICY_NAMES := [["everyone", "Everyone"], ["friends", "Friends"], ["nobody", "Nobody"]]

func _init() -> void:
	super()
	title = "Visiting Board"
	window_size = Vector2(820, 0)

func _plots() -> Node:
	return get_tree().get_first_node_in_group("home_plots") if is_inside_tree() else null

func _build() -> void:
	_tabs = UiStyle.hbox(8)
	win.body.add_child(_tabs)
	_status = UiStyle.label("", 16, UiStyle.INK_SOFT, "text")
	win.body.add_child(_status)
	_policy_row = UiStyle.hbox(8)
	_policy_row.name = "PolicyRow"
	win.body.add_child(_policy_row)
	_add_row = UiStyle.hbox(8)
	win.body.add_child(_add_row)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Character name"
	_name_edit.max_length = 20
	_name_edit.custom_minimum_size = Vector2(300, 0)
	_name_edit.text_submitted.connect(func(_t: String): _add_friend())
	_add_row.add_child(_name_edit)
	var add := UiStyle.button("Add friend", "AccentButton")
	add.pressed.connect(_add_friend)
	_add_row.add_child(add)
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	win.body.add_child(inset)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(740, 360)
	inset.add_child(sc)
	_list = UiStyle.vbox(8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)
	if Net.has_signal("players_changed"):
		Net.players_changed.connect(func():
			if is_inside_tree(): refresh())
	var hp := _plots()
	if hp and hp.has_signal("plots_changed"):
		hp.connect("plots_changed", func():
			if is_inside_tree(): refresh())

func open(p_data: Dictionary) -> void:
	_tab = "friends" if (panel_name == "friends" or String(p_data.get("tab", "")) == "friends") else "board"
	super(p_data)

func refresh() -> void:
	if _list == null: return
	set_title("Visiting Board" if _tab == "board" else "Friends")
	UiStyle.clear(_tabs)
	for t in [["board", "Visit"], ["friends", "Friends (%d)" % Friends.list().size()]]:
		var tb := UiStyle.button(t[1], "TabButton")
		tb.toggle_mode = true
		tb.button_pressed = t[0] == _tab
		tb.pressed.connect(func():
			_tab = t[0]
			refresh.call_deferred())
		_tabs.add_child(tb)
	_add_row.visible = _tab == "friends"
	UiStyle.clear(_list)
	var hp := _plots()
	_fill_policy(hp)
	var online := Friends.online_names()
	if _tab == "board":
		var here := String(hp.current_plot_owner()) if hp and hp.has_method("current_plot_owner") else ""
		var me := String(GameState.profile.get("name", ""))
		_status.text = "Pick someone to visit their home plot." if hp else "Travel isn't available here yet."
		if hp and hp.has_method("go_home") and here != "" and here != me:
			_list.add_child(_row("Your home", "Go back to your own plot", true, "Go home", func(): _travel("go_home")))
		if hp and hp.has_method("leave") and here != "":
			_list.add_child(_row("The valley", "Leave to the village, by the Home Gate", true, "Leave", func(): _travel("leave"), "SkyButton"))
		var names := online.duplicate()
		for f in Friends.list():
			if not f in names: names.append(f)
		if names.is_empty():
			_list.add_child(_empty("Nobody else is here right now.\nFriends you add show up here too."))
		for n in names:
			var is_on: bool = n in online
			var ok: bool = hp != null and hp.has_method("visit") and (not hp.has_method("can_visit") or bool(hp.can_visit(n)))
			var sub := ("On this server" if is_on else "Friend, away") + ("  •  friend" if is_on and Friends.is_friend(n) else "")
			var why := ""
			if hp and hp.has_method("visit_block_reason"):
				why = String(hp.visit_block_reason(n))
				if why != "": ok = false
			if n == here: sub += "  •  you are here"
			elif why != "": sub = why
			_list.add_child(_row(n, sub, is_on, "Visit", (func(): _visit(n)) if ok and n != here else Callable()))
	else:
		_status.text = "Friends are saved with this character. Add them by character name."
		if Friends.list().is_empty():
			_list.add_child(_empty("No friends yet."))
		for f in Friends.list().duplicate():
			_list.add_child(_row(f, "On this server" if f in online else "Away", f in online, "Remove", func():
				Friends.remove(f)
				refresh.call_deferred(), "DangerButton"))
		for n in online:
			if not Friends.is_friend(n):
				_list.add_child(_row(n, "On this server", true, "Add friend", func():
					Friends.add(n)
					refresh.call_deferred(), "AccentButton"))

## Owner-only row on your own plot: who may visit.
func _fill_policy(hp: Node) -> void:
	UiStyle.clear(_policy_row)
	var mine: bool = _tab == "board" and hp != null and hp.has_method("set_visit_policy") and hp.has_method("visit_policy") \
		and hp.has_method("current_pid") and hp.has_method("current_plot_owner") \
		and String(hp.current_plot_owner()) != "" and String(hp.current_plot_owner()) == String(GameState.profile.get("name", ""))
	_policy_row.visible = mine
	if not mine: return
	_policy_row.add_child(UiStyle.label("Visitors allowed:", 18, UiStyle.INK, "body"))
	var cur := String(hp.visit_policy(int(hp.current_pid())))
	for pn in POLICY_NAMES:
		var b := UiStyle.button(pn[1], "TabButton")
		b.name = "Policy_" + pn[0]
		b.toggle_mode = true
		b.button_pressed = pn[0] == cur
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(func():
			hp.set_visit_policy(pn[0])
			refresh.call_deferred())
		_policy_row.add_child(b)

func _travel(method: String) -> void:
	var hp := _plots()
	if hp == null or not hp.has_method(method): return
	close_requested.emit()
	hp.call_deferred(method)

func _visit(who: String) -> void:
	var hp := _plots()
	if hp == null or not hp.has_method("visit"): return
	close_requested.emit()
	hp.visit.call_deferred(who)

func _add_friend() -> void:
	var err := Friends.add(_name_edit.text)
	if err != "":
		Events.toast.emit(err, "warn")
		return
	Events.toast.emit("Added %s to your friends." % _name_edit.text.strip_edges(), "good")
	_name_edit.text = ""
	refresh()

func _empty(text: String) -> Control:
	var l := UiStyle.label(text, 18, UiStyle.INK_SOFT, "text")
	l.custom_minimum_size = Vector2(700, 90)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _row(who: String, sub: String, is_on: bool, action: String, on_press: Callable, variation := "PrimaryButton") -> Control:
	var card := UiStyle.card(10)
	var h := UiStyle.hbox(12)
	card.add_child(h)
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.color = UiStyle.LEAF if is_on else Color("cbb9a0")
	h.add_child(dot)
	var v := UiStyle.vbox(0)
	h.add_child(v)
	v.add_child(UiStyle.label(who, 20, UiStyle.INK, "head"))
	v.add_child(UiStyle.label(sub, 14, UiStyle.INK_SOFT, "text"))
	h.add_child(UiStyle.expander())
	var b := UiStyle.button(action, variation, 130)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = not on_press.is_valid()
	if on_press.is_valid(): b.pressed.connect(on_press)
	h.add_child(b)
	return card
