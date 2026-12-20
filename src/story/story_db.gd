class_name StoryDB
extends RefCounted
## Adapter that serves Narrative data in the exact shape the NPC runtime (src/npc/npc_data.gd) reads.
## Source of truth is Story (src/story/story.gd) + src/story/data/*.json.
##
##   StoryDB.villagers() -> Array      NPC format + extras (see README)
##   StoryDB.schedule_for(id, day, weather) -> Array   picks workday/restday/rain/storm
##   StoryDB.conversations() -> Array  {id, with, place, hours, weather(String), lines} + extras days/event/min_chapter/once/weight
##   StoryDB.dialogues() -> Dictionary node-graph dialogues (meet_<id>)
##   StoryDB.smalltalk() -> Array      generic a/b chats
##   StoryDB.greeting(id, hour, weather, level) / gift_reaction(id, item) / event_line(id, event)

const _S := preload("res://src/story/story.gd")

const PORTRAIT_COLORS := {
	"maple": "#e07a8a", "brann": "#c4622d", "posy": "#a48ad6", "fennick": "#2e8b8b", "barnaby": "#2f4170",
	"juniper": "#4f9a48", "rowan": "#d9a42b", "orrin": "#6fa8dc", "pip": "#f08cb4", "marigold": "#e8c473", "tansy": "#7fb3ad",
}
const CHARART_DIR := "res://assets/custom/characters/"

static func villagers() -> Array:
	var out: Array = []
	for v in _S.villagers():
		if v is Dictionary:
			out.append(_villager(v))
	return out

static func _villager(v: Dictionary) -> Dictionary:
	var id: String = v.id
	var d := _S.dialogue(id)
	var variants := _S.schedule_variants(id)
	var gifts: Dictionary = v.get("gifts", {})
	var greet: Dictionary = d.get("greetings", {})
	var barks: Array = []
	for band in ["morning", "afternoon", "evening", "night"]:
		barks.append_array(greet.get(band, []))
	barks.append_array(d.get("idle", []))
	var talk: Array = []
	var f: Dictionary = d.get("friendship", {})
	for l in range(1, 6):
		talk.append(f.get(str(l), []))
	var gift_lines := {}
	var g: Dictionary = d.get("gift", {})
	for tier in ["love", "like", "neutral", "dislike"]:
		var lines: Array = g.get(tier, [])
		gift_lines[tier] = String(lines[0]) if not lines.is_empty() else ""
	var look := ""
	for ext in [".tscn", ".glb", ".scn"]:
		if ResourceLoader.exists(CHARART_DIR + id + ext):
			look = CHARART_DIR + id + ext
			break
	var look_info: Dictionary = v.get("look", {})
	var out := {
		"id": id,
		"name": v.get("name", id.capitalize()),
		"title": v.get("title", ""),
		"bio": v.get("bio", ""),
		"portrait_color": PORTRAIT_COLORS.get(id, "#9a6a43"),
		"appearance": look_info.get("appearance", {}),
		"look": look,
		"home": v.get("home", "home_" + id),
		"workplace": v.get("workplace", ""),
		"rest_day": int(v.get("rest_day", -1)),
		"age_group": v.get("age_group", "adult"),
		"schedule": variants.get("workday", []),
		"restday_schedule": variants.get("restday", []),
		"rain_schedule": variants.get("rain", []),
		"storm_schedule": variants.get("storm", []),
		"likes": gifts.get("likes", []),
		"loves": gifts.get("loves", []),
		"dislikes": gifts.get("dislikes", []),
		"barks": barks,
		"talk": talk,
		"gift_lines": gift_lines,
		"gift_lines_all": g,
		"greetings": greet,
		"weather_lines": d.get("weather", {}),
		"event_lines": d.get("events", {}),
		"forecast_lines": d.get("forecast", []),
		"farewell": d.get("farewell", []),
		"friendship_levels": v.get("friendship", {}).get("levels", []),
		"weather_behaviour": v.get("weather_behaviour", {}),
		"personality": v.get("personality", ""),
		"voice_pitch": float(v.get("voice_pitch", 1.0)),
		"walk_speed": 0.85 if v.get("age_group", "") == "elder" else (1.15 if id in ["pip", "rowan"] else 1.0),
	}
	if v.has("pet"):
		out["pet"] = v.pet
	return out

static func schedule_for(id: String, day: int, weather: String = "clear") -> Array:
	return _S.schedule(id, day, weather)

## Conversations with weather lists expanded to one entry per weather id (incl. Weather team's
## partly_cloudy/overcast for "cloudy"), so `weather` is always a single String.
static func conversations() -> Array:
	var out: Array = []
	for c in _S.conversations():
		if not (c is Dictionary):
			continue
		var weathers: Array = []
		var w = c.get("weather", "")
		if w is Array:
			weathers = w
		elif String(w) != "":
			weathers = [w]
		var expanded: Array = []
		for x in weathers:
			if x == "cloudy":
				expanded.append_array(["partly_cloudy", "overcast"])
			else:
				expanded.append(x)
		if expanded.is_empty():
			expanded = [""]
		for i in expanded.size():
			var e: Dictionary = c.duplicate(true)
			e["weather"] = String(expanded[i])
			if expanded.size() > 1:
				e["id"] = "%s__%s" % [c.id, expanded[i]]
				e["group"] = c.id
			out.append(e)
	return out

static func dialogues() -> Dictionary:
	return _S.dialogues()

static func smalltalk() -> Array:
	return _S.smalltalk()

static func greeting(id: String, hour: float, weather: String = "clear", level: int = 1) -> String:
	return _S.greeting(id, hour, weather, level)

static func gift_reaction(id: String, item_id: String) -> Dictionary:
	return _S.gift_reaction(id, item_id)

static func event_line(id: String, event_id: String) -> String:
	return _S.event_line(id, event_id)

static func friendship_rules() -> Dictionary:
	return _S.friendship_rules()
