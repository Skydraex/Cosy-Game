class_name SocialCore
extends RefCounted
## Host-side rules for the Help Board, Collection Boxes, Hearth Tokens, the Token Vendor and Trading Post booths.
## Pure logic over one Dictionary (GameState.world["social"]) — no networking, no nodes — so it is unit-tested
## with simulated players (tests/social_logic.gd). SocialManager feeds it requests and delivers `out` messages.
##
## Every actor is a CHARACTER NAME (persists across sessions, works while the player is offline).
## Items move host<->client only through two journaled handshakes (see README "Item transfer handshake"):
##   deposit  (client -> host): client removes + journals first, host decides once per txid (s.tx), replies tx_result.
##   grant    (host -> client): host parks items in s.outbox[name][gid] until the client acks (dedup by gid).

# ------------------------------------------------------------------ tunables (one table)
const MAX_ACTIVE := 3                 # open requests per player
const REQUEST_MINUTES := 3 * 1440     # requests expire after 3 in-game days
const MAX_QTY := 999
const MAX_TIP := 5000
const HELPER_DAILY_TOKENS := 20       # Hearth Tokens one helper can earn per in-game day
const PAIR_DAILY_TOKENS := 8          # ... from any single requester per day (stops alt/friend farming)
const PAIR_DAILY_NEIGH := 6           # Neighbourliness from one requester per day
const TOKENS_MAX_PER_GIFT := 6
const TOKEN_VALUE_STEP := 40          # +1 token per 40 coins of sell value delivered
const TX_KEEP_MINUTES := 7 * 1440     # how long decided transactions are remembered (reconnect recovery)
const TRADE_LOG_MAX := 100
const BOX_NOTES_MAX := 14
const TRADE_MAX_STACKS := 8
const TRADE_MAX_COINS := 10000000
const ESCROW_TIMEOUT := 12.0          # real seconds both clients have to hand their offer to the host
const BOOTH_COUNT := 4
const TITLES := [[0, "New Neighbour"], [5, "Friendly Face"], [20, "Helping Hand"], [50, "Good Neighbour"],
	[100, "Valley Treasure"], [200, "Heart of Hearthvale"]]
const NO_TRADE_CATEGORIES := ["quest"]

var s: Dictionary
var out: Array = []                   # [{to: name | "*", kind, data}]
var booths: Dictionary = {}           # int -> booth (transient; never saved)
var clock_real := 0.0                 # real seconds, advanced by tick_real()
var now_fn: Callable                  # () -> int total game minutes (tests inject; default GameState)
var dirty := false
var booths_dirty := false
var goals: SocialGoalBackend           # Community Goals (DESIGN v10); swap for an online backend later
var effects: Array = []               # host-side world effects for SocialManager: [{type, event|unlock, ...}]

const TOKEN_CREDIT_MAX := 100         # Hearth Tokens one "token_credit" message may add (bundle rewards are 5-40)
const TOKEN_CREDIT_DAILY := 300       # SPEC v27: client-reported token credit per character per in-game day (spam cap)
const LOST_OVERFLOW_MAX := 999        # SPEC v27: per item, for a "lost" tx's refund that didn't fit the bag
const VILLAGER_REQUESTS := 2          # villager requests kept on the board (solo worlds need someone to help)
const VILLAGER_POSTERS := ["Maple", "Brann", "Posy", "Fennick", "Barnaby", "Juniper", "Rowan", "Marigold"]
## [item, qty, thank-you line]
const VILLAGER_WANTS := [
	["carrot", 4, "These will make a lovely stew. Thank you!"],
	["log", 8, "Just what the woodpile needed. You're a star."],
	["potato", 4, "Perfect for tonight's supper. Bless you!"],
	["stone", 8, "That path will be mended by morning, thanks to you."],
	["fiber", 6, "Now I can finish that basket. Thank you, neighbour!"],
	["mushroom", 3, "Oh, these smell wonderful. Thank you!"],
	["copper_ore", 4, "The forge thanks you, and so do I."],
	["plank", 5, "Straight and true. Much obliged!"],
	["wheat", 5, "Fresh bread for everyone tomorrow. Thank you!"],
	["sweet_herb", 3, "The whole kitchen smells better already."],
]
var villager_requests := false        # SocialManager turns this on for real worlds (unit sims keep exact conservation)

const ACTIVITY_REPORT_CAP := 40       # max units of one activity a client may report per message (sanity)

func _init(state: Dictionary, p_now: Callable = Callable()) -> void:
	s = ensure(state)
	now_fn = p_now
	for i in BOOTH_COUNT:
		booths[i] = _new_booth(i)
	if not (s.get("goals") is Dictionary):
		s.goals = {}
	set_goal_backend(SocialGoalsLocal.new(s.goals, func(): return now()))

