class_name SocialGoalsLocal
extends SocialGoalBackend
## Community Goals aggregated by the HOST for one world, saved in GameState.world.social.goals.
## Content comes from Narrative's res://src/story/data/community_goals.json (schema in src/social/README.md);
## DEFAULT_GOALS is used when that file is missing or empty.

const CONTENT := "res://src/story/data/community_goals.json"
const ACTIVE_SLOTS := 2
const DEFAULT_DAYS := 7
const ACTIVITIES := ["fish_caught", "bug_caught", "crop_planted", "crop_harvested", "dish_cooked", "item_crafted", "tree_felled", "rock_mined"]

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

func _init(state: Dictionary, p_now: Callable = Callable(), p_defs = null) -> void:
	st = state
	now_fn = p_now
	for k in ["active", "contrib"]:
		if not (st.get(k) is Dictionary): st[k] = {}
	for k in ["history", "unlocked"]:
		if not (st.get(k) is Array): st[k] = []
	st.next = int(st.get("next", 0))
	st.seq = int(st.get("seq", 0))
	defs = p_defs if p_defs is Array else load_defs()

static func load_defs() -> Array:
	if FileAccess.file_exists(CONTENT):
		var d = JSON.parse_string(FileAccess.get_file_as_string(CONTENT))
		var arr = d.get("goals", []) if d is Dictionary else (d if d is Array else [])
		var good := []
		for g in arr:
			if g is Dictionary and g.has("id") and int(g.get("target", 0)) > 0:
				good.append(g)
		if good.size() > 0:
			return good
	return DEFAULT_GOALS.duplicate(true)

func now() -> int:
	return int(now_fn.call()) if now_fn.is_valid() else GameState.total_minutes()

func _def(def_id: String) -> Dictionary:
	for g in defs:
		if String(g.id) == def_id:
			return g
	return {}

func _start_next(kind_pref := "", exclude := "") -> void:
	if defs.is_empty():
		return
	var running := {}
	for gid in st.active:
		running[String(st.active[gid].def)] = true
	for i in defs.size():
		var d: Dictionary = defs[(int(st.next) + i) % defs.size()]
		if running.has(String(d.id)) or String(d.id) == exclude:
			continue
		if kind_pref != "" and String(d.get("kind", "donate")) != kind_pref and i < defs.size() - 1:
			continue
		st.next = (int(st.next) + i + 1) % defs.size()
		st.seq = int(st.seq) + 1
		var gid := "cg%d" % int(st.seq)
		st.active[gid] = {"def": String(d.id), "progress": 0, "target": int(d.target), "started": now(),
			"ends": now() + int(d.get("days", DEFAULT_DAYS)) * 1440}
		st.contrib[gid] = {}
		return

func ensure_running(exclude := "") -> void:
	var guard := 0
	while st.active.size() < min(ACTIVE_SLOTS, defs.size()) and guard < 8:
		guard += 1
		var kinds := {}
		for gid in st.active:
			kinds[String(_def(st.active[gid].def).get("kind", "donate"))] = true
		_start_next("activity" if kinds.has("donate") else "donate", exclude if guard == 1 else "")

func goals_view() -> Array:
	var out := []
	for gid in st.active:
		var g: Dictionary = st.active[gid]
		var d := _def(g.def)
		out.append({"id": gid, "def": g.def, "title": d.get("title", g.def), "desc": d.get("desc", ""),
			"kind": d.get("kind", "donate"), "activity": d.get("activity", ""), "accept": d.get("accept", {}),
			"progress": int(g.progress), "target": int(g.target), "ends": int(g.ends), "top": _top(gid, 5),
			"reward": d.get("reward", {}), "scope": "world"})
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
	if done:
		var unlock := String(d.get("reward", {}).get("unlock", ""))
		if unlock != "" and not (unlock in st.unlocked):
			st.unlocked.append(unlock)
		goal_completed.emit({"id": gid, "def": g.def, "title": d.get("title", g.def), "reward": d.get("reward", {})}, contributors)
	ensure_running(String(g.def))

func tick(_now: int) -> void:
	var t := now()
	for gid in st.active.keys():
		if st.active.has(gid) and t >= int(st.active[gid].ends):
			_finish(gid, false)      # ran out of time: no penalty, it just fades and the next goal starts
	ensure_running()
