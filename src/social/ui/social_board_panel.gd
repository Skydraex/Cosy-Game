extends UiPanel
## Help Board window (registered as HUD panel "help_board"). Tabs:
##   requests  — browse open requests, give items (fully or partly), take down your own
##   post      — pick an item, quantity and coin tip, pin it (max 3 active)
##   box       — your Collection Box (deliveries + refunds), Collect all
##   tokens    — Hearth Tokens, Neighbourliness title, Token Stall
##   community — Community Goals: progress, top helpers, donate
## data: {"tab": String}

const TABS := [["requests", "Requests"], ["post", "Post a Request"], ["box", "Collection Box"],
	["tokens", "Token Stall"], ["community", "Community"]]

var tab := "requests"
var _tab_buttons := {}
var _content: VBoxContainer
var _header_tokens: PanelContainer
var _post_item := ""
var _post_qty := 5
var _post_tip := 0
var _post_cat := "crop"
var _post_search := ""
var _m: Node

func _init() -> void:
	super()
	title = "Help Board"
	window_size = Vector2(1060, 680)

func _build() -> void:
	_m = SocialUi.mgr(self)
	var top := UiStyle.hbox(8)
	win.body.add_child(top)
	var group := ButtonGroup.new()
	for t in TABS:
		var b := UiStyle.button(t[1], "TabButton", 0)
		b.toggle_mode = true
		b.button_group = group
		b.pressed.connect(_set_tab.bind(t[0]))
		top.add_child(b)
		_tab_buttons[t[0]] = b
	top.add_child(UiStyle.expander())
	win.header_right.add_child(coins_pill())
	_content = UiStyle.vbox(10)
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(_content)
	if _m:
		_m.view_changed.connect(_on_view_changed)
	Events.inventory_changed.connect(_on_view_changed)
	tree_exiting.connect(func():
		if _m and _m.view_changed.is_connected(_on_view_changed): _m.view_changed.disconnect(_on_view_changed)
		if Events.inventory_changed.is_connected(_on_view_changed): Events.inventory_changed.disconnect(_on_view_changed))

func _on_view_changed() -> void:
	if is_inside_tree():
		refresh.call_deferred()

func _set_tab(t: String) -> void:
	tab = t
	refresh()

func open(p_data: Dictionary) -> void:
	tab = String(p_data.get("tab", tab))
	super(p_data)

func refresh() -> void:
	if _content == null:
		return
	if _m == null: _m = SocialUi.mgr(self)
	for k in _tab_buttons:
		_tab_buttons[k].button_pressed = k == tab
	set_title("Community Board" if tab == "community" else ("Token Stall" if tab == "tokens" else "Help Board"))
	UiStyle.clear(_content)
	if _m == null:
		_content.add_child(SocialUi.empty_note("The board is still being put up…"))
		return
	match tab:
		"requests": _build_requests()
		"post": _build_post()
		"box": _build_box()
		"tokens": _build_tokens()
		"community": _build_community()
	UiStyle.juice_all(_content)

# ------------------------------------------------------------------ requests
func _build_requests() -> void:
	var intro := SocialUi.wrap_label("Neighbours pin what they need here. Bring some (or all) of it and earn their tip, " +
		"Hearth Tokens and Neighbourliness. Deliveries wait in their Collection Box, even if they're away.", 16)
	_content.add_child(intro)
	var list := UiStyle.vbox(10)
	var reqs: Array = _m.requests()
	if reqs.is_empty():
		_content.add_child(SocialUi.empty_note("No requests right now. Why not pin one of your own?"))
		return
	var me: String = _m.my_name()
	for r in reqs:
		list.add_child(_request_card(r, String(r.by) == me))
	var inset := UiStyle.inset()
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.add_child(SocialUi.scroll(list))
	_content.add_child(inset)