func set_goal_backend(b: SocialGoalBackend) -> void:
	if b == null:
		# A backend that failed to load must never leave `goals` null (that flooded the log every tick): use the no-op base.
		push_warning("Social: community goal backend missing, goals disabled")
		b = SocialGoalBackend.new()
	if goals and goals.goal_completed.is_connected(_on_goal_completed):
		goals.goal_completed.disconnect(_on_goal_completed)
	goals = b
	goals.goal_completed.connect(_on_goal_completed)
	if goals.has_method("ensure_running"):
		goals.ensure_running()

static func ensure(st: Dictionary) -> Dictionary:
	for k in ["requests", "boxes", "rep", "tx", "outbox"]:
		if not st.has(k) or not (st[k] is Dictionary):
			st[k] = {}
	if not st.has("trade_log") or not (st.trade_log is Array):
		st.trade_log = []
	st.seq = int(st.get("seq", 0))
	st.v = 1
	return st

func now() -> int:
	return int(now_fn.call()) if now_fn.is_valid() else GameState.total_minutes()

func today() -> int:
	return int(now() / 1440)

func _id(prefix: String) -> String:
	s.seq = int(s.seq) + 1
	return "%s%d" % [prefix, s.seq]

func _send(to: String, kind: String, data: Dictionary = {}) -> void:
	out.append({"to": to, "kind": kind, "data": data})

func _toast(to: String, text: String, kind := "info") -> void:
	_send(to, "toast", {"text": text, "kind": kind})

func _changed() -> void:
	dirty = true

func take_out() -> Array:
	var o := out
	out = []
	return o

## Single entry point for everything a client can ask (SocialManager's RPC and the tests both use it).
func handle(who: String, kind: String, d: Dictionary) -> void:
	if who == "":
		return
	match kind:
		"deposit":
			var p = d.get("payload", {})
			deposit(who, String(d.get("txid", "")), String(d.get("kind", "")), p if p is Dictionary else {},
				d.get("items", {}), int(d.get("coins", 0)))
		"tx_status": tx_status(who, d.get("txids", []))
		"grant_ack": grant_ack(who, String(d.get("gid", "")), d.get("leftover", {}))
		"overflow": overflow(who, String(d.get("txid", "")), d.get("items", {}))
		"collect": collect_box(who)
		"cancel": cancel_request(who, String(d.get("rid", "")))
		"vendor_buy": vendor_buy(who, String(d.get("item", "")), int(d.get("qty", 1)))
		"booth_join": booth_join(who, int(d.get("booth", -1)))
		"booth_leave": booth_leave(who)
		"offer": trade_offer(who, d.get("items", {}), int(d.get("coins", 0)))
		"lock": trade_lock(who, int(d.get("rev", -1)), bool(d.get("on", false)))
		"confirm": trade_confirm(who, int(d.get("rev", -1)))
		"trade_fail": trade_fail(who, int(d.get("booth", -1)))
		"goal_progress": goal_progress(who, d.get("acts", {}))
		"token_credit": credit_tokens(who, int(d.get("n", 0)), String(d.get("why", "")))

# ------------------------------------------------------------------ items
static func item_ok(id: String) -> bool:
	if not ItemDB.has(id):
		return false
	return not (String(ItemDB.get_item(id).get("category", "")) in NO_TRADE_CATEGORIES)

static func item_name(id: String) -> String:
	return ItemDB.display_name(id)

static func qty_text(id: String, n: int) -> String:
	return "%d %s" % [n, item_name(id)]

static func sell_value(id: String) -> int:
	return max(1, int(ItemDB.get_item(id).get("sell", 0)))

## Keeps only valid ids with positive integer quantities.
static func clean_items(d) -> Dictionary:
	var o := {}
	if not (d is Dictionary):
		return o
	for k in d:
		var n := int(d[k])
		if n > 0 and ItemDB.has(String(k)):
			o[String(k)] = o.get(String(k), 0) + n
	return o

static func items_equal(a: Dictionary, b: Dictionary) -> bool:
	var ca := clean_items(a)
	var cb := clean_items(b)
	if ca.size() != cb.size():
		return false
	for k in ca:
		if int(cb.get(k, -1)) != int(ca[k]):
			return false
	return true

static func items_text(items: Dictionary, coins := 0) -> String:
	var parts := []
	for k in items:
		parts.append(qty_text(k, int(items[k])))
	if coins > 0:
		parts.append("%d coins" % coins)
	return ", ".join(parts) if parts.size() > 0 else "nothing"

# ------------------------------------------------------------------ boxes / rep
func box(who: String) -> Dictionary:
	if not s.boxes.has(who):
		s.boxes[who] = {"items": {}, "coins": 0, "notes": []}
	var b: Dictionary = s.boxes[who]
	if not b.has("items"): b.items = {}
	if not b.has("notes"): b.notes = []
	b.coins = int(b.get("coins", 0))
	return b

func _box_add(who: String, items: Dictionary, coins: int, note := "") -> void:
	var b := box(who)
	for k in items:
		b.items[k] = int(b.items.get(k, 0)) + int(items[k])
	b.coins = int(b.coins) + max(0, coins)
	if note != "":
		b.notes.push_front({"t": now(), "text": note})
		while b.notes.size() > BOX_NOTES_MAX:
			b.notes.pop_back()
	_changed()

