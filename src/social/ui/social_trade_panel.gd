extends UiPanel
## Trade window (HUD panel "trade"), only reachable from a Trading Post booth.
## Left: your offer (click a slot to take it back). Right: your partner's offer. Below: your bag (click = add 1,
## right-click = add the whole stack). Lock → Confirm; ANY change to either offer unlocks both sides (host rule).
## Closing the window (or walking away) leaves the booth; the trade is cancelled safely at any time.

var _m: Node
var _status: Label
var _my_col: VBoxContainer
var _their_col: VBoxContainer
var _bag_grid: GridContainer
var _lock_btn: Button
var _confirm_btn: Button
var _coins: SpinBox
var _coin_timer: Timer
var _ignore_coin := false
var _log_box: VBoxContainer

func _init() -> void:
	super()
	title = "Trading Post"
	window_size = Vector2(1080, 700)

func _build() -> void:
	_m = SocialUi.mgr(self)
	win.header_right.add_child(coins_pill())
	_status = UiStyle.label("", 19, UiStyle.INK, "bold")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	win.body.add_child(_status)
	var cols := UiStyle.hbox(14)
	win.body.add_child(cols)
	_my_col = UiStyle.vbox(8)
	_their_col = UiStyle.vbox(8)
	for c in [_my_col, _their_col]:
		var card := UiStyle.card(14)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_child(c)
		cols.add_child(card)
	var lower := UiStyle.hbox(14)
	lower.size_flags_vertical = Control.SIZE_EXPAND_FILL
	win.body.add_child(lower)
	var bag_card := UiStyle.inset()
	bag_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bv := UiStyle.vbox(6)
	bag_card.add_child(bv)
	bv.add_child(UiStyle.label("Your bag — click to add 1, right-click to add the stack", 15, UiStyle.INK_SOFT, "bold"))
	_bag_grid = GridContainer.new()
	_bag_grid.columns = 12
	_bag_grid.add_theme_constant_override("h_separation", 5)
	_bag_grid.add_theme_constant_override("v_separation", 5)
	bv.add_child(SocialUi.scroll(_bag_grid))
	lower.add_child(bag_card)
	var side := UiStyle.vbox(10)
	side.custom_minimum_size.x = 250
	lower.add_child(side)
	_lock_btn = UiStyle.button("Lock offer", "SkyButton", 0)
	_lock_btn.pressed.connect(_on_lock)
	side.add_child(_lock_btn)
	_confirm_btn = UiStyle.button("Confirm trade", "PrimaryButton", 0)
	_confirm_btn.pressed.connect(func(): _m.trade_confirm())
	side.add_child(_confirm_btn)
	var cancel := UiStyle.button("Leave booth", "GhostButton", 0)
	cancel.pressed.connect(func(): close_requested.emit())
	side.add_child(cancel)
	side.add_child(SocialUi.wrap_label("Both lock, then both confirm. Any change unlocks both sides, so nobody can swap " +
		"something at the last second.", 13))
	_log_box = UiStyle.vbox(2)
	side.add_child(_log_box)
	_coin_timer = Timer.new()
	_coin_timer.one_shot = true
	_coin_timer.wait_time = 0.45
	_coin_timer.timeout.connect(_send_offer)
	add_child(_coin_timer)
	if _m:
		_m.booths_changed.connect(_on_changed)
		_m.view_changed.connect(_on_changed)
	Events.inventory_changed.connect(_on_changed)
	tree_exiting.connect(func():
		if _m:
			if _m.booths_changed.is_connected(_on_changed): _m.booths_changed.disconnect(_on_changed)
			if _m.view_changed.is_connected(_on_changed): _m.view_changed.disconnect(_on_changed)
		if Events.inventory_changed.is_connected(_on_changed): Events.inventory_changed.disconnect(_on_changed))

func _on_changed() -> void:
	if is_inside_tree():
		refresh.call_deferred()

func _booth() -> Dictionary:
	return _m.my_booth() if _m else {}

func _my_offer() -> Dictionary:
	var b := _booth()
	return b.get("offers", {}).get(_m.my_name(), {"items": {}, "coins": 0}) if not b.is_empty() else {"items": {}, "coins": 0}

func _partner() -> String:
	var b := _booth()
	if b.is_empty(): return ""
	var me: String = _m.my_name()
	return String(b.b) if String(b.a) == me else String(b.a)

