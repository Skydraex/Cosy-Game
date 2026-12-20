class_name ToolWear
extends RefCounted
## Tool durability (DESIGN v13). Tools wear with use and get weaker, but never break or vanish.
## Wear is stored per tool item id on the character: GameState.profile["tool_wear"] = {item_id: uses}.
## (One wear value per tool id: a character normally owns one of each tiered tool. Crafting a new tool resets it.)
##   ToolWear.use(id)            one use (a swing, a cast, a till, a pour)
##   ToolWear.condition(id)      1.0 new .. 0.0 blunt
##   ToolWear.power(id)          strength multiplier for damage/speed: 1.0, 0.85 (worn), 0.7 (badly worn), 0.55 (blunt)
##   ToolWear.repair_cost(id)    {coins, item, qty} ; ToolWear.repair(id) -> bool (Brann's counter in the smithy)


## Uses a tool lasts, by tier (index tier - 1).
const MAX_USES := [120, 200, 320, 480, 700]
## Coins for a full repair from 0 %, by tier.
const FULL_REPAIR := [20, 45, 90, 180, 360]
## One of these is also needed when the tool is below 50 %.
const REPAIR_MAT := ["stone", "copper_bar", "iron_bar", "gold_bar", "starsteel_bar"]
const WORN := 0.5
const BAD := 0.2

## True for tools that wear (axe, pickaxe, rod, net, hoe, watering can). Not named is_tool: that is Script.is_tool().
static func wears(id: String) -> bool:
	if id == "" or not ItemDB.has(id): return false
	var it := ItemDB.get_item(id)
	return String(it.get("category", "")) == "tool" and GameplayTiers.KIND_BASE.has(String(it.get("tool", "")))

static func tier(id: String) -> int:
	return clampi(int(ItemDB.get_item(id).get("tier", 1)), 1, 5)

static func max_uses(id: String) -> int:
	return MAX_USES[tier(id) - 1]

static func _store() -> Dictionary:
	var w = GameState.profile.get("tool_wear")
	if not (w is Dictionary):
		w = {}
		GameState.profile["tool_wear"] = w
	return w

static func uses(id: String) -> int:
	return int(_store().get(id, 0))

static func condition(id: String) -> float:
	if not wears(id): return 1.0
	return clampf(1.0 - float(uses(id)) / float(max_uses(id)), 0.0, 1.0)

static func state_name(id: String) -> String:
	var c := condition(id)
	if c <= 0.0: return "Blunt"
	if c < BAD: return "Badly worn"
	if c < WORN: return "Worn"
	return "Good"

static func power(id: String) -> float:
	if not wears(id): return 1.0
	var c := condition(id)
	if c <= 0.0: return 0.55
	if c < BAD: return 0.7
	if c < WORN: return 0.85
	return 1.0

## Power of the best usable tool of a kind ("axe", "pickaxe", "rod", "net", "hoe", "watering_can").
static func power_for_kind(kind: String) -> float:
	var id := String(GameplayTiers.best_usable(kind).get("id", ""))
	return power(id) if id != "" else 1.0

static func use_kind(kind: String, n := 1) -> void:
	var id := String(GameplayTiers.best_usable(kind).get("id", ""))
	if id != "": use(id, n)

## One use. Tells the player once when a tool crosses into worn / badly worn / blunt.
static func use(id: String, n := 1) -> void:
	if not wears(id) or n <= 0: return
	var before := state_name(id)
	var st := _store()
	st[id] = mini(max_uses(id), int(st.get(id, 0)) + n)
	var after := state_name(id)
	if after != before:
		var nm := ItemDB.display_name(id)
		match after:
			"Worn": Events.toast.emit("Your %s is getting worn. Brann can mend it at the smithy." % nm, "info")
			"Badly worn": Events.toast.emit("Your %s is badly worn and works slower." % nm, "warn")
			"Blunt": Events.toast.emit("Your %s is blunt. It still works, slowly. Brann can mend it." % nm, "warn")
		Events.inventory_changed.emit()
	elif int(st[id]) % 8 == 0:
		Events.inventory_changed.emit()   # keeps the icon bar fresh without redrawing on every swing

static func reset(id: String) -> void:
	_store().erase(id)
	Events.inventory_changed.emit()

## {coins: int, item: String ("" = none), qty: int}. Coins scale with the missing condition.
static func repair_cost(id: String) -> Dictionary:
	if not wears(id) or uses(id) <= 0: return {"coins": 0, "item": "", "qty": 0}
	var t := tier(id)
	var missing := 1.0 - condition(id)
	var need_mat := condition(id) < WORN and ItemDB.has(REPAIR_MAT[t - 1])
	return {"coins": maxi(1, ceili(FULL_REPAIR[t - 1] * missing)), "item": REPAIR_MAT[t - 1] if need_mat else "", "qty": 1 if need_mat else 0}