func rep(who: String) -> Dictionary:
	if not s.rep.has(who):
		s.rep[who] = {"tokens": 0, "earned": 0, "neigh": 0, "helped": 0, "day": -1, "day_tokens": 0, "pairs": {}}
	var r: Dictionary = s.rep[who]
	for k in ["tokens", "earned", "neigh", "helped", "day", "day_tokens"]:
		r[k] = int(r.get(k, 0))
	if not (r.get("pairs") is Dictionary): r.pairs = {}
	if r.day != today():
		r.day = today()
		r.day_tokens = 0
		r.pairs = {}
	return r

static func title_for(neigh: int) -> String:
	var t: String = TITLES[0][1]
	for e in TITLES:
		if neigh >= int(e[0]):
			t = e[1]
	return t

static func next_title(neigh: int) -> Array:
	for e in TITLES:
		if neigh < int(e[0]):
			return [int(e[0]), String(e[1])]
	return []

func active_count(who: String) -> int:
	var n := 0
	for rid in s.requests:
		if s.requests[rid].by == who:
			n += 1
	return n

# ------------------------------------------------------------------ deposits (client -> host)
## The client has ALREADY removed `items`/`coins` from its bag and journaled them under `txid`.
## Decides once; a repeated txid just re-sends the recorded result (idempotent).
func deposit(who: String, txid: String, kind: String, payload: Dictionary, items, coins: int) -> void:
	if txid == "" or who == "":
		return
	if s.tx.has(txid):
		if String(s.tx[txid].by) == who:
			_send(who, "tx_result", _tx_msg(txid))
		return
	var it := clean_items(items)
	coins = max(0, coins)
	var res: Dictionary
	match kind:
		"post": res = _do_post(who, payload, it, coins)
		"fulfil": res = _do_fulfil(who, payload, it, coins)
		"trade": res = _do_trade_escrow(who, txid, payload, it, coins)
		"goal": res = _do_goal_donate(who, payload, it, coins)
		_: res = {"ok": false, "why": "That isn't something the board understands."}
	if res.get("pending", false):
		return          # trade escrow: decided at commit / abort
	_record(txid, who, kind, res)
	s.tx[txid]["paid"] = it.duplicate()     # SPEC v27: bounds a later "overflow" for this tx
	if coins > 0: s.tx[txid]["paid_coins"] = coins
	_send(who, "tx_result", _tx_msg(txid))

func _record(txid: String, who: String, kind: String, res: Dictionary) -> void:
	s.tx[txid] = {"by": who, "kind": kind, "ok": bool(res.get("ok", false)), "why": String(res.get("why", "")),
		"give": res.get("give", {"items": {}, "coins": 0}), "info": res.get("info", {}), "t": now()}
	_changed()

func _tx_msg(txid: String) -> Dictionary:
	var t: Dictionary = s.tx[txid]
	return {"txid": txid, "ok": t.ok, "why": t.why, "give": t.give, "info": t.info, "kind": t.kind}

func _do_post(who: String, p: Dictionary, items: Dictionary, coins: int) -> Dictionary:
	if not items.is_empty():
		return {"ok": false, "why": "Posting a request only takes a coin tip."}
	var item := String(p.get("item", ""))
	var qty := int(p.get("qty", 0))
	if not item_ok(item):
		return {"ok": false, "why": "That item can't be requested."}
	if qty < 1 or qty > MAX_QTY:
		return {"ok": false, "why": "Ask for between 1 and %d." % MAX_QTY}
	if coins > MAX_TIP:
		return {"ok": false, "why": "Tips are capped at %d coins." % MAX_TIP}
	if active_count(who) >= MAX_ACTIVE:
		return {"ok": false, "why": "You already have %d requests on the board." % MAX_ACTIVE}
	var rid := _id("r")
	s.requests[rid] = {"id": rid, "by": who, "item": item, "qty": qty, "got": 0, "tip": coins, "tip_left": coins,
		"posted": now(), "expires": now() + REQUEST_MINUTES, "helpers": {}}
	_changed()
	_toast("*!" + who, "%s pinned a request on the Help Board: %s" % [who, qty_text(item, qty)], "info")
	return {"ok": true, "info": {"rid": rid, "item": item, "qty": qty, "tip": coins}}