func refresh() -> void:
	if _my_col == null or _m == null:
		return
	var b := _booth()
	var me: String = _m.my_name()
	var partner := _partner()
	set_title("Trading Post · Booth %d" % (int(b.get("id", 0)) + 1) if not b.is_empty() else "Trading Post")
	var phase := String(b.get("phase", "free"))
	var lock: Dictionary = b.get("lock", {})
	var conf: Dictionary = b.get("conf", {})
	if b.is_empty():
		_status.text = "You're not at a booth any more."
	elif phase == "waiting":
		_status.text = "Waiting for a neighbour to come and trade… everyone in the valley has been told you're here."
	elif phase == "escrow":
		_status.text = "Handing over… the Trading Post keeper is swapping your goods."
	elif lock.get(me, false) and lock.get(partner, false):
		_status.text = "Both offers locked. Confirm when you're happy!" if not conf.get(me, false) else "Confirmed — waiting for %s…" % partner
	elif lock.get(me, false):
		_status.text = "Locked. Waiting for %s to lock their offer." % partner
	else:
		_status.text = "Trading with %s. Add items or coins, then lock your offer." % partner
	_fill_offer(_my_col, "Your offer", _my_offer(), true, lock.get(me, false), conf.get(me, false))
	var theirs: Dictionary = b.get("offers", {}).get(partner, {"items": {}, "coins": 0})
	_fill_offer(_their_col, ("%s's offer" % partner) if partner != "" else "Waiting for a partner", theirs, false,
		lock.get(partner, false), conf.get(partner, false))
	_fill_bag()
	var open := phase == "open"
	_lock_btn.disabled = not open
	_lock_btn.text = "Unlock" if lock.get(me, false) else "Lock offer"
	_confirm_btn.disabled = not (open and lock.get(me, false) and lock.get(partner, false) and not conf.get(me, false))
	UiStyle.clear(_log_box)
	var tlog: Array = _m.view.get("trade_log", [])
	var mine := tlog.filter(func(e): return e.a == me or e.b == me)
	if mine.size() > 0:
		_log_box.add_child(UiStyle.label("Your recent trades", 15, UiStyle.INK, "bold"))
		for e in mine.slice(0, 4):
			var other: String = e.b if e.a == me else e.a
			var got: Dictionary = e.b_items if e.a == me else e.a_items
			var gotc: int = int(e.b_coins if e.a == me else e.a_coins)
			_log_box.add_child(SocialUi.wrap_label("with %s: got %s" % [other, SocialCore.items_text(got, gotc)], 13))

func _fill_offer(col: VBoxContainer, head: String, offer: Dictionary, mine: bool, locked: bool, confirmed: bool) -> void:
	UiStyle.clear(col)
	var top := UiStyle.hbox(8)
	top.add_child(UiStyle.label(head, 21, UiStyle.INK, "head"))
	top.add_child(UiStyle.expander())
	if confirmed:
		top.add_child(UiStyle.req_badge("Confirmed", true))
	elif locked:
		top.add_child(UiStyle.req_badge("Locked", true))
	else:
		top.add_child(UiStyle.req_badge("Editing", false))
	col.add_child(top)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var items: Dictionary = offer.get("items", {})
	var keys := items.keys()
	for i in SocialCore.TRADE_MAX_STACKS:
		var s: UiSlot
		if i < keys.size():
			s = SocialUi.slot(String(keys[i]), int(items[keys[i]]), 70)
			if mine:
				var id := String(keys[i])
				s.clicked.connect(func(_sl, btn): _remove(id, 1 if btn == MOUSE_BUTTON_RIGHT else -1))
		else:
			s = SocialUi.slot("", 0, 70)
			s.disabled = true
		grid.add_child(s)
	col.add_child(grid)
	var cr := UiStyle.hbox(8)
	cr.add_child(UiStyle.label("Coins", 18, UiStyle.GOLD_DARK, "bold"))
	cr.add_child(UiStyle.expander())
	if mine:
		_ignore_coin = true
		_coins = SocialUi.spin(0, Inventory.coins, int(offer.get("coins", 0)), 130)
		_coins.step = 5
		_coins.editable = String(_booth().get("phase", "")) == "open"
		_coins.value_changed.connect(func(_v):
			if not _ignore_coin: _coin_timer.start())
		cr.add_child(_coins)
		_ignore_coin = false
	else:
		cr.add_child(UiStyle.label(UiStyle.format_num(int(offer.get("coins", 0))), 20, UiStyle.GOLD_DARK, "bold"))
	col.add_child(cr)

func _fill_bag() -> void:
	UiStyle.clear(_bag_grid)
	var offered: Dictionary = _my_offer().get("items", {})
	var counts := {}
	var order := []
	for s in Inventory.slots:
		if s.is_empty(): continue
		if not counts.has(s.id): order.append(s.id)
		counts[s.id] = int(counts.get(s.id, 0)) + int(s.qty)
	for id in order:
		var left: int = counts[id] - int(offered.get(id, 0))
		var tradeable := SocialCore.item_ok(String(id))
		var s := SocialUi.slot(String(id), max(0, left), 64)
		s.dim = left <= 0 or not tradeable
		if left > 0 and tradeable:
			s.clicked.connect(func(_sl, btn): _add(String(id), left if btn == MOUSE_BUTTON_RIGHT else 1, left))
		_bag_grid.add_child(s)

func _add(id: String, n: int, left: int) -> void:
	if String(_booth().get("phase", "")) != "open": return
	var items: Dictionary = Dictionary(_my_offer().get("items", {})).duplicate()
	if not items.has(id) and items.size() >= SocialCore.TRADE_MAX_STACKS:
		Events.toast.emit("Up to %d different items per trade." % SocialCore.TRADE_MAX_STACKS, "warn")
		return
	items[id] = int(items.get(id, 0)) + min(n, left)
	UiStyle.sfx("ui_click")
	_m.trade_offer(items, int(_coins.value) if _coins else 0)

func _remove(id: String, n: int) -> void:
	if String(_booth().get("phase", "")) != "open": return
	var items: Dictionary = Dictionary(_my_offer().get("items", {})).duplicate()
	if n < 0 or int(items.get(id, 0)) <= n:
		items.erase(id)
	else:
		items[id] = int(items[id]) - n
	UiStyle.sfx("ui_click")
	_m.trade_offer(items, int(_coins.value) if _coins else 0)

func _send_offer() -> void:
	if _m == null or _coins == null: return
	var offer := _my_offer()
	if int(_coins.value) != int(offer.get("coins", 0)):
		_m.trade_offer(Dictionary(offer.get("items", {})), int(_coins.value))

func _on_lock() -> void:
	var b := _booth()
	_m.trade_lock(not b.get("lock", {}).get(_m.my_name(), false))
