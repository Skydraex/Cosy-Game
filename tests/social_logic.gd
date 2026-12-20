extends Node
## Headless logic tests for src/social (Help Board, boxes, tokens, vendor, trading booths, handshake recovery).
##   tools/godot.sh --headless res://tests/social_logic.tscn
## Simulates 2 and 4 players: each has its own fake bag + SocialClient; a message "wire" connects them to one
## SocialCore (the host). Players can go offline (messages dropped both ways) to test disconnects.

var fails := 0
var checks := 0
var minute := 1440 * 2 + 600

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)

# ------------------------------------------------------------------ fake bag (limited stacks)
class FakeBag:
	var items := {}
	var money := 0
	var max_kinds := 36
	func count(id: String) -> int: return int(items.get(id, 0))
	func remove(id: String, n: int) -> bool:
		if count(id) < n: return false
		items[id] = count(id) - n
		if items[id] <= 0: items.erase(id)
		return true
	func add(id: String, n: int) -> int:
		if not items.has(id) and items.size() >= max_kinds: return n
		items[id] = count(id) + n
		return 0
	func coins() -> int: return money
	func spend(n: int) -> bool:
		if money < n: return false
		money -= n
		return true
	func add_coins(n: int) -> void: money = max(0, money + n)

# ------------------------------------------------------------------ simulated session
class Sim:
	var core: SocialCore
	var state: Dictionary
	var clients := {}
	var bags := {}
	var journals := {}
	var online := {}
	var to_host: Array = []
	var inbox := {}         # name -> [ [kind, data] ] messages received (for assertions)
	var minute_ref: Array   # [int] shared clock
	func _init(p_state: Dictionary, p_minute: Array) -> void:
		state = p_state
		minute_ref = p_minute
		core = SocialCore.new(state, func(): return minute_ref[0])
		core.set_goal_backend(SocialGoalBackend.new())   # goals tested separately (_goal_sim)
	func add_player(n: String, coins := 0, items := {}) -> void:
		var b := FakeBag.new()
		b.money = coins
		for k in items: b.items[k] = items[k]
		bags[n] = b
		if not journals.has(n): journals[n] = {}
		online[n] = true
		inbox[n] = []
		clients[n] = SocialClient.new(b, journals[n], func(kind, d): _client_send(n, kind, d), Callable(), "W", n)
	func adopt(n: String, b: FakeBag, j: Dictionary) -> void:
		bags[n] = b
		journals[n] = j
		online[n] = false
		inbox[n] = []
		clients[n] = SocialClient.new(b, j, func(kind, d): _client_send(n, kind, d), Callable(), "W", n)
	func _client_send(n: String, kind: String, d: Dictionary) -> void:
		if online.get(n, false):
			to_host.append([n, kind, d.duplicate(true)])
	func send(n: String, kind: String, d := {}) -> void:
		_client_send(n, kind, d)
		pump()
	func pump() -> void:
		var guard := 0
		while guard < 1000:
			guard += 1
			if to_host.size() > 0:
				var m: Array = to_host.pop_front()
				core.handle(m[0], m[1], m[2])
				continue
			var o := core.take_out()
			if o.is_empty():
				break
			for msg in o:
				for n in _targets(String(msg.to)):
					inbox[n].append([msg.kind, msg.data.duplicate(true)])
					clients[n].on_msg(msg.kind, msg.data.duplicate(true))
	func _targets(to: String) -> Array:
		var t := []
		for n in clients:
			if not online[n]: continue
			if to == "*" or (to.begins_with("*!") and to.substr(2) != n) or to == n:
				t.append(n)
		return t
	func disconnect_player(n: String) -> void:
		online[n] = false
		to_host = to_host.filter(func(m): return m[0] != n)
		core.player_gone(n)
		pump()
	func reconnect(n: String) -> void:
		online[n] = true
		core.resend_outbox(n)
		pump()
		clients[n].resync()
		pump()
	func got(n: String, kind: String) -> Array:
		return inbox[n].filter(func(m): return m[0] == kind)
	func clear_inbox() -> void:
		for n in inbox: inbox[n] = []
	## Total of an item across bags, boxes, outboxes and journals (pending hand-overs).
	func total(id: String) -> int:
		var t := 0
		for n in bags: t += bags[n].count(id)
		for n in state.boxes: t += int(state.boxes[n].items.get(id, 0))
		for n in state.outbox:
			for g in state.outbox[n]: t += int(state.outbox[n][g].items.get(id, 0))
		for n in journals:
			for txid in journals[n].get("pending", {}):
				t += int(journals[n].pending[txid].items.get(id, 0))
		return t
	func total_coins() -> int:
		var t := 0
		for n in bags: t += bags[n].money
		for n in state.boxes: t += int(state.boxes[n].coins)
		for n in state.outbox:
			for g in state.outbox[n]: t += int(state.outbox[n][g].coins)
		for rid in state.requests: t += int(state.requests[rid].tip_left)
		for n in journals:
			for txid in journals[n].get("pending", {}):
				t += int(journals[n].pending[txid].coins)
		return t
	func pending(n: String) -> int:
		return journals[n].get("pending", {}).size()

func _ready() -> void:
	_run.call_deferred()

func _clock() -> Array:
	return [minute]

func _run() -> void:
	print("[social-test] start")
	SocialItems.register_missing()
	_test_two_players()
	_test_board_four()
	_test_caps()
	_test_expiry_cancel()
	_test_vendor()
	_test_trade_rules()
	_test_trade_disconnects()
	_test_save_load()
	_test_views()
	_test_goals()
	print("[social-test] %d checks, %d failed" % [checks, fails])
	print("SOCIAL TESTS PASSED" if fails == 0 else "SOCIAL TESTS FAILED")
	get_tree().quit(1 if fails > 0 else 0)

