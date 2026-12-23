class_name QuestBundles
extends Node
## Hearthlight Bundles (SPEC v9 + v9.1). Node "Bundles" under Quests, group "bundles".
## PER CHARACTER: state lives in GameState.profile["bundles"] and is saved with the character. Donations come
## only from the local player's own bag (and personal storage). Nothing is networked: a friend finishing a
## bundle never fills yours. Village restorations from completed groups are applied client-side for the LOCAL
## player via World.set_restoration(id, true).
## Data: Narrative's res://src/story/data/bundles.json  {ledger, groups:[{id, order, name, chapter, unlock:{after_quest},
##   keeper, flavour, restores:{id,name,text}, reward, bundles:[{id, name, villager, flavour, required?, slots:[{accept:[ids], qty}], reward}]}]}

signal bundles_changed
signal slot_filled(bundle_id: String, slot: int)
signal bundle_completed(bundle_id: String)
signal group_completed(group_id: String)
signal group_unlocked(group_id: String)

const DATA := "res://src/story/data/bundles.json"
const SAMPLE := "res://src/quests/sample_bundles.json"

var ledger: Dictionary = {}
var groups: Array = []              # ordered group dicts
var _groups_by_id: Dictionary = {}
var _bundles_by_id: Dictionary = {} # bundle id -> bundle dict (with "group" key added)
var quests: QuestManager
var _needed_cache: Dictionary = {}  # item id -> bool (cleared on any change)
var _unlocked_seen: Dictionary = {}
var _pending: Array = []            # [{bundle, slot, item, qty, until_msec}] waiting for items from storage

func _ready() -> void:
	name = "Bundles"
	add_to_group("bundles")
	if quests == null: quests = get_parent() as QuestManager
	load_data()
	_ensure_state()
	Events.inventory_changed.connect(_on_inventory_changed)
	if quests:
		quests.quest_completed.connect(func(_q): _check_unlocks())
	_check_unlocks.call_deferred(true)

# ================================================================== data
func load_data(path := "") -> void:
	var p := path
	if p == "": p = DATA if FileAccess.file_exists(DATA) else SAMPLE
	ledger = {}
	groups = []
	_groups_by_id.clear()
	_bundles_by_id.clear()
	var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if FileAccess.file_exists(p) else null
	if not (d is Dictionary):
		push_warning("Bundles: no bundle data at %s" % p)
		return
	ledger = d.get("ledger", {})
	var gs: Array = d.get("groups", [])
	gs.sort_custom(func(a, b): return int(a.get("order", a.get("chapter", 0))) < int(b.get("order", b.get("chapter", 0))))
	for g in gs:
		if not (g is Dictionary): continue
		var gid := String(g.get("id", ""))
		if gid == "": continue
		var ng: Dictionary = g.duplicate(true)
		ng["chapter"] = int(ng.get("chapter", 1))
		if not ng.has("reward"): ng["reward"] = {}
		if not ng.has("restores"): ng["restores"] = {}
		var bl: Array = []
		for b in ng.get("bundles", []):
			if not (b is Dictionary): continue
			var nb: Dictionary = b
			nb["group"] = gid
			var slots: Array = []
			for s in nb.get("slots", []):
				var acc: Array = []
				for a in s.get("accept", []): acc.append(String(a))
				slots.append({"accept": acc, "qty": maxi(1, int(s.get("qty", 1)))})
			nb["slots"] = slots
			nb["required"] = clampi(int(nb.get("required", slots.size())), 1, maxi(1, slots.size()))
			if not nb.has("reward"): nb["reward"] = {}
			bl.append(nb)
			_bundles_by_id[String(nb.id)] = nb
		ng["bundles"] = bl
		groups.append(ng)
		_groups_by_id[gid] = ng
	_needed_cache.clear()

func get_group(gid: String) -> Dictionary: return _groups_by_id.get(gid, {})
func get_bundle(bid: String) -> Dictionary: return _bundles_by_id.get(bid, {})

# ================================================================== state (per character)
func state() -> Dictionary:
	return _ensure_state()

func _ensure_state() -> Dictionary:
	if not GameState.profile.has("bundles") or not (GameState.profile.bundles is Dictionary):
		GameState.profile["bundles"] = {}
	var s: Dictionary = GameState.profile.bundles
	for k in ["slots", "items", "done", "groups_done", "unlocked"]:
		if not s.has(k) or not (s[k] is Dictionary): s[k] = {}
	if not s.has("tokens"): s["tokens"] = 0
	if not s.has("titles") or not (s.titles is Array): s["titles"] = []
	return s

func _slot_qty(bid: String, i: int) -> int:
	var a = state().slots.get(bid, [])
	return int(a[i]) if a is Array and i < a.size() else 0

func _slot_item(bid: String, i: int) -> String:
	var a = state().items.get(bid, [])
	return String(a[i]) if a is Array and i < a.size() else ""

