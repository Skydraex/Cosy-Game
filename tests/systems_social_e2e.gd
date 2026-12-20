extends Node
## Social end-to-end test through the REAL SocialManager node, HUD panels and Inventory (Systems team).
##   solo:   tools/godot.sh --headless res://tests/systems_social_e2e.tscn -- --role=solo
##   co-op:  ... -- --role=host --name=Hosty   and, once the host prints "host listening",   ... -- --role=client --name=Visitor
## Solo: Help Board (post / tip escrow / cancel / refund / Collection Box), villager requests -> Hearth Tokens -> Token Stall,
##       Community Goals (donate + activity + completion reward), booth open/leave, panels, save + reload of the world.
## Co-op: client fulfils the host's request, host collects; booth trade with lock / unlock-on-change / confirm and the
##        atomic host swap (item + coin totals conserved across both bags); client goal donation shows on the host.
## Prints "[social-e2e] <role> PASS|FAIL ..." and "[social-e2e] <role> RESULT fails=N checks=M".

var args := {}
var role := "solo"
var fails := 0
var checks := 0
var so: Node
var hud: Node
var done_trades: Array = []
var fulfilled: Array = []
var contributed: Array = []

func check(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[social-e2e] %s %s %s" % [role, "PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

## Polls until cond() is true or `secs` passed. Returns the last cond() value.
func until(cond: Callable, secs := 20.0) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call(): return true
		await wait(0.2)
		t += 0.2
	return cond.call()

func part(n: String) -> Node:
	return get_tree().root.get_node_or_null("Main/WorldRoot/" + n)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1]
	role = args.get("role", "solo")
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	var me_name: String = args.get("name", {"solo": "SoloSocial", "host": "Hosty", "client": "Visitor"}.get(role, "P"))
	GameState.profile = {"name": me_name, "appearance": {}}
	Inventory.clear()
	Skills.reset()
	load("res://src/gameplay/starting_kit.gd").give()
	match role:
		"solo": main.start_host(false, "SocialE2ESolo", false)
		"host": main.start_host(true, "SocialE2ECoop", false)
		_: main.start_join("127.0.0.1")
	var t := 0.0
	while Net.local_player() == null and t < 150.0:
		await wait(0.5)
		t += 0.5
	check(Net.local_player() != null, "spawned in the world (%.0f s)" % t)
	so = part("Social")
	hud = part("HUD")
	check(so != null and so.get("client") != null, "Social node ready")
	if so == null or Net.local_player() == null:
		return _finish()
	so.trade_completed.connect(func(i): done_trades.append(i))
	so.request_fulfilled.connect(func(i): fulfilled.append(i))
	so.goal_contributed.connect(func(i): contributed.append(i))
	await wait(1.0)
	match role:
		"solo": await _solo()
		"host": await _host()
		_: await _client()
	_finish()

func _finish() -> void:
	print("[social-e2e] %s RESULT fails=%d checks=%d" % [role, fails, checks])
	await wait(float(args.get("linger", "1")))
	for f in ["user://characters/SoloSocial.json", "user://characters/Hosty.json", "user://characters/Visitor.json",
			"user://worlds/SocialE2ESolo.json", "user://worlds/SocialE2ECoop.json"]:
		if role != "client" or f.contains("Visitor"): DirAccess.remove_absolute(f)
	get_tree().quit(1 if fails else 0)

# ------------------------------------------------------------------ helpers
func _goal(kind: String) -> Dictionary:
	for g in so.goals():
		if String(g.kind) == kind: return g
	return {}

## An item this donate goal accepts.
func _goal_item(g: Dictionary) -> String:
	var acc: Dictionary = g.get("accept", {})
	for id in acc.get("items", []):
		if ItemDB.has(id): return id
	for it in ItemDB.all():
		if String(it.category) in Array(acc.get("categories", [])): return it.id
	return ""

func _at_booth(i: int) -> void:
	var p: Vector3 = so.site.booth_position(i)
	if p != Vector3.INF: Net.local_player().global_position = p + Vector3(0, 0.3, 0)

func _panel() -> String:
	return String(hud.get("current_panel")) if hud else ""

func _total(id: String) -> int:
	return Inventory.count(id)

