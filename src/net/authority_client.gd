extends RefCounted
## (no class_name on purpose: load with preload("res://src/net/authority_client.gd"), so it works without a class-cache rescan)
## Client half of the generic authority handshake (SPEC v27). One per player; the host's own player has one too.
## Bags are client-owned today, so the client is the only code that touches its bag for a transfer, and only:
##   (a) DEPOSIT: remove + journal + save FIRST, then send the request (host decides once per txid), or
##   (b) when the host confirms: tx result (refund on reject) or a durable GRANT (applied once per gid, then acked).
## A crash or disconnect at any point is recovered on the next join: journaled txids are re-asked (status), parked
## grants are re-sent by the host, and the applied-gid list makes a re-sent grant a no-op.
## Same shape as SocialClient (social/README "Item transfer handshake"); generic so any system can use it.
##
## bag: object with owned(id) -> int, take(id, n) -> bool, give(id, n) -> int (leftover)
##      (AuthClient.LiveBag wraps Inventory + Decor Storage; tests pass a fake bag)

const APPLIED_KEEP := 300

var bag
var journal: Dictionary          # GameState.profile.authority = {pending: {txid: {...}}, applied: [world:gid]}
var world_key := ""
var me := ""
var send: Callable               # (kind: String, data: Dictionary) -> void   to the authority
var save: Callable               # () -> void   persist journal + bag (GameState.save_character)
var on_apply: Callable           # (sys: String, payload: Dictionary) -> void   applies a grant's non-item parts (toasts, xp...)
var on_result: Callable          # (d: Dictionary) -> void   every tx result, after refunds

## Live bag: bag + Decor Storage (SPEC v24 decor goes to Decor Storage first, like Farm/Housing grants).
class LiveBag:
	func owned(id: String) -> int:
		return int(BuildCatalogue.owned(id))
	func take(id: String, n: int) -> bool:
		if Inventory.count(id) >= n: return Inventory.remove(id, n)   # the bag first, then Decor Storage (+ bag)
		return BuildCatalogue.decor_take(id, n)
	func give(id: String, n: int) -> int:
		if BuildCatalogue.decor_add(id, n): return 0
		return Inventory.add(id, n)
	func coins() -> int: return Inventory.coins
	func spend(n: int) -> bool: return Inventory.spend(n)
	func add_coins(n: int) -> void: Inventory.add_coins(n)

func _init(p_bag, p_journal: Dictionary, p_send: Callable, p_save: Callable, p_world := "", p_me := "") -> void:
	bag = p_bag
	journal = p_journal
	if not (journal.get("pending") is Dictionary): journal["pending"] = {}
	if not (journal.get("applied") is Array): journal["applied"] = []
	send = p_send
	save = p_save
	world_key = p_world
	me = p_me

static func new_txid(who: String) -> String:
	return "a%s-%d-%d" % [who.left(10).validate_filename(), Time.get_ticks_usec() + int(Time.get_unix_time_from_system()) * 1000000, randi() % 1000000]

static func clean_items(d) -> Dictionary:
	var o := {}
	if not (d is Dictionary): return o
	for k in d:
		var n := int(d[k])
		if n > 0 and n <= 1000000 and ItemDB.has(String(k)):
			o[String(k)] = int(o.get(String(k), 0)) + n
	return o

func _save() -> void:
	if save.is_valid(): save.call()

func can_afford(items: Dictionary, coins := 0) -> bool:
	for k in items:
		if int(bag.owned(String(k))) < int(items[k]): return false
	return coins <= 0 or int(bag.coins()) >= coins

## Pay first, then ask. Returns the txid, or "" if the bag doesn't hold everything (nothing is touched then).
func deposit(sys: String, op: String, args: Array, items: Dictionary, coins := 0) -> String:
	items = clean_items(items)
	coins = maxi(0, coins)
	if not can_afford(items, coins): return ""
	var taken := {}
	for k in items:
		if not bag.take(String(k), int(items[k])):
			for t in taken: bag.give(String(t), int(taken[t]))   # bag changed under us: put back, refuse
			return ""
		taken[k] = items[k]
	if coins > 0 and not bag.spend(coins):
		for t in taken: bag.give(String(t), int(taken[t]))
		return ""
	var txid := new_txid(me)
	journal.pending[txid] = {"w": world_key, "sys": sys, "op": op, "items": items, "coins": coins,
		"t": int(Time.get_unix_time_from_system())}
	_save()
	send.call("dep", {"txid": txid, "sys": sys, "op": op, "args": args, "items": items, "coins": coins})
	return txid

func pending_count() -> int:
	var n := 0
	for txid in journal.pending:
		if String(journal.pending[txid].get("w", "")) == world_key: n += 1
	return n

## After (re)joining: ask about every journaled transaction for this world.
func resync() -> void:
	var ids := []
	for txid in journal.pending:
		if String(journal.pending[txid].get("w", "")) == world_key: ids.append(txid)
	if not ids.is_empty(): send.call("status", {"txids": ids})

func on_msg(kind: String, d: Dictionary) -> void:
	match kind:
		"res": _on_res(d)
		"grant": _on_grant(d)

func _give_all(items: Dictionary) -> Dictionary:
	var left := {}
	for k in items:
		var lo := int(bag.give(String(k), int(items[k])))
		if lo > 0: left[k] = lo
	return left

func _on_res(d: Dictionary) -> void:
	var txid := String(d.get("txid", ""))
	if not journal.pending.has(txid): return          # already settled (duplicate / re-sent result)
	var p: Dictionary = journal.pending[txid]
	journal.pending.erase(txid)
	var back: Dictionary
	var coins_back := 0
	if bool(d.get("ok", false)):
		back = clean_items(d.get("refund", {}))        # the part the authority couldn't use (e.g. storage full)
		# never more than we handed over
		for k in back.keys():
			back[k] = mini(int(back[k]), int(p.items.get(k, 0)))
			if int(back[k]) <= 0: back.erase(k)
		coins_back = clampi(int(d.get("refund_coins", 0)), 0, int(p.get("coins", 0)))
	else:
		back = clean_items(p.get("items", {}))           # rejected or lost: everything comes back
		coins_back = int(p.get("coins", 0))
	var left := _give_all(back)
	if coins_back > 0: bag.add_coins(coins_back)
	_save()
	if not left.is_empty():
		send.call("overflow", {"txid": txid, "items": left})
	if on_result.is_valid(): on_result.call(d)

func _on_grant(d: Dictionary) -> void:
	var gid := String(d.get("gid", ""))
	if gid == "": return
	var key := world_key + ":" + gid
	if key in journal.applied:
		send.call("ack", {"gid": gid, "left": {}})
		return
	var p: Dictionary = d.get("p", {})
	var left := _give_all(clean_items(p.get("add", {})))
	if int(p.get("coins", 0)) > 0: bag.add_coins(int(p.coins))
	journal.applied.append(key)
	while journal.applied.size() > APPLIED_KEEP: journal.applied.pop_front()
	if on_apply.is_valid(): on_apply.call(String(d.get("sys", "")), p)
	_save()
	send.call("ack", {"gid": gid, "left": left})