func _set_slot(bid: String, i: int, qty: int, item: String) -> void:
	var b := get_bundle(bid)
	var n: int = b.slots.size()
	var s := state()
	var qa: Array = s.slots.get(bid, []) if s.slots.get(bid, []) is Array else []
	var ia: Array = s.items.get(bid, []) if s.items.get(bid, []) is Array else []
	while qa.size() < n: qa.append(0)
	while ia.size() < n: ia.append("")
	qa[i] = qty
	ia[i] = item
	s.slots[bid] = qa
	s.items[bid] = ia

# ================================================================== queries
## Group unlocked for THIS character: its unlock.after_quest is done (else: its chapter is unlocked).
func is_group_unlocked(gid: String) -> bool:
	var g := get_group(gid)
	if g.is_empty(): return false
	var after := String(g.get("unlock", {}).get("after_quest", ""))
	if quests == null: return true
	if after != "" and quests.db.quests.has(after): return quests.is_done(after)
	return quests.chapter_unlocked(int(g.chapter))

func is_slot_filled(bid: String, i: int) -> bool:
	var b := get_bundle(bid)
	return i < b.get("slots", []).size() and _slot_qty(bid, i) >= int(b.slots[i].qty)

func filled_count(bid: String) -> int:
	var n := 0
	for i in get_bundle(bid).get("slots", []).size():
		if is_slot_filled(bid, i): n += 1
	return n

func is_bundle_complete(bid: String) -> bool:
	return state().done.has(bid)

func is_group_complete(gid: String) -> bool:
	return state().groups_done.has(gid)

func group_progress(gid: String) -> Vector2i:
	var g := get_group(gid)
	var d := 0
	for b in g.get("bundles", []):
		if is_bundle_complete(b.id): d += 1
	return Vector2i(d, g.get("bundles", []).size())

## Does `item_id` still have a home in one of this character's UNLOCKED, incomplete bundles?
## (badge on item icons + soft sell confirm). Cached; cleared on every change.
func is_item_needed(item_id: String) -> bool:
	if item_id == "": return false
	if _needed_cache.has(item_id): return _needed_cache[item_id]
	var res := not slots_needing(item_id).is_empty()
	_needed_cache[item_id] = res
	return res

## [{bundle, slot, need}] — open slots that would take this item (unlocked groups, incomplete bundles).
func slots_needing(item_id: String) -> Array:
	var out: Array = []
	for g in groups:
		if not is_group_unlocked(g.id): continue
		for b in g.bundles:
			if is_bundle_complete(b.id): continue
			for i in b.slots.size():
				var sl: Dictionary = b.slots[i]
				if is_slot_filled(b.id, i) or not item_id in sl.accept: continue
				var locked := _slot_item(b.id, i)
				if locked != "" and locked != item_id and _slot_qty(b.id, i) > 0: continue
				out.append({"bundle": b.id, "slot": i, "need": int(sl.qty) - _slot_qty(b.id, i)})
	return out

## UI snapshot: [{id, name, order, chapter, unlocked, complete, flavour, keeper, reward, restores, progress: Vector2i,
##   bundles: [{id, name, villager, flavour, required, complete, reward, filled, slots: [{accept, qty, have, item, filled}]}]}]
func get_bundles() -> Array:
	var out: Array = []
	for g in groups:
		var go := {"id": g.id, "name": String(g.get("name", g.id)), "order": int(g.get("order", 0)), "chapter": int(g.chapter),
			"unlocked": is_group_unlocked(g.id), "complete": is_group_complete(g.id), "flavour": String(g.get("flavour", "")),
			"keeper": String(g.get("keeper", "")), "reward": g.reward, "restores": g.restores,
			"unlock_quest": String(g.get("unlock", {}).get("after_quest", "")), "progress": group_progress(g.id), "bundles": []}
		for b in g.bundles:
			var bo := {"id": b.id, "name": String(b.get("name", b.id)), "villager": String(b.get("villager", "")),
				"flavour": String(b.get("flavour", "")), "required": int(b.required), "complete": is_bundle_complete(b.id),
				"reward": b.reward, "filled": filled_count(b.id), "slots": []}
			for i in b.slots.size():
				bo.slots.append({"accept": b.slots[i].accept, "qty": int(b.slots[i].qty), "have": _slot_qty(b.id, i),
					"item": _slot_item(b.id, i), "filled": is_slot_filled(b.id, i)})
			go.bundles.append(bo)
		out.append(go)
	return out

## How many of item_id the local player owns (bag + personal storage).
func owned(item_id: String) -> int:
	return Inventory.count(item_id) + storage_count(item_id)

func storage_count(item_id: String) -> int:
	var f := _farm()
	if f == null or not f.has_method("get_storage"): return 0
	var n := 0
	for e in f.get_storage():
		if String(e.get("id", "")) == item_id: n += int(e.get("qty", 0))
	return n