func _do_fulfil(who: String, p: Dictionary, items: Dictionary, coins: int) -> Dictionary:
	var rid := String(p.get("rid", ""))
	if coins > 0:
		return {"ok": false, "why": "Only items can be delivered."}
	if not s.requests.has(rid):
		return {"ok": false, "why": "That request has already been filled or taken down."}
	var r: Dictionary = s.requests[rid]
	if String(r.by) == who:
		return {"ok": false, "why": "You can't fill your own request."}
	if now() >= int(r.expires):
		return {"ok": false, "why": "That request has expired."}
	if items.size() != 1 or not items.has(r.item):
		return {"ok": false, "why": "That request is for %s." % item_name(r.item)}
	var n := int(items[r.item])
	var remaining := int(r.qty) - int(r.got)
	var take: int = min(n, remaining)
	if take <= 0:
		return {"ok": false, "why": "That request is already full."}
	r.got = int(r.got) + take
	r.helpers[who] = int(r.helpers.get(who, 0)) + take
	var completes := int(r.got) >= int(r.qty)
	var share := int(r.tip_left) if completes else int(int(r.tip) * take / int(r.qty))
	share = clampi(share, 0, int(r.tip_left))
	r.tip_left = int(r.tip_left) - share
	var npc := bool(r.get("npc", false))
	if not npc:
		_box_add(r.by, {r.item: take}, 0, "%s brought you %s." % [who, qty_text(r.item, take)])
	var aw := _award(who, String(r.by), String(r.item), take, completes)
	goals.report_activity(who, "help_request", 1)
	var back := {}
	if n > take:
		back[r.item] = n - take
	var info := {"rid": rid, "item": r.item, "qty": take, "tip": share, "tokens": aw.tokens, "neigh": aw.neigh,
		"capped": aw.capped, "completed": completes, "requester": r.by}
	if completes:
		s.requests.erase(rid)
	if npc:
		if completes: _toast(who, "%s: \"%s\"" % [r.by, String(r.get("thanks", "Thank you, neighbour!"))], "good")
	else:
		if completes:
			_toast(r.by, "Your request for %s is complete! Collect it at the Help Board." % qty_text(r.item, int(r.qty)), "good")
		else:
			_toast(r.by, "%s brought %s for your request. It's waiting in your Collection Box." % [who, qty_text(r.item, take)], "good")
		_send(r.by, "delivered", {"rid": rid, "from": who, "item": r.item, "qty": take, "completed": completes})
	_changed()
	return {"ok": true, "give": {"items": back, "coins": share}, "info": info}

## Hearth Tokens + Neighbourliness for one fulfilment, with the anti-farming caps.
func _award(helper: String, requester: String, item: String, take: int, completes: bool) -> Dictionary:
	var r := rep(helper)
	var pair: Dictionary = r.pairs.get(requester, {"t": 0, "n": 0})
	var want: int = clampi(1 + sell_value(item) * take / TOKEN_VALUE_STEP, 1, TOKENS_MAX_PER_GIFT)
	var t: int = max(0, min(want, HELPER_DAILY_TOKENS - int(r.day_tokens), PAIR_DAILY_TOKENS - int(pair.t)))
	var nb: int = max(0, min(2 if completes else 1, PAIR_DAILY_NEIGH - int(pair.n)))
	r.tokens = int(r.tokens) + t
	r.earned = int(r.earned) + t
	r.day_tokens = int(r.day_tokens) + t
	var before := title_for(int(r.neigh))
	r.neigh = int(r.neigh) + nb
	r.helped = int(r.helped) + 1
	r.pairs[requester] = {"t": int(pair.t) + t, "n": int(pair.n) + nb}
	var after := title_for(int(r.neigh))
	if after != before:
		_toast(helper, "New title: %s!" % after, "level")
	return {"tokens": t, "neigh": nb, "capped": t < want}

# ------------------------------------------------------------------ villager requests (DESIGN v9.1: never need another player)
## The villagers pin small requests too, so the Help Board, Hearth Tokens and the Token Stall all work in a solo world.
## Topped up to VILLAGER_REQUESTS once per in-game day. Delivered items simply go to the villager (no Collection Box);
## the helper gets the villager's tip + the usual Hearth Tokens / Neighbourliness (same daily caps as player requests).
func _villager_requests() -> void:
	if not villager_requests or int(s.get("npc_day", -1)) == today():
		return
	s["npc_day"] = today()
	var have := {}
	var n := 0
	for rid in s.requests:
		if s.requests[rid].get("npc", false):
			n += 1
			have[String(s.requests[rid].by)] = true
			have[String(s.requests[rid].item)] = true
	var guard := 0
	while n < VILLAGER_REQUESTS and guard < 40:
		guard += 1
		var seed_n: int = today() * 31 + int(s.seq) * 7 + guard * 13
		var who: String = VILLAGER_POSTERS[seed_n % VILLAGER_POSTERS.size()]
		var want: Array = VILLAGER_WANTS[(seed_n / 3) % VILLAGER_WANTS.size()]
		var item := String(want[0])
		if have.has(who) or have.has(item) or not item_ok(item):
			continue
		var qty := int(want[1])
		var tip: int = max(5, int(sell_value(item) * qty * 1.5))
		var rid := _id("r")
		s.requests[rid] = {"id": rid, "by": who, "item": item, "qty": qty, "got": 0, "tip": tip, "tip_left": tip,
			"posted": now(), "expires": now() + REQUEST_MINUTES, "helpers": {}, "npc": true, "thanks": String(want[2])}
		have[who] = true
		have[item] = true
		n += 1
		_changed()