static func can_repair(id: String) -> bool:
	var c := repair_cost(id)
	if int(c.coins) <= 0 or Inventory.coins < int(c.coins): return false
	return String(c.item) == "" or Inventory.has(String(c.item), int(c.qty))

static func repair(id: String) -> bool:
	if not can_repair(id): return false
	var c := repair_cost(id)
	if String(c.item) != "" and not Inventory.remove(String(c.item), int(c.qty)): return false
	Inventory.spend(int(c.coins))
	reset(id)
	return true

## Tool ids in the bag that have any wear, most worn first.
static func worn_tools() -> Array:
	var out: Array = []
	for s in Inventory.slots:
		var id := String(s.get("id", ""))
		if id != "" and wears(id) and uses(id) > 0 and not id in out: out.append(id)
	out.sort_custom(func(a, b): return condition(a) < condition(b))
	return out

## All tool ids in the bag (for the repair list).
static func bag_tools() -> Array:
	var out: Array = []
	for s in Inventory.slots:
		var id := String(s.get("id", ""))
		if id != "" and wears(id) and not id in out: out.append(id)
	return out

# ------------------------------------------------------------------ tool manuals (tier recipes sold by the smith)
const MANUALS := {
	2: {"name": "Copper Toolmaking", "price": 300, "desc": "Brann's notes on working copper. Unlocks every Copper tool recipe at the Anvil."},
	3: {"name": "Iron Toolmaking", "price": 900, "desc": "Drawing out and tempering iron. Unlocks every Iron tool recipe at the Anvil."},
	4: {"name": "Gold Toolmaking", "price": 2400, "desc": "Gilded edges that never dull quickly. Unlocks every Gold tool recipe at the Anvil."},
	5: {"name": "Starsteel Toolmaking", "price": 6000, "desc": "The old way of folding starsteel. Unlocks every Starsteel tool recipe at the Anvil."},
}

static func manual_key(t: int) -> String:
	return "tooltier_%d" % t

static func _unlocks() -> Array:
	var unl = GameState.profile.get("unlocks")
	if not (unl is Dictionary):
		unl = {}
		GameState.profile["unlocks"] = unl
	if not (unl.get("recipes") is Array): unl["recipes"] = []
	return unl["recipes"]

static func has_manual(t: int) -> bool:
	return t <= 1 or manual_key(t) in _unlocks()

## "" if the manual can be bought now, else the reason.
static func manual_block(t: int) -> String:
	if not MANUALS.has(t): return "Unknown"
	if has_manual(t): return "Owned"
	if not has_manual(t - 1): return "Needs %s first" % MANUALS[t - 1].name
	if Inventory.coins < int(MANUALS[t].price): return "Not enough coins"
	return ""

static func buy_manual(t: int) -> bool:
	if manual_block(t) != "": return false
	if not Inventory.spend(int(MANUALS[t].price)): return false
	_unlocks().append(manual_key(t))
	GameState.save_character()
	return true

# ------------------------------------------------------------------ chef recipes (taught at the kitchen pass)
## recipe id -> {price, cooking level, friendship level with the chef}
const CHEF_RECIPES := {
	"berry_pie": {"price": 120, "level": 3, "friend": 1},
	"veggie_stew": {"price": 200, "level": 4, "friend": 2},
	"pumpkin_soup": {"price": 320, "level": 5, "friend": 2},
}

static func knows_recipe(id: String) -> bool:
	return id in _unlocks()

## "" if it can be learned now, else the reason. friend_level: the player's friendship level with the chef (1..5).
static func chef_block(id: String, friend_level: int) -> String:
	if not CHEF_RECIPES.has(id): return "Unknown"
	if knows_recipe(id): return "Known"
	var d: Dictionary = CHEF_RECIPES[id]
	if Skills.level("cooking") < int(d.level): return "Cooking %d" % int(d.level)
	if friend_level < int(d.friend): return "Friendship %d with the chef" % int(d.friend)
	if Inventory.coins < int(d.price): return "Not enough coins"
	return ""

static func learn_recipe(id: String, friend_level: int) -> bool:
	if chef_block(id, friend_level) != "": return false
	if not Inventory.spend(int(CHEF_RECIPES[id].price)): return false
	_unlocks().append(id)
	GameState.save_character()
	return true