# ================================================================== donating
## Donate up to `qty` of item_id (from the local bag; tops up from personal storage) into a slot.
## Returns the amount donated right now (storage top-ups arrive a moment later and are donated automatically).
func donate(bundle_id: String, slot: int, item_id: String, qty: int = -1) -> int:
	var b := get_bundle(bundle_id)
	if b.is_empty() or slot < 0 or slot >= b.slots.size(): return 0
	if not is_group_unlocked(String(b.group)) or is_bundle_complete(bundle_id) or is_slot_filled(bundle_id, slot): return 0
	var sl: Dictionary = b.slots[slot]
	if not item_id in sl.accept: return 0
	var locked := _slot_item(bundle_id, slot)
	if locked != "" and locked != item_id and _slot_qty(bundle_id, slot) > 0:
		Events.toast.emit("This basket already holds %s." % ItemDB.display_name(locked), "info")
		return 0
	var need: int = int(sl.qty) - _slot_qty(bundle_id, slot)
	var want := need if qty < 0 else mini(qty, need)
	var from_bag := mini(want, Inventory.count(item_id))
	if from_bag > 0:
		Inventory.remove(item_id, from_bag)
		_set_slot(bundle_id, slot, _slot_qty(bundle_id, slot) + from_bag, item_id)
	var short := want - from_bag
	if short > 0 and storage_count(item_id) > 0:
		var f := _farm()
		if f and f.has_method("storage_take") and f.storage_take(item_id, mini(short, storage_count(item_id))):
			_pending.append({"bundle": bundle_id, "slot": slot, "item": item_id, "qty": short, "until": Time.get_ticks_msec() + 5000})
	if from_bag > 0:
		_after_donation(bundle_id, slot)
	return from_bag

## Fill every slot of a bundle you can from what you own. Returns the number of items donated.
func donate_all(bundle_id: String) -> int:
	var b := get_bundle(bundle_id)
	var total := 0
	for i in b.get("slots", []).size():
		if is_bundle_complete(bundle_id): break
		if is_slot_filled(bundle_id, i): continue
		var pick := best_item_for(bundle_id, i)
		if pick != "": total += donate(bundle_id, i, pick)
	return total

## The accepted item the player owns most of (respecting a slot that's already started with one item).
func best_item_for(bundle_id: String, slot: int) -> String:
	var b := get_bundle(bundle_id)
	if b.is_empty(): return ""
	var locked := _slot_item(bundle_id, slot)
	if locked != "" and _slot_qty(bundle_id, slot) > 0:
		return locked if owned(locked) > 0 else ""
	var best := ""
	var best_n := 0
	for a in b.slots[slot].accept:
		var n := owned(a)
		if n > best_n:
			best_n = n
			best = a
	return best

func _after_donation(bundle_id: String, slot: int) -> void:
	_needed_cache.clear()
	var b := get_bundle(bundle_id)
	if is_slot_filled(bundle_id, slot):
		slot_filled.emit(bundle_id, slot)
		_audio("notify", "pickup")
	else:
		_audio("ui_click", "ui_click")
	if not is_bundle_complete(bundle_id) and filled_count(bundle_id) >= int(b.required):
		_complete_bundle(bundle_id)
	bundles_changed.emit()
	if quests: quests._save()

func _complete_bundle(bid: String) -> void:
	var b := get_bundle(bid)
	state().done[bid] = int(Time.get_unix_time_from_system())     # SPEC v17: when (real time), never a day number
	var granted := _grant(b.reward)
	bundle_completed.emit(bid)
	if quests: quests._show_bundle_fanfare(b, granted, false)
	var gid := String(b.group)
	var all := true
	for ob in get_group(gid).get("bundles", []):
		if not is_bundle_complete(ob.id): all = false
	if all and not is_group_complete(gid):
		var g := get_group(gid)
		state().groups_done[gid] = state().done[bid]
		var gg := _grant(g.reward)
		group_completed.emit(gid)
		_apply_restorations()
		if quests: quests._show_bundle_fanfare(g, gg, true)

