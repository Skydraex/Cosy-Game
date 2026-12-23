class_name FishingJournal
extends RefCounted
## The local player's fishing record: species caught, counts, personal bests, equipped bait.
## Stored inside GameState.profile["fishing"], so it is saved with the character file
## (GameState.save_character writes the whole profile).
##   profile.fishing = {"bait": String, "fish": {id: {"count": int, "best": float, "first_at": unix time (SPEC v17; old saves may have "first_day")}}, "total": int}

static func _data() -> Dictionary:
	if not GameState.profile.has("fishing") or not (GameState.profile.fishing is Dictionary):
		GameState.profile["fishing"] = {"bait": "", "fish": {}, "total": 0}
	var d: Dictionary = GameState.profile.fishing
	if not d.has("fish") or not (d.fish is Dictionary): d["fish"] = {}
	if not d.has("bait"): d["bait"] = ""
	if not d.has("total"): d["total"] = 0
	return d

static func equipped_bait() -> String:
	return String(_data().bait)

static func set_bait(id: String) -> void:
	_data().bait = id

## Records a catch. Returns {"new_species": bool, "new_best": bool, "previous_best": float}.
static func record(id: String, size_cm: float) -> Dictionary:
	var d := _data()
	var fish: Dictionary = d.fish
	var e: Dictionary = fish.get(id, {})
	var new_species := e.is_empty()
	var prev := float(e.get("best", 0.0))
	e["count"] = int(e.get("count", 0)) + 1
	var new_best := size_cm > prev
	if new_best: e["best"] = size_cm
	if new_species: e["first_at"] = int(Time.get_unix_time_from_system())   # SPEC v17: real timestamp, no day number
	fish[id] = e
	d.total = int(d.total) + 1
	return {"new_species": new_species, "new_best": new_best and not new_species, "previous_best": prev}

static func count(id: String) -> int:
	return int(_data().fish.get(id, {}).get("count", 0))

static func best(id: String) -> float:
	return float(_data().fish.get(id, {}).get("best", 0.0))

static func species_caught() -> int:
	var n := 0
	for id in FishingSpecies.ids():
		if count(id) > 0: n += 1
	return n

static func species_total() -> int:
	return FishingSpecies.FISH.size()

static func total_caught() -> int:
	return int(_data().total)
