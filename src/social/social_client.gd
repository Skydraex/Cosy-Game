class_name SocialClient
extends RefCounted
## Client half of the item-transfer handshake (one per player; the host's own player has one too).
## Inventories are client-owned, so the client is the only one that ever touches its bag — and it only does so
## (a) when it hands items to the host (removed + journaled BEFORE sending) or (b) when the host confirms
## something (tx_result / grant). Everything is journaled in `journal` (GameState.profile.social) and saved
## right away, so a crash or disconnect at any point is recovered on the next join (see README).
##
## bag: object with count(id) -> int, remove(id, n) -> bool, add(id, n) -> int (leftover), coins() -> int,
##      spend(n) -> bool, add_coins(n)   (SocialBag wraps the Inventory autoload; tests use a fake bag)

signal toast(text: String, kind: String)
signal result(msg: Dictionary)          # every tx_result after it was applied (UI + quest hooks)
signal granted(why: String, items: Dictionary, coins: int)
signal changed                          # journal / bag touched

const APPLIED_KEEP := 200

var bag
var journal: Dictionary
var world_key := ""
var me := ""
var send: Callable       # (kind: String, data: Dictionary) -> void   (to the host)
var save: Callable       # () -> void   persist journal + bag (GameState.save_character)

func _init(p_bag, p_journal: Dictionary, p_send: Callable, p_save: Callable, p_world := "", p_me := "") -> void:
	bag = p_bag
	journal = p_journal
	if not (journal.get("pending") is Dictionary): journal.pending = {}
	if not (journal.get("applied") is Array): journal.applied = []
	send = p_send
	save = p_save
	world_key = p_world
	me = p_me

func _save() -> void:
	if save.is_valid():
		save.call()
	changed.emit()

static func new_txid(who: String) -> String:
	return "%s-%d-%d" % [who.left(12), Time.get_ticks_usec() + int(Time.get_unix_time_from_system()) * 1000000, randi() % 100000]

func can_afford(items: Dictionary, coins: int) -> bool:
	for k in items:
		if bag.count(k) < int(items[k]):
			return false
	return bag.coins() >= coins

## Hand items/coins to the host. Removes + journals FIRST, then sends. Returns the txid ("" if you lack them).
func deposit(kind: String, payload: Dictionary, items: Dictionary, coins: int, txid := "") -> String:
	items = SocialCore.clean_items(items)
	coins = max(0, coins)
	if not can_afford(items, coins):
		return ""
	if txid == "":
		txid = new_txid(me)
	for k in items:
		bag.remove(k, int(items[k]))
	if coins > 0:
		bag.spend(coins)
	journal.pending[txid] = {"w": world_key, "kind": kind, "items": items, "coins": coins,
		"t": int(Time.get_unix_time_from_system())}
	_save()
	send.call("deposit", {"txid": txid, "kind": kind, "payload": payload, "items": items, "coins": coins})
	return txid

## On (re)joining a world: ask the host about every journaled transaction for this world.
func resync() -> void:
	var ids := []
	for txid in journal.pending:
		if String(journal.pending[txid].get("w", "")) == world_key:
			ids.append(txid)
	if ids.size() > 0:
		send.call("tx_status", {"txids": ids})

func pending_count() -> int:
	var n := 0
	for txid in journal.pending:
		if String(journal.pending[txid].get("w", "")) == world_key:
			n += 1
	return n

func on_msg(kind: String, d: Dictionary) -> void:
	match kind:
		"tx_result": _on_result(d)
		"grant": _on_grant(d)
		"escrow_req": _on_escrow_req(d)

func _add_items(items: Dictionary) -> Dictionary:
	var left := {}
	for k in items:
		var lo := int(bag.add(String(k), int(items[k])))
		if lo > 0:
			left[k] = lo
	return left

func _on_result(d: Dictionary) -> void:
	var txid := String(d.get("txid", ""))
	if not journal.pending.has(txid):
		return            # already applied (duplicate / re-sent result)
	var p: Dictionary = journal.pending[txid]
	journal.pending.erase(txid)
	var left := {}
	if d.get("ok", false):
		var give: Dictionary = d.get("give", {})
		left = _add_items(SocialCore.clean_items(give.get("items", {})))
		if int(give.get("coins", 0)) > 0:
			bag.add_coins(int(give.coins))
	else:
		# rollback: everything we handed over comes back
		left = _add_items(SocialCore.clean_items(p.get("items", {})))
		if int(p.get("coins", 0)) > 0:
			bag.add_coins(int(p.coins))
		var why := String(d.get("why", ""))
		if why != "" and why != "lost" and String(d.get("kind", "")) != "trade":
			toast.emit(why, "warn")
	_save()
	if not left.is_empty():
		send.call("overflow", {"txid": txid, "items": left})
	result.emit(d)

func _on_grant(d: Dictionary) -> void:
	var gid := String(d.get("gid", ""))
	var key := world_key + ":" + gid
	if gid == "":
		return
	if key in journal.applied:
		send.call("grant_ack", {"gid": gid, "leftover": {}})
		return
	var items := SocialCore.clean_items(d.get("items", {}))
	var left := _add_items(items)
	if int(d.get("coins", 0)) > 0:
		bag.add_coins(int(d.coins))
	journal.applied.append(key)
	while journal.applied.size() > APPLIED_KEEP:
		journal.applied.pop_front()
	_save()
	send.call("grant_ack", {"gid": gid, "leftover": left})
	var got := items.duplicate()
	for k in left:
		got[k] = int(got.get(k, 0)) - int(left[k])
		if got[k] <= 0: got.erase(k)
	granted.emit(String(d.get("why", "")), got, int(d.get("coins", 0)))

## Host asks us to hand over our locked trade offer.
func _on_escrow_req(d: Dictionary) -> void:
	var items := SocialCore.clean_items(d.get("items", {}))
	var coins := int(d.get("coins", 0))
	if not can_afford(items, coins):
		send.call("trade_fail", {"booth": int(d.get("booth", -1))})
		toast.emit("You don't have everything you offered any more.", "warn")
		return
	deposit("trade", {"booth": int(d.get("booth", -1)), "rev": int(d.get("rev", 0))}, items, coins, String(d.txid))