func _grant(r: Dictionary) -> Dictionary:
	var out := {"coins": int(r.get("coins", 0)), "items": {}, "xp": {}, "recipes": [], "blueprints": [], "tokens": 0, "title": ""}
	if out.coins > 0: Inventory.add_coins(out.coins)
	for id in r.get("items", {}):
		if ItemDB.has(id):
			var q := int(r.items[id])
			out.items[id] = q
			if quests: quests.give_item(id, q)      # a full bag never loses a reward (owed until there's room)
			else: Inventory.add(id, q)
	var tk := int(r.get("hearth_tokens", 0))
	if tk > 0:
		out.tokens = tk
		# Hearth Tokens are Social's per-world wallet (spent at the Token Stall). `tokens` = lifetime earned from bundles,
		# `owed` = not yet paid into a wallet (no Social node yet); paid out as soon as one exists.
		state().tokens = int(state().tokens) + tk
		state()["owed"] = int(state().get("owed", 0)) + tk
		_pay_tokens()
	if not GameState.profile.has("unlocks") or not (GameState.profile.unlocks is Dictionary): GameState.profile["unlocks"] = {}
	var un: Dictionary = GameState.profile.unlocks
	for k in ["recipes", "blueprints"]:
		if not un.has(k): un[k] = []
		for id in r.get(k, []):
			if not id in un[k]: un[k].append(id)
			if k == "blueprints" and ItemDB.has(id):
				if quests: quests.give_item(id, 1)
				else: Inventory.add(id, 1)
			out[k].append(id)
	for sk in r.get("xp", {}):
		if Skills.SKILLS.has(sk):
			Skills.add_xp(sk, int(r.xp[sk]))
			out.xp[sk] = int(r.xp[sk])
	var t := String(r.get("title", ""))
	if t != "":
		if not t in state().titles: state().titles.append(t)
		out.title = t
	return out

func _on_inventory_changed() -> void:
	if _pending.is_empty(): return
	var now := Time.get_ticks_msec()
	var keep: Array = []
	for p in _pending:
		if is_slot_filled(p.bundle, p.slot) or is_bundle_complete(p.bundle): continue
		var have := Inventory.count(p.item)
		if have > 0:
			var n := mini(have, int(p.qty))
			Inventory.remove(p.item, n)
			_set_slot(p.bundle, p.slot, _slot_qty(p.bundle, p.slot) + n, p.item)
			_after_donation.call_deferred(p.bundle, p.slot)
			p.qty = int(p.qty) - n
		if int(p.qty) > 0 and now < int(p.until): keep.append(p)
	_pending = keep

# ================================================================== unlocks + restorations
func _check_unlocks(silent := false) -> void:
	_needed_cache.clear()
	for g in groups:
		var u := is_group_unlocked(g.id)
		if u and not state().unlocked.has(g.id):
			state().unlocked[g.id] = int(Time.get_unix_time_from_system())
			group_unlocked.emit(g.id)
			if not silent:
				Events.toast.emit("A new page of the Hearthlight Ledger: %s" % String(g.get("name", g.id)), "good")
	_apply_restorations()
	_pay_tokens()
	bundles_changed.emit()

func _pay_tokens() -> void:
	var owed := int(state().get("owed", 0))
	if owed <= 0: return
	var p := quests.get_parent() if quests else null
	var so: Node = p.get_node_or_null("Social") if p else null
	if so and so.has_method("credit_tokens") and so.get("client") != null:
		state()["owed"] = 0
		so.credit_tokens(owed, "Hearthlight Ledger")

## Client-side, LOCAL progress only (v9.1). World may add set_restoration later; we call it when present.
func _apply_restorations() -> void:
	var w := _world()
	if w == null or not w.has_method("set_restoration"): return
	for g in groups:
		var rid := String(g.restores.get("id", ""))
		if rid != "": w.set_restoration(rid, is_group_complete(g.id))

## Count for `complete_bundle` objectives: "any" (all bundles), "any:<group>" (bundles done in group),
## "group:<group>" (1 when the whole group is done), or a bundle id (1 when done).
func objective_value(target: String) -> int:
	if target == "any" or target == "":
		return state().done.size()
	if target.begins_with("any:"):
		return group_progress(target.substr(4)).x
	if target.begins_with("group:"):
		return 1 if is_group_complete(target.substr(6)) else 0
	return 1 if is_bundle_complete(target) else 0

## Wipe this character's bundle progress (tests).
func reset() -> void:
	GameState.profile["bundles"] = {}
	_ensure_state()
	_needed_cache.clear()
	bundles_changed.emit()

## Call after GameState.profile was swapped/reloaded (switching character, tests).
func profile_changed() -> void:
	_ensure_state()
	_needed_cache.clear()
	_apply_restorations()
	bundles_changed.emit()

static func instance() -> QuestBundles:
	var t := Engine.get_main_loop() as SceneTree
	return t.get_first_node_in_group("bundles") as QuestBundles if t else null

## Static convenience for UI: QuestBundles.needed(item_id)
static func needed(item_id: String) -> bool:
	var b := instance()
	return b != null and b.is_item_needed(item_id)

func _farm() -> Node:
	var p := quests.get_parent() if quests else null
	return p.get_node_or_null("Farm") if p else null

func _world() -> Node:
	var p := quests.get_parent() if quests else null
	return p.get_node_or_null("World") if p else null

func _audio(sound: String, fallback: String) -> void:
	if quests: quests._audio(sound, fallback)
