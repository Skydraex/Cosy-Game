extends RefCounted
## Titles and name flairs for profiles (SPEC v22) on top of the v24 Unlock Codex (src/progression/codex.gd).
## - The Codex is THE registry + per-character unlock/equip state when it exists. My collection / event / bundle
##   entries (data/profile_unlocks.json) are registered into it, and their rules are evaluated here (evaluate/met)
##   and unlocked with Codex.unlock(). Accomplishment titles/flairs belong to Progression.
## - Without the Codex (tests, older builds) the same json is used on its own and state lives in ProfileStore.
## Categories: "title" | "flair". Facts for rules (gathered by the Profiles node):
##   {skills: {skill: level}, total_level, collection: {category: percent, "": overall}, bundles: {id: true},
##    groups: {id: true}, events: {id: true}, grants: {id: true}}

const DATA := "res://src/social/profile/data/profile_unlocks.json"
const CODEX_PATH := "res://src/progression/codex.gd"
const PLAIN_TITLE := "title_newcomer"
const PLAIN_FLAIR := "flair_plain"
const SHAPES := ["leaf", "heart", "flame", "flower", "star", "lantern", "moon"]
const FRAME_SHAPES := {"leaf": "leaf", "heart": "heart", "ember": "flame", "star": "star", "flower": "flower",
	"lantern": "lantern", "moon": "moon", "firefly": "lantern"}

static var _data: Dictionary = {}
static var _codex = null
static var _codex_checked := false
static var _registered := false
static var use_codex := true                 # tests may switch the bridge off

static func data() -> Dictionary:
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
		_data = d if d is Dictionary else {"titles": [], "flairs": []}
	return _data

## Our own entries (with unlock rules). kind: "title" | "flair".
static func own_list(kind: String) -> Array:
	return data().get("titles" if kind == "title" else "flairs", [])

static func codex():
	if not use_codex: return null
	if not _codex_checked:
		_codex_checked = true
		if ResourceLoader.exists(CODEX_PATH):
			var s = load(CODEX_PATH)
			if s is GDScript and s.can_instantiate(): _codex = s
	if _codex and not _registered:
		_registered = true
		for kind in ["title", "flair"]:
			for e in own_list(kind):
				var c: Dictionary = (e as Dictionary).duplicate(true)
				c.erase("unlock")
				c["category"] = kind
				_codex.register(c)
	return _codex

## Everything selectable of a kind: [{id, name, text, desc, how, source, data}].
static func list(kind: String) -> Array:
	var cx = codex()
	var out := []
	if cx:
		for e in cx.entries(kind):
			if (e.get("data", {}) is Dictionary) and bool(e.data.get("coming_soon", false)): continue
			out.append(_norm(e))
		return out
	out.append(_norm(_synthetic_plain(kind)))
	for e in own_list(kind): out.append(_norm(e))
	return out

static func _synthetic_plain(kind: String) -> Dictionary:
	if kind == "title":
		return {"id": PLAIN_TITLE, "name": "Newcomer", "desc": "", "how": "Yours from the start.", "source": "default", "data": {"text": "Newcomer"}}
	return {"id": PLAIN_FLAIR, "name": "Plain", "desc": "Just your name.", "how": "Yours from the start.", "source": "default", "data": {"frame": "plain"}}

static func _norm(e: Dictionary) -> Dictionary:
	var d: Dictionary = e.get("data", {}) if e.get("data", {}) is Dictionary else {}
	return {"id": String(e.get("id", "")), "name": String(e.get("name", "")), "text": String(d.get("text", e.get("name", ""))),
		"desc": String(e.get("desc", "")), "how": String(e.get("how", "")), "source": String(e.get("source", "")), "data": d}

static func get_def(kind: String, id: String) -> Dictionary:
	if id == "": return {}
	var cx = codex()
	if cx:
		var e: Dictionary = cx.get_entry(id)
		return _norm(e) if not e.is_empty() and String(e.get("category", "")) == kind else {}
	if id == (PLAIN_TITLE if kind == "title" else PLAIN_FLAIR): return _norm(_synthetic_plain(kind))
	for e in own_list(kind):
		if String(e.get("id", "")) == id: return _norm(e)
	return {}

static func exists(kind: String, id: String) -> bool:
	return not get_def(kind, id).is_empty()

static func default_id(kind: String) -> String:
	return PLAIN_TITLE if kind == "title" else PLAIN_FLAIR

static func title_text(id: String) -> String:
	return String(get_def("title", id).get("text", ""))

## Look of a flair: {id, name, plain, color, outline, icon (flair_art shape or ""), plate}.
static func flair_look(id: String) -> Dictionary:
	var e := get_def("flair", id)
	var d: Dictionary = e.get("data", {})
	var frame := String(d.get("frame", "plain"))
	var plain := e.is_empty() or id == PLAIN_FLAIR or (frame == "plain" and String(d.get("icon", "")) == "")
	var icon := String(d.get("icon", ""))
	if not icon in SHAPES: icon = String(FRAME_SHAPES.get(frame, ""))
	var col := Color(String(d.get("color", "#fffaee")))
	var outline := Color(String(d["outline"])) if d.has("outline") else col.darkened(0.62)
	if d.has("color") and not d.has("outline"):
		col = col.lightened(0.55)                # Codex colours are mid-tones: a light name, dark outline reads best
	return {"id": id, "name": String(e.get("name", "Plain")), "plain": plain, "color": col, "outline": outline,
		"icon": "" if plain else icon, "plate": frame == "plate"}

## Default (starter) ids among our own entries.
static func defaults(kind: String) -> Array:
	var out := [default_id(kind)]
	for e in own_list(kind):
		if String((e.get("unlock", {}) as Dictionary).get("type", "")) == "default": out.append(String(e.id))
	return out

## True when the rule is met by `facts`.
static func evaluate(rule: Dictionary, facts: Dictionary) -> bool:
	if rule.has("any"):
		for r in rule.any:
			if evaluate(r, facts): return true
		return false
	if rule.has("all"):
		for r in rule.all:
			if not evaluate(r, facts): return false
		return true
	match String(rule.get("type", "")):
		"default": return true
		"skill": return int((facts.get("skills", {}) as Dictionary).get(String(rule.get("skill", "")), 0)) >= int(rule.get("level", 1))
		"total_level": return int(facts.get("total_level", 0)) >= int(rule.get("level", 1))
		"collection": return float((facts.get("collection", {}) as Dictionary).get(String(rule.get("category", "")), 0)) >= float(rule.get("percent", 100))
		"bundle": return (facts.get("bundles", {}) as Dictionary).has(String(rule.get("id", "")))
		"bundle_group": return (facts.get("groups", {}) as Dictionary).has(String(rule.get("id", "")))
		"event": return (facts.get("events", {}) as Dictionary).has(String(rule.get("id", "")))
		"grant": return (facts.get("grants", {}) as Dictionary).has(String(rule.get("id", "")))
	return false

## Our ids of `kind` whose rule is met now.
static func met(kind: String, facts: Dictionary) -> Array:
	var out := []
	for e in own_list(kind):
		if evaluate(e.get("unlock", {}), facts): out.append(String(e.id))
	return out

static func source_of(id: String) -> String:
	for kind in ["title", "flair"]:
		for e in own_list(kind):
			if String(e.get("id", "")) == id: return String(e.get("source", ""))
	return ""
