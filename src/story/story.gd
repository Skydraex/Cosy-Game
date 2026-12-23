class_name Story
extends RefCounted
## Narrative data access (Narrative team). Pure data: everything lives in res://src/story/data/*.json.
## All functions are static and cache their JSON on first use. See src/story/README.md for the schemas.
##
## Quick reference
##   Story.lore() -> Dictionary
##   Story.villagers() -> Array          Story.villager(id) -> Dictionary
##   Story.villager_ids() -> Array       Story.friendship_rules() -> Dictionary
##   Story.friendship_level(points) -> int (1..5)
##   Story.schedule(id, day, weather) -> Array of {at, place, do, activity, bubble?}
##   Story.dialogue(id) -> Dictionary    Story.greeting(id, hour, weather, level) -> String
##   Story.talk_line(id, level) -> String     Story.idle_line(id) -> String
##   Story.weather_line(id, weather) -> String   Story.event_line(id, event_id) -> String
##   Story.gift_tier(id, item) -> String  Story.gift_reaction(id, item) -> {tier, line, points}
##   Story.conversations() -> Array      Story.smalltalk() -> Array    Story.dialogues() -> Dictionary
##   Story.quest_data() -> Dictionary {chapters, quests, npc_names}
##   Story.event_flavour(event_id) -> Dictionary    Story.notices(chapter, weather) -> Array
##   Story.letters() -> Array            Story.story_items() -> Array    Story.ensure_items_registered()
##   Story.bundle_groups() / bundle(id) / bundle_wanted_items(unlocked, filled) / community_goals()
##   Story.normalize_weather(w) -> String  (partly_cloudy/overcast -> cloudy)
##   Story.weekday(day) -> int           Story.weekday_name(day) -> String

const DATA_DIR := "res://src/story/data/"
const VILLAGER_IDS := ["maple", "brann", "posy", "fennick", "barnaby", "juniper", "rowan", "orrin", "pip", "marigold", "tansy"]
const EVENT_ALIASES := {"lost_kitten": "lost_pet", "shooting_stars": "starfall", "wandering_merchant": "merchant",
	"fairy_ring": "mushroom_ring", "wishing_lanterns": "lantern_night"}

static var _cache: Dictionary = {}

# ------------------------------------------------------------------ raw loading
static func _load(rel: String):
	if _cache.has(rel):
		return _cache[rel]
	var path := DATA_DIR + rel
	var data = null
	if FileAccess.file_exists(path):
		var txt := FileAccess.get_file_as_string(path)
		var j := JSON.new()
		if j.parse(txt) == OK:
			data = j.data
		else:
			push_error("Story: JSON error in %s line %d: %s" % [path, j.get_error_line(), j.get_error_message()])
	else:
		push_error("Story: missing data file %s" % path)
	_cache[rel] = data
	return data

static func _dict(v) -> Dictionary:
	return v if v is Dictionary else {}

static func _arr(v) -> Array:
	return v if v is Array else []

static func reload() -> void:
	_cache.clear()

static func _pick(lines: Array) -> String:
	if lines.is_empty():
		return ""
	return String(lines[randi() % lines.size()])

# ------------------------------------------------------------------ helpers
static func normalize_weather(w: String) -> String:
	match w:
		"partly_cloudy", "overcast", "cloudy": return "cloudy"
		"", "sunny": return "clear"
	return w

static func weekday(day: int) -> int:
	return posmod(day - 1, 7)

static func weekday_name(day: int) -> String:
	var names: Array = _arr(_dict(_dict(lore()).get("calendar", {})).get("weekday_names", []))
	if names.size() == 7:
		return String(names[weekday(day)])
	return ""      # SPEC v17: never show a day number

static func time_band(hour: float) -> String:
	if hour >= 5.0 and hour < 11.0: return "morning"
	if hour >= 11.0 and hour < 17.0: return "afternoon"
	if hour >= 17.0 and hour < 21.0: return "evening"
	return "night"

# ------------------------------------------------------------------ lore
static func lore() -> Dictionary:
	return _dict(_load("lore.json"))

static func secret_info(secret_id: String) -> Dictionary:
	for s in _arr(lore().get("secrets", [])):
		if s is Dictionary and s.get("id", "") == secret_id:
			return s
	return {}

# ------------------------------------------------------------------ villagers
static func _villager_file() -> Dictionary:
	return _dict(_load("villagers.json"))

static func villagers() -> Array:
	return _arr(_villager_file().get("villagers", []))

static func villager_ids() -> Array:
	return VILLAGER_IDS.duplicate()

static func villager(id: String) -> Dictionary:
	for v in villagers():
		if v is Dictionary and v.get("id", "") == id:
			return v
	return {}

static func friendship_rules() -> Dictionary:
	return _dict(_villager_file().get("friendship_rules", {}))

## Points -> level 1..5.
static func friendship_level(points: int) -> int:
	var th: Array = _arr(friendship_rules().get("level_points", [0, 100, 250, 450, 700]))
	var lvl := 1
	for i in th.size():
		if points >= int(th[i]):
			lvl = i + 1
	return lvl