## Hearth Tokens earned outside the board (Hearthlight Bundle rewards). Co-op trust, bounded per message.
func credit_tokens(who: String, n: int, why := "") -> void:
	n = clampi(n, 0, TOKEN_CREDIT_MAX)
	if n <= 0:
		return
	var r := rep(who)
	# SPEC v27: bundle rewards are reported by the client (bundles are per character), so cap them per day
	if int(r.get("credit_day", -1)) != today():
		r["credit_day"] = today()
		r["credit_today"] = 0
	n = mini(n, TOKEN_CREDIT_DAILY - int(r.get("credit_today", 0)))
	if n <= 0:
		_toast(who, "That's all the Hearth Tokens the Ledger can pay out today.", "info")
		return
	r["credit_today"] = int(r.get("credit_today", 0)) + n
	r.tokens = int(r.tokens) + n
	r.earned = int(r.earned) + n
	_toast(who, "+%d Hearth Tokens%s" % [n, (" (" + why + ")") if why != "" else ""], "good")
	_changed()

# ------------------------------------------------------------------ community goals (DESIGN v10)
func _do_goal_donate(who: String, p: Dictionary, items: Dictionary, coins: int) -> Dictionary:
	var gid := String(p.get("goal", ""))
	if coins > 0 or items.is_empty():
		return {"ok": false, "why": "Bring items to donate."}
	for k in items:
		if not goals.accepts_item(gid, k):
			return {"ok": false, "why": "This goal doesn't need %s." % item_name(k)}
	var room := goals.remaining(gid)
	if room <= 0:
		return {"ok": false, "why": "That goal isn't running any more."}
	var back := {}
	var used := {}
	var left := room
	for k in items:
		var n: int = min(int(items[k]), left)
		left -= n
		if n > 0: used[k] = n
		if int(items[k]) > n: back[k] = int(items[k]) - n
	var total := 0
	for k in used: total += int(used[k])
	var title := ""
	for g in goals.goals_view():
		if g.id == gid: title = String(g.title)
	var took := goals.contribute(who, gid, total)
	_changed()
	return {"ok": true, "give": {"items": back, "coins": 0}, "info": {"goal": gid, "title": title, "amount": took}}

## Client-reported activity (fish caught, crops planted...). Co-op trust, bounded per message.
func player_seen(who: String) -> void:
	if goals.has_method("seen"):
		goals.seen(who)

func goal_progress(who: String, acts) -> void:
	if not (acts is Dictionary):
		return
	for a in acts:
		if String(a) in SocialGoalsLocal.ACTIVITIES and String(a) != "help_request":
			var n := clampi(int(acts[a]), 0, ACTIVITY_REPORT_CAP)
			if n > 0 and goals.report_activity(who, String(a), n) > 0:
				_changed()

func _on_goal_completed(g: Dictionary, contributors: Dictionary) -> void:
	var rw: Dictionary = g.get("reward", {})
	var tokens := int(rw.get("tokens", 0))
	var min_amount := int(ceil(float(rw.get("min_share", 0.0)) * int(g.get("base", 0))))
	var items := clean_items(rw.get("items", {}))
	for who in contributors:
		if int(contributors[who]) < max(1, min_amount):
			_toast(who, "\"%s\" is complete! Help a little more next time to earn the helper reward." % g.get("title", ""), "info")
			continue
		if tokens > 0:
			var r := rep(who)
			r.tokens = int(r.tokens) + tokens
			r.earned = int(r.earned) + tokens
		if not items.is_empty():
			_grant(who, items, 0, "goal")
	effects.append(rw.duplicate(true))
	_send("*", "goal_done", {"title": g.get("title", ""), "text": rw.get("text", ""), "type": rw.get("type", ""),
		"tokens": tokens, "helpers": contributors.keys(), "cosmetic": rw.get("cosmetic", "")})
	_changed()

# ------------------------------------------------------------------ requester actions
func cancel_request(who: String, rid: String) -> void:
	if not s.requests.has(rid) or String(s.requests[rid].by) != who:
		_toast(who, "That request isn't yours to take down.", "warn")
		return
	var r: Dictionary = s.requests[rid]
	s.requests.erase(rid)
	_box_add(who, {}, int(r.tip_left), "You took down your request for %s. %d coins of tip returned." % [qty_text(r.item, int(r.qty)), int(r.tip_left)]
		if int(r.tip_left) > 0 else "You took down your request for %s." % qty_text(r.item, int(r.qty)))
	_toast(who, "Request taken down. Anything delivered is in your Collection Box.", "info")

## Expire old requests; prune remembered transactions. Call often (cheap).
func tick() -> void:
	var t := now()
	for rid in s.requests.keys():
		var r: Dictionary = s.requests[rid]
		if t >= int(r.expires):
			s.requests.erase(rid)
			if r.get("npc", false):
				_changed()
				continue
			var note := "Your request for %s expired" % qty_text(r.item, int(r.qty))
			if int(r.got) > 0: note += " (%d delivered)" % int(r.got)
			if int(r.tip_left) > 0: note += ". %d coins of tip returned." % int(r.tip_left)
			else: note += "."
			_box_add(String(r.by), {}, int(r.tip_left), note)
			_toast(String(r.by), note + " See your Collection Box.", "info")
	for txid in s.tx.keys():
		if t - int(s.tx[txid].get("t", 0)) > TX_KEEP_MINUTES:
			s.tx.erase(txid)
	_villager_requests()
	var before := JSON.stringify(s.goals)
	goals.tick(t)
	if JSON.stringify(s.goals) != before:
		_changed()