func _request_card(r: Dictionary, mine: bool) -> Control:
	var card := UiStyle.card(12)
	var h := UiStyle.hbox(14)
	card.add_child(h)
	h.add_child(SocialUi.slot(String(r.item), int(r.qty), 70))
	var mid := UiStyle.vbox(4)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)
	var who := "You" if mine else String(r.by)
	mid.add_child(UiStyle.label("%s %s" % [int(r.qty), ItemDB.display_name(String(r.item))], 22, UiStyle.INK, "head"))
	var sub := "%s asked · %s" % [who, SocialUi.time_left(int(r.expires) - GameState.total_minutes())]
	if int(r.tip) > 0:
		sub += " · tip %d coins (%d left)" % [int(r.tip), int(r.tip_left)]
	mid.add_child(UiStyle.label(sub, 16, UiStyle.INK_SOFT, "text"))
	var pr := UiStyle.hbox(8)
	var bar := UiStyle.progress(UiStyle.LEAF, 14)
	bar.max_value = int(r.qty)
	bar.value = int(r.got)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pr.add_child(bar)
	pr.add_child(UiStyle.label("%d / %d" % [int(r.got), int(r.qty)], 16, UiStyle.LEAF_DARK, "bold"))
	mid.add_child(pr)
	var helpers: Dictionary = r.get("helpers", {})
	if helpers.size() > 0:
		mid.add_child(UiStyle.label("Helped by " + ", ".join(helpers.keys()), 14, UiStyle.INK_SOFT, "text"))
	var right := UiStyle.vbox(6)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(right)
	var remaining := int(r.qty) - int(r.got)
	if mine:
		var b := UiStyle.button("Take down", "DangerButton", 150)
		b.pressed.connect(func():
			var dlg := UiDialog.open(self, "Take down request?", "Any tip that's left goes back to your Collection Box.",
				[["Keep it", "GhostButton"], ["Take down", "DangerButton"]])
			var choice = await dlg.chosen
			if int(choice) == 1: _m.cancel_request(String(r.id)))
		right.add_child(b)
	else:
		var have := Inventory.count(String(r.item))
		var row := UiStyle.hbox(6)
		var sp := SocialUi.spin(1, min(have, remaining), min(have, remaining), 96)
		sp.editable = have > 0
		row.add_child(sp)
		var give := UiStyle.button("Give", "PrimaryButton", 110)
		give.disabled = have <= 0
		give.pressed.connect(func():
			if _m.fulfil(String(r.id), String(r.item), int(sp.value)):
				UiStyle.sfx("coin"))
		row.add_child(give)
		right.add_child(row)
		right.add_child(UiStyle.label("You have %d" % have, 15, UiStyle.LEAF_DARK if have > 0 else UiStyle.BERRY_DARK, "bold"))
	return card

# ------------------------------------------------------------------ post
func _postable(it: Dictionary) -> bool:
	return not (String(it.get("category", "")) in ["quest"]) and not SocialItems.is_vendor_item(String(it.id))

func _build_post() -> void:
	var h := UiStyle.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(h)
	# left: picker
	var left := UiStyle.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	var search := LineEdit.new()
	search.placeholder_text = "Search items…"
	search.text = _post_search
	search.text_changed.connect(func(t):
		_post_search = t
		_fill_picker())
	left.add_child(search)
	var cats := HFlowContainer.new()
	cats.add_theme_constant_override("h_separation", 6)
	cats.add_theme_constant_override("v_separation", 6)
	var present := {}
	for it in ItemDB.all():
		if _postable(it): present[String(it.category)] = true
	for c in ["crop", "seed", "forage", "fish", "bug", "food", "resource", "ore", "furniture", "tool"]:
		if not present.has(c): continue
		var b := UiStyle.button(UiStyle.CATEGORY_NAMES.get(c, c.capitalize()), "TabButton", 0)
		b.toggle_mode = true
		b.button_pressed = c == _post_cat
		b.pressed.connect(func():
			_post_cat = c
			refresh())
		cats.add_child(b)
	left.add_child(cats)
	var inset := UiStyle.inset()
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.name = "Picker"
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	inset.add_child(SocialUi.scroll(grid))
	left.add_child(inset)
	_picker = grid
	_fill_picker()
	# right: form
	var form := UiStyle.card(16)
	form.custom_minimum_size.x = 340
	h.add_child(form)
	var f := UiStyle.vbox(10)
	form.add_child(f)
	f.add_child(UiStyle.label("Your request", 22, UiStyle.INK, "head"))
	var sel := UiStyle.hbox(10)
	sel.add_child(SocialUi.slot(_post_item, 0, 64))
	sel.add_child(UiStyle.label(ItemDB.display_name(_post_item) if _post_item != "" else "Pick an item", 20,
		UiStyle.INK if _post_item != "" else UiStyle.INK_SOFT, "bold"))
	f.add_child(sel)
	var q := UiStyle.hbox(8)
	q.add_child(UiStyle.label("How many", 18, UiStyle.INK, "body"))
	q.add_child(UiStyle.expander())
	var qs := SocialUi.spin(1, SocialCore.MAX_QTY, _post_qty)
	qs.value_changed.connect(func(v): _post_qty = int(v))
	q.add_child(qs)
	f.add_child(q)
	var t := UiStyle.hbox(8)
	t.add_child(UiStyle.label("Coin tip", 18, UiStyle.INK, "body"))
	t.add_child(UiStyle.expander())
	var ts := SocialUi.spin(0, min(Inventory.coins, SocialCore.MAX_TIP), _post_tip)
	ts.step = 5
	ts.value_changed.connect(func(v): _post_tip = int(v))
	t.add_child(ts)
	f.add_child(t)
	f.add_child(SocialUi.wrap_label("The tip is held by the board and shared out as neighbours deliver. Anything " +
		"unused comes back if the request expires (3 days) or you take it down.", 14))
	var active: int = _m.my_requests().size()
	var post := UiStyle.button("Pin to the board", "PrimaryButton", 0)
	post.disabled = _post_item == "" or active >= SocialCore.MAX_ACTIVE
	post.pressed.connect(func():
		if _m.post_request(_post_item, _post_qty, _post_tip):
			_post_item = ""
			_post_tip = 0
			tab = "requests"
			refresh())
	f.add_child(post)
	f.add_child(UiStyle.req_badge("%d / %d requests pinned" % [active, SocialCore.MAX_ACTIVE], active < SocialCore.MAX_ACTIVE))

