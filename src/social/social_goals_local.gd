class_name SocialGoalsLocal
extends SocialGoalBackend
## Community Goals aggregated by the HOST for one world, saved in GameState.world.social.goals.
## Content comes from Narrative's res://src/story/data/community_goals.json (schema in src/social/README.md);
## DEFAULT_GOALS is used when that file is missing or empty.

const CONTENT := "res://src/story/data/community_goals.json"
const ACTIVE_SLOTS := 2
const DEFAULT_DAYS := 7
const ACTIVITIES := ["fish_caught", "bug_caught", "crop_planted", "crop_harvested", "dish_cooked", "item_crafted",
	"gathered", "help_request", "event_attended"]
## Narrative target.kind -> our activity (deliver = donate at the board)
const KIND_MAP := {"catch_fish": "fish_caught", "catch_bug": "bug_caught", "plant": "crop_planted", "harvest": "crop_harvested",
	"craft": "item_crafted", "cook": "dish_cooked", "gather": "gathered", "help_requests": "help_request",
	"attend_event": "event_attended"}
const ACTIVE_WINDOW := 7 * 1440      # "active players this week" for target scaling

const DEFAULT_GOALS := [
	{"id": "festival_larder", "title": "Restock the Festival Larder", "kind": "donate", "accept": {"categories": ["food"]},
		"target": 40, "days": 7, "desc": "Marigold wants the tavern larder full before the next lantern night. Any cooked dish helps!",
		"reward": {"type": "festival", "event": "lantern_night", "tokens": 4, "text": "The larder is bursting — Lantern Night begins!"}},
	{"id": "green_valley", "title": "Green the Valley", "kind": "activity", "activity": "crop_planted",
		"target": 150, "days": 7, "desc": "Every seed planted on any farm counts. Let's make the whole valley bloom.",
		"reward": {"type": "decoration", "unlock": "plaza_flower_tubs", "tokens": 3, "text": "Flower tubs now brighten the plaza!"}},
	{"id": "big_catch", "title": "The Big Catch", "kind": "activity", "activity": "fish_caught",
		"target": 80, "days": 7, "desc": "Barnaby is counting every fish landed this week. Cast a line!",
		"reward": {"type": "merchant", "event": "merchant", "tokens": 3, "text": "Word of the catch spread — the Wandering Wagon rolls in!"}},
	{"id": "timber_drive", "title": "Timber for the Bridge", "kind": "donate", "accept": {"items": ["log", "oak_log", "maple_log", "plank"]},
		"target": 200, "days": 7, "desc": "Rowan is mending the old footbridge railings. Logs and planks welcome.",
		"reward": {"type": "upgrade", "unlock": "plaza_lantern_arch", "tokens": 4, "text": "A lantern arch now welcomes everyone to the plaza!"}},
	{"id": "garden_buzz", "title": "A Buzzing Garden", "kind": "activity", "activity": "bug_caught",
		"target": 60, "days": 7, "desc": "Juniper is surveying the meadow's little visitors. Catch (and admire) bugs!",
		"reward": {"type": "cosmetic", "item": "friendship_bunting", "tokens": 2, "text": "Every helper received Friendship Bunting!"}},
	{"id": "harvest_home", "title": "Harvest Home", "kind": "donate", "accept": {"categories": ["crop"]},
		"target": 120, "days": 7, "desc": "Fill the village harvest cart with fresh crops for the bakery.",
		"reward": {"type": "decoration", "unlock": "plaza_harvest_cart", "tokens": 3, "text": "A harvest cart overflowing with produce now sits in the plaza."}},
]

var st: Dictionary
var defs: Array = []
var now_fn: Callable
var scale_targets := true            # tests can turn player scaling off

func _init(state: Dictionary, p_now: Callable = Callable(), p_defs = null) -> void:
	st = state
	now_fn = p_now
	for k in ["active", "contrib", "carry", "seen", "cool"]:
		if not (st.get(k) is Dictionary): st[k] = {}
	for k in ["history", "unlocked"]:
		if not (st.get(k) is Array): st[k] = []
	st.next = int(st.get("next", 0))
	st.seq = int(st.get("seq", 0))
	if p_defs is Array:
		for g in p_defs:
			var n := normalize(g)
			if not n.is_empty(): defs.append(n)
	else:
		defs = load_defs()

static func load_defs() -> Array:
	var src: Array = []
	if FileAccess.file_exists(CONTENT):
		var d = JSON.parse_string(FileAccess.get_file_as_string(CONTENT))
		var arr = d.get("goals", []) if d is Dictionary else (d if d is Array else [])
		src = arr if arr is Array else []
	var good := []
	for g in src:
		var n := normalize(g)
		if not n.is_empty():
			good.append(n)
	if good.is_empty():
		for g in DEFAULT_GOALS:
			good.append(normalize(g))
	return good