# ------------------------------------------------------------------ schedules
static func _schedules() -> Dictionary:
	return _dict(_dict(_load("schedules.json")).get("villagers", {}))

## Day plan for a villager: storm list (if weather == storm and present) > rain (rain/storm) > restday > workday.
static func schedule(id: String, day: int, weather: String = "clear") -> Array:
	var s: Dictionary = _dict(_schedules().get(id, {}))
	if s.is_empty():
		return []
	var w := normalize_weather(weather)
	if w == "storm" and s.has("storm"):
		return _arr(s.storm)
	if (w == "rain" or w == "storm") and s.has("rain"):
		return _arr(s.rain)
	if weekday(day) == int(villager(id).get("rest_day", -1)) and s.has("restday"):
		return _arr(s.restday)
	return _arr(s.get("workday", []))

static func schedule_variants(id: String) -> Dictionary:
	return _dict(_schedules().get(id, {}))

## The entry active at hour h in a schedule list.
static func entry_at(sched: Array, h: float) -> Dictionary:
	if sched.is_empty():
		return {}
	var cur: Dictionary = sched[sched.size() - 1]
	for e in sched:
		if float(e.get("at", 0.0)) <= h:
			cur = e
		else:
			break
	return cur

# ------------------------------------------------------------------ dialogue
static func dialogue(id: String) -> Dictionary:
	return _dict(_load("dialogue/%s.json" % id))

static func greeting(id: String, hour: float, weather: String = "clear", level: int = 1) -> String:
	var d := dialogue(id)
	var w := normalize_weather(weather)
	# Unusual weather gets a weather line about a third of the time.
	if w in ["rain", "storm", "fog", "windy", "rainbow"] and randf() < 0.4:
		var wl := _pick(_arr(_dict(d.get("weather", {})).get(w, [])))
		if wl != "":
			return wl
	if level >= 3 and randf() < 0.3:
		var fl := talk_line(id, level)
		if fl != "":
			return fl
	return _pick(_arr(_dict(d.get("greetings", {})).get(time_band(hour), [])))

static func talk_line(id: String, level: int) -> String:
	var f: Dictionary = _dict(dialogue(id).get("friendship", {}))
	for l in range(clampi(level, 1, 5), 0, -1):
		var lines := _arr(f.get(str(l), []))
		if not lines.is_empty():
			return _pick(lines)
	return ""

static func idle_line(id: String) -> String:
	return _pick(_arr(dialogue(id).get("idle", [])))

static func weather_line(id: String, weather: String) -> String:
	return _pick(_arr(_dict(dialogue(id).get("weather", {})).get(normalize_weather(weather), [])))

static func event_line(id: String, event_id: String) -> String:
	var ev: Dictionary = _dict(dialogue(id).get("events", {}))
	var key: String = EVENT_ALIASES.get(event_id, event_id)
	return _pick(_arr(ev.get(key, ev.get(event_id, []))))

static func forecast_line(id: String, forecast: String) -> String:
	return _pick(_arr(dialogue(id).get("forecast", []))).replace("{forecast}", forecast)

static func farewell(id: String) -> String:
	return _pick(_arr(dialogue(id).get("farewell", [])))

# ------------------------------------------------------------------ gifts
static func gift_tier(id: String, item_id: String) -> String:
	var g: Dictionary = _dict(villager(id).get("gifts", {}))
	if _arr(g.get("loves", [])).has(item_id): return "love"
	if _arr(g.get("likes", [])).has(item_id): return "like"
	if _arr(g.get("dislikes", [])).has(item_id): return "dislike"
	return "neutral"

static func gift_reaction(id: String, item_id: String) -> Dictionary:
	var tier := gift_tier(id, item_id)
	var pts: Dictionary = _dict(friendship_rules().get("points", {}))
	return {"tier": tier, "line": _pick(_arr(_dict(dialogue(id).get("gift", {})).get(tier, []))),
		"points": int(pts.get("gift_" + tier, 15))}

# ------------------------------------------------------------------ conversations & dialogues
static func conversations() -> Array:
	return _arr(_dict(_load("conversations.json")).get("conversations", []))

static func smalltalk() -> Array:
	return _arr(_dict(_load("smalltalk.json")).get("smalltalk", []))

static func dialogues() -> Dictionary:
	return _dict(_dict(_load("dialogues.json")).get("dialogues", {}))

# ------------------------------------------------------------------ quests
static func quest_data() -> Dictionary:
	return _dict(_load("quests.json"))

static func quests() -> Array:
	return _arr(quest_data().get("quests", []))

static func quest(id: String) -> Dictionary:
	for q in quests():
		if q is Dictionary and q.get("id", "") == id:
			return q
	return {}

static func main_chapters() -> Array:
	return _arr(quest_data().get("chapters", []))

static func side_quests_for(villager_id: String) -> Array:
	var out: Array = []
	for q in quests():
		if q is Dictionary and q.get("kind", "") == "side" and q.get("giver", "") == villager_id:
			out.append(q)
	return out

