class_name Codex
extends RefCounted
## SPEC v24 UNLOCK CODEX: one data-driven registry of everything unlockable (titles, name flairs, clothing,
## decorations, wallpapers, floors, recipes, emotes, mounts later). Static, so it works before the world exists
## (menus, tests) and any team can register into it.
##
## Entry: {id, category, name, icon, desc, how, source, item?, data?, accomplishment?, action?}
##   category: title | flair | clothing | decoration | wallpaper | floor | recipe | emote | mount
##   source:   accomplishment | bundle | shop | event | craft | collection | default
##   item:     ItemDB / BuildCatalogue id granted once when the entry unlocks (decor goes to Decor Storage)
##   check:    (providers only) "recipe" | "build" | "" = how the live unlock state is worked out
## Per character save: GameState.profile.codex = {unlocked: {id: unix_ts}, equipped: {title: id, flair: id}, v: 1}

const SEED_PATH := "res://src/progression/data/codex.json"
const CATEGORIES := ["title", "flair", "clothing", "decoration", "wallpaper", "floor", "recipe", "emote", "mount"]
const CATEGORY_NAMES := {"title": "Titles", "flair": "Name Flairs", "clothing": "Clothing", "decoration": "Decorations",
	"wallpaper": "Wallpapers", "floor": "Floors", "recipe": "Recipes", "emote": "Emotes", "mount": "Mounts"}
const SOURCE_NAMES := {"accomplishment": "Accomplishment", "bundle": "Hearthlight Bundle", "shop": "Shop", "event": "Event",
	"craft": "Crafting", "collection": "Collection", "default": "Starter"}
const EQUIP_SLOTS := ["title", "flair"]
const EMOTES := [["wave", "Wave", "A friendly wave (G)."], ["sit", "Sit", "Sit down on the ground (X)."]]
const WARDROBE := "res://assets/custom/characters/v2/wardrobe.gd"
const EMOTE_DB := "res://src/emotes/emote_db.gd"      # SPEC v30: the Emotes team registers its emotes + stickers

class Bus extends RefCounted:
	signal changed
	signal unlocked(id: String)
	signal equipped_changed(category: String, id: String)

static var _bus: Bus
static var _entries: Dictionary = {}     # id -> entry
static var _order: Array = []           # ids in registration order
static var _loaded := false

static func bus() -> Bus:
	if _bus == null: _bus = Bus.new()
	return _bus

# ------------------------------------------------------------------ registry
static func register(e: Dictionary) -> void:
	var id := String(e.get("id", ""))
	if id == "": return
	var full := {"id": id, "category": "decoration", "name": id, "icon": "", "desc": "", "how": "", "source": "default", "data": {}}
	if _entries.has(id):
		full = _entries[id]
	else:
		_order.append(id)
	for k in e:
		var v = e[k]
		if v is String and String(v) == "" and full.has(k) and String(full.get(k, "")) != "": continue   # never blank out a known field
		full[k] = v
	_entries[id] = full

static func register_many(list: Array) -> void:
	for e in list:
		if e is Dictionary: register(e)