# ------------------------------------------------------------------ 2 players: the whole loop once
func _test_two_players() -> void:
	print("-- 2 players")
	var clock := [minute]
	var sim := Sim.new({}, clock)
	sim.add_player("Ann", 500, {"carrot": 3})
	sim.add_player("Ben", 100, {"carrot": 20, "log": 10})
	var c0 := sim.total("carrot")
	var m0 := sim.total_coins()
	sim.clients["Ann"].deposit("post", {"item": "carrot", "qty": 8}, {}, 80)
	sim.pump()
	ok(sim.state.requests.size() == 1, "request posted")
	ok(sim.bags["Ann"].money == 420, "tip escrowed from Ann (%d)" % sim.bags["Ann"].money)
	ok(sim.pending("Ann") == 0, "Ann journal cleared after host confirm")
	ok(sim.got("Ben", "toast").size() == 1 and sim.got("Ann", "toast").size() == 0, "others told about the new request, poster not")
	var rid: String = sim.state.requests.keys()[0]
	sim.clients["Ben"].deposit("fulfil", {"rid": rid}, {"carrot": 8}, 0)
	sim.pump()
	ok(sim.state.requests.is_empty(), "request completed and removed")
	ok(sim.bags["Ben"].count("carrot") == 12, "Ben gave 8 carrots")
	ok(sim.bags["Ben"].money == 180, "Ben earned the whole tip (%d)" % sim.bags["Ben"].money)
	ok(int(sim.state.boxes["Ann"].items.carrot) == 8, "carrots wait in Ann's Collection Box")
	ok(int(sim.state.rep["Ben"].tokens) > 0, "Ben earned Hearth Tokens")
	ok(int(sim.state.rep["Ben"].neigh) == 2, "completing gives 2 Neighbourliness")
	ok(sim.got("Ann", "delivered").size() == 1, "Ann notified of delivery")
	sim.send("Ann", "collect")
	ok(sim.bags["Ann"].count("carrot") == 11, "Ann collected her carrots")
	ok(sim.state.outbox.is_empty(), "outbox cleared after ack")
	ok(sim.total("carrot") == c0 and sim.total_coins() == m0, "2p: nothing created or lost")
	# trade once
	sim.send("Ann", "booth_join", {"booth": 1})
	sim.send("Ben", "booth_join", {"booth": 1})
	ok(sim.core.booths[1].phase == "open", "2p booth open")
	sim.send("Ann", "offer", {"items": {"carrot": 5}, "coins": 20})
	sim.send("Ben", "offer", {"items": {"log": 4}, "coins": 0})
	var rev: int = sim.core.booths[1].rev
	for n in ["Ann", "Ben"]: sim.send(n, "lock", {"rev": rev, "on": true})
	for n in ["Ann", "Ben"]: sim.send(n, "confirm", {"rev": rev})
	ok(sim.bags["Ann"].count("log") == 4 and sim.bags["Ben"].count("carrot") == 17, "2p swap done")
	ok(sim.bags["Ann"].money == 400 and sim.bags["Ben"].money == 200, "2p coins swapped")
	ok(sim.state.trade_log.size() == 1, "trade logged")
	ok(sim.got("Ann", "trade_done").size() == 1 and sim.got("Ben", "trade_done").size() == 1, "trade_done sent to both")
	ok(sim.total("carrot") == c0 and sim.total("log") == 10 and sim.total_coins() == m0, "2p trade conserves everything")

# ------------------------------------------------------------------ 4 players: posting / fulfilling / partial / boxes
func _test_board_four() -> void:
	print("-- 4 players: board")
	var clock := [minute]
	var sim := Sim.new({}, clock)
	sim.add_player("Ann", 1000, {"carrot": 2, "stone": 5})
	sim.add_player("Ben", 50, {"carrot": 30, "potato": 6})
	sim.add_player("Cat", 50, {"carrot": 30, "stone": 40})
	sim.add_player("Dan", 50, {"log": 30})
	var c0 := sim.total("carrot")
	var m0 := sim.total_coins()
	var A: SocialClient = sim.clients["Ann"]
	A.deposit("post", {"item": "carrot", "qty": 10}, {}, 100)
	A.deposit("post", {"item": "stone", "qty": 20}, {}, 0)
	A.deposit("post", {"item": "log", "qty": 5}, {}, 30)
	sim.pump()
	ok(sim.state.requests.size() == 3, "3 requests posted")
	ok(sim.bags["Ann"].money == 870, "tips held (%d)" % sim.bags["Ann"].money)
	A.deposit("post", {"item": "potato", "qty": 1}, {}, 50)
	sim.pump()
	ok(sim.state.requests.size() == 3, "4th request refused (max 3 active)")
	ok(sim.bags["Ann"].money == 870, "refused request's tip rolled back")
	ok(sim.pending("Ann") == 0, "journal clear after rollback")
	ok(A.deposit("post", {"item": "carrot", "qty": 1}, {}, 99999) == "", "can't tip more coins than you have")
	sim.add_player("Eve", 100, {})
	sim.clients["Eve"].deposit("post", {"item": "no_such_item", "qty": 1}, {}, 10)
	sim.clients["Eve"].deposit("post", {"item": "carrot", "qty": 0}, {}, 10)
	sim.clients["Eve"].deposit("post", {"item": "carrot", "qty": 1}, {}, SocialCore.MAX_TIP + 1)
	sim.pump()
	ok(sim.bags["Eve"].money == 100 and sim.state.requests.size() == 3, "invalid posts refused + refunded")
	var rid_c := _rid(sim, "Ann", "carrot")
	var rid_s := _rid(sim, "Ann", "stone")
	# self-fulfil
	A.deposit("fulfil", {"rid": rid_c}, {"carrot": 2}, 0)
	sim.pump()
	ok(int(sim.state.requests[rid_c].got) == 0 and sim.bags["Ann"].count("carrot") == 2, "can't fulfil your own request (rolled back)")
	# wrong item
	sim.clients["Ben"].deposit("fulfil", {"rid": rid_c}, {"potato": 2}, 0)
	sim.pump()
	ok(sim.bags["Ben"].count("potato") == 6, "wrong item refused")
	# partial
	sim.clients["Ben"].deposit("fulfil", {"rid": rid_c}, {"carrot": 4}, 0)
	sim.pump()
	var r: Dictionary = sim.state.requests[rid_c]
	ok(int(r.got) == 4, "partial fulfil counted (4/10)")
	ok(sim.bags["Ben"].money == 90, "partial tip share 40 (%d)" % sim.bags["Ben"].money)
	ok(int(sim.state.rep["Ben"].neigh) == 1, "partial gives 1 Neighbourliness")
	# over-fulfil: Cat sends 10, only 6 needed
	sim.clients["Cat"].deposit("fulfil", {"rid": rid_c}, {"carrot": 10}, 0)
	sim.pump()
	ok(not sim.state.requests.has(rid_c), "request completed")
	ok(sim.bags["Cat"].count("carrot") == 24, "Cat's extra 4 carrots came back (%d)" % sim.bags["Cat"].count("carrot"))
	ok(sim.bags["Cat"].money == 110, "Cat got the remaining tip 60 (%d)" % sim.bags["Cat"].money)
	ok(int(sim.state.boxes["Ann"].items.carrot) == 10, "Ann's box has all 10 carrots")
	# fulfilling a completed request
	sim.clients["Dan"].deposit("fulfil", {"rid": rid_c}, {"carrot": 1}, 0)
	sim.pump()
	ok(sim.pending("Dan") == 0, "fulfilling a finished request is refused cleanly")
	# stone partial by Cat; Ann collects with a FULL bag (only stone fits)
	sim.clients["Cat"].deposit("fulfil", {"rid": rid_s}, {"stone": 15}, 0)
	sim.pump()
	sim.bags["Ann"].remove("carrot", 2)          # Ann hands her 2 carrots to Dan, so carrots are a NEW kind for her
	sim.bags["Dan"].add("carrot", 2)
	sim.bags["Ann"].max_kinds = sim.bags["Ann"].items.size()   # bag "full": only existing stacks (stone) can grow
	var ann_carrot_before: int = sim.bags["Ann"].count("carrot")
	sim.send("Ann", "collect")
	ok(sim.bags["Ann"].count("stone") == 20, "stone collected into existing stack")
	ok(sim.bags["Ann"].count("carrot") == ann_carrot_before, "carrots didn't fit")
	ok(int(sim.state.boxes["Ann"].items.get("carrot", 0)) == 10, "unfit carrots went back to the box")
	ok(sim.state.outbox.is_empty(), "grant acked")
	sim.bags["Ann"].max_kinds = 36
	sim.send("Ann", "collect")
	ok(sim.bags["Ann"].count("carrot") == 10, "collected later once there was room")
	# Collection box works while the requester is offline
	sim.disconnect_player("Ann")
	sim.clients["Dan"].deposit("fulfil", {"rid": _rid(sim, "Ann", "log")}, {"log": 5}, 0)
	sim.pump()
	ok(int(sim.state.boxes["Ann"].items.get("log", 0)) == 5, "delivery while requester offline lands in the box")
	sim.reconnect("Ann")
	sim.send("Ann", "collect")
	ok(sim.bags["Ann"].count("log") == 5, "collected after coming back")
	# 2 extra carrot from earlier: the totals must match exactly
	ok(sim.total("carrot") == c0 + 0 and sim.total_coins() == m0 + 100, "4p board conserves items/coins (Eve's 100 added)")
	# duplicate deliveries of the same message are harmless
	sim.clients["Ben"].deposit("fulfil", {"rid": rid_s}, {"stone": 0}, 0)
	var txid: String = sim.clients["Cat"].deposit("fulfil", {"rid": rid_s}, {"stone": 1}, 0)
	sim.pump()
	var got_before: int = sim.bags["Cat"].count("stone")
	sim.to_host.append(["Cat", "deposit", {"txid": txid, "kind": "fulfil", "payload": {"rid": rid_s}, "items": {"stone": 1}, "coins": 0}])
	sim.pump()
	ok(sim.bags["Cat"].count("stone") == got_before, "replayed deposit has no second effect")