# ------------------------------------------------------------------ SOLO
func _solo() -> void:
	var me: String = so.my_name()
	# --- panels
	for tab in ["requests", "post", "box", "tokens", "community"]:
		so.open_board(tab)
		await get_tree().process_frame
		check(_panel() == "help_board", "Help Board panel opens on tab '%s'" % tab)
	if hud and hud.has_method("close_panel"): hud.close_panel()
	await get_tree().process_frame
	# --- post / tip escrow / own-request guard / cancel / refund through the Collection Box
	var c0: int = Inventory.coins
	check(so.post_request("log", 5, 20), "post a request (5 logs, 20 coin tip)")
	await get_tree().process_frame
	var mine: Array = so.my_requests()
	check(mine.size() == 1 and Inventory.coins == c0 - 20, "request is on the board and the tip left the wallet")
	check(so.client.pending_count() == 0, "deposit journal is empty after the host answered")
	Inventory.add("log", 6)
	var logs: int = _total("log")
	if mine.size() == 1:
		so.fulfil(String(mine[0].id), "log", 2)
		await get_tree().process_frame
		check(_total("log") == logs and so.my_requests()[0].got == 0, "can't fill your own request (items rolled back)")
		so.cancel_request(String(mine[0].id))
		await get_tree().process_frame
		check(so.my_requests().is_empty() and int(so.my_box().coins) == 20, "cancel returns the tip to the Collection Box")
		so.collect_box()
		await get_tree().process_frame
		check(Inventory.coins == c0 and so.box_count() == 0, "collecting the box puts the coins back in the wallet")
	# --- villager requests: the solo way to earn Hearth Tokens
	var npc_reqs: Array = so.requests().filter(func(r): return r.get("npc", false))
	check(npc_reqs.size() >= 1, "villagers pinned requests (%d) so a solo world has someone to help" % npc_reqs.size())
	var tokens0: int = so.tokens()
	if npc_reqs.size() >= 1:
		var r: Dictionary = npc_reqs[0]
		Inventory.add(String(r.item), int(r.qty) + 2)
		var have: int = _total(String(r.item))
		var coins1: int = Inventory.coins
		so.fulfil(String(r.id), String(r.item), int(r.qty) + 2)
		await get_tree().process_frame
		check(_total(String(r.item)) == have - int(r.qty), "villager request takes exactly what it needs, extra handed back")
		check(Inventory.coins == coins1 + int(r.tip), "villager's tip paid (+%d)" % int(r.tip))
		check(so.tokens() > tokens0 and so.neighbourliness() >= 2, "Hearth Tokens + Neighbourliness earned (%d tokens)" % so.tokens())
		check(fulfilled.size() == 1 and fulfilled[0].get("completed", false), "request_fulfilled signal (quests hook)")
		check(not so.requests().any(func(x): return x.id == r.id), "completed villager request leaves the board")
	# --- Token Stall (tokens from a Hearthlight Bundle reward are paid into the same wallet)
	so.credit_tokens(10, "test")
	await get_tree().process_frame
	var tk: int = so.tokens()
	check(tk >= 10, "bundle-style token credit reaches the wallet (%d)" % tk)
	so.vendor_buy("hydrangea_bush")
	await get_tree().process_frame
	check(Inventory.count("hydrangea_bush") == 1 and so.tokens() == tk - 7, "Token Stall: bought a Hydrangea Bush for 7 tokens")
	so.vendor_buy("garden_swing", 10)
	await get_tree().process_frame
	check(Inventory.count("garden_swing") == 0 and so.tokens() == tk - 7, "Token Stall refuses when tokens are short")
	# --- Community Goals
	var gs: Array = so.goals()
	check(gs.size() == 2, "two Community Goals are running (%s)" % ", ".join(gs.map(func(g): return String(g.title))))
	var dg := _goal("donate")
	var ag := _goal("activity")
	check(not dg.is_empty() and not ag.is_empty(), "one donate goal and one activity goal")
	if not dg.is_empty():
		var item := _goal_item(dg)
		check(item != "", "donate goal accepts a real item (%s)" % item)
		Inventory.add(item, 6)
		var had: int = _total(item)
		so.donate_goal(String(dg.id), {item: 4})
		await get_tree().process_frame
		var dg2 := _goal("donate")
		check(_total(item) == had - 4 and int(dg2.get("progress", 0)) == int(dg.progress) + 4, "donation consumed and counted (%d/%d)" % [int(dg2.get("progress", 0)), int(dg2.get("target", 0))])
		check(contributed.size() == 1 and dg2.get("top", []).size() >= 1 and dg2.top[0][0] == me, "contributor credited by name")
		var wrong := "log" if item != "log" and not so.core.goals.accepts_item(String(dg.id), "log") else "stone"
		Inventory.add(wrong, 2)
		var w0: int = _total(wrong)
		so.donate_goal(String(dg.id), {wrong: 2})
		await get_tree().process_frame
		check(_total(wrong) == w0, "wrong item is refused and handed back")
	if not ag.is_empty():
		var p0 := int(ag.progress)
		so._act(String(ag.activity), 3)
		await wait(3.6)      # activity is flushed to the host every 3 s
		var ag2 := {}
		for g in so.goals():
			if g.id == ag.id: ag2 = g
		check(int(ag2.get("progress", -1)) == p0 + 3, "activity (%s) reported and counted (%d/%d)" % [ag.activity, int(ag2.get("progress", -1)), int(ag2.get("target", 0))])
		# finish it: every contributor is rewarded and the next goal rotates in
		var tk2: int = so.tokens()
		var left: int = int(ag2.get("target", 0)) - int(ag2.get("progress", 0))
		while left > 0:
			so.core.goal_progress(me, {String(ag.activity): mini(left, 40)})
			left -= 40
		so._flush()
		await get_tree().process_frame
		check(so.view.get("goal_history", []).size() >= 1 and so.view.goal_history[0].get("done", false), "goal completes and moves to history")
		check(so.tokens() >= tk2, "completion reward reaches contributors (tokens %d -> %d)" % [tk2, so.tokens()])
		check(so.goals().size() == 2, "the next goal rotated in")
	# --- Trading Post: open a booth alone, walk away
	_at_booth(1)
	await wait(0.3)
	so.booth_join(1)
	await get_tree().process_frame
	check(so.my_booth_id() == 1 and String(so.my_booth().phase) == "waiting", "booth 2 opened, waiting for a partner")
	so.trade_offer({"log": 1}, 0)
	await get_tree().process_frame
	check(so.my_booth().offers.is_empty() or so.my_booth().offers.get(me, {}).get("items", {}).is_empty(), "no offers until a partner arrives")
	Net.local_player().global_position += Vector3(30, 0, 0)
	await wait(0.5)
	check(so.my_booth_id() == -1, "walking away frees the booth")
	# --- no error flood + save / reload of the social world state
	GameState.save_world()
	var saved = JSON.parse_string(FileAccess.get_file_as_string("user://worlds/SocialE2ESolo.json"))
	var sw: Dictionary = saved.get("social", saved.get("world", {}).get("social", {})) if saved is Dictionary else {}
	check(sw.has("goals") and sw.has("rep") and int(sw.rep.get(me, {}).get("tokens", -1)) == so.tokens(), "social state (tokens, goals) is in the saved world")
	var core2 := SocialCore.new(sw.duplicate(true), func(): return GameState.total_minutes())
	check(core2.public_view().goals.size() == 2 and int(core2.rep(me).tokens) == so.tokens(), "saved world reloads into a fresh SocialCore")

