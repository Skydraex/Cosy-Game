class_name ContentTonics
extends RefCounted
const _CD = preload("res://src/content/content_defs.gd")
## Tracking-tonic buffs of the LOCAL player (SPEC v19). Real-time (SPEC v17).
## While a family's buff is active, that family's rare nodes within the buff's range show on the compass.

## family -> {until: float (ContentTonics.now() seconds), range: float, item: String, total: float}
static var active: Dictionary = {}
## Tests advance time with this instead of waiting.
static var clock_offset := 0.0

static func now() -> float:
	return Time.get_ticks_msec() / 1000.0 + clock_offset

## Drink: refreshes the buff to the full duration (a greater tonic keeps the larger range while it lasts).
static func drink(item_id: String) -> bool:
	if not _CD.TONICS.has(item_id):
		return false
	var fam: String = _CD.TONICS[item_id].family
	var secs := _CD.tonic_seconds(item_id)
	var rng := _CD.tonic_range(item_id)
	var cur: Dictionary = active.get(fam, {})
	if not cur.is_empty() and float(cur.until) > now() and float(cur.range) > rng:
		rng = float(cur.range)
		item_id = String(cur.item)
	active[fam] = {"until": now() + secs, "range": rng, "item": item_id, "total": secs, "start": now(), "finds": 0, "last_find": 0.0}
	return true

## A rare of `family` was found: counts toward the tonic window (assist rule, SPEC v31).
static func note_find(family: String) -> void:
	if is_active(family):
		active[family]["finds"] = int(active[family].get("finds", 0)) + 1
		active[family]["last_find"] = now()

static func is_active(family: String) -> bool:
	return active.has(family) and float(active[family].until) > now()

static func range_of(family: String) -> float:
	return float(active[family].range) if is_active(family) else 0.0

static func seconds_left(family: String) -> float:
	return maxf(0.0, float(active[family].until) - now()) if active.has(family) else 0.0

## Drops expired buffs; returns the active families.
static func families() -> Array:
	var out: Array = []
	for f in active.keys():
		if is_active(f):
			out.append(f)
		else:
			active.erase(f)
	return out

static func clear() -> void:
	active.clear()