func _rid(sim: Sim, who: String, item: String) -> String:
	for rid in sim.state.requests:
		if sim.state.requests[rid].by == who and sim.state.requests[rid].item == item:
			return rid
	return ""

# ------------------------------------------------------------------ anti-abuse caps
func _test_caps() -> void:
	print("-- caps")
	var clock := [minute]
	var sim := Sim.new({}, clock)
	sim.add_player("Ann", 1000, {})
	sim.add_player("Bob", 1000, {})
	sim.add_player("Cid", 1000, {})
	sim.add_player("Hal", 0, {"copper_bar": 200, "salmon": 50})
	for i in 6:
		for n in ["Ann", "Bob", "Cid"]:
			sim.clients[n].deposit("post", {"item": "copper_bar", "qty": 5}, {}, 0)
		sim.pump()
		for rid in sim.state.requests.keys():
			sim.clients["Hal"].deposit("fulfil", {"rid": rid}, {"copper_bar": 5}, 0)
		sim.pump()
	var r: Dictionary = sim.state.rep["Hal"]
	ok(int(r.day_tokens) <= SocialCore.HELPER_DAILY_TOKENS, "daily token cap holds (%d)" % int(r.day_tokens))
	ok(int(r.tokens) == SocialCore.HELPER_DAILY_TOKENS, "helper reached the cap exactly (%d)" % int(r.tokens))
	for n in ["Ann", "Bob", "Cid"]:
		ok(int(r.pairs[n].t) <= SocialCore.PAIR_DAILY_TOKENS, "per-requester cap for %s (%d)" % [n, int(r.pairs[n].t)])
		ok(int(r.pairs[n].n) <= SocialCore.PAIR_DAILY_NEIGH, "per-requester neighbourliness cap for %s" % n)
	ok(int(r.helped) == 18, "every delivery still counted as help")
	var capped_msgs := sim.got("Hal", "tx_result").filter(func(m): return m[1].info.get("capped", false))
	ok(capped_msgs.size() > 0, "capped deliveries tell the helper")
	# next day resets
	clock[0] += 1440
	sim.clients["Ann"].deposit("post", {"item": "salmon", "qty": 2}, {}, 0)
	sim.pump()
	sim.clients["Hal"].deposit("fulfil", {"rid": _rid(sim, "Ann", "salmon")}, {"salmon": 2}, 0)
	sim.pump()
	ok(int(sim.state.rep["Hal"].tokens) > SocialCore.HELPER_DAILY_TOKENS, "tokens flow again the next day")
	ok(int(sim.state.rep["Hal"].day_tokens) > 0 and int(sim.state.rep["Hal"].day_tokens) <= SocialCore.TOKENS_MAX_PER_GIFT, "day counter reset")
	ok(SocialCore.title_for(0) == "New Neighbour" and SocialCore.title_for(25) == "Helping Hand", "titles")
	ok(sim.got("Hal", "toast").any(func(m): return String(m[1].text).begins_with("New title")), "title-up toast")

