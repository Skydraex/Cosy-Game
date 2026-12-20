class_name NpcData
extends RefCounted
## Loads villager data. Source order:
##   1. Narrative's StoryDB script  res://src/story/story_db.gd  (static villagers()/conversations()/dialogues()/smalltalk())
##   2. Narrative JSON files        res://src/story/villagers.json, conversations.json, dialogues.json, smalltalk.json
##   3. NpcSampleData (3 sample villagers) — only until Narrative's data exists.
## Everything is normalised into the schema documented in src/npc/README.md, so the runtime never has
## to care where the data came from.

const STORY_DB := "res://src/story/story_db.gd"
const STORY_DIR := "res://src/story/"

var villagers: Array = []          # normalised villager dicts, stable order
var by_id: Dictionary = {}
var conversations: Array = []
var smalltalk: Array = []
var dialogues: Dictionary = {}
var source := "sample"
var story_db = null                # Narrative's StoryDB script (static helpers), when present

func load_all() -> void:
	var raw_v: Array = []
	var raw_c: Array = []
	var raw_s: Array = []
	var raw_d: Dictionary = {}
	var db = null
	if ResourceLoader.exists(STORY_DB):
		db = load(STORY_DB)
	if db != null and _can(db, "villagers"):
		source = "story_db"
		story_db = db
		raw_v = _arr(db.villagers())
		if _can(db, "conversations"): raw_c = _arr(db.conversations())
		if _can(db, "smalltalk"): raw_s = _arr(db.smalltalk())
		if _can(db, "dialogues"): raw_d = _dict(db.dialogues())
	elif FileAccess.file_exists(STORY_DIR + "villagers.json"):
		source = "json"
		raw_v = _arr(_json(STORY_DIR + "villagers.json"))
		raw_c = _arr(_json(STORY_DIR + "conversations.json"))
		raw_s = _arr(_json(STORY_DIR + "smalltalk.json"))
		raw_d = _dict(_json(STORY_DIR + "dialogues.json"))
	if raw_v.is_empty():
		source = "sample"
		raw_v = NpcSampleData.villagers()
		raw_c = NpcSampleData.conversations()
		raw_d = NpcSampleData.dialogues()
	if raw_s.is_empty():
		raw_s = NpcSampleData.smalltalk()
	for v in raw_v:
		if v is Dictionary:
			var n := _norm_villager(v)
			if n.id != "" and not by_id.has(n.id):
				villagers.append(n)
				by_id[n.id] = n
	for c in raw_c:
		if c is Dictionary:
			var n := _norm_convo(c)
			if not n.lines.is_empty(): conversations.append(n)
	for s in raw_s:
		var lines: Array = s.get("lines", []) if s is Dictionary else _arr(s)
		if not lines.is_empty(): smalltalk.append(lines)
	dialogues = raw_d

static func _can(script, method: String) -> bool:
	if script is Script:
		for m in (script as Script).get_script_method_list():
			if m.name == method: return true
	return false

static func _arr(v) -> Array:
	return v if v is Array else []

static func _dict(v) -> Dictionary:
	return v if v is Dictionary else {}

static func _json(path: String):
	if not FileAccess.file_exists(path): return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _norm_villager(v: Dictionary) -> Dictionary:
	var id := String(v.get("id", "")).strip_edges().to_lower()
	var n: Dictionary = v.duplicate(true)      # keep Narrative's extra fields (greetings, pet, age_group...)
	n.merge({
		"id": id,
		"name": String(v.get("name", id.capitalize())),
		"title": String(v.get("title", v.get("job", v.get("role", "")))),
		"bio": String(v.get("bio", v.get("story", ""))),
		"portrait_color": String(v.get("portrait_color", v.get("color", "#9a6a43"))),
		"appearance": _dict(v.get("appearance", {})),
		"look": String(v.get("look", v.get("model", ""))),
		"home": String(v.get("home", "home_" + id)),
		"umbrella": String(v.get("umbrella", "")),
		"schedule": _norm_schedule(_arr(v.get("schedule", []))),
		"rain_schedule": _norm_schedule(_arr(v.get("rain_schedule", []))),
		"likes": _arr(v.get("likes", [])),
		"loves": _arr(v.get("loves", [])),
		"dislikes": _arr(v.get("dislikes", [])),
		"barks": _arr(v.get("barks", [])),
		"talk": _norm_talk(v.get("talk", v.get("lines", []))),
		"gift_lines": _dict(v.get("gift_lines", {})),
		"walk_speed": float(v.get("walk_speed", 1.0)),
		"restday_schedule": _norm_schedule(_arr(v.get("restday_schedule", []))),
		"storm_schedule": _norm_schedule(_arr(v.get("storm_schedule", []))),
		"rest_day": int(v.get("rest_day", -1)),
		"age_group": String(v.get("age_group", "adult")),
		"voice_pitch": float(v.get("voice_pitch", 0.0)),
	}, true)
	if n.voice_pitch <= 0.0:
		n.voice_pitch = 1.3 if n.age_group == "child" else (0.85 if n.age_group == "elder" else 0.9 + float(hash(id) % 30) / 100.0)
	if n.schedule.is_empty():
		n.schedule = [{"at": 0.0, "place": "plaza_centre", "do": "idle", "anim": "", "held": ""}]
	return n