# ------------------------------------------------------------------ grants (host -> client)
func _grant(who: String, items: Dictionary, coins: int, why: String) -> String:
	if items.is_empty() and coins <= 0:
		return ""
	if not s.outbox.has(who):
		s.outbox[who] = {}
	var gid := _id("g")
	s.outbox[who][gid] = {"items": items.duplicate(), "coins": coins, "why": why, "t": now()}
	_send(who, "grant", {"gid": gid, "items": items.duplicate(), "coins": coins, "why": why})
	_changed()
	return gid

func collect_box(who: String) -> void:
	var b := box(who)
	if b.items.is_empty() and int(b.coins) <= 0:
		_toast(who, "Your Collection Box is empty.", "info")
		return
	var items: Dictionary = b.items.duplicate()
	var coins := int(b.coins)
	b.items = {}
	b.coins = 0
	_grant(who, items, coins, "box")

func grant_ack(who: String, gid: String, leftover) -> void:
	if not s.outbox.has(who) or not s.outbox[who].has(gid):
		return
	var g: Dictionary = s.outbox[who][gid]
	s.outbox[who].erase(gid)
	if s.outbox[who].is_empty():
		s.outbox.erase(who)
	var lo := clean_items(leftover)
	var back := {}
	for k in lo:      # never more than was granted
		var n: int = min(int(lo[k]), int(g.items.get(k, 0)))
		if n > 0: back[k] = n
	if not back.is_empty():
		_box_add(who, back, 0, "Your bag was full: %s kept safe here." % items_text(back))
		_toast(who, "Your bag is full — the rest is waiting in your Collection Box.", "warn")
	_changed()

func resend_outbox(who: String) -> void:
	for gid in s.outbox.get(who, {}):
		var g: Dictionary = s.outbox[who][gid]
		_send(who, "grant", {"gid": gid, "items": g.items.duplicate(), "coins": int(g.coins), "why": g.why})

## A client's refund/payout didn't fit in its bag: park it in the box. Accepted once per transaction.
func overflow(who: String, txid: String, items) -> void:
	if not s.tx.has(txid) or String(s.tx[txid].by) != who or s.tx[txid].get("overflowed", false):
		return
	var it := clean_items(items)
	if it.is_empty():
		return
	# SPEC v27: never more than this tx actually handed back (accepted: the payout; rejected: what was paid in)
	var t: Dictionary = s.tx[txid]
	var allowed: Dictionary = {}
	if bool(t.get("ok", false)):
		allowed = Dictionary(t.get("give", {})).get("items", {})
	elif t.has("paid"):
		allowed = t.paid
	else:
		for k in it: allowed[k] = LOST_OVERFLOW_MAX      # "lost": the host never saw it (client-trust, bounded)
	var capped := {}
	for k in it:
		var n: int = min(int(it[k]), int(allowed.get(k, 0)))
		if n > 0: capped[k] = n
	it = capped
	if it.is_empty():
		return
	s.tx[txid].overflowed = true
	_box_add(who, it, 0, "Your bag was full: %s kept safe here." % items_text(it))

## Reconnect recovery: the client lists its journaled txids. Decided ones re-send their result; unknown ones were
## never received (or the host's world was not saved since) → tombstoned as rejected so the client restores them.
func tx_status(who: String, txids) -> void:
	if not (txids is Array):
		return
	for txid in txids:
		txid = String(txid)
		if s.tx.has(txid):
			if String(s.tx[txid].by) == who:
				_send(who, "tx_result", _tx_msg(txid))
			continue
		if _txid_in_escrow(txid):
			continue
		_record(txid, who, "lost", {"ok": false, "why": "lost"})
		_send(who, "tx_result", _tx_msg(txid))

# ------------------------------------------------------------------ token vendor
func vendor_buy(who: String, item: String, qty := 1) -> void:
	var price := SocialItems.price(item)
	qty = clampi(qty, 1, 10)
	if price <= 0:
		_toast(who, "That isn't for sale here.", "warn")
		return
	var r := rep(who)
	if int(r.tokens) < price * qty:
		_toast(who, "You need %d Hearth Tokens for that." % (price * qty), "warn")
		return
	r.tokens = int(r.tokens) - price * qty
	_grant(who, {item: qty}, 0, "vendor")
	_toast(who, "Thank you, neighbour! %s is yours." % item_name(item), "good")
	_changed()

# ------------------------------------------------------------------ trading booths
func _new_booth(i: int) -> Dictionary:
	return {"id": i, "a": "", "b": "", "phase": "free", "offers": {}, "lock": {}, "conf": {}, "rev": 0,
		"tx": {}, "held": {}, "t0": 0.0}

func booth_of(who: String) -> int:
	for i in booths:
		if booths[i].a == who or booths[i].b == who:
			return i
	return -1