# ------------------------------------------------------------------ bundles (per character, SPEC v9/v9.1)
static func bundle_data() -> Dictionary:
	return _dict(_load("bundles.json"))

static func bundle_groups() -> Array:
	return _arr(bundle_data().get("groups", []))

static func bundle_group(group_id: String) -> Dictionary:
	for g in bundle_groups():
		if g is Dictionary and g.get("id", "") == group_id:
			return g
	return {}

static func bundle(bundle_id: String) -> Dictionary:
	for g in bundle_groups():
		for b in _arr(g.get("bundles", [])):
			if b is Dictionary and b.get("id", "") == bundle_id:
				return b
	return {}

static func bundle_group_of(bundle_id: String) -> String:
	for g in bundle_groups():
		for b in _arr(g.get("bundles", [])):
			if b is Dictionary and b.get("id", "") == bundle_id:
				return String(g.id)
	return ""

## How many slots a bundle needs (its `required`, default all slots).
static func bundle_required(b: Dictionary) -> int:
	return int(b.get("required", _arr(b.get("slots", [])).size()))

## Item ids still wanted by the character's unlocked, incomplete bundles -> drives the bundle badge.
## unlocked_groups: Array of group ids; filled: {bundle_id: [slot indices filled]}.
static func bundle_wanted_items(unlocked_groups: Array, filled: Dictionary) -> Dictionary:
	var out := {}
	for g in bundle_groups():
		if not unlocked_groups.has(g.get("id", "")):
			continue
		for b in _arr(g.get("bundles", [])):
			var done: Array = _arr(filled.get(b.id, []))
			if done.size() >= bundle_required(b):
				continue
			var slots: Array = _arr(b.get("slots", []))
			for i in slots.size():
				if done.has(i):
					continue
				for id in _arr(slots[i].get("accept", [])):
					out[id] = true
	return out

# ------------------------------------------------------------------ community goals (SPEC v10, Social team runs them)
static func community_goals() -> Array:
	return _arr(_dict(_load("community_goals.json")).get("goals", []))

static func community_goal(goal_id: String) -> Dictionary:
	for g in community_goals():
		if g is Dictionary and g.get("id", "") == goal_id:
			return g
	return {}

# ------------------------------------------------------------------ events, notices, letters
static func event_flavour(event_id: String) -> Dictionary:
	var f: Dictionary = _dict(_load("events_flavour.json"))
	var key: String = EVENT_ALIASES.get(event_id, event_id)
	var d: Dictionary = _dict(_dict(f.get("events", {})).get(key, {}))
	if d.is_empty():
		d = _dict(_dict(f.get("proposed", {})).get(event_id, {}))
	if d.is_empty():
		return {}
	d = d.duplicate()
	var lines := {}
	for vid in VILLAGER_IDS:
		var l := event_line(vid, event_id)
		if l != "":
			lines[vid] = l
	d["npc_lines"] = lines
	return d

## Notices that fit the current chapter/weather/day (pinned ones first).
static func notices(chapter: int = 1, weather: String = "clear", day: int = 1) -> Array:
	var out_pinned: Array = []
	var out: Array = []
	var w := normalize_weather(weather)
	for n in _arr(_dict(_load("notices.json")).get("notices", [])):
		if not (n is Dictionary):
			continue
		var c: Dictionary = _dict(n.get("when", {}))
		if c.has("min_chapter") and chapter < int(c.min_chapter): continue
		if c.has("max_chapter") and chapter > int(c.max_chapter): continue
		if c.has("weather") and not _arr(c.weather).has(w): continue
		if c.has("days") and not _arr(c.days).has(weekday(day)): continue
		if n.get("pinned", false):
			out_pinned.append(n)
		else:
			out.append(n)
	return out_pinned + out

static func letters() -> Array:
	return _arr(_dict(_load("letters.json")).get("letters", []))

static func letters_for(trigger_type: String, key: String = "", value = null) -> Array:
	var out: Array = []
	for l in letters():
		if not (l is Dictionary): continue
		var t: Dictionary = _dict(l.get("trigger", {}))
		if t.get("type", "") != trigger_type: continue
		if key != "" and t.get(key) != value: continue
		out.append(l)
	return out

# ------------------------------------------------------------------ story items
static func story_items() -> Array:
	return _arr(_dict(_load("story_items.json")).get("items", []))

## Registers quest-only story items ItemDB doesn't know yet (fallback until Gameplay adds them).
## Only items owned by narrative are registered here; recipes/buildables belong to their teams.
static func ensure_items_registered() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var item_db = tree.root.get_node_or_null("/root/ItemDB") if tree else null
	if item_db == null:
		return 0
	var n := 0
	for it in story_items():
		if not (it is Dictionary) or String(it.get("owner", "")) != "narrative":
			continue
		if item_db.has(it.id):
			continue
		var d: Dictionary = {}
		for k in ["id", "name", "category", "sell", "stack", "rarity", "desc"]:
			if it.has(k):
				d[k] = it[k]
		d["icon"] = "res://assets/icons/%s.png" % it.id
		d["model"] = ""
		item_db.register(d)
		n += 1
	return n
