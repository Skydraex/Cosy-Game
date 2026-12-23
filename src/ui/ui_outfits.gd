class_name UiOutfits
extends RefCounted
## Saved outfits (SPEC v18, owner P42). Outfits are BUILT at a wardrobe (housing wardrobe furniture or the tailor)
## and saved into named slots; any saved outfit can then be worn from the character screen, anywhere.
## Clothing pieces are never edited outside a wardrobe.
##
## Stored on the character: GameState.profile["outfits"] = Array of MAX entries, each {} (empty) or
##   {"name": String, "look": {clothing keys only}}. It is written into the character save with the profile.
## Wearing an outfit merges its clothing keys into the current appearance and calls Player.set_appearance(), which
## applies it, syncs it to everyone in co-op (RPC + Net.players) and stores it in the profile.

const MAX := 6
const NAME_MAX := 20
## Appearance keys that belong to an outfit (clothes and their colours). Body, hair, skin, eyes and face stay yours.
const CLOTHING_KEYS := ["top", "legs", "shoes", "hat", "acc", "arms", "cape",
	"top_color", "top_color2", "legs_color", "legs_color2", "shoes_color", "hat_color", "acc_color", "cape_color"]

static func _store() -> Array:
	var a = GameState.profile.get("outfits")
	if not (a is Array):
		a = []
		GameState.profile["outfits"] = a
	while (a as Array).size() < MAX: (a as Array).append({})
	return a

## All MAX slots ({} = empty).
static func slots() -> Array:
	return _store()

static func get_slot(i: int) -> Dictionary:
	var a := _store()
	return a[i] if i >= 0 and i < MAX and a[i] is Dictionary else {}

static func is_empty(i: int) -> bool:
	return get_slot(i).is_empty()

static func count() -> int:
	var n := 0
	for s in _store():
		if s is Dictionary and not s.is_empty(): n += 1
	return n

## Only the clothing part of an appearance.
static func clothing_of(appearance: Dictionary) -> Dictionary:
	var out := {}
	for k in CLOTHING_KEYS:
		if appearance.has(k): out[k] = appearance[k]
	return out

static func clean_name(n: String) -> String:
	n = n.strip_edges().replace("\n", " ")
	return n.left(NAME_MAX)

## SPEC v22: outfit names go through Social's TextFilter (same rules as names and bios). "" = fine.
static func name_problem(nm: String) -> String:
	var path := "res://src/social/text_filter.gd"
	if not ResourceLoader.exists(path): return ""
	var tf = load(path)
	if tf == null or not (tf as GDScript).can_instantiate(): return ""
	var r = tf.check(nm, "outfit")
	if r is Dictionary and not bool(r.get("ok", true)):
		return String(r.get("message", "Please choose another name."))
	return ""

static func default_name(i: int) -> String:
	return "Outfit %d" % (i + 1)

## Saves `appearance`'s clothing into slot i. Returns "" or an error message.
static func save(i: int, outfit_name: String, appearance: Dictionary) -> String:
	if i < 0 or i >= MAX: return "No such outfit slot."
	var look := clothing_of(appearance)
	if look.is_empty(): return "Nothing to save yet."
	var nm := clean_name(outfit_name)
	if nm == "": nm = default_name(i)
	var bad := name_problem(nm)
	if bad != "": return bad
	_store()[i] = {"name": nm, "look": look}
	_persist()
	return ""

static func rename(i: int, outfit_name: String) -> String:
	if is_empty(i): return "That slot is empty."
	var nm := clean_name(outfit_name)
	if nm == "": return "Give the outfit a name."
	var bad := name_problem(nm)
	if bad != "": return bad
	_store()[i]["name"] = nm
	_persist()
	return ""

static func delete(i: int) -> void:
	if i < 0 or i >= MAX: return
	_store()[i] = {}
	_persist()

## Current appearance with outfit i's clothes on.
static func applied(i: int, appearance: Dictionary) -> Dictionary:
	var out := appearance.duplicate(true)
	var look: Dictionary = get_slot(i).get("look", {})
	for k in CLOTHING_KEYS:
		if look.has(k): out[k] = look[k]
		elif out.has(k) and k in ["hat", "acc", "cape"]: out[k] = "none"   # pieces the outfit doesn't have come off
	return out

## Wears outfit i on the local player (applies, syncs in co-op, saves). Returns true if it changed anything.
static func wear(i: int) -> bool:
	if is_empty(i): return false
	var cur := current_appearance()
	var next := applied(i, cur)
	var me := Net.local_player()
	if me and me.has_method("set_appearance"):
		me.set_appearance(next)
	else:
		GameState.profile["appearance"] = next
	_persist()
	Events.toast.emit("Wearing %s" % String(get_slot(i).get("name", "")), "good")
	return true

static func current_appearance() -> Dictionary:
	var me := Net.local_player()
	if me and me.has_method("get_appearance"):
		var a = me.get_appearance()
		if a is Dictionary and not a.is_empty(): return a
	var p = GameState.profile.get("appearance", {})
	return p if p is Dictionary else {}

## Index of the saved outfit the character is wearing right now, or -1.
static func worn_index(appearance: Dictionary = {}) -> int:
	if appearance.is_empty(): appearance = current_appearance()
	var mine := clothing_of(appearance)
	for i in MAX:
		var s := get_slot(i)
		if s.is_empty(): continue
		var look: Dictionary = s.get("look", {})
		var same := true
		for k in look:
			if str(mine.get(k, "")) != str(look[k]):
				same = false
				break
		if same: return i
	return -1

static func _persist() -> void:
	if String(GameState.profile.get("name", "")) != "" and GameState.has_method("save_character"):
		GameState.save_character()
	if Events.has_signal("outfits_changed"):
		Events.emit_signal("outfits_changed")
	var t := Engine.get_main_loop() as SceneTree
	if t: t.call_group("ui_outfits_listeners", "_on_outfits_changed")