# ------------------------------------------------------------------ expiry, refunds, cancel
func _test_expiry_cancel() -> void:
	print("-- expiry / cancel")
	var clock := [minute]
	var sim := Sim.new({}, clock)
	sim.add_player("Ann", 300, {})
	sim.add_player("Ben", 0, {"wheat": 10})
	var m0 := sim.total_coins()
	sim.clients["Ann"].deposit("post", {"item": "wheat", "qty": 10}, {}, 100)
	sim.clients["Ann"].deposit("post", {"item": "stone", "qty": 3}, {}, 50)
	sim.pump()
	var rw := _rid(sim, "Ann", "wheat")
	var rs := _rid(sim, "Ann", "stone")
	sim.clients["Ben"].deposit("fulfil", {"rid": rw}, {"wheat": 3}, 0)
	sim.pump()
	ok(sim.bags["Ben"].money == 30, "partial tip 30")
	# Ben can't cancel Ann's request
	sim.send("Ben", "cancel", {"rid": rs})
	ok(sim.state.requests.has(rs), "only the owner can take a request down")
	sim.send("Ann", "cancel", {"rid": rs})
	ok(not sim.state.requests.has(rs), "owner cancelled")
	ok(int(sim.state.boxes["Ann"].coins) == 50, "cancelled tip returned to the box")
	clock[0] += SocialCore.REQUEST_MINUTES - 1
	sim.core.tick()
	ok(sim.state.requests.has(rw), "not expired a minute early")
	clock[0] += 1
	sim.core.tick()
	sim.pump()
	ok(not sim.state.requests.has(rw), "expired after 3 in-game days")
	ok(int(sim.state.boxes["Ann"].coins) == 120, "remaining tip 70 refunded to the box (%d)" % int(sim.state.boxes["Ann"].coins))
	ok(int(sim.state.boxes["Ann"].items.get("wheat", 0)) == 3, "delivered wheat stays in the box")
	ok(sim.got("Ann", "toast").any(func(m): return "expired" in String(m[1].text)), "requester told about expiry")
	sim.clients["Ben"].deposit("fulfil", {"rid": rw}, {"wheat": 1}, 0)
	sim.pump()
	ok(sim.bags["Ben"].count("wheat") == 7, "can't deliver to an expired request")
	sim.send("Ann", "collect")
	ok(sim.bags["Ann"].money == 270 and sim.bags["Ann"].count("wheat") == 3, "refund collected (%d)" % sim.bags["Ann"].money)
	ok(sim.total_coins() == m0, "expiry/cancel conserve coins")
	ok(Array(sim.state.boxes["Ann"].notes).size() >= 3, "box keeps delivery/expiry notes")
	# remembered transactions are pruned after a week
	clock[0] += SocialCore.TX_KEEP_MINUTES + 10
	sim.core.tick()
	ok(sim.state.tx.is_empty(), "old transaction records pruned")

# ------------------------------------------------------------------ token vendor
func _test_vendor() -> void:
	print("-- vendor")
	var clock := [minute]
	var sim := Sim.new({}, clock)
	sim.add_player("Ann", 0, {})
	sim.send("Ann", "vendor_buy", {"item": "cosy_birdhouse"})
	ok(sim.bags["Ann"].count("cosy_birdhouse") == 0, "can't buy without tokens")
	sim.core.rep("Ann").tokens = 25
	sim.send("Ann", "vendor_buy", {"item": "cosy_birdhouse"})
	ok(sim.bags["Ann"].count("cosy_birdhouse") == 1, "bought with tokens")
	ok(int(sim.state.rep["Ann"].tokens) == 25 - SocialItems.price("cosy_birdhouse"), "tokens deducted")
	sim.send("Ann", "vendor_buy", {"item": "carrot"})
	ok(sim.bags["Ann"].count("carrot") == 0, "non-vendor item refused")
	ok(ItemDB.has("cosy_birdhouse"), "vendor items registered in ItemDB")
	for e in SocialItems.STOCK:
		ok(ResourceLoader.exists(e[3]), "vendor model exists: %s" % e[3])

