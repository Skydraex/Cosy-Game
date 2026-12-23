class_name HousingDecor
extends Node
## SPEC v24 Decor Storage: furniture, decorations, wallpapers and floors live here, never in the bag and never in chest
## capacity. Unlimited (no slot or stack limit). Per character, client-owned like the bag, saved in the character file:
##   GameState.profile.decor = {"items": {id: qty}, "added": {id: unix time of the last arrival}}
## Arrivals: Farm's pick-up grant puts decor straight in here; anything decor that lands in the bag any other way
## (shop, crafting, quest rewards, returned items, trades) is swept in on the next frame.
## Reached from build mode (B panel "Decor Storage" button) and from any home chest ("Decor" tab): panel "decor".
## Static API (works anywhere, also before the world exists):
##   is_decor(id), count(id), owned(id) (decor + bag), add(id, n), take(id, n), take_owned(id, n), entries(query, cat),
##   category_of(id), CATEGORIES, kinds(), total(). The live node (child "Decor" of Housing) emits `changed`.

signal changed

const CATEGORIES := [
	["all", "Everything"], ["seating", "Seating"], ["beds", "Beds"], ["tables", "Tables"], ["storage", "Storage"],
	["lighting", "Lighting"], ["rugs", "Rugs"], ["wall", "Wall decor"], ["plants", "Plants"], ["showcase", "Showcases"],
	["furniture", "Furniture"], ["outdoor", "Outdoor"], ["wallpaper", "Wallpaper"], ["floor", "Floors"],
]
const LIGHT_IDS := ["lamp", "lamp_post", "hearth_lantern", "star_globe", "hearth_brazier", "bedside_table"]
const TABLE_IDS := ["table", "bedside_table", "workbench"]

static var _live: HousingDecor = null
var _sweep_queued := false

# ------------------------------------------------------------------ node
func _ready() -> void:
	name = "Decor"
	_live = self
	Events.inventory_changed.connect(_queue_sweep)
	_queue_sweep()

func _exit_tree() -> void:
	if _live == self: _live = null

func _queue_sweep() -> void:
	if _sweep_queued: return
	_sweep_queued = true
	_sweep_now.call_deferred()

func _sweep_now() -> void:
	_sweep_queued = false
	HousingDecor.sweep_bag()

static func _notify() -> void:
	if is_instance_valid(_live): _live.changed.emit()

static func live() -> HousingDecor:
	return _live if is_instance_valid(_live) else null

# ------------------------------------------------------------------ data
static func data() -> Dictionary:
	var d = GameState.profile.get("decor", null)
	if not (d is Dictionary):
		d = {}
		GameState.profile["decor"] = d
	if not (d.get("items", null) is Dictionary): d["items"] = {}
	if not (d.get("added", null) is Dictionary): d["added"] = {}
	return d

## Wallpaper or floor (applied to rooms, never placed): "wall" | "floor" | "".
static func finish_kind(id: String) -> String:
	if HousingCatalogue.is_finish(id): return "wall" if String(HousingCatalogue.FINISHES[id].kind) == "wallpaper" else "floor"
	var c := String(ItemDB.get_item(id).get("category", ""))
	return "wall" if c == "wallpaper" else ("floor" if c == "floor" else "")

## Furniture, decorations, showcases, wallpapers and floors. Buildings (workbench, well, fences…) and soil stay in the bag.
static func is_decor(id: String) -> bool:
	if id == "": return false
	if HousingCatalogue.is_finish(id): return true
	var e := BuildCatalogue.get_entry(id)
	if e.is_empty():
		var it := ItemDB.get_item(id)   # wallpapers / floors registered by other teams (Progression's codex rewards)
		return String(it.get("category", "")) in ["wallpaper", "floor"] or bool(it.get("decor", false))
	return String(e.get("category", "")) in ["furniture", "decor"]

static func count(id: String) -> int:
	return int(data().items.get(id, 0))

## Decor Storage + bag (what build mode may place "from your things").
static func owned(id: String) -> int:
	return count(id) + Inventory.count(id)

static func add(id: String, n := 1) -> bool:
	if n <= 0 or not is_decor(id): return false
	var d := data()
	d.items[id] = int(d.items.get(id, 0)) + n
	d.added[id] = int(Time.get_unix_time_from_system())
	_notify()
	return true