# ------------------------------------------------------------------ CO-OP: shared trade script
const HOST_OFFER := {"items": {"stone": 3}, "coins": 10}
const CLIENT_OFFER := {"items": {"fiber": 4}, "coins": 0}

func _offer_matches(o: Dictionary, want: Dictionary) -> bool:
	return SocialCore.items_equal(o.get("items", {}), want.items) and int(o.get("coins", 0)) == int(want.coins)

## Drives one side of a booth trade purely from the replicated booth view. `tamper`: change my offer once after both
## sides have locked (must unlock both), then put it back.
func _trade(my_offer: Dictionary, their_offer: Dictionary, partner: String, tamper: bool) -> void:
	var me: String = so.my_name()
	var tampered := not tamper
	var sent_rev := -1
	var t := 0.0
	while done_trades.is_empty() and t < 60.0:
		var b: Dictionary = so.my_booth()
		if not b.is_empty() and String(b.phase) == "open":
			var mine: Dictionary = b.offers.get(me, {})
			var theirs: Dictionary = b.offers.get(partner, {})
			var both_locked: bool = b.lock.get(me, false) and b.lock.get(partner, false)
			if not _offer_matches(mine, my_offer):
				if sent_rev != int(b.rev):
					sent_rev = int(b.rev)
					so.trade_offer(my_offer.items, int(my_offer.coins))
			elif _offer_matches(theirs, their_offer):
				if not b.lock.get(me, false):
					so.trade_lock(true)
				elif both_locked and not tampered:
					tampered = true
					so.trade_offer({}, 999)                      # anti-scam: swap my goods for something else after the lock
					await until(func(): return not so.my_booth().get("lock", {}).get(partner, false), 10.0)
					var b2: Dictionary = so.my_booth()
					check(not b2.lock.get(me, false) and not b2.lock.get(partner, false) and b2.conf.is_empty(),
						"changing an offer after both locked unlocks BOTH sides and clears confirms")
					sent_rev = -1
				elif both_locked and not b.conf.get(me, false):
					so.trade_confirm()
		await wait(0.25)
		t += 0.25