# ------------------------------------------------------------------ trade lock / confirm / unlock-on-change
func _test_trade_rules() -> void:
	print("-- trade rules (4 players)")
	var clock := [minute]
	var sim := Sim.new({}, clock)
	sim.add_player("Ann", 500, {"carrot": 10, "trout": 3})
	sim.add_player("Ben", 300, {"log": 20, "iron_bar": 2})
	sim.add_player("Cat", 100, {"stone": 9})
	sim.add_player("Dan", 100, {"stone": 9})
	var m0 := sim.total_coins()
	sim.send("Ann", "booth_join", {"booth": 0})
	ok(sim.core.booths[0].phase == "waiting" and sim.core.booths[0].a == "Ann", "Ann waits at booth 0")
	ok(sim.got("Cat", "toast").any(func(m): return "Trading Post" in String(m[1].text)), "others invited to come and trade")
	sim.send("Ben", "booth_join", {"booth": 0})
	sim.send("Cat", "booth_join", {"booth": 0})
	ok(sim.core.booths[0].b == "Ben" and sim.core.booth_of("Cat") == -1, "booth busy for a third player")
	sim.send("Cat", "booth_join", {"booth": 2})
	sim.send("Dan", "booth_join", {"booth": 2})
	ok(sim.core.booths[2].phase == "open", "second pair trades at booth 2 in parallel")
	var b: Dictionary = sim.core.booths[0]
	sim.send("Ann", "offer", {"items": {"carrot": 5}, "coins": 50})
	sim.send("Ben", "offer", {"items": {"log": 10}, "coins": 0})
	var rev: int = b.rev
	sim.send("Ann", "lock", {"rev": rev, "on": true})
	sim.send("Ann", "confirm", {"rev": rev})
	ok(not b.conf.get("Ann", false), "can't confirm before both lock")
	sim.send("Ben", "lock", {"rev": rev, "on": true})
	ok(b.lock.get("Ann", false) and b.lock.get("Ben", false), "both locked")
	sim.send("Ann", "offer", {"items": {"carrot": 4}, "coins": 50})
	ok(b.lock.is_empty() and int(b.rev) > rev, "changing an offer unlocks BOTH sides")
	sim.send("Ben", "lock", {"rev": rev, "on": true})
	ok(not b.lock.get("Ben", false), "stale lock (old revision) ignored")
	rev = b.rev
	sim.send("Ann", "lock", {"rev": rev, "on": true})
	sim.send("Ben", "lock", {"rev": rev, "on": true})
	sim.send("Ann", "confirm", {"rev": rev})
	sim.send("Ben", "offer", {"items": {"log": 10, "iron_bar": 1}, "coins": 0})
	ok(b.conf.is_empty() and b.lock.is_empty(), "change after a confirm clears confirms and locks")
	sim.send("Ann", "offer", {"items": {"quest_nothing": 1, "carrot": 4}, "coins": 50})
	ok(b.offers["Ann"].items.size() == 1, "unknown ids are dropped from offers")
	var too_many := {}
	for id in ["carrot", "trout", "log", "stone", "potato", "wheat", "onion", "corn", "tomato"]: too_many[id] = 1
	var rev_before: int = b.rev
	sim.send("Ann", "offer", {"items": too_many, "coins": 0})
	ok(int(b.rev) == rev_before, "more than %d stacks refused" % SocialCore.TRADE_MAX_STACKS)
	rev = b.rev
	for n in ["Ann", "Ben"]: sim.send(n, "lock", {"rev": rev, "on": true})
	sim.send("Ben", "lock", {"rev": rev, "on": false})
	sim.send("Ann", "confirm", {"rev": rev})
	ok(not b.conf.get("Ann", false), "unlocking blocks confirm")
	sim.send("Ben", "lock", {"rev": rev, "on": true})
	for n in ["Ann", "Ben"]: sim.send(n, "confirm", {"rev": rev})
	ok(sim.bags["Ann"].count("log") == 10 and sim.bags["Ann"].count("iron_bar") == 1, "Ann received logs + iron bar")
	ok(sim.bags["Ben"].count("carrot") == 4 and sim.bags["Ben"].money == 350, "Ben received carrots + 50 coins")
	ok(sim.bags["Ann"].count("carrot") == 6 and sim.bags["Ann"].money == 450, "Ann's side left her bag")
	ok(b.phase == "open" and b.offers["Ann"].items.is_empty(), "booth reset for another round")
	ok(sim.pending("Ann") == 0 and sim.pending("Ben") == 0 and sim.state.outbox.is_empty(), "handshake fully settled")
	# gift: one side empty
	sim.send("Cat", "offer", {"items": {"stone": 3}, "coins": 0})
	var rv: int = sim.core.booths[2].rev
	for n in ["Cat", "Dan"]: sim.send(n, "lock", {"rev": rv, "on": true})
	for n in ["Cat", "Dan"]: sim.send(n, "confirm", {"rev": rv})
	ok(sim.bags["Dan"].count("stone") == 12 and sim.bags["Cat"].count("stone") == 6, "one-sided gift works")
	# nothing on either side
	rv = sim.core.booths[2].rev
	for n in ["Cat", "Dan"]: sim.send(n, "lock", {"rev": rv, "on": true})
	for n in ["Cat", "Dan"]: sim.send(n, "confirm", {"rev": rv})
	ok(sim.core.booths[2].phase == "open" and sim.state.trade_log.size() == 2, "empty trade refused")
	# offer something you no longer have → hand-over fails, other side rolled back
	sim.send("Cat", "offer", {"items": {"stone": 6}, "coins": 0})
	sim.send("Dan", "offer", {"items": {"stone": 2}, "coins": 10})
	rv = sim.core.booths[2].rev
	for n in ["Cat", "Dan"]: sim.send(n, "lock", {"rev": rv, "on": true})
	sim.bags["Cat"].remove("stone", 3)       # sold them meanwhile
	var dan_before: int = sim.bags["Dan"].count("stone")
	for n in ["Cat", "Dan"]: sim.send(n, "confirm", {"rev": rv})
	ok(sim.bags["Dan"].count("stone") == dan_before and sim.bags["Dan"].money == 100, "Dan's half rolled back when Cat couldn't pay")
	ok(sim.pending("Dan") == 0 and sim.pending("Cat") == 0, "no stuck journals")
	ok(sim.core.booths[2].phase == "open", "booth back to open after failed hand-over")
	# leaving
	sim.send("Ben", "booth_leave")
	ok(b.a == "Ann" and b.phase == "waiting", "partner left: Ann keeps the booth, waiting")
	sim.send("Ann", "booth_leave")
	ok(b.phase == "free" or sim.core.booths[0].phase == "free", "booth free again")
	ok(sim.total("carrot") == 10 and sim.total("log") == 20 and sim.total("stone") == 15 and sim.total_coins() == m0,
		"4p trades conserve everything (stone 18-3 sold)")

# ------------------------------------------------------------------ disconnect mid-trade (every phase)
func _setup_trade(sim: Sim) -> int:
	sim.send("Ann", "booth_join", {"booth": 3})
	sim.send("Ben", "booth_join", {"booth": 3})
	sim.send("Ann", "offer", {"items": {"carrot": 5}, "coins": 40})
	sim.send("Ben", "offer", {"items": {"log": 7}, "coins": 0})
	var rev: int = sim.core.booths[3].rev
	for n in ["Ann", "Ben"]: sim.send(n, "lock", {"rev": rev, "on": true})
	return rev