static func take(id: String, n := 1) -> bool:
	var d := data()
	var have := int(d.items.get(id, 0))
	if n <= 0 or have < n: return false
	if have == n: d.items.erase(id)
	else: d.items[id] = have - n
	_notify()
	return true

## Removes n of an owned thing: Decor Storage first, then the bag. False (and nothing removed) if not enough.
static func take_owned(id: String, n := 1) -> bool:
	if owned(id) < n: return false
	var from_decor := mini(count(id), n)
	if from_decor > 0: take(id, from_decor)
	if n - from_decor > 0: Inventory.remove(id, n - from_decor)
	return true

## Moves every decor stack out of the bag into Decor Storage. Returns how many items moved.
static func sweep_bag() -> int:
	var moved := 0
	var ids := {}
	for s in Inventory.slots:
		var id := String(s.get("id", ""))
		if id != "" and is_decor(id): ids[id] = int(ids.get(id, 0)) + int(s.qty)
	for id in ids:
		if Inventory.remove(id, int(ids[id])):
			var d := data()
			d.items[id] = int(d.items.get(id, 0)) + int(ids[id])
			d.added[id] = int(Time.get_unix_time_from_system())
			moved += int(ids[id])
	if moved > 0: _notify()
	return moved

static func kinds() -> int:
	return data().items.size()

static func total() -> int:
	var n := 0
	for id in data().items: n += int(data().items[id])
	return n

# ------------------------------------------------------------------ browsing
## Filter category of a decor item (see CATEGORIES).
static func category_of(id: String) -> String:
	if HousingCatalogue.is_finish(id):
		return "wallpaper" if String(HousingCatalogue.FINISHES[id].kind) == "wallpaper" else "floor"
	var e := BuildCatalogue.get_entry(id)
	if e.is_empty():
		var ic := String(ItemDB.get_item(id).get("category", ""))
		return ic if ic in ["wallpaper", "floor"] else "furniture"
	if String(e.get("showcase", "")) != "" or String(e.get("display", "")) != "": return "showcase"
	match String(e.get("use", "")):
		"chest", "wardrobe": return "storage"
		"sit": return "seating"
		"sleep": return "beds"
	if bool(e.get("wall", false)): return "wall"
	if bool(e.get("floor", false)): return "rugs"
	if id in LIGHT_IDS or bool(e.get("glow_at_night", false)): return "lighting"
	if id in TABLE_IDS: return "tables"
	for k in ["plant", "fern", "hydrangea", "flower", "cactus", "bonsai"]:
		if k in id: return "plants"
	return "outdoor" if String(e.get("category", "")) == "decor" else "furniture"

static func display_name(id: String) -> String:
	if HousingCatalogue.is_finish(id): return String(HousingCatalogue.FINISHES[id].name)
	var e := BuildCatalogue.get_entry(id)
	if not e.is_empty(): return String(e.get("name", id))
	return ItemDB.display_name(id)

## Stored entries matching a search text and a category ("all" / "" = any). Sorted: sort_by "name" | "newest" | "qty".
static func entries(query := "", cat := "all", sort_by := "name") -> Array:
	var out := []
	var q := query.strip_edges().to_lower()
	var d := data()
	for id in d.items:
		var n := int(d.items[id])
		if n <= 0: continue
		var c := category_of(String(id))
		if cat != "" and cat != "all" and c != cat: continue
		var nm := display_name(String(id))
		if q != "" and not (q in nm.to_lower() or q in String(id) or q in c): continue
		out.append({"id": String(id), "qty": n, "name": nm, "cat": c, "added": int(d.added.get(id, 0))})
	match sort_by:
		"newest": out.sort_custom(func(a, b): return a.added > b.added if a.added != b.added else a.name < b.name)
		"qty": out.sort_custom(func(a, b): return a.qty > b.qty if a.qty != b.qty else a.name < b.name)
		_: out.sort_custom(func(a, b): return a.name < b.name)
	return out

## Per-category counts of stored kinds (for the filter tabs).
static func category_counts() -> Dictionary:
	var out := {"all": 0}
	for id in data().items:
		if int(data().items[id]) <= 0: continue
		var c := category_of(String(id))
		out[c] = int(out.get(c, 0)) + 1
		out.all = int(out.all) + 1
	return out