func partner_of(who: String) -> String:
	var i := booth_of(who)
	if i < 0: return ""
	var b: Dictionary = booths[i]
	return b.b if b.a == who else b.a

func _booth_changed() -> void:
	booths_dirty = true

func booth_join(who: String, id: int) -> void:
	if not booths.has(id):
		return
	var cur := booth_of(who)
	if cur == id:
		return
	if cur >= 0:
		booth_leave(who, "")
	var b: Dictionary = booths[id]
	if b.a == "":
		b.a = who
		b.phase = "waiting"
		_reset_offers(b)
		_booth_changed()
		_toast("*!" + who, "%s is waiting at the Trading Post — come and trade!" % who, "info")
	elif b.b == "":
		b.b = who
		b.phase = "open"
		_reset_offers(b)
		_booth_changed()
		_toast(b.a, "%s came to trade with you!" % who, "good")
	else:
		_toast(who, "That booth is busy — try another one.", "warn")

func _reset_offers(b: Dictionary) -> void:
	b.offers = {}
	for side in [b.a, b.b]:
		if side != "":
			b.offers[side] = {"items": {}, "coins": 0}
	b.lock = {}
	b.conf = {}
	b.rev = int(b.rev) + 1

func booth_leave(who: String, why := "") -> void:
	var i := booth_of(who)
	if i < 0:
		return
	var b: Dictionary = booths[i]
	var other: String = b.b if b.a == who else b.a
	if b.phase == "escrow":
		_abort(b, "%s left the booth." % who)
	if other == "":
		booths[i] = _new_booth(i)
		booths[i].rev = int(b.rev) + 1
	else:
		b.a = other
		b.b = ""
		b.phase = "waiting"
		_reset_offers(b)
		_toast(other, (why if why != "" else "%s left the booth." % who) + " You're still at the booth.", "info")
	_booth_changed()

func player_gone(who: String) -> void:
	booth_leave(who, "%s left the valley." % who)

func trade_offer(who: String, items, coins: int) -> void:
	var b := _open_booth_for(who)
	if b.is_empty():
		return
	var it := clean_items(items)
	if it.size() > TRADE_MAX_STACKS:
		_toast(who, "Up to %d different items per trade." % TRADE_MAX_STACKS, "warn")
		return
	for k in it:
		if not item_ok(k):
			_toast(who, "%s can't be traded." % item_name(k), "warn")
			return
	b.offers[who] = {"items": it, "coins": clampi(coins, 0, TRADE_MAX_COINS)}
	b.lock = {}        # ANY change unlocks both sides
	b.conf = {}
	b.rev = int(b.rev) + 1
	_booth_changed()

func trade_lock(who: String, rev: int, on: bool) -> void:
	var b := _open_booth_for(who)
	if b.is_empty() or rev != int(b.rev):
		return
	b.lock[who] = on
	if not on:
		b.conf = {}
	_booth_changed()

func trade_confirm(who: String, rev: int) -> void:
	var b := _open_booth_for(who)
	if b.is_empty() or rev != int(b.rev):
		return
	if not (b.lock.get(b.a, false) and b.lock.get(b.b, false)):
		return
	var oa: Dictionary = b.offers[b.a]
	var ob: Dictionary = b.offers[b.b]
	if oa.items.is_empty() and int(oa.coins) == 0 and ob.items.is_empty() and int(ob.coins) == 0:
		_toast(who, "Add something to the trade first.", "warn")
		return
	b.conf[who] = true
	_booth_changed()
	if b.conf.get(b.a, false) and b.conf.get(b.b, false):
		_begin_escrow(b)

func _open_booth_for(who: String) -> Dictionary:
	var i := booth_of(who)
	if i < 0 or booths[i].phase != "open":
		return {}
	return booths[i]

func _begin_escrow(b: Dictionary) -> void:
	b.phase = "escrow"
	b.t0 = clock_real
	b.tx = {}
	b.held = {}
	for side in [b.a, b.b]:
		var o: Dictionary = b.offers[side]
		if o.items.is_empty() and int(o.coins) == 0:
			b.held[side] = {"items": {}, "coins": 0}     # nothing to hand over
			continue
		var txid := _id("t")
		b.tx[side] = txid
		_send(side, "escrow_req", {"booth": b.id, "txid": txid, "rev": b.rev, "items": o.items.duplicate(), "coins": int(o.coins)})
	_booth_changed()
	if b.held.size() == 2:
		_commit(b)

func _txid_in_escrow(txid: String) -> bool:
	for i in booths:
		if txid in booths[i].tx.values():
			return true
	return false

func _do_trade_escrow(who: String, txid: String, p: Dictionary, items: Dictionary, coins: int) -> Dictionary:
	var id := int(p.get("booth", -1))
	if not booths.has(id):
		return {"ok": false, "why": "The trade was cancelled."}
	var b: Dictionary = booths[id]
	if b.phase != "escrow" or String(b.tx.get(who, "")) != txid:
		return {"ok": false, "why": "The trade was cancelled."}
	var o: Dictionary = b.offers[who]
	if not items_equal(items, o.items) or coins != int(o.coins):
		b.tx.erase(who)
		_abort(b, "The offer didn't match what was handed over.")
		return {"ok": false, "why": "The offer changed."}
	b.held[who] = {"items": items, "coins": coins}
	if b.held.size() == 2:
		_commit(b)
	return {"pending": true}