func _test_trade_disconnects() -> void:
	print("-- disconnect mid-trade")
	var clock := [minute]
	# A) Ben drops before his hand-over arrives (his escrow_req is lost)
	var sim := Sim.new({}, clock)
	sim.add_player("Ann", 100, {"carrot": 10})
	sim.add_player("Ben", 100, {"log": 10})
	var rev := _setup_trade(sim)
	sim.send("Ann", "confirm", {"rev": rev})
	sim.online["Ben"] = false                       # link dies before Ben's confirm-triggered escrow arrives
	sim.core.handle("Ben", "confirm", {"rev": rev})  # his confirm got through just before
	sim.pump()                                      # Ann hands over; Ben's escrow_req is dropped
	ok(sim.pending("Ann") == 1, "Ann's half is in escrow")
	sim.disconnect_player("Ben")
	ok(sim.pending("Ann") == 0 and sim.bags["Ann"].count("carrot") == 10 and sim.bags["Ann"].money == 100, "A: Ann rolled back on Ben's disconnect")
	sim.reconnect("Ben")
	ok(sim.bags["Ben"].count("log") == 10 and sim.pending("Ben") == 0, "A: Ben untouched")
	ok(sim.total("carrot") == 10 and sim.total("log") == 10 and sim.total_coins() == 200, "A: conserved")
	# B) Ben handed over (removed + journaled) but the message never reached the host
	sim = Sim.new({}, clock)
	sim.add_player("Ann", 100, {"carrot": 10})
	sim.add_player("Ben", 100, {"log": 10})
	rev = _setup_trade(sim)
	sim.send("Ann", "confirm", {"rev": rev})
	sim.core.handle("Ben", "confirm", {"rev": rev})
	var msgs := sim.core.take_out()
	for m in msgs:                                  # deliver escrow_reqs; Ben's deposit is then lost
		for n in sim._targets(String(m.to)):
			sim.clients[n].on_msg(m.kind, m.data.duplicate(true))
	sim.to_host = sim.to_host.filter(func(m): return m[0] != "Ben")
	ok(sim.pending("Ben") == 1 and sim.bags["Ben"].count("log") == 3, "B: Ben's logs left his bag (journaled)")
	sim.disconnect_player("Ben")
	sim.reconnect("Ben")
	ok(sim.pending("Ben") == 0 and sim.bags["Ben"].count("log") == 10, "B: reconnect restored Ben's logs (unknown tx)")
	ok(sim.pending("Ann") == 0 and sim.bags["Ann"].count("carrot") == 10, "B: Ann rolled back")
	ok(sim.total("carrot") == 10 and sim.total("log") == 10 and sim.total_coins() == 200, "B: conserved")
	# C) swap committed, Ben drops before he receives results/goods
	sim = Sim.new({}, clock)
	sim.add_player("Ann", 100, {"carrot": 10})
	sim.add_player("Ben", 100, {"log": 10})
	rev = _setup_trade(sim)
	sim.send("Ann", "confirm", {"rev": rev})
	sim.send("Ben", "confirm", {"rev": rev})
	ok(sim.state.trade_log.size() == 1, "C: committed")
	# rewind Ben's client: pretend the tx_result + grant never arrived
	sim2_rewind_ben(sim)
	ok(sim.bags["Ben"].count("carrot") == 0 and sim.pending("Ben") == 1, "C: Ben hasn't received anything yet")
	sim.disconnect_player("Ben")
	sim.reconnect("Ben")
	ok(sim.bags["Ben"].count("carrot") == 5 and sim.bags["Ben"].money == 140 and sim.bags["Ben"].count("log") == 3,
		"C: reconnect delivers Ben's goods without refunding his logs")
	ok(sim.pending("Ben") == 0 and sim.state.outbox.is_empty(), "C: settled")
	ok(sim.total("carrot") == 10 and sim.total("log") == 10 and sim.total_coins() == 200, "C: conserved")
	# D) hand-over timeout (Ben never answers but stays connected)
	sim = Sim.new({}, clock)
	sim.add_player("Ann", 100, {"carrot": 10})
	sim.add_player("Ben", 100, {"log": 10})
	rev = _setup_trade(sim)
	sim.send("Ann", "confirm", {"rev": rev})
	sim.core.handle("Ben", "confirm", {"rev": rev})
	var o := sim.core.take_out()
	for m in o:
		if m.to == "Ann":
			sim.clients["Ann"].on_msg(m.kind, m.data.duplicate(true))
	sim.pump()
	sim.core.tick_real(SocialCore.ESCROW_TIMEOUT + 1.0)
	sim.pump()
	ok(sim.pending("Ann") == 0 and sim.bags["Ann"].count("carrot") == 10, "D: timeout rolls Ann back")
	ok(sim.core.booths[3].phase == "open", "D: booth reopened")

## Simulates Ben's machine having missed the tx_result + grant: puts his journal back and removes delivered goods.
func sim2_rewind_ben(sim: Sim) -> void:
	var ben: FakeBag = sim.bags["Ben"]
	ben.remove("carrot", 5)
	ben.money -= 40
	ben.remove("log", 0)
	var tx_ids: Array = sim.state.tx.keys().filter(func(t): return sim.state.tx[t].by == "Ben" and sim.state.tx[t].kind == "trade")
	sim.journals["Ben"].pending[tx_ids[0]] = {"w": "W", "kind": "trade", "items": {"log": 7}, "coins": 0, "t": 0}
	sim.journals["Ben"].applied.clear()
	# host still has the grant parked (as if the ack never came)
	sim.state.outbox["Ben"] = {"g999": {"items": {"carrot": 5}, "coins": 40, "why": "trade", "t": 0}}

# ------------------------------------------------------------------ save / load
func _test_save_load() -> void:
	print("-- save / load")
	var clock := [minute]
	var sim := Sim.new({}, clock)
	sim.add_player("Ann", 200, {})
	sim.add_player("Ben", 0, {"potato": 9})
	sim.clients["Ann"].deposit("post", {"item": "potato", "qty": 6}, {}, 60)
	sim.pump()
	var rid := _rid(sim, "Ann", "potato")
	sim.clients["Ben"].deposit("fulfil", {"rid": rid}, {"potato": 2}, 0)
	sim.pump()
	# a parked grant (Ann collecting while her ack is lost)
	sim.online["Ann"] = false
	sim.core.collect_box("Ann")
	sim.core.take_out()
	# save → JSON → load into a fresh host
	var saved: String = JSON.stringify({"social": sim.state})
	var loaded: Dictionary = JSON.parse_string(saved).social
	var sim2 := Sim.new(loaded, clock)
	for n in ["Ann", "Ben"]:
		sim2.adopt(n, sim.bags[n], sim.journals[n])
	ok(sim2.state.requests.has(rid) and int(sim2.state.requests[rid].got) == 2, "request survives save/load")
	ok(sim2.state.outbox.has("Ann"), "parked grant survives save/load")
	sim2.reconnect("Ann")
	sim2.reconnect("Ben")
	ok(sim2.bags["Ann"].count("potato") == 2, "Ann gets her parked potatoes after load")
	sim2.clients["Ben"].deposit("fulfil", {"rid": rid}, {"potato": 4}, 0)
	sim2.pump()
	ok(not sim2.state.requests.has(rid) and sim2.bags["Ben"].money == 60, "fulfil after load completes with full tip (floats cast)")
	ok(int(sim2.state.rep["Ben"].neigh) == 3, "rep survives load")
	ok(int(sim2.state.seq) > int(sim.state.seq) - 1, "id sequence continues")
	# host crash before saving: Ben's hand-over wasn't saved → unknown → restored
	var sim3 := Sim.new(JSON.parse_string(JSON.stringify(sim2.state)), clock)
	sim3.add_player("Ann", 0, {})
	sim3.add_player("Ben", 0, {"onion": 5})
	sim3.clients["Ben"].deposit("post", {"item": "onion", "qty": 1}, {}, 0)   # irrelevant, settles
	sim3.pump()
	var journ: Dictionary = sim3.journals["Ben"]
	var bag3: FakeBag = sim3.bags["Ben"]
	bag3.remove("onion", 5)
	journ.pending["Ben-lost-1"] = {"w": "W", "kind": "fulfil", "items": {"onion": 5}, "coins": 0, "t": 0}
	sim3.reconnect("Ben")
	ok(bag3.count("onion") == 5 and journ.pending.is_empty(), "un-saved hand-over restored after host restart")
	ok(sim3.state.tx.has("Ben-lost-1") and not sim3.state.tx["Ben-lost-1"].ok, "tombstone stops a late duplicate")
	# booths are transient
	ok(sim3.core.booths[0].phase == "free", "booths start free after load")

