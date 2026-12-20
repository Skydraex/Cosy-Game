extends Node
## The LOCAL player's inventory + wallet. Inventories are owned by each client (like Palia),
## and saved with the character profile. World changes are host-authoritative (see SPEC.md).

const SIZE := 36          # 4 rows x 9; the first 9 slots are the hotbar
const HOTBAR := 9

var slots: Array = []     # each: {} (empty) or {"id": String, "qty": int}
var coins: int = 0
var selected: int = 0     # hotbar index 0..8

func _ready() -> void:
	clear()
	Events.world_ready.connect(retry_pending)

func clear() -> void:
	pending.clear()
	slots.clear()
	for i in SIZE:
		slots.append({})
	coins = 0
	selected = 0

## Adds items, filling existing stacks then empty slots. Returns leftover that didn't fit.
func add(id: String, qty: int = 1) -> int:
	if not ItemDB.has(id) or qty <= 0:
		return qty
	var max_stack: int = ItemDB.get_item(id).stack
	var left := qty
	for s in slots:
		if left <= 0: break
		if s.get("id", "") == id and s.qty < max_stack:
			var put: int = min(max_stack - s.qty, left)
			s.qty += put
			left -= put
	for i in SIZE:
		if left <= 0: break
		if slots[i].is_empty():
			var put: int = min(max_stack, left)
			slots[i] = {"id": id, "qty": put}
			left -= put
	var gained := qty - left
	if gained > 0:
		Events.item_gained.emit(id, gained)
		Events.inventory_changed.emit()
		_emit_hotbar()
	if left > 0:
		Events.toast.emit("Your bag is full!", "warn")
	return left

func count(id: String) -> int:
	var n := 0
	for s in slots:
		if s.get("id", "") == id:
			n += s.qty
	return n

func has(id: String, qty: int = 1) -> bool:
	return count(id) >= qty

## Removes qty of id. Returns false (and removes nothing) if not enough.
func remove(id: String, qty: int = 1) -> bool:
	if count(id) < qty:
		return false
	var left := qty
	for i in range(SIZE - 1, -1, -1):
		if left <= 0: break
		var s: Dictionary = slots[i]
		if s.get("id", "") == id:
			var take: int = min(s.qty, left)
			s.qty -= take
			left -= take
			if s.qty <= 0:
				slots[i] = {}
	Events.inventory_changed.emit()
	_emit_hotbar()
	return true

func remove_at(index: int, qty: int = 1) -> void:
	var s: Dictionary = slots[index]
	if s.is_empty(): return
	s.qty -= qty
	if s.qty <= 0:
		slots[index] = {}
	Events.inventory_changed.emit()
	_emit_hotbar()

func swap(a: int, b: int) -> void:
	var t = slots[a]
	slots[a] = slots[b]
	slots[b] = t
	Events.inventory_changed.emit()
	_emit_hotbar()

func select(index: int) -> void:
	selected = clampi(index, 0, HOTBAR - 1)
	_emit_hotbar()

func selected_id() -> String:
	return slots[selected].get("id", "")

func selected_item() -> Dictionary:
	var id := selected_id()
	return ItemDB.get_item(id) if id != "" else {}

## Best tool of a kind anywhere in the bag (used so you don't have to pre-select tools).
func best_tool(kind: String) -> Dictionary:
	var best := {}
	for s in slots:
		if s.is_empty(): continue
		var it := ItemDB.get_item(s.id)
		if it.get("tool", "") == kind and it.get("tier", 1) > best.get("tier", 0):
			best = it
	return best

func add_coins(n: int) -> void:
	coins = max(0, coins + n)
	Events.coins_changed.emit(coins)

func spend(n: int) -> bool:
	if coins < n: return false
	add_coins(-n)
	return true

func _emit_hotbar() -> void:
	Events.hotbar_selected.emit(selected, selected_id())

## Saved stacks whose id ItemDB didn't know at load time ({"slot", "id", "qty"}). They are never
## dropped: kept here, written back by to_dict(), and restored by retry_pending() once the id exists.
var pending: Array = []

func to_dict() -> Dictionary:
	var out := slots.duplicate(true)
	for p in pending:   # keep unknown items in the save, in their old slot if it's still free
		var i: int = int(p.slot)
		if i >= 0 and i < out.size() and (out[i] as Dictionary).is_empty():
			out[i] = {"id": p.id, "qty": p.qty}
		else:
			out.append({"id": p.id, "qty": p.qty})
	return {"slots": out, "coins": coins, "selected": selected}

func from_dict(d: Dictionary) -> void:
	clear()
	pending.clear()
	var src: Array = d.get("slots", [])
	for i in src.size():
		var s = src[i]
		if not (s is Dictionary and s.has("id")):
			continue
		if i < SIZE and ItemDB.has(s.id):
			slots[i] = {"id": s.id, "qty": int(s.qty)}
		else:
			pending.append({"slot": i, "id": String(s.id), "qty": int(s.get("qty", 1))})
	coins = int(d.get("coins", 0))
	selected = int(d.get("selected", 0))
	Events.inventory_changed.emit()
	Events.coins_changed.emit(coins)
	_emit_hotbar()

## Re-inserts pending stacks whose ids are now registered (call after late item registration).
func retry_pending() -> void:
	if pending.is_empty():
		return
	var still: Array = []
	var changed := false
	for p in pending:
		if not ItemDB.has(p.id):
			still.append(p)
			continue
		var i: int = int(p.slot)
		if i >= 0 and i < SIZE and (slots[i] as Dictionary).is_empty():
			slots[i] = {"id": p.id, "qty": int(p.qty)}
			changed = true
		else:
			var left := add(p.id, int(p.qty))
			if left > 0:
				still.append({"slot": -1, "id": p.id, "qty": left})
			changed = true
	pending = still
	if changed:
		Events.inventory_changed.emit()
		_emit_hotbar()
