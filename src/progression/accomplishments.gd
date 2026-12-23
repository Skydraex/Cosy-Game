class_name Accomplishments
extends RefCounted
## SPEC v24 ACCOMPLISHMENTS: long-term, account-style progression for this character.
## Data: res://src/progression/data/accomplishments.json  {stats: {stat: {name, section}}, sections: [{id, name, skill}],
##   accomplishments: [{id, section, name, desc, stat, goal, rewards: [codex ids]}]}
## Firsts are goal 1; tiered ladders are several accomplishments on the same stat (100 / 1,000 / 5,000 / 10,000).
## Per character save (real timestamps, SPEC v17: no day numbers):
##   GameState.profile.progress = {counters: {stat: int}, done: {acc_id: unix_ts}, recent: [acc_id, ...], v: 1}
## Counting is O(remaining accomplishments on that stat) per report, so hooks can call it on every catch / swing.

const DATA_PATH := "res://src/progression/data/accomplishments.json"
const RECENT_MAX := 12

class Bus extends RefCounted:
	signal completed(id: String)
	signal progressed(stat: String, value: int)

static var _bus: Bus
static var _data: Dictionary = {}
static var _by_id: Dictionary = {}
static var _by_stat: Dictionary = {}     # stat -> [acc sorted by goal]

static func bus() -> Bus:
	if _bus == null: _bus = Bus.new()
	return _bus

static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f else null
		_data = d if d is Dictionary else {"stats": {}, "sections": [], "accomplishments": []}
		_by_id.clear()
		_by_stat.clear()
		for a in _data.accomplishments:
			a["goal"] = int(a.goal)
			_by_id[String(a.id)] = a
			if not _by_stat.has(a.stat): _by_stat[a.stat] = []
			(_by_stat[a.stat] as Array).append(a)
		for s in _by_stat:
			(_by_stat[s] as Array).sort_custom(func(x, y): return int(x.goal) < int(y.goal))
	return _data

static func all() -> Array:
	return data().accomplishments

static func sections() -> Array:
	return data().sections

static func get_acc(id: String) -> Dictionary:
	data()
	return _by_id.get(id, {})

static func in_section(section: String) -> Array:
	return all().filter(func(a): return String(a.section) == section)

static func stat_name(stat: String) -> String:
	return String(data().stats.get(stat, {}).get("name", stat.capitalize()))

static func ladder(stat: String) -> Array:
	data()
	return _by_stat.get(stat, [])

# ------------------------------------------------------------------ state
static func state() -> Dictionary:
	var p: Dictionary = GameState.profile
	var s = p.get("progress")
	if not (s is Dictionary):
		s = {"counters": {}, "done": {}, "recent": [], "v": 1}
		p["progress"] = s
	if not ((s as Dictionary).get("counters") is Dictionary): s["counters"] = {}
	if not ((s as Dictionary).get("done") is Dictionary): s["done"] = {}
	if not ((s as Dictionary).get("recent") is Array): s["recent"] = []
	return s

static func value(stat: String) -> int:
	return int((state().counters as Dictionary).get(stat, 0))

static func is_done(id: String) -> bool:
	return (state().done as Dictionary).has(id)

static func done_at(id: String) -> int:
	return int((state().done as Dictionary).get(id, 0))

static func recent() -> Array:
	return state().recent

## Progress of one accomplishment as 0..1.
static func progress(id: String) -> float:
	var a := get_acc(id)
	if a.is_empty(): return 0.0
	if is_done(id): return 1.0
	return clampf(float(value(String(a.stat))) / float(maxi(1, int(a.goal))), 0.0, 1.0)

## {done, total}
static func totals(section := "") -> Vector2i:
	var t := 0
	var d := 0
	for a in all():
		if section != "" and String(a.section) != section: continue
		t += 1
		if is_done(String(a.id)): d += 1
	return Vector2i(d, t)

## The next unfinished tier on a stat ({} when the ladder is complete).
static func next_tier(stat: String) -> Dictionary:
	for a in ladder(stat):
		if not is_done(String(a.id)): return a
	return {}

# ------------------------------------------------------------------ counting
## Adds qty to a stat and completes every accomplishment whose goal it reaches. Returns the newly completed ids.
static func report(stat: String, qty := 1) -> Array:
	if qty <= 0 or stat == "": return []
	data()
	var c: Dictionary = state().counters
	var v := int(c.get(stat, 0)) + qty
	c[stat] = v
	var out: Array = []
	for a in _by_stat.get(stat, []):
		if int(a.goal) > v: break
		if not is_done(String(a.id)):
			_complete(a)
			out.append(String(a.id))
	bus().progressed.emit(stat, v)
	return out

## Re-checks every ladder against the counters (after a data change adds new tiers to an old save).
static func reconcile() -> Array:
	var out: Array = []
	for a in all():
		if not is_done(String(a.id)) and value(String(a.stat)) >= int(a.goal):
			_complete(a)
			out.append(String(a.id))
	return out

static func _complete(a: Dictionary) -> void:
	var id := String(a.id)
	state().done[id] = int(Time.get_unix_time_from_system())
	var r: Array = state().recent
	r.push_front(id)
	while r.size() > RECENT_MAX: r.pop_back()
	for reward in a.get("rewards", []):
		Codex.unlock(String(reward), "accomplishment")
	bus().completed.emit(id)

## Plain-language reward list, e.g. "Title: Timberheart, Flair: Bark Ring".
static func reward_text(id: String) -> String:
	var parts: PackedStringArray = []
	for r in get_acc(id).get("rewards", []):
		var e := Codex.get_entry(String(r))
		if e.is_empty(): continue
		var cat := String(e.category)
		var label: String = {"title": "Title", "flair": "Flair", "wallpaper": "Wallpaper", "floor": "Floor", "decoration": "Decor"}.get(cat, cat.capitalize())
		var nm := String(e.name)
		if cat == "title": nm = "\u201c%s\u201d" % nm
		parts.append("%s %s" % [label, nm])
	return ", ".join(parts)