var _picker: GridContainer

func _fill_picker() -> void:
	if _picker == null: return
	UiStyle.clear(_picker)
	var items: Array = ItemDB.all().filter(func(it): return _postable(it) and (
		(_post_search == "" and String(it.category) == _post_cat) or
		(_post_search != "" and String(it.name).to_lower().contains(_post_search.to_lower()))))
	items.sort_custom(func(a, b): return String(a.name) < String(b.name))
	for it in items.slice(0, 120):
		var s := SocialUi.slot(String(it.id), 0, 62)
		s.selected = String(it.id) == _post_item
		s.pressed.connect(func():
			_post_item = String(it.id)
			UiStyle.sfx("ui_click")
			refresh())
		_picker.add_child(s)

# ------------------------------------------------------------------ box
func _build_box() -> void:
	var b: Dictionary = _m.my_box()
	var h := UiStyle.hbox(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(h)
	var left := UiStyle.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(left)
	left.add_child(SocialUi.wrap_label("Everything neighbours bring for your requests, plus returned tips, waits here " +
		"until you collect it — even across play sessions.", 16))
	var inset := UiStyle.inset()
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var items: Dictionary = b.get("items", {})
	for k in items:
		grid.add_child(SocialUi.slot(String(k), int(items[k]), 76))
	if items.is_empty() and int(b.get("coins", 0)) <= 0:
		inset.add_child(SocialUi.empty_note("Your Collection Box is empty."))
	else:
		inset.add_child(SocialUi.scroll(grid))
	left.add_child(inset)
	var row := UiStyle.hbox(10)
	if int(b.get("coins", 0)) > 0:
		row.add_child(UiStyle.label("+ %s coins" % UiStyle.format_num(int(b.coins)), 20, UiStyle.GOLD_DARK, "bold"))
	row.add_child(UiStyle.expander())
	var col := UiStyle.button("Collect all", "PrimaryButton", 200)
	col.disabled = items.is_empty() and int(b.get("coins", 0)) <= 0
	col.pressed.connect(func(): _m.collect_box())
	row.add_child(col)
	left.add_child(row)
	var notes := UiStyle.card(14)
	notes.custom_minimum_size.x = 360
	h.add_child(notes)
	var nv := UiStyle.vbox(6)
	notes.add_child(nv)
	nv.add_child(UiStyle.label("Recent notes", 20, UiStyle.INK, "head"))
	var arr: Array = b.get("notes", [])
	if arr.is_empty():
		nv.add_child(UiStyle.label("Nothing yet.", 16, UiStyle.INK_SOFT, "text"))
	for n in arr.slice(0, 9):
		nv.add_child(SocialUi.wrap_label("• " + String(n.get("text", "")), 15, UiStyle.INK, "text"))

# ------------------------------------------------------------------ tokens
func _build_tokens() -> void:
	var rep: Dictionary = _m.me_rep()
	var head := UiStyle.card(14)
	_content.add_child(head)
	var hh := UiStyle.hbox(18)
	head.add_child(hh)
	hh.add_child(SocialUi.token_pill(int(rep.get("tokens", 0))))
	var tv := UiStyle.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hh.add_child(tv)
	var neigh := int(rep.get("neigh", 0))
	tv.add_child(UiStyle.label("%s · Neighbourliness %d" % [rep.get("title", ""), neigh], 20, UiStyle.PLUM, "head"))
	var nxt := SocialCore.next_title(neigh)
	var bar := UiStyle.progress(UiStyle.PLUM, 12)
	if nxt.size() > 0:
		bar.max_value = int(nxt[0])
		bar.value = neigh
		tv.add_child(bar)
		tv.add_child(UiStyle.label("%d more to become \"%s\"" % [int(nxt[0]) - neigh, nxt[1]], 14, UiStyle.INK_SOFT, "text"))
	hh.add_child(UiStyle.label("Today %d / %d tokens" % [int(rep.get("day_tokens", 0)), SocialCore.HELPER_DAILY_TOKENS],
		16, UiStyle.INK_SOFT, "bold"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for e in SocialItems.STOCK:
		grid.add_child(_vendor_card(e, int(rep.get("tokens", 0))))
	var inset := UiStyle.inset()
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.add_child(SocialUi.scroll(grid))
	_content.add_child(inset)

func _vendor_card(e: Array, tokens: int) -> Control:
	var card := UiStyle.card(10)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UiStyle.hbox(10)
	card.add_child(h)
	h.add_child(SocialUi.slot(String(e[0]), 0, 64))
	var v := UiStyle.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	v.add_child(UiStyle.label(String(e[1]), 18, UiStyle.INK, "bold"))
	var d := SocialUi.wrap_label(String(e[5]), 13)
	d.custom_minimum_size.x = 170
	v.add_child(d)
	var row := UiStyle.hbox(6)
	row.add_child(SocialUi.token_icon(20))
	row.add_child(UiStyle.label(str(e[2]), 17, UiStyle.BERRY_DARK, "bold"))
	row.add_child(UiStyle.expander())
	var buy := UiStyle.button("Buy", "AccentButton", 70)
	buy.disabled = tokens < int(e[2])
	buy.pressed.connect(func(): _m.vendor_buy(String(e[0])))
	row.add_child(buy)
	v.add_child(row)
	return card

# ------------------------------------------------------------------ community goals
func _build_community() -> void:
	_content.add_child(SocialUi.wrap_label("Goals the whole valley works on together. Everything counts, nothing is required " +
		"— when a goal is reached, something lovely happens for everyone.", 16))
	var list := UiStyle.vbox(10)
	var goals: Array = _m.goals()
	if goals.is_empty():
		list.add_child(SocialUi.empty_note("New goals are being written up. Check back soon!"))
	for g in goals:
		list.add_child(_goal_card(g))
	var hist: Array = _m.view.get("goal_history", [])
	if hist.size() > 0:
		list.add_child(UiStyle.label("Recently", 20, UiStyle.INK, "head"))
		for e in hist.slice(0, 4):
			var tx := ("✓ " if e.get("done", false) else "· ") + String(e.get("title", ""))
			tx += "  — %d neighbours helped" % int(e.get("helpers", 0)) if e.get("done", false) else "  — faded (%d / %d)" % [int(e.progress), int(e.target)]
			list.add_child(UiStyle.label(tx, 15, UiStyle.LEAF_DARK if e.get("done", false) else UiStyle.INK_SOFT, "text"))
	var inset := UiStyle.inset()
	inset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.add_child(SocialUi.scroll(list))
	_content.add_child(inset)

const ACTIVITY_TEXT := {"gathered": "gather wood, ore or forage", "help_request": "help with a Help Board request",
	"event_attended": "join a village event", "fish_caught": "catch a fish", "bug_caught": "catch a bug", "crop_planted": "plant a seed",
	"crop_harvested": "harvest a crop", "dish_cooked": "cook a dish", "item_crafted": "craft something",
	"tree_felled": "fell a tree", "rock_mined": "break a rock"}

func _goal_card(g: Dictionary) -> Control:
	var card := UiStyle.card(14)
	var h := UiStyle.hbox(16)
	card.add_child(h)
	var v := UiStyle.vbox(5)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var tr := UiStyle.hbox(8)
	tr.add_child(UiStyle.label(String(g.title), 22, UiStyle.INK, "head"))
	tr.add_child(UiStyle.expander())
	tr.add_child(UiStyle.label(SocialUi.time_left(int(g.get("ends", 0)) - GameState.total_minutes()), 15, UiStyle.INK_SOFT, "bold"))
	v.add_child(tr)
	if String(g.get("desc", "")) != "":
		v.add_child(SocialUi.wrap_label(String(g.desc), 15))
	var pr := UiStyle.hbox(8)
	var bar := UiStyle.progress(UiStyle.GOLD, 18)
	bar.max_value = int(g.target)
	bar.value = int(g.progress)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pr.add_child(bar)
	pr.add_child(UiStyle.label("%s / %s" % [UiStyle.format_num(int(g.progress)), UiStyle.format_num(int(g.target))], 17, UiStyle.GOLD_DARK, "bold"))
	v.add_child(pr)
	if String(g.get("line", "")) != "":
		v.add_child(SocialUi.wrap_label("“%s”" % String(g.line), 15, UiStyle.WOOD, "text"))
	var rw: Dictionary = g.get("reward", {})
	if String(rw.get("text", "")) != "":
		v.add_child(UiStyle.label("Reward: " + String(rw.text), 15, UiStyle.PLUM, "bold"))
	elif int(rw.get("tokens", 0)) > 0:
		v.add_child(UiStyle.label("Reward: %d Hearth Tokens for every helper" % int(rw.tokens), 15, UiStyle.PLUM, "bold"))
	var side := UiStyle.vbox(4)
	side.custom_minimum_size.x = 250
	h.add_child(side)
	side.add_child(UiStyle.label("Top neighbours", 16, UiStyle.INK, "bold"))
	if int(rw.get("tokens", 0)) > 0 or String(rw.get("cosmetic", "")) != "":
		var hr := "Helpers get %d tokens" % int(rw.get("tokens", 0))
		if String(rw.get("cosmetic", "")) != "": hr += " + " + String(rw.cosmetic)
		side.add_child(UiStyle.label(hr, 14, UiStyle.BERRY_DARK, "bold"))
	var top: Array = g.get("top", [])
	if top.is_empty():
		side.add_child(UiStyle.label("Be the first!", 15, UiStyle.INK_SOFT, "text"))
	for i in top.size():
		side.add_child(UiStyle.label("%d. %s — %d" % [i + 1, top[i][0], int(top[i][1])], 15,
			UiStyle.GOLD_DARK if i == 0 else UiStyle.INK, "text"))
	if String(g.get("kind", "")) == "activity":
		v.add_child(UiStyle.label("Counts automatically every time you %s." % ACTIVITY_TEXT.get(String(g.activity), "help"),
			15, UiStyle.LEAF_DARK, "bold"))
	else:
		v.add_child(_donate_row(g))
	return card

func _donate_row(g: Dictionary) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	var acc: Dictionary = g.get("accept", {})
	var cats: Array = acc.get("categories", [])
	var ids: Array = acc.get("items", [])
	var have := {}
	for s in Inventory.slots:
		if s.is_empty(): continue
		var it := ItemDB.get_item(s.id)
		if String(s.id) in ids or String(it.get("category", "")) in cats:
			have[s.id] = int(have.get(s.id, 0)) + int(s.qty)
	if have.is_empty():
		var want := []
		for c in cats: want.append(UiStyle.CATEGORY_NAMES.get(c, c))
		for i in ids: want.append(ItemDB.display_name(i))
		row.add_child(UiStyle.label("Bring: " + ", ".join(want), 15, UiStyle.INK_SOFT, "bold"))
		return row
	for id in have:
		var cell := UiStyle.hbox(4)
		var s := SocialUi.slot(String(id), int(have[id]), 52)
		s.tooltip_text = "Donate all your %s" % ItemDB.display_name(String(id))
		s.pressed.connect(func():
			_m.donate_goal(String(g.id), {String(id): int(have[id])}))
		cell.add_child(s)
		row.add_child(cell)
	row.add_child(UiStyle.label("Click an item to donate the stack", 14, UiStyle.INK_SOFT, "text"))
	return row