## Client couldn't hand over its offer (items gone from its bag).
func trade_fail(who: String, booth_id: int) -> void:
	if not booths.has(booth_id):
		return
	var b: Dictionary = booths[booth_id]
	if b.phase == "escrow" and (b.a == who or b.b == who):
		b.tx.erase(who)
		_abort(b, "%s doesn't have everything they offered any more." % who)

## THE atomic swap: both offers are held by the host; one synchronous step records both transactions as done,
## parks each side's goods in the other's outbox (survives disconnect), logs it and resets the booth.
func _commit(b: Dictionary) -> void:
	var a: String = b.a
	var c: String = b.b
	var ha: Dictionary = b.held[a]
	var hc: Dictionary = b.held[c]
	for pair in [[a, c, hc, ha], [c, a, ha, hc]]:
		var me: String = pair[0]
		var other: String = pair[1]
		var got: Dictionary = pair[2]
		var gave: Dictionary = pair[3]
		var info := {"partner": other, "got": got.duplicate(true), "gave": gave.duplicate(true), "booth": b.id}
		if b.tx.has(me):
			_record(b.tx[me], me, "trade", {"ok": true, "info": info})
			_send(me, "tx_result", _tx_msg(b.tx[me]))
		_grant(me, got.items, int(got.coins), "trade")
		_send(me, "trade_done", info)
	s.trade_log.push_front({"t": now(), "booth": b.id, "a": a, "b": c, "a_items": ha.items, "a_coins": ha.coins,
		"b_items": hc.items, "b_coins": hc.coins})
	while s.trade_log.size() > TRADE_LOG_MAX:
		s.trade_log.pop_back()
	b.phase = "open"
	b.tx = {}
	b.held = {}
	_reset_offers(b)
	_changed()
	_booth_changed()

func _abort(b: Dictionary, why: String) -> void:
	for side in b.held:
		if b.tx.has(side):
			_record(b.tx[side], side, "trade", {"ok": false, "why": why})
			s.tx[b.tx[side]]["paid"] = Dictionary(b.held[side].get("items", {})).duplicate()
			_send(side, "tx_result", _tx_msg(b.tx[side]))
	for side in [b.a, b.b]:
		if side != "":
			_toast(side, "Trade cancelled: " + why, "warn")
	b.tx = {}
	b.held = {}
	b.phase = "open" if b.a != "" and b.b != "" else ("waiting" if b.a != "" else "free")
	b.lock = {}
	b.conf = {}
	b.rev = int(b.rev) + 1
	_booth_changed()

func tick_real(delta: float) -> void:
	clock_real += delta
	for i in booths:
		var b: Dictionary = booths[i]
		if b.phase == "escrow" and clock_real - float(b.t0) > ESCROW_TIMEOUT:
			_abort(b, "the hand-over timed out.")

# ------------------------------------------------------------------ views (replicated to everyone)
func public_view() -> Dictionary:
	var v := view_of(s, today())
	v.goals = goals.goals_view()
	v.goal_history = goals.history_view().slice(0, 8)
	v.unlocked = goals.unlocked()
	return v

static func view_of(st: Dictionary, day: int) -> Dictionary:
	var reps := {}
	for n in st.get("rep", {}):
		var r: Dictionary = st.rep[n]
		var neigh := int(r.get("neigh", 0))
		reps[n] = {"tokens": int(r.get("tokens", 0)), "earned": int(r.get("earned", 0)), "neigh": neigh,
			"helped": int(r.get("helped", 0)), "title": title_for(neigh),
			"day_tokens": int(r.get("day_tokens", 0)) if int(r.get("day", -1)) == day else 0}
	var boxes := {}
	for n in st.get("boxes", {}):
		var b: Dictionary = st.boxes[n]
		boxes[n] = {"items": Dictionary(b.get("items", {})).duplicate(), "coins": int(b.get("coins", 0)),
			"notes": Array(b.get("notes", [])).duplicate(true)}
	var tlog: Array = Array(st.get("trade_log", [])).slice(0, 30)
	return {"requests": Dictionary(st.get("requests", {})).duplicate(true), "boxes": boxes, "rep": reps,
		"trade_log": tlog.duplicate(true), "goals": [], "goal_history": [],
		"unlocked": Array(st.get("goals", {}).get("unlocked", [])).duplicate()}

func booths_view() -> Dictionary:
	var v := {}
	for i in booths:
		var b: Dictionary = booths[i]
		v[i] = {"id": i, "a": b.a, "b": b.b, "phase": b.phase, "offers": b.offers.duplicate(true),
			"lock": b.lock.duplicate(), "conf": b.conf.duplicate(), "rev": b.rev}
	return v