## Accepts our compact format (DEFAULT_GOALS) or Narrative's community_goals.json format and returns
## {id, title, desc, villager, kind, activity, accept{items,categories}, base, days, lines[], reward{type, event, unlock,
##  items{}, tokens, text, cosmetic, min_share, permanent}}. Returns {} for unusable entries.
static func normalize(g) -> Dictionary:
	if not (g is Dictionary) or not g.has("id"):
		return {}
	var o := {"id": String(g.id), "villager": String(g.get("villager", "")), "lines": Array(g.get("progress_lines", []))}
	o.title = String(g.get("title", g.get("name", g.id)))
	o.desc = String(g.get("desc", g.get("board_text", "")))
	o.days = int(g.get("days", g.get("duration_days", DEFAULT_DAYS)))
	var rw := {"items": {}, "tokens": 0, "text": "", "type": "", "event": "", "unlock": "", "cosmetic": "", "min_share": 0.0, "permanent": false}
	if g.get("target") is Dictionary:          # Narrative format
		var t: Dictionary = g.target
		var tk := String(t.get("kind", "deliver"))
		o.base = int(t.get("base", 0))
		if tk == "deliver":
			o.kind = "donate"
			var items = t.get("item", t.get("items", []))
			o.accept = {"items": items if items is Array else ([items] if String(items) != "" else []),
				"categories": [String(t.category)] if t.has("category") else []}
		else:
			o.kind = "activity"
			o.activity = KIND_MAP.get(tk, tk)
		var oc: Dictionary = g.get("on_complete", {})
		rw.type = String(oc.get("kind", ""))
		rw.text = String(oc.get("text", ""))
		rw.permanent = bool(oc.get("permanent", false))
		if rw.type in ["festival", "merchant"]: rw.event = String(oc.get("id", ""))
		else: rw.unlock = String(oc.get("id", ""))
		var cr: Dictionary = g.get("contributor_reward", {})
		rw.tokens = int(cr.get("hearth_tokens", 0))
		rw.items = Dictionary(cr.get("items", {})).duplicate()
		rw.cosmetic = String(cr.get("cosmetic", ""))
		rw.min_share = float(cr.get("min_share", 0.0))
	else:                                      # compact format
		o.base = int(g.get("target", 0))
		o.kind = String(g.get("kind", "donate"))
		o.activity = String(g.get("activity", ""))
		o.accept = Dictionary(g.get("accept", {})).duplicate(true)
		var r: Dictionary = g.get("reward", {})
		for k in ["type", "event", "unlock", "text", "cosmetic"]:
			rw[k] = String(r.get(k, ""))
		rw.tokens = int(r.get("tokens", 0))
		rw.permanent = rw.type in ["decoration", "upgrade"]
		if r.has("items"): rw.items = Dictionary(r.items).duplicate()
		if String(r.get("item", "")) != "": rw.items[String(r.item)] = int(r.get("qty", 1))
		rw.min_share = float(r.get("min_share", 0.0))
	if not o.has("accept"): o.accept = {"items": [], "categories": []}
	if not o.has("activity"): o.activity = ""
	o.reward = rw
	return o if int(o.base) > 0 else {}

## A player was in this world (counts towards "active players this week").
func seen(who: String) -> void:
	st.seen[who] = now()

func active_players() -> int:
	var n := 0
	for w in st.seen:
		if now() - int(st.seen[w]) <= ACTIVE_WINDOW:
			n += 1
	return clampi(n, 1, 8)

## Narrative's scaling: base × clamp(active players, 1, 8) × 0.75, never below base.
func scaled_target(base: int) -> int:
	if not scale_targets:
		return base
	return max(base, int(round(base * active_players() * 0.75)))

func now() -> int:
	return int(now_fn.call()) if now_fn.is_valid() else GameState.total_minutes()

func _def(def_id: String) -> Dictionary:
	for g in defs:
		if String(g.id) == def_id:
			return g
	return {}

## Picks the next goal: prefer the wanted kind, skip goals that ended within a day (rotation feels fresh), and
## never restart one that ended this very minute.
func _start_next(kind_pref := "") -> bool:
	if defs.is_empty():
		return false
	var running := {}
	for gid in st.active:
		running[String(st.active[gid].def)] = true
	var t := now()
	for rule in [0, 1, 2]:
		for i in defs.size():
			var d: Dictionary = defs[(int(st.next) + i) % defs.size()]
			var id := String(d.id)
			if running.has(id):
				continue
			var ended := int(st.cool.get(id, -100000))
			if rule < 2 and t - ended < 1440:
				continue
			if rule == 2 and ended == t:
				continue
			if rule == 0 and kind_pref != "" and String(d.get("kind", "donate")) != kind_pref:
				continue
			st.next = (int(st.next) + i + 1) % defs.size()
			_begin(d)
			return true
	return false

func _begin(d: Dictionary) -> void:
	st.seq = int(st.seq) + 1
	var gid := "cg%d" % int(st.seq)
	var carry: Dictionary = st.carry.get(String(d.id), {})
	st.carry.erase(String(d.id))
	var target := scaled_target(int(d.base))
	st.active[gid] = {"def": String(d.id), "progress": min(int(carry.get("progress", 0)), target - 1), "target": target,
		"started": now(), "ends": now() + int(d.days) * 1440}
	st.contrib[gid] = Dictionary(carry.get("contrib", {})).duplicate()