static func ensure_loaded() -> void:
	if _loaded: return
	_loaded = true
	var f := FileAccess.open(SEED_PATH, FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary: register_many(d.get("entries", []))
	_register_surfaces()
	_provide_recipes()
	_provide_buildables()
	_provide_clothing()
	_provide_emotes()
	_link_rewards()

## Tests: forget everything (state in the profile is untouched).
static func reset_registry() -> void:
	_entries.clear()
	_order.clear()
	_loaded = false

static func has(id: String) -> bool:
	ensure_loaded()
	return _entries.has(id)

static func get_entry(id: String) -> Dictionary:
	ensure_loaded()
	return _entries.get(id, {})

static func entries(category := "", query := "") -> Array:
	ensure_loaded()
	var q := query.strip_edges().to_lower()
	var out: Array = []
	for id in _order:
		var e: Dictionary = _entries[id]
		if category != "" and category != "all" and String(e.category) != category: continue
		if q != "" and not (String(e.name).to_lower().contains(q) or String(e.desc).to_lower().contains(q)
				or String(e.how).to_lower().contains(q)): continue
		out.append(e)
	return out

## {total, unlocked} for one category ("" = all).
static func count(category := "") -> Vector2i:
	var t := 0
	var u := 0
	for e in entries(category):
		if e.get("data", {}) is Dictionary and bool((e.get("data", {}) as Dictionary).get("coming_soon", false)): continue
		t += 1
		if is_unlocked(String(e.id)): u += 1
	return Vector2i(u, t)

# ------------------------------------------------------------------ state
static func state() -> Dictionary:
	var p: Dictionary = GameState.profile
	var s = p.get("codex")
	if not (s is Dictionary):
		s = {"unlocked": {}, "equipped": {}, "v": 1}
		p["codex"] = s
	for k in ["unlocked", "equipped"]:
		if not ((s as Dictionary).get(k) is Dictionary): s[k] = {}
	return s

static func is_unlocked(id: String) -> bool:
	var e := get_entry(id)
	if e.is_empty(): return false
	if String(e.get("source", "")) == "default": return true
	if (state().unlocked as Dictionary).has(id): return true
	match String(e.get("check", "")):
		"recipe": return _recipe_ok(String(e.get("recipe", id)))
		"build": return _build_ok(String(e.get("item", "")))
	return false

## When it was unlocked (unix seconds, 0 = unknown / not stored).
static func unlocked_at(id: String) -> int:
	return int((state().unlocked as Dictionary).get(id, 0))

## Unlocks an entry for this character and grants its item once. Returns true if it was newly unlocked.
static func unlock(id: String, _why := "") -> bool:
	var e := get_entry(id)
	if e.is_empty():
		push_warning("Codex: unknown unlock id '%s'" % id)
		return false
	var u: Dictionary = state().unlocked
	if u.has(id): return false
	u[id] = int(Time.get_unix_time_from_system())
	var item := String(e.get("item", ""))
	if item != "": _grant_item(item)
	bus().unlocked.emit(id)
	bus().changed.emit()
	return true

static func equipped(category: String) -> String:
	var id := String((state().equipped as Dictionary).get(category, ""))
	if id == "":
		id = {"title": "title_newcomer", "flair": "flair_plain"}.get(category, "")
	return id

## Equips a title or flair (must be unlocked). Returns true on success.
static func equip(id: String) -> bool:
	var e := get_entry(id)
	var cat := String(e.get("category", ""))
	if not cat in EQUIP_SLOTS or not is_unlocked(id): return false
	state().equipped[cat] = id
	bus().equipped_changed.emit(cat, id)
	bus().changed.emit()
	return true

static func unequip(category: String) -> void:
	(state().equipped as Dictionary).erase(category)
	bus().equipped_changed.emit(category, equipped(category))
	bus().changed.emit()

## Display text of the equipped title ("" when the default Newcomer is worn and hide_default).
static func title_text(hide_default := false) -> String:
	var id := equipped("title")
	if hide_default and id == "title_newcomer": return ""
	var e := get_entry(id)
	return String((e.get("data", {}) as Dictionary).get("text", e.get("name", "")))

## What clicking an unlocked entry does: {kind: equip|recipe|place|emote|wardrobe|none, label}
static func action_for(id: String) -> Dictionary:
	var e := get_entry(id)
	match String(e.get("category", "")):
		"title", "flair":
			return {"kind": "equip", "label": "Equipped" if equipped(String(e.category)) == id else "Equip"}
		"recipe": return {"kind": "recipe", "label": "Open recipe"}
		"decoration", "wallpaper", "floor": return {"kind": "place", "label": "Place in build mode"}
		"emote": return {"kind": "emote", "label": "Play emote"}
		"clothing": return {"kind": "wardrobe", "label": "Use at a wardrobe"}
	return {"kind": "none", "label": ""}

# ------------------------------------------------------------------ helpers
static func _grant_item(item: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var housing: Node = tree.root.get_node_or_null("/root/Main/WorldRoot/Housing") if tree else null
	if housing and housing.has_method("decor_storage_add"):
		housing.call("decor_storage_add", item, 1)
		return
	var farm: Node = tree.root.get_node_or_null("/root/Main/WorldRoot/Farm") if tree else null
	if farm and farm.has_method("decor_storage_add"):
		farm.call("decor_storage_add", item, 1)
		return
	if ItemDB.has(item):
		var left := Inventory.add(item, 1)
		if left > 0:
			# bag full: keep it owed and hand it over next time (never lost)
			var owed: Dictionary = state().get("owed", {})
			owed[item] = int(owed.get(item, 0)) + 1
			state()["owed"] = owed

## Hands over items a full bag couldn't take. Called by the manager now and then.
static func deliver_owed() -> void:
	var owed = state().get("owed", {})
	if not (owed is Dictionary) or (owed as Dictionary).is_empty(): return
	for item in (owed as Dictionary).keys():
		var n := int(owed[item])
		var left := Inventory.add(String(item), n)
		if left <= 0: (owed as Dictionary).erase(item)
		else: owed[item] = left

static func _recipe_ok(rid: String) -> bool:
	var r := Recipes.get_recipe(rid)
	if r.is_empty(): return false
	return Recipes.is_learned(rid) and Skills.level(String(r.skill)) >= int(r.get("level", 1))

static func _build_ok(id: String) -> bool:
	var b := BuildCatalogue.get_entry(id)
	if b.is_empty(): return false
	return Skills.level("building") >= int(b.get("level", 1))

# ------------------------------------------------------------------ providers (live game data)
## Wallpapers and floors become ItemDB items so Housing's painting tool and Decor Storage can hold them.
static func _register_surfaces() -> void:
	for e in _entries.values():
		var cat := String(e.category)
		if not cat in ["wallpaper", "floor"]: continue
		var item := String(e.get("item", e.id))
		if ItemDB.has(item): continue
		var d: Dictionary = e.get("data", {})
		ItemDB.register({"id": item, "name": String(e.name), "category": cat, "desc": String(e.desc), "stack": 99,
			"sell": 0, "buy": 0, "decor": true, "surface": "wall" if cat == "wallpaper" else "floor",
			"swatch": String(d.get("swatch", "#cccccc")), "pattern": String(d.get("pattern", ""))})

static func _provide_recipes() -> void:
	for r in Recipes.all():
		var id := "recipe_" + String(r.id)
		if _entries.has(id): continue
		var station := String(r.station)
		var how := ""
		var tag := String(r.get("unlock", ""))
		if tag == "quest": how = "Learned from a story or side quest."
		elif tag == "chef": how = "Learn it from the chef at the village kitchen."
		elif tag.begins_with("tooltier"): how = "Buy the smith's tool manual at the forge."
		var lvl := int(r.get("level", 1))
		var skill_name := String(Skills.SKILLS.get(String(r.skill), {}).get("name", String(r.skill).capitalize()))
		if lvl > 1: how = (how + " " if how != "" else "") + "Needs %s %d." % [skill_name, lvl]
		if how == "": how = "Known from the start."
		var out_item := String(r.output.item)
		register({"id": id, "category": "recipe", "name": String(r.get("name", out_item)), "icon": String(ItemDB.get_item(out_item).get("icon", "")),
			"desc": "%s recipe (%s)." % ["Cooking" if station == "cooking" else "Crafting", String(r.get("group", station))],
			"how": how, "source": "craft", "check": "recipe", "recipe": String(r.id), "item": "", "data": {"station": station, "output": out_item}})

static func _provide_buildables() -> void:
	for b in BuildCatalogue.all():
		var cat := String(b.category)
		if not cat in ["furniture", "decor"]: continue
		var id := String(b.id)
		var lvl := int(b.get("level", 1))
		var how := "Reach Building %d, then place it from materials in build mode." % lvl if lvl > 1 else "Place it from materials in build mode."
		if bool(b.get("item_only", false)):
			how = BuildCatalogue.need_item_text(id) + (" (Building %d)." % lvl if lvl > 1 else ".")
		var known: Dictionary = _entries.get(id, {})
		var e := {"id": id, "category": "decoration", "name": String(b.name), "icon": "res://assets/icons/%s.png" % id,
			"desc": String(b.get("desc", "")), "data": {"buildable": id, "build_category": cat}}
		if known.is_empty():
			e["how"] = how
			e["source"] = "craft" if String(b.get("source", "")) == "craft" else ("shop" if bool(b.get("item_only", false)) else "craft")
			e["check"] = "build"
			e["item"] = ""
		else:
			e["item"] = id    # an accomplishment reward: granted into Decor Storage once; still craftable as usual
			e["check"] = "build"
		register(e)

static func _provide_clothing() -> void:
	if not ResourceLoader.exists(WARDROBE): return
	var w = load(WARDROBE)
	if w == null or not w.has_method("data"): return
	var d: Dictionary = w.data()
	var creator: Dictionary = d.get("creator", {})
	var parts: Dictionary = d.get("parts", {})
	var slot_names := {"top": "Top", "bottom": "Bottoms", "shoes": "Shoes", "hat": "Hat", "acc": "Accessory"}
	for slot in creator:
		for key in creator[slot]:
			var p: Dictionary = parts.get("%s/%s" % [slot, key], {})
			var label := String(p.get("label", String(key).capitalize().replace("_", " ")))
			register({"id": "cloth_%s_%s" % [slot, key], "category": "clothing", "name": label,
				"desc": "%s. Build outfits with it at a wardrobe or the tailor." % slot_names.get(slot, String(slot).capitalize()),
				"how": "Available in every wardrobe from the start.", "source": "default", "data": {"slot": slot, "part": key}})

static func _provide_emotes() -> void:
	if ResourceLoader.exists(EMOTE_DB):
		var edb = load(EMOTE_DB)
		if edb and edb.has_method("register_codex"):
			edb.register_codex()
	for em in EMOTES:
		register({"id": "emote_" + String(em[0]), "category": "emote", "name": String(em[1]), "desc": String(em[2]),
			"how": "Known from the start.", "source": "default", "data": {"emote": String(em[0])}})

## Every accomplishment reward's "how" names the accomplishment that gives it (also for other teams' entries).
static func _link_rewards() -> void:
	for a in Accomplishments.all():
		for r in a.get("rewards", []):
			var id := String(r)
			if not _entries.has(id): continue
			var e: Dictionary = _entries[id]
			if String(e.get("accomplishment", "")) != "": continue
			e["accomplishment"] = String(a.id)
			e["how"] = "Accomplishment \u201c%s\u201d: %s" % [String(a.name), String(a.desc)]