func _host() -> void:
	var me: String = so.my_name()
	print("[social-e2e] host listening")
	check(await until(func(): return Net.players.size() >= 2, 150.0), "a friend joined")
	var friend := ""
	for pid in Net.players:
		if String(Net.players[pid].name) != me: friend = String(Net.players[pid].name)
	# --- Help Board across players
	var c0: int = Inventory.coins
	var log0: int = _total("log")
	so.post_request("log", 5, 30)
	check(await until(func(): return int(so.my_box().get("items", {}).get("log", 0)) == 5, 40.0), "friend's delivery is waiting in my Collection Box")
	check(so.my_requests().is_empty(), "my request is complete and off the board")
	so.collect_box()
	check(await until(func(): return _total("log") == log0 + 5, 10.0), "collected 5 logs from the box")
	check(Inventory.coins == c0 - 30, "the tip was paid out of my wallet (30)")
	check(int(so.view.get("rep", {}).get(friend, {}).get("tokens", 0)) > 0, "friend earned Hearth Tokens")
	# --- Trading Post
	Inventory.add("stone", 5)
	var stone0: int = _total("stone")
	var fiber0: int = _total("fiber")
	var c1: int = Inventory.coins
	_at_booth(0)
	await wait(0.3)
	so.booth_join(0)
	check(await until(func(): return String(so.my_booth().get("phase", "")) == "open", 40.0), "friend joined my booth, trade window can open")
	check(_panel() == "trade", "trade window opened by itself")
	await _trade(HOST_OFFER, CLIENT_OFFER, friend, true)
	check(done_trades.size() == 1, "trade completed")
	check(await until(func(): return _total("fiber") == fiber0 + 4, 10.0), "received 4 fiber")
	check(_total("stone") == stone0 - 3 and Inventory.coins == c1 - 10, "gave exactly 3 stone + 10 coins")
	check(so.core.s.trade_log.size() == 1 and so.core.s.outbox.get(me, {}).is_empty(), "trade logged, nothing left parked on the host")
	check(String(so.my_booth().get("phase", "")) == "open" and so.my_booth().offers.get(me, {}).get("items", {}).is_empty(), "booth reset for another trade")
	so.booth_leave()
	# --- Community Goal: the friend's donation shows up here
	var dg := _goal("donate")
	check(await until(func(): return _goal("donate").get("top", []).any(func(e): return e[0] == friend), 40.0), "friend's Community Goal donation counted on the host")
	check(int(_goal("donate").get("progress", 0)) >= int(dg.get("progress", 0)), "goal progress replicated")
	check(so.client.pending_count() == 0, "no unfinished transactions")
	await wait(4.0)

func _client() -> void:
	var me: String = so.my_name()
	var host := ""
	for pid in Net.players:
		if String(Net.players[pid].name) != me: host = String(Net.players[pid].name)
	check(host != "", "I can see the host (%s)" % host)
	check(so.core == null and so.goals().size() == 2, "client has no core; goals arrived by replication")
	# --- fulfil the host's request
	check(await until(func(): return so.requests().any(func(r): return r.by == host), 60.0), "host's request appears on my board")
	var rq: Dictionary = {}
	for r in so.requests():
		if r.by == host: rq = r
	Inventory.add("log", 8)
	var log0: int = _total("log")
	var c0: int = Inventory.coins
	so.fulfil(String(rq.get("id", "")), "log", 8)
	check(await until(func(): return fulfilled.size() == 1, 15.0), "delivery accepted by the host")
	check(_total("log") == log0 - 5, "only the 5 needed were taken, 3 handed back")
	check(Inventory.coins == c0 + 30, "I got the 30 coin tip")
	check(await until(func(): return so.tokens() > 0, 10.0), "I earned Hearth Tokens (%d)" % so.tokens())
	# --- trade at the host's booth
	Inventory.add("fiber", 6)
	var fiber0: int = _total("fiber")
	var stone0: int = _total("stone")
	var c1: int = Inventory.coins
	check(await until(func(): return String(so.booths.get(0, {}).get("a", "")) == host, 60.0), "host is waiting at booth 1")
	_at_booth(0)
	await wait(0.3)
	so.booth_join(0)
	check(await until(func(): return so.my_booth_id() == 0, 10.0), "joined the booth")
	await _trade(CLIENT_OFFER, HOST_OFFER, host, false)
	check(done_trades.size() == 1, "trade completed")
	check(await until(func(): return _total("stone") == stone0 + 3 and Inventory.coins == c1 + 10, 10.0), "received 3 stone + 10 coins")
	check(_total("fiber") == fiber0 - 4, "gave exactly 4 fiber")
	# --- Community Goal donation
	var dg := _goal("donate")
	var item := _goal_item(dg)
	Inventory.add(item, 3)
	var had: int = _total(item)
	so.donate_goal(String(dg.get("id", "")), {item: 3})
	check(await until(func(): return contributed.size() == 1, 15.0), "goal donation accepted by the host")
	check(_total(item) == had - 3, "donated items left my bag")
	check(so.client.pending_count() == 0, "no unfinished transactions")
	await wait(2.0)
