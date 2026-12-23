class_name UiBag
extends RefCounted
## Inventory helpers shared by panels (merge/swap/quick-equip/use) — all act on the Inventory autoload.

const FARM_PATH := "/root/Main/WorldRoot/Farm"

static func move(a: int, b: int) -> void:
	if a == b or a < 0 or b < 0: return
	var sa: Dictionary = Inventory.slots[a]
	var sb: Dictionary = Inventory.slots[b]
	if not sa.is_empty() and not sb.is_empty() and sa.id == sb.id:
		var max_stack := int(ItemDB.get_item(sa.id).get("stack", 99))
		var room: int = max_stack - int(sb.qty)
		if room > 0:
			var put: int = mini(room, int(sa.qty))
			sb.qty += put
			sa.qty -= put
			if sa.qty <= 0: Inventory.slots[a] = {}
			_changed()
			return
	Inventory.swap(a, b)

static func sort() -> void:
	# Keep the hotbar as-is; sort the bag (9..35) by category then name, merging stacks.
	var items := {}
	for i in range(Inventory.HOTBAR, Inventory.SIZE):
		var s: Dictionary = Inventory.slots[i]
		if s.is_empty(): continue
		items[s.id] = int(items.get(s.id, 0)) + int(s.qty)
		Inventory.slots[i] = {}
	var order := ["tool", "seed", "soil", "bait", "crop", "food", "fish", "bug", "forage", "resource", "ore", "furniture", "building", "decor"]
	var ids := items.keys()
	ids.sort_custom(func(x, y):
		var cx := order.find(String(ItemDB.get_item(x).get("category", "")))
		var cy := order.find(String(ItemDB.get_item(y).get("category", "")))
		if cx != cy: return cx < cy
		return ItemDB.display_name(x) < ItemDB.display_name(y))
	var i := Inventory.HOTBAR
	for id in ids:
		var left: int = items[id]
		var max_stack := int(ItemDB.get_item(id).get("stack", 99))
		while left > 0 and i < Inventory.SIZE:
			var put: int = mini(left, max_stack)
			Inventory.slots[i] = {"id": id, "qty": put}
			left -= put
			i += 1
	_changed()

## Right-click behaviour. Returns true if the caller should close its panel.
static func use_slot(index: int) -> bool:
	var s: Dictionary = Inventory.slots[index]
	if s.is_empty(): return false
	var it := ItemDB.get_item(s.id)
	var cat := String(it.get("category", ""))
	var me := Net.local_player()
	if cat == "food" or cat == "bait" or int(it.get("energy", 0)) > 0:
		Events.use_item.emit(String(s.id), me)
		return false
	if cat in ["furniture", "building", "decor", "soil"] or String(it.get("buildable", "")) != "":
		var f := farm()
		if f and f.has_method("enter_build_mode"):
			Events.use_item.emit(String(s.id), me)
			return true
		return false
	# tools / seeds / anything else: bring it to the hotbar and select it
	if index < Inventory.HOTBAR:
		Inventory.select(index)
		return false
	var target := -1
	for h in Inventory.HOTBAR:
		if Inventory.slots[h].is_empty():
			target = h
			break
	if target == -1: target = Inventory.selected
	Inventory.swap(index, target)
	Inventory.select(target)
	return false

## First empty slot in [from, to), or -1.
static func first_empty(from: int = 0, to: int = -1) -> int:
	if to < 0: to = Inventory.SIZE
	for i in range(from, mini(to, Inventory.SIZE)):
		if Inventory.slots[i].is_empty(): return i
	return -1

## Moves half of a stack (rounded down) into the first empty backpack slot (hotbar as a last resort).
static func split(index: int) -> bool:
	var s: Dictionary = Inventory.slots[index]
	if s.is_empty() or int(s.qty) < 2: return false
	var t := first_empty(Inventory.HOTBAR)
	if t < 0: t = first_empty(0, Inventory.HOTBAR)
	if t < 0: return false
	var half := int(s.qty) / 2
	s.qty = int(s.qty) - half
	Inventory.slots[t] = {"id": s.id, "qty": half}
	_changed()
	return true

## Quest items can't be thrown away; everything else can (with a confirm in the UI).
static func can_discard(id: String) -> bool:
	if id == "": return false
	var it := ItemDB.get_item(id)
	return String(it.get("category", "")) != "quest" and not bool(it.get("no_discard", false))

static func _changed() -> void:
	Events.inventory_changed.emit()
	Events.hotbar_selected.emit(Inventory.selected, Inventory.selected_id())

static func farm() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null(FARM_PATH)