static func _norm_schedule(s: Array) -> Array:
	var out: Array = []
	for e in s:
		if not (e is Dictionary): continue
		var at = e.get("at", e.get("from", e.get("hour", e.get("time", 0.0))))
		var h := 0.0
		if at is String and ":" in at:
			var parts: PackedStringArray = at.split(":")
			h = float(parts[0]) + float(parts[1]) / 60.0
		else:
			h = float(at)
		out.append({
			"at": fposmod(h, 24.0),
			"place": e.get("place", e.get("marker", e.get("where", "plaza_centre"))),
			"do": String(e.get("do", e.get("activity", "idle"))),
			"activity": String(e.get("activity", e.get("do", ""))),
			"anim": String(e.get("anim", "")),
			"held": String(e.get("held", "")),
			"bubble": String(e.get("bubble", "")),
			"with": _arr(e.get("with", [])),
		})
	out.sort_custom(func(a, b): return a.at < b.at)
	return out

static func _norm_talk(t) -> Array:
	# Accept [[lvl0 lines], [lvl1 lines]...], {"0": [...], ...} or a flat list of lines.
	var out: Array = []
	if t is Dictionary:
		for i in 5:
			out.append(_arr(t.get(str(i), t.get(i, []))))
	elif t is Array and not t.is_empty() and t[0] is Array:
		out = t.duplicate()
	elif t is Array:
		out = [t]
	return out

static func _norm_convo(c: Dictionary) -> Dictionary:
	var lines: Array = []
	for l in _arr(c.get("lines", [])):
		if l is Dictionary:
			lines.append({"who": String(l.get("who", l.get("speaker", ""))).to_lower(), "text": String(l.get("text", ""))})
		elif l is Array and l.size() >= 2:
			lines.append({"who": String(l[0]).to_lower(), "text": String(l[1])})
	var who: Array = []
	for w in _arr(c.get("with", c.get("participants", []))):
		who.append(String(w).to_lower())
	if who.is_empty():
		for l in lines:
			if not who.has(l.who): who.append(l.who)
	var hours: Array = _arr(c.get("hours", []))
	var when = c.get("when", {})
	if hours.is_empty() and when is Dictionary: hours = _arr(when.get("hours", []))
	var place = c.get("place", "")
	var places: Array = []
	if place is Array: places = place
	elif String(place) != "": places = [String(place)]
	for w in _arr(c.get("where", [])): places.append(String(w))
	var weather = c.get("weather", "")
	return {"id": String(c.get("id", "")), "with": who, "places": places,
		"hours": hours, "weather": String(weather) if not (weather is Array) else ",".join(weather), "lines": lines,
		"days": _arr(c.get("days", [])), "event": String(c.get("event", "")), "min_chapter": int(c.get("min_chapter", 0)),
		"once": bool(c.get("once", false)), "weight": float(c.get("weight", 1.0)), "group": String(c.get("group", c.get("id", "")))}

## StoryDB helper call if available, else `fallback`.
func story(method: String, args: Array, fallback = null):
	if story_db != null and _can(story_db, method):
		return story_db.callv(method, args)
	return fallback

# ------------------------------------------------------------------ queries
## The schedule entry active at hour h (entries run from `at` until the next one, wrapping at 24).
static func entry_at(schedule: Array, h: float) -> Dictionary:
	if schedule.is_empty(): return {}
	var cur: Dictionary = schedule[schedule.size() - 1]
	for e in schedule:
		if e.at <= h: cur = e
		else: break
	return cur

## Lines for a level, falling back to lower levels.
static func talk_lines(v: Dictionary, level: int) -> Array:
	var t: Array = v.get("talk", [])
	for l in range(mini(level, t.size() - 1), -1, -1):
		if t[l] is Array and not t[l].is_empty(): return t[l]
	return ["Hello there!"]

static func gift_reaction(v: Dictionary, item_id: String) -> String:
	if v.loves.has(item_id): return "love"
	if v.likes.has(item_id): return "like"
	if v.dislikes.has(item_id): return "dislike"
	return "neutral"