func _test_views() -> void:
	print("-- views")
	var clock := [minute]
	var sim := Sim.new({}, clock)
	sim.add_player("Ann", 100, {})
	sim.clients["Ann"].deposit("post", {"item": "carrot", "qty": 2}, {}, 10)
	sim.pump()
	var v := SocialCore.view_of(JSON.parse_string(JSON.stringify(sim.state)), int(clock[0] / 1440))
	ok(v.requests.size() == 1 and v.has("boxes") and v.has("rep"), "public view from a JSON snapshot (late joiner)")
	var bv := sim.core.booths_view()
	ok(bv.size() == SocialCore.BOOTH_COUNT, "booth view lists every booth")

# ------------------------------------------------------------------ community goals (DESIGN v10)
const GOAL_DEFS := [
	{"id": "larder", "title": "Festival Larder", "kind": "donate", "accept": {"categories": ["food"], "items": ["carrot"]},
		"target": 10, "days": 7, "reward": {"type": "festival", "event": "lantern_night", "tokens": 4, "item": "friendship_bunting"}},
	{"id": "fishy", "title": "Big Catch", "kind": "activity", "activity": "fish_caught", "target": 50, "days": 3,
		"reward": {"type": "decoration", "unlock": "plaza_flower_tubs", "tokens": 2}},
	{"id": "timber", "title": "Timber", "kind": "donate", "accept": {"items": ["log"]}, "target": 5, "days": 7,
		"reward": {"type": "upgrade", "unlock": "plaza_lantern_arch"}},
]

class FakeServerBackend:
	extends SocialGoalBackend
	var calls := []
	func goals_view() -> Array:
		return [{"id": "srv1", "title": "Server goal", "kind": "activity", "activity": "fish_caught", "progress": 0, "target": 1000000, "top": [], "scope": "server"}]
	func report_activity(who: String, activity: String, amount: int) -> int:
		calls.append([who, activity, amount])
		return amount

func _goal_sim(clock: Array) -> Sim:
	var sim := Sim.new({}, clock)
	var g := {}
	sim.state.goals = g
	sim.core.set_goal_backend(SocialGoalsLocal.new(g, func(): return clock[0], GOAL_DEFS.duplicate(true)))
	return sim

func _goal_id(sim: Sim, def: String) -> String:
	for g in sim.core.goals.goals_view():
		if g.def == def: return g.id
	return ""

func _test_goals() -> void:
	print("-- community goals")
	var clock := [minute]
	var sim := _goal_sim(clock)
	sim.add_player("Ann", 0, {"veggie_stew": 6, "carrot": 10, "log": 3})
	sim.add_player("Ben", 0, {"baked_potato": 8})
	sim.add_player("Cat", 0, {})
	var v: Array = sim.core.goals.goals_view()
	ok(v.size() == 2, "two goals running")
	ok(v.any(func(g): return g.kind == "donate") and v.any(func(g): return g.kind == "activity"), "one donate + one activity goal")
	var larder := _goal_id(sim, "larder")
	sim.clients["Ann"].deposit("goal", {"goal": larder}, {"log": 2}, 0)
	sim.pump()
	ok(sim.bags["Ann"].count("log") == 3, "item the goal doesn't need is handed back")
	sim.clients["Ann"].deposit("goal", {"goal": larder}, {"veggie_stew": 4, "carrot": 2}, 0)
	sim.pump()
	ok(int(sim.state.goals.active[larder].progress) == 6, "category + listed items accepted (6/10)")
	ok(sim.bags["Ann"].count("veggie_stew") == 2, "donated items consumed")
	var fishy := _goal_id(sim, "fishy")
	sim.send("Cat", "goal_progress", {"acts": {"fish_caught": 500, "not_a_thing": 9}})
	ok(int(sim.state.goals.active[fishy].progress) == SocialCore.ACTIVITY_REPORT_CAP, "activity report capped per message")
	sim.send("Ben", "goal_progress", {"acts": {"fish_caught": 3}})
	var top: Array = sim.core.goals.goals_view().filter(func(g): return g.id == fishy)[0].top
	ok(top.size() == 2 and top[0][0] == "Cat" and top[1][0] == "Ben", "top contributors sorted")
	# Ben finishes the larder (over-donation handed back) while Cat is offline
	sim.disconnect_player("Cat")
	sim.clients["Ben"].deposit("goal", {"goal": larder}, {"baked_potato": 8}, 0)
	sim.pump()
	ok(sim.bags["Ben"].count("baked_potato") == 4, "only the 4 still needed were taken")
	ok(not sim.state.goals.active.has(larder), "goal completed")
	ok(sim.core.effects.any(func(e): return e.get("event", "") == "lantern_night"), "completion queues the festival effect")
	ok(int(sim.state.rep["Ann"].tokens) == 4 and int(sim.state.rep["Ben"].tokens) == 4, "contributors earn reward tokens")
	ok(sim.bags["Ann"].count("friendship_bunting") == 1 and sim.bags["Ben"].count("friendship_bunting") == 1, "contributor cosmetic granted")
	ok(sim.got("Ann", "goal_done").size() == 1, "everyone told the goal is done")
	ok(sim.core.goals.goals_view().size() == 2 and _goal_id(sim, "timber") != "", "next goal rotates in")
	ok(sim.core.goals.history_view()[0].done, "history records the success")
	# activity goal expires without finishing: no reward, no penalty
	clock[0] += 3 * 1440
	sim.core.tick()
	sim.pump()
	ok(_goal_id(sim, "fishy") == "" and not sim.core.goals.history_view()[0].done, "unfinished goal fades after its days")
	ok(not ("plaza_flower_tubs" in sim.core.goals.unlocked()), "no unlock for an unfinished goal")
	ok(sim.core.goals.goals_view().size() == 2, "still two goals after expiry")
	# complete timber -> permanent unlock; save/load keeps it
	var timber := _goal_id(sim, "timber")
	sim.clients["Ann"].deposit("goal", {"goal": timber}, {"log": 3}, 0)
	sim.pump()
	sim.add_player("Dan", 0, {"log": 5})
	sim.clients["Dan"].deposit("goal", {"goal": timber}, {"log": 5}, 0)
	sim.pump()
	ok("plaza_lantern_arch" in sim.core.goals.unlocked(), "upgrade unlocked permanently")
	ok(sim.core.public_view().unlocked.has("plaza_lantern_arch"), "unlock in the replicated view")
	ok(sim.bags["Dan"].count("log") == 3, "Dan's extra logs handed back")
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(sim.state))
	var g2 := SocialGoalsLocal.new(loaded.goals, func(): return clock[0], GOAL_DEFS.duplicate(true))
	ok("plaza_lantern_arch" in g2.unlocked() and g2.goals_view().size() == sim.core.goals.goals_view().size() and g2.goals_view().size() >= 1, "goals + unlocks survive save/load")
	# Cat comes back: her cosmetic? She contributed to fishy (failed) only -> nothing parked
	sim.reconnect("Cat")
	ok(sim.bags["Cat"].count("friendship_bunting") == 0, "no reward for a goal you didn't help")
	# swap in a server-style backend through the interface
	var srv := FakeServerBackend.new()
	sim.core.set_goal_backend(srv)
	sim.send("Ann", "goal_progress", {"acts": {"fish_caught": 2}})
	ok(srv.calls.size() == 1 and srv.calls[0][0] == "Ann", "aggregation goes through the backend interface")
	ok(sim.core.public_view().goals[0].scope == "server", "view comes from the active backend")
	# goals never touch personal progression: no tx/journal left behind, quests untouched by design
	ok(sim.pending("Ann") == 0 and sim.pending("Ben") == 0, "donations fully settled")
	_test_goal_content()

