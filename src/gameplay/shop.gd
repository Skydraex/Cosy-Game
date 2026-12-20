class_name Shop
extends RefCounted
## Village market: buy seeds / tools / furniture, sell anything with a sell price.
## Inventories are client-owned, so trades are purely local (no RPC needed).

## Tabs for the UI, in display order.
const CATEGORIES := [
	{"id": "seed", "name": "Seeds"},
	{"id": "soil", "name": "Soil"},
	{"id": "tool", "name": "Tools"},
	{"id": "bait", "name": "Bait"},
	{"id": "blueprint", "name": "Blueprints"},
	{"id": "furniture", "name": "Furniture"},
	{"id": "building", "name": "Building"},
]
const _ORDER := {"seed": 0, "soil": 1, "tool": 2, "bait": 3, "blueprint": 4, "furniture": 5, "building": 6}

## Everything the stall sells, sorted by tab then price.
static func stock() -> Array:
	var out := ItemDB.shop_stock()
	out.sort_custom(func(a, b):
		var ca: int = _ORDER.get(a.category, 9)
		var cb: int = _ORDER.get(b.category, 9)
		if ca != cb: return ca < cb
		return a.buy < b.buy)
	return out

static func stock_in(category: String) -> Array:
	return stock().filter(func(i): return i.category == category)

static func buy_price(item_id: String) -> int:
	return int(ItemDB.get_item(item_id).get("buy", 0))

static func sell_price(item_id: String) -> int:
	return int(ItemDB.get_item(item_id).get("sell", 0))

static func can_buy(item_id: String, qty := 1) -> bool:
	var p := buy_price(item_id)
	return p > 0 and qty > 0 and Inventory.coins >= p * qty and not is_locked(item_id)

## Seeds are locked behind Farming levels (item fields "skill" + "level"); tools are always buyable.
static func is_locked(item_id: String) -> bool:
	return lock_reason(item_id) != ""

## Extra shop-only gates (Fishing team): item -> [skill, level].
const SHOP_LOCKS := {"glow_grub": ["fishing", 4], "star_lure": ["fishing", 8]}

## "" or e.g. "Farming 4".
static func lock_reason(item_id: String) -> String:
	var it := ItemDB.get_item(item_id)
	if it.get("category", "") == "tool":
		return ""
	var skill: String = it.get("skill", "")
	var lvl: int = int(it.get("level", 1))
	if SHOP_LOCKS.has(item_id):
		skill = SHOP_LOCKS[item_id][0]
		lvl = SHOP_LOCKS[item_id][1]
	if skill != "" and Skills.level(skill) < lvl:
		return "%s %d" % [Skills.SKILLS.get(skill, {}).get("name", skill), lvl]
	return ""

static func buy(item_id: String, qty: int = 1) -> bool:
	var price := buy_price(item_id)
	if price <= 0 or qty <= 0:
		return false
	var lock := lock_reason(item_id)
	if lock != "":
		Events.toast.emit("Unlocks at %s." % lock, "warn")
		Sfx.play("fail")
		return false
	if Inventory.coins < price * qty:
		Events.toast.emit("Not enough coins.", "warn")
		Sfx.play("fail")
		return false
	if not Inventory.spend(price * qty):
		return false
	var left := Inventory.add(item_id, qty)
	if left > 0:   # bag full: refund what didn't fit
		Inventory.add_coins(price * left)
	if left >= qty:
		return false
	Sfx.play("coin")
	return true

## Sell qty from a bag slot (qty <= 0 sells the whole stack).
static func sell_slot(slot_index: int, qty: int = 1) -> bool:
	if slot_index < 0 or slot_index >= Inventory.slots.size():
		return false
	var s: Dictionary = Inventory.slots[slot_index]
	if s.is_empty():
		return false
	var price := sell_price(s.id)
	if price <= 0:
		Events.toast.emit("The market won't buy that.", "warn")
		return false
	var n: int = s.qty if qty <= 0 else mini(qty, int(s.qty))
	Inventory.remove_at(slot_index, n)
	Inventory.add_coins(price * n)
	Sfx.play("coins_many")
	return true

static func sell_item(item_id: String, qty: int = 1) -> bool:
	var price := sell_price(item_id)
	if price <= 0 or qty <= 0 or not Inventory.remove(item_id, qty):
		return false
	Inventory.add_coins(price * qty)
	Sfx.play("coins_many")
	return true

## Sell every item of a category (e.g. "fish"). Returns coins earned.
static func sell_all(category: String) -> int:
	var earned := 0
	for i in Inventory.slots.size():
		var s: Dictionary = Inventory.slots[i]
		if s.is_empty(): continue
		var it := ItemDB.get_item(s.id)
		if it.get("category", "") == category and int(it.get("sell", 0)) > 0:
			earned += int(it.sell) * int(s.qty)
			Inventory.remove_at(i, s.qty)
	if earned > 0:
		Inventory.add_coins(earned)
		Sfx.play("coins_many")
	return earned
