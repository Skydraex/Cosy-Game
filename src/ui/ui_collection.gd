class_name UiCollection
extends RefCounted
## Collection Journal data (SPEC v7.3, per character per v9.1): which collectable items the local character has
## ever held. Stored in GameState.profile["collection"] = {item_id: {"n": total gained, "day": first found}} so it
## saves with the character. The HUD calls record() on every Events.item_gained.

const CATEGORIES := ["fish", "bug", "crop", "forage", "gem", "ore", "curio", "food"]
const MILESTONES := [25, 50, 75, 100]
const RARITY_STARS := {"common": 1, "uncommon": 2, "rare": 3, "epic": 4, "legendary": 5}

static func data() -> Dictionary:
	if not (GameState.profile.get("collection", null) is Dictionary): GameState.profile["collection"] = {}
	return GameState.profile.collection

static func collectable(id: String) -> bool:
	return String(ItemDB.get_item(id).get("category", "")) in CATEGORIES

static func found(id: String) -> bool:
	return data().has(id)

## Returns true when this is a first find.
static func record(id: String, qty: int) -> bool:
	if qty <= 0 or not collectable(id): return false
	var d := data()
	var first := not d.has(id)
	var e: Dictionary = d.get(id, {"n": 0, "at": int(Time.get_unix_time_from_system())})   # SPEC v17: real date, never a day number
	e["n"] = int(e.get("n", 0)) + qty
	d[id] = e
	return first

static func items_in(cat: String) -> Array:
	var out := ItemDB.by_category(cat)
	out.sort_custom(func(a, b): return String(a.get("name", a.id)).naturalnocasecmp_to(String(b.get("name", b.id))) < 0)
	return out

## {found, total} for one category ("" = everything collectable).
static func progress(cat: String = "") -> Dictionary:
	var f := 0
	var t := 0
	var d := data()
	for c in (CATEGORIES if cat == "" else [cat]):
		for it in ItemDB.by_category(c):
			t += 1
			if d.has(String(it.id)): f += 1
	return {"found": f, "total": t}

static func percent(cat: String = "") -> int:
	var p := progress(cat)
	return int(floor(100.0 * p.found / p.total)) if p.total > 0 else 0

static func stars(it: Dictionary) -> int:
	if int(it.get("stars", 0)) > 0: return clampi(int(it.stars), 1, 5)
	return int(RARITY_STARS.get(String(it.get("rarity", "common")).to_lower(), 1))