func _test_goal_content() -> void:
	print("-- community goal content (Narrative schema)")
	var defs := SocialGoalsLocal.load_defs()
	ok(defs.size() >= 6, "goal content loads (%d goals)" % defs.size())
	for d in defs:
		ok(d.kind == "donate" or String(d.activity) in SocialGoalsLocal.ACTIVITIES, "goal %s maps to a known activity (%s)" % [d.id, d.activity])
		if d.kind == "donate":
			var acc: Dictionary = d.accept
			ok(Array(acc.items).size() + Array(acc.categories).size() > 0, "donate goal %s accepts something" % d.id)
	var n := SocialGoalsLocal.normalize({"id": "x", "name": "X", "target": {"kind": "catch_fish", "any": true, "base": 40},
		"duration_days": 5, "on_complete": {"kind": "festival", "id": "fishing_derby", "text": "Derby!"},
		"contributor_reward": {"hearth_tokens": 15, "items": {"carrot": 2}, "min_share": 0.1}, "progress_lines": ["a", "b"]})
	ok(n.kind == "activity" and n.activity == "fish_caught" and n.base == 40 and n.days == 5, "narrative target normalised")
	ok(n.reward.event == "fishing_derby" and n.reward.tokens == 15 and n.reward.items.carrot == 2, "narrative reward normalised")
	# scaling with active players + min_share + carry-over
	var clock := [minute]
	var g := {}
	var be := SocialGoalsLocal.new(g, func(): return clock[0], [
		{"id": "fishx", "name": "Fish", "target": {"kind": "catch_fish", "base": 40}, "duration_days": 2,
			"on_complete": {"kind": "festival", "id": "lantern_night"}, "contributor_reward": {"hearth_tokens": 5, "min_share": 0.1}},
		{"id": "potx", "name": "Pots", "target": {"kind": "deliver", "category": "crop", "base": 10}, "duration_days": 2,
			"on_complete": {"kind": "upgrade", "id": "well_roof", "permanent": true}}])
	for w in ["A", "B", "C", "D"]: be.seen(w)
	be.st.active.clear()
	be.ensure_running()
	var fx := ""
	for gid in g.active:
		if g.active[gid].def == "fishx": fx = gid
	ok(int(g.active[fx].target) == 120, "target scales: 40 × 4 players × 0.75 = 120 (%d)" % int(g.active[fx].target))
	be.report_activity("A", "fish_caught", 30)
	clock[0] += 2 * 1440
	be.tick(clock[0])
	var fx2 := ""
	for gid in g.active:
		if g.active[gid].def == "fishx": fx2 = gid
	ok(fx2 == "" and g.carry.has("fishx") and int(g.carry.fishx.progress) == 30, "expired goal keeps its progress for next time")
	var core := SocialCore.new({}, func(): return clock[0])
	var g3 := {}
	var be3 := SocialGoalsLocal.new(g3, func(): return clock[0], [
		{"id": "f", "name": "F", "target": {"kind": "catch_fish", "base": 20}, "on_complete": {"kind": "festival", "id": "no_such_festival"},
			"contributor_reward": {"hearth_tokens": 5, "items": {"carrot": 1}, "min_share": 0.25}}])
	core.set_goal_backend(be3)
	core.goal_progress("Big", {"fish_caught": 18})
	core.goal_progress("Tiny", {"fish_caught": 2})
	ok(int(core.rep("Big").tokens) == 5 and int(core.rep("Tiny").tokens) == 0, "min_share: tiny contributions don't earn the helper reward")
	ok(core.effects.size() == 1 and core.effects[0].event == "no_such_festival", "festival effect queued (manager falls back if unknown)")
	var help := SocialCore.new({}, func(): return clock[0])
	var g4 := {}
	help.set_goal_backend(SocialGoalsLocal.new(g4, func(): return clock[0], [
		{"id": "h", "name": "Helping Hands", "target": {"kind": "help_requests", "base": 2}, "on_complete": {"kind": "cosmetic", "id": "neighbour_sash"},
			"contributor_reward": {"hearth_tokens": 20, "cosmetic": "Good Neighbour Sash"}}]))
	help.deposit("Req", "p1", "post", {"item": "carrot", "qty": 4}, {}, 0)
	var rid: String = help.s.requests.keys()[0]
	help.goal_progress("Hal", {"help_request": 9})
	ok(int(g4.active.values()[0].progress) == 0, "help_request can't be self-reported")
	help.deposit("Hal", "f1", "fulfil", {"rid": rid}, {"carrot": 1}, 0)
	help.deposit("Hal", "f2", "fulfil", {"rid": rid}, {"carrot": 1}, 0)
	ok(g4.history.size() == 1 and g4.history[0].done, "Help Board deliveries count for Helping Hands")
