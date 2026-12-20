class_name QuestDB
extends RefCounted
## Loads quest + chapter data. Preferred source: Narrative's res://src/story/quest_data.gd
## (static quests()/chapters()), then res://src/story/quests.json, then our sample data.
## Every quest is normalised so the engine can rely on all keys being present.

const STORY_SCRIPT := "res://src/story/quest_data.gd"
const STORY_JSON := "res://src/story/quests.json"
const SAMPLE := "res://src/quests/sample_quests.gd"

const OBJECTIVE_TYPES := ["talk_to", "gather", "deliver", "visit", "catch_fish", "catch_bug", "craft", "build",
	"plant", "harvest", "reach_skill_level", "attend_event", "find_secret", "complete_bundle", "go_home"]

var quests: Dictionary = {}     # id -> quest dict (normalised)
var order: Array = []           # ids in data order
var chapters: Dictionary = {}   # chapter int -> {chapter, title, blurb, art}
var npc_names: Dictionary = {}
var source := ""

## force: a script path with static quests()/chapters() to load instead (tests use SAMPLE).
func load_all(force := "") -> void:
	quests.clear(); order.clear(); chapters.clear(); npc_names.clear()
	var raw_q: Array = []
	var raw_c: Array = []
	if force != "":
		var fs = load(force)
		raw_q = fs.quests()
		raw_c = fs.chapters()
		if _has_static(fs, "npc_names"): npc_names = fs.npc_names()
		source = force
	elif ResourceLoader.exists(STORY_SCRIPT):
		var s = load(STORY_SCRIPT)
		if s and _has_static(s, "quests"):
			raw_q = s.call("quests")
			if _has_static(s, "chapters"): raw_c = s.call("chapters")
			if _has_static(s, "npc_names"): npc_names = s.call("npc_names")
			source = STORY_SCRIPT
	if raw_q.is_empty() and FileAccess.file_exists(STORY_JSON):
		var d = JSON.parse_string(FileAccess.get_file_as_string(STORY_JSON))
		if d is Dictionary:
			raw_q = d.get("quests", [])
			raw_c = d.get("chapters", [])
			npc_names = d.get("npc_names", {})
			source = STORY_JSON
	if raw_q.is_empty():
		var s = load(SAMPLE)
		raw_q = s.quests()
		raw_c = s.chapters()
		npc_names = s.npc_names()
		source = SAMPLE
	for c in raw_c:
		if c is Dictionary:
			var n := int(c.get("chapter", 0))
			chapters[n] = {"chapter": n, "title": String(c.get("title", "Chapter %d" % n)),
				"blurb": String(c.get("blurb", "")), "art": String(c.get("art", ""))}
	for q in raw_q:
		if not (q is Dictionary) or String(q.get("id", "")) == "": continue
		var nq := normalise(q)
		quests[nq.id] = nq
		order.append(nq.id)
		if nq.kind == "main" and not chapters.has(nq.chapter):
			chapters[nq.chapter] = {"chapter": nq.chapter, "title": "Chapter %d" % nq.chapter, "blurb": "", "art": ""}

static func _has_static(s: Script, m: String) -> bool:
	for meta in s.get_script_method_list():
		if meta.name == m: return true
	return false

static func normalise(q: Dictionary) -> Dictionary:
	var out := {
		"id": String(q.id),
		"kind": String(q.get("kind", "side")),
		"chapter": int(q.get("chapter", 0)),
		"title": String(q.get("title", String(q.id).capitalize())),
		"summary": String(q.get("summary", "")),
		"giver": String(q.get("giver", "")),
		"turn_in": String(q.get("turn_in", "")),
		"requires": [],
		"min_day": int(q.get("min_day", 0)),
		"min_friendship": q.get("min_friendship", {}) if q.get("min_friendship", {}) is Dictionary else {},
		"min_level": q.get("min_level", {}) if q.get("min_level", {}) is Dictionary else {},
		"objectives": [],
		"rewards": {},
		"dialogue": {},
	}
	for r in q.get("requires", []): out.requires.append(String(r))
	for o in q.get("objectives", []):
		if not (o is Dictionary): continue
		var t := String(o.get("type", ""))
		if not t in OBJECTIVE_TYPES:
			push_warning("Quests: unknown objective type '%s' in %s" % [t, out.id])
			continue
		var no := {"type": t, "target": String(o.get("target", "any")), "count": maxi(1, int(o.get("count", 1))),
			"text": String(o.get("text", "")), "marker": String(o.get("marker", "")),
			"npc": String(o.get("npc", "")), "radius": float(o.get("radius", 6.0))}
		if t == "deliver" and no.npc == "": no.npc = out.turn_in
		if no.text == "": no.text = default_text(no)
		out.objectives.append(no)
	var rw: Dictionary = q.get("rewards", {}) if q.get("rewards", {}) is Dictionary else {}
	out.rewards = {
		"coins": int(rw.get("coins", 0)),
		"items": rw.get("items", {}) if rw.get("items", {}) is Dictionary else {},
		"xp": rw.get("xp", {}) if rw.get("xp", {}) is Dictionary else {},
		"recipes": Array(rw.get("recipes", [])),
		"blueprints": Array(rw.get("blueprints", [])),
		"friendship": rw.get("friendship", {}) if rw.get("friendship", {}) is Dictionary else {},
	}
	var dl = q.get("dialogue", {})
	if dl is Dictionary:
		for k in ["offer", "progress", "complete"]:
			var lines = dl.get(k, [])
			if lines is String: lines = [lines]
			out.dialogue[k] = Array(lines)
	return out

static func default_text(o: Dictionary) -> String:
	var tgt := String(o.target)
	var nice := tgt.replace("_", " ").capitalize() if tgt != "any" else ""
	if ItemDB.has(tgt): nice = ItemDB.display_name(tgt)
	var n := int(o.count)
	match String(o.type):
		"talk_to": return "Talk to %s" % nice
		"gather": return "Gather %d %s" % [n, nice]
		"deliver": return "Deliver %d %s" % [n, nice]
		"visit": return "Visit %s" % nice
		"catch_fish": return "Catch %d %s" % [n, "fish" if tgt == "any" else ("fish from a bubbling pool" if tgt == "pool" else nice)]
		"catch_bug": return "Catch %d %s" % [n, "bugs" if tgt == "any" else nice]
		"craft": return "Craft %d %s" % [n, "items" if tgt == "any" else nice]
		"build": return "Build %s" % ("something on your plot" if tgt == "any" else ("a new room" if tgt == "room" else nice))
		"plant": return "Plant %d %s" % [n, "seeds" if tgt == "any" else nice]
		"harvest": return "Harvest %d %s" % [n, "crops" if tgt == "any" else nice]
		"reach_skill_level": return "Reach %s level %d" % [String(Skills.SKILLS.get(tgt, {}).get("name", nice)), n]
		"attend_event": return "Join %s" % ("a valley event" if tgt == "any" else nice)
		"find_secret": return "Discover a hidden place"
		"complete_bundle": return "Fill bundles in the Hearthlight Ledger"
	return nice

func get_quest(id: String) -> Dictionary:
	return quests.get(id, {})

func chapter_info(n: int) -> Dictionary:
	return chapters.get(n, {"chapter": n, "title": "Chapter %d" % n, "blurb": "", "art": ""})

func main_quests_in(chapter: int) -> Array:
	return order.filter(func(id): return quests[id].kind == "main" and quests[id].chapter == chapter)

func chapter_numbers() -> Array:
	var a := chapters.keys()
	a.sort()
	return a
