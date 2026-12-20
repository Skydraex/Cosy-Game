class_name UiGp
extends RefCounted
## Guarded access to other teams' static APIs (Shop, Crafting, Recipes, BuildCatalogue, StartingKit)
## so the UI keeps working while those files are still being written.

const PATHS := {
	"shop": "res://src/gameplay/shop.gd",
	"crafting": "res://src/gameplay/crafting.gd",
	"recipes": "res://src/gameplay/recipes.gd",
	"catalogue": "res://src/farm/build_catalogue.gd",
	"kit": "res://src/gameplay/starting_kit.gd",
}

static func script(key: String) -> Script:
	var p: String = PATHS.get(key, "")
	if p == "" or not ResourceLoader.exists(p): return null
	var s = load(p)
	return s if s is Script else null

static func has(key: String, method: String) -> bool:
	var s := script(key)
	if s == null: return false
	for m in s.get_script_method_list():
		if m.name == method: return true
	return false

static func call_static(key: String, method: String, args: Array = []):
	var s := script(key)
	if s == null or not has(key, method): return null
	return s.callv(method, args)

# ------------------------------------------------------------------ shop
static func sell_price(id: String) -> int:
	if has("shop", "sell_price"): return int(call_static("shop", "sell_price", [id]))
	return int(ItemDB.get_item(id).get("sell", 0))

static func buy_price(id: String) -> int:
	if has("shop", "buy_price"): return int(call_static("shop", "buy_price", [id]))
	return int(ItemDB.get_item(id).get("buy", 0))

static func buy(id: String, qty: int) -> bool:
	if has("shop", "buy"): return bool(call_static("shop", "buy", [id, qty]))
	var cost := buy_price(id) * qty
	if cost <= 0 or Inventory.coins < cost: return false
	Inventory.spend(cost)
	var left := Inventory.add(id, qty)
	if left > 0: Inventory.add_coins(buy_price(id) * left)
	return left < qty

static func sell_slot(slot: int, qty: int) -> bool:
	if has("shop", "sell_slot"): return bool(call_static("shop", "sell_slot", [slot, qty]))
	var s: Dictionary = Inventory.slots[slot]
	if s.is_empty(): return false
	var price := sell_price(String(s.id))
	if price <= 0: return false
	var n: int = mini(qty, int(s.qty))
	Inventory.remove_at(slot, n)
	Inventory.add_coins(price * n)
	return true

# ------------------------------------------------------------------ crafting
static func recipes() -> Array:
	var r = call_static("recipes", "all")
	return r if r is Array else []

static func craft(recipe_id: String) -> bool:
	return bool(call_static("crafting", "craft", [recipe_id]))

# ------------------------------------------------------------------ building
static func catalogue() -> Array:
	var r = call_static("catalogue", "all")
	return r if r is Array else []