func ensure_running() -> void:
	var guard := 0
	while st.active.size() < min(ACTIVE_SLOTS, defs.size()) and guard < 4:
		guard += 1
		var kinds := {}
		for gid in st.active:
			kinds[String(_def(st.active[gid].def).get("kind", "donate"))] = true
		if not _start_next("activity" if kinds.has("donate") else "donate"):
			break

func goals_view() -> Array:
	var out := []
	for gid in st.active:
		var g: Dictionary = st.active[gid]
		var d := _def(g.def)
		var pct: float = float(g.progress) / maxf(1.0, float(g.target))
		var lines: Array = d.get("lines", [])
		var line := ""
		if lines.size() >= 2 and pct >= 0.9: line = String(lines[1])
		elif lines.size() >= 1 and pct >= 0.5: line = String(lines[0])
		out.append({"id": gid, "def": g.def, "title": d.get("title", g.def), "desc": d.get("desc", ""),
			"kind": d.get("kind", "donate"), "activity": d.get("activity", ""), "accept": d.get("accept", {}),
			"progress": int(g.progress), "target": int(g.target), "ends": int(g.ends), "top": _top(gid, 5),
			"reward": d.get("reward", {}), "villager": d.get("villager", ""), "line": line, "scope": "world"})
	out.sort_custom(func(a, b): return String(a.id) < String(b.id))
	return out

func history_view() -> Array:
	return Array(st.history).duplicate(true)

func unlocked() -> Array:
	return Array(st.unlocked).duplicate()

func _top(gid: String, n: int) -> Array:
	var arr := []
	var c: Dictionary = st.contrib.get(gid, {})
	for who in c:
		arr.append([who, int(c[who])])
	arr.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and String(a[0]) < String(b[0])))
	return arr.slice(0, n)

func accepts_item(goal_id: String, item: String) -> bool:
	if not st.active.has(goal_id):
		return false
	var d := _def(st.active[goal_id].def)
	if String(d.get("kind", "donate")) != "donate":
		return false
	var acc: Dictionary = d.get("accept", {})
	if item in Array(acc.get("items", [])):
		return true
	var cat := String(ItemDB.get_item(item).get("category", ""))
	return cat != "" and cat in Array(acc.get("categories", []))

func remaining(goal_id: String) -> int:
	if not st.active.has(goal_id):
		return 0
	var g: Dictionary = st.active[goal_id]
	return max(0, int(g.target) - int(g.progress))

func contribute(who: String, goal_id: String, amount: int) -> int:
	if amount <= 0 or not st.active.has(goal_id) or now() >= int(st.active[goal_id].ends):
		return 0
	var g: Dictionary = st.active[goal_id]
	var take: int = min(amount, remaining(goal_id))
	if take <= 0:
		return 0
	g.progress = int(g.progress) + take
	var c: Dictionary = st.contrib[goal_id]
	c[who] = int(c.get(who, 0)) + take
	if int(g.progress) >= int(g.target):
		_finish(goal_id, true)
	return take

func report_activity(who: String, activity: String, amount: int) -> int:
	var total := 0
	for gid in st.active.keys():
		if not st.active.has(gid):
			continue
		var d := _def(st.active[gid].def)
		if String(d.get("kind", "")) == "activity" and String(d.get("activity", "")) == activity:
			total += contribute(who, gid, amount)
	return total

func _finish(gid: String, done: bool) -> void:
	var g: Dictionary = st.active[gid]
	var d := _def(g.def)
	var contributors: Dictionary = Dictionary(st.contrib.get(gid, {})).duplicate()
	st.history.push_front({"def": g.def, "title": d.get("title", g.def), "done": done, "t": now(),
		"progress": int(g.progress), "target": int(g.target), "top": _top(gid, 5), "helpers": contributors.size()})
	while st.history.size() > 20:
		st.history.pop_back()
	st.active.erase(gid)
	st.contrib.erase(gid)
	st.cool[String(g.def)] = now()
	if done:
		var rw: Dictionary = d.get("reward", {})
		var unlock := String(rw.get("unlock", ""))
		if unlock != "" and (rw.get("permanent", false) or String(rw.get("type", "")) in ["decoration", "upgrade"]) and not (unlock in st.unlocked):
			st.unlocked.append(unlock)
		goal_completed.emit({"id": gid, "def": g.def, "title": d.get("title", g.def), "reward": rw, "base": int(d.get("base", 0))}, contributors)
	else:
		# Narrative: progress is kept toward the next time this goal rotates in
		st.carry[String(g.def)] = {"progress": int(g.progress), "contrib": contributors}
	ensure_running()

func tick(_now: int) -> void:
	var t := now()
	for gid in st.active.keys():
		if st.active.has(gid) and t >= int(st.active[gid].ends):
			_finish(gid, false)      # ran out of time: no penalty, it just fades and the next goal starts
	ensure_running()
