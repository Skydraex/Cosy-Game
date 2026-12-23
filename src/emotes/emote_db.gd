extends RefCounted
## SPEC v30 emote registry (Emotes team). Static data + per-character wheel state; works before the world exists
## (menus, tests). Use it through `const EmoteDB := preload("res://src/emotes/emote_db.gd")` so the class cache never
## matters.
##
## Emote entry: {id, name, kind, clip, fallback, loop, icon, source, how, desc}
##   kind    "anim" (body animation, synced through Player.play_action) | "sit" (Player's ground sit) |
##           "sticker" (quick emote: a little animated sticker over the head, no body animation)
##   clip    "hv/<clip>" in the Animation team's library; fallback = KayKit clip when the library lacks it
##   loop    true = keeps playing until you move
##   source  "default" (starter set, always unlocked) | accomplishment | event | bundle | shop  (SPEC v24 Codex sources)
## Unlock state lives in the v24 Codex (`Codex.is_unlocked("emote_<id>")`); every entry here registers there.
##
## Wheels (per character, saved with the character): GameState.profile.emotes =
##   {v: 1, wheels: [[8 ids], [8 ids], [8 ids]], wheel: 0}   "" = empty slot

const SLOTS := 8
const WHEELS := 3
const ICON_DIR := "res://assets/custom/emotes/icons/"
const STICKER_DIR := "res://assets/custom/emotes/stickers/"
const CODEX_SCRIPT := "res://src/progression/codex.gd"

## [id, name, kind, clip, loop, source, how]
const ANIMS := [
	["wave", "Wave", "anim", "hv/emote_wave", false, "default", ""],
	["point", "Point", "anim", "hv/emote_point", false, "default", ""],
	["laugh", "Laugh", "anim", "hv/emote_laugh", false, "default", ""],
	["clap", "Clap", "anim", "hv/emote_clap", false, "default", ""],
	["thumbs_up", "Thumbs Up", "anim", "hv/emote_thumbsup", false, "default", ""],
	["shrug", "Shrug", "anim", "hv/emote_shrug", false, "default", ""],
	["sit", "Sit", "sit", "", true, "default", ""],
	["think", "Think", "anim", "hv/emote_think", false, "default", ""],
	["peace", "Peace Sign", "anim", "hv/emote_peace", false, "accomplishment", "Take your first 10 photos in Photo Mode."],
	["heart", "Heart Hands", "anim", "hv/emote_heart", false, "accomplishment", "Give 10 gifts to villagers."],
	["cute", "Cute Pose", "anim", "hv/emote_cute", false, "event", "A gift from a seasonal festival in the village."],
	["cool", "Cool Pose", "anim", "hv/emote_cool", false, "accomplishment", "Catch 100 fish."],
	["cheer", "Cheer", "anim", "hv/emote_cheer", false, "accomplishment", "Help finish a Community Goal."],
	["bow", "Bow", "anim", "hv/emote_bow", false, "bundle", "Complete your first Hearthlight Bundle."],
	["dance", "Dance", "anim", "hv/emote_dance", true, "event", "Join in at a village celebration."],
	["yawn", "Sleepy Yawn", "anim", "hv/emote_yawn", false, "accomplishment", "Still be out and about after midnight."],
]
const STICKERS := [
	["st_heart", "Heart", "default", ""],
	["st_wave", "Hello!", "default", ""],
	["st_come_here", "Over Here!", "default", ""],
	["st_exclaim", "!", "default", ""],
	["st_question", "?", "default", ""],
	["st_thumbs_up", "Thumbs Up", "default", ""],
	["st_follow_me", "Follow Me", "default", ""],
	["st_sparkle", "Sparkle", "accomplishment", "Find your first rare resource."],
	["st_laugh", "Giggle", "accomplishment", "Fulfil 5 Help Board requests."],
	["st_thank_you", "Thank You", "accomplishment", "Trade with another player for the first time."],
]
const DEFAULT_WHEELS := [
	["wave", "point", "laugh", "clap", "thumbs_up", "shrug", "sit", "think"],
	["st_heart", "st_wave", "st_come_here", "st_exclaim", "st_question", "st_thumbs_up", "st_follow_me", ""],
	["", "", "", "", "", "", "", ""],
]

class Bus extends RefCounted:
	signal wheels_changed

static var _bus: Bus
static var _by_id: Dictionary = {}
static var _order: Array = []
static var _registered := false
static var _codex_cache = null

static func bus() -> Bus:
	if _bus == null: _bus = Bus.new()
	return _bus

# ------------------------------------------------------------------ registry
static func _ensure() -> void:
	if not _order.is_empty(): return
	for a in ANIMS:
		var id := String(a[0])
		_add({"id": id, "name": String(a[1]), "kind": String(a[2]), "clip": String(a[3]), "loop": bool(a[4]),
			"source": String(a[5]), "how": String(a[6]), "icon": ICON_DIR + id + ".png",
			"fallback": "Cheer" if id in ["wave", "cheer"] else ""})
	for s in STICKERS:
		var id := String(s[0])
		_add({"id": id, "name": String(s[1]), "kind": "sticker", "clip": "", "loop": false, "source": String(s[2]),
			"how": String(s[3]), "icon": STICKER_DIR + id.trim_prefix("st_") + ".png", "fallback": ""})

static func _add(e: Dictionary) -> void:
	_by_id[e.id] = e
	_order.append(e.id)

static func all(kind := "") -> Array:
	_ensure()
	var out: Array = []
	for id in _order:
		var e: Dictionary = _by_id[id]
		if kind == "" or (kind == "sticker") == (e.kind == "sticker"):
			out.append(e)
	return out

static func has(id: String) -> bool:
	_ensure()
	return _by_id.has(id)

static func get_emote(id: String) -> Dictionary:
	_ensure()
	return _by_id.get(id, {})

static func is_sticker(id: String) -> bool:
	return String(get_emote(id).get("kind", "")) == "sticker"

static func codex_id(id: String) -> String:
	return "emote_" + id

static var _tex_cache: Dictionary = {}

static func icon(id: String) -> Texture2D:
	return _texture(String(get_emote(id).get("icon", "")))

static func sticker_texture(id: String) -> Texture2D:
	return _texture(STICKER_DIR + id.trim_prefix("st_") + ".png")

## Imported texture, or (a fresh PNG nobody has imported yet) the file read straight from disk, so a new sticker
## never shows up blank before the next import.
static func _texture(p: String) -> Texture2D:
	if p == "": return null
	if _tex_cache.has(p): return _tex_cache[p]
	var t: Texture2D = null
	if ResourceLoader.exists(p):
		t = load(p)
	elif FileAccess.file_exists(p):
		var img := Image.load_from_file(p)
		if img:
			img.generate_mipmaps()
			t = ImageTexture.create_from_image(img)
	_tex_cache[p] = t
	return t

## The animation clip to play for an "anim" emote on this machine ("" if none can play). masc = the player has a
## masculine body: a "<clip>_m" variant is used when the library has one (AD round 81: playful, not coy).
static func clip_for(id: String, masc := false) -> String:
	var e := get_emote(id)
	var c := String(e.get("clip", ""))
	if masc and c != "" and _has_anim(c + "_m"): return c + "_m"
	if c != "" and _has_anim(c): return c
	var f := String(e.get("fallback", ""))
	if f != "" and _has_anim(f): return f
	return ""

static func _has_anim(c: String) -> bool:
	var cm = load("res://src/player/character_model.gd")
	return cm != null and cm.has_animation(c)

# ------------------------------------------------------------------ codex (SPEC v24)
static func _codex():
	if _codex_cache == null and ResourceLoader.exists(CODEX_SCRIPT):
		_codex_cache = load(CODEX_SCRIPT)
	return _codex_cache

## Registers every emote and sticker into the Unlock Codex (category "emote"). Safe to call many times.
static func register_codex() -> void:
	var cx = _codex()
	if cx == null: return
	for e in all():
		var st := String(e.kind) == "sticker"
		var how := String(e.how)
		if String(e.source) == "default": how = "Known from the start."
		cx.register({"id": codex_id(String(e.id)), "category": "emote", "name": String(e.name) + (" (sticker)" if st else ""),
			"desc": ("A quick-emote sticker that pops above your head." if st else "An emote for your emote wheel (hold %s)." % key_label()),
			"how": how, "source": String(e.source), "icon": String(e.icon),
			"data": {"emote": String(e.id), "kind": String(e.kind)}})
	_registered = true

static func is_unlocked(id: String) -> bool:
	var e := get_emote(id)
	if e.is_empty(): return false
	if String(e.source) == "default": return true
	var cx = _codex()
	if cx == null: return false
	if not _registered: register_codex()
	return bool(cx.is_unlocked(codex_id(id)))

static func unlocked(kind := "") -> Array:
	var out: Array = []
	for e in all(kind):
		if is_unlocked(String(e.id)): out.append(e)
	return out

# ------------------------------------------------------------------ wheels (per character)
static func state() -> Dictionary:
	var p: Dictionary = GameState.profile
	var s = p.get("emotes")
	if not (s is Dictionary) or not ((s as Dictionary).get("wheels") is Array):
		s = {"v": 1, "wheels": DEFAULT_WHEELS.duplicate(true), "wheel": 0}
		p["emotes"] = s
	var w: Array = s.wheels
	while w.size() < WHEELS: w.append(["", "", "", "", "", "", "", ""])
	for i in w.size():
		if not (w[i] is Array): w[i] = []
		while (w[i] as Array).size() < SLOTS: (w[i] as Array).append("")
		for j in SLOTS:
			var v = w[i][j]
			w[i][j] = String(v) if (v is String and has(String(v))) else ""
	s["wheel"] = clampi(int(s.get("wheel", 0)), 0, WHEELS - 1)
	return s

static func wheel(i: int) -> Array:
	return (state().wheels as Array)[clampi(i, 0, WHEELS - 1)]

static func current_wheel() -> int:
	return int(state().wheel)

static func set_current_wheel(i: int) -> void:
	state()["wheel"] = posmod(i, WHEELS)

## Puts an emote into a wheel slot ("" clears it). Locked or unknown emotes are refused. Returns true on change.
static func set_slot(w: int, slot: int, id: String) -> bool:
	if w < 0 or w >= WHEELS or slot < 0 or slot >= SLOTS: return false
	if id != "" and (not has(id) or not is_unlocked(id)): return false
	var row: Array = wheel(w)
	if String(row[slot]) == id: return false
	row[slot] = id
	bus().wheels_changed.emit()
	return true

static func swap_slots(w: int, a: int, b: int) -> void:
	if a == b: return
	var row: Array = wheel(w)
	var t = row[a]
	row[a] = row[b]
	row[b] = t
	bus().wheels_changed.emit()

static func reset_wheels() -> void:
	GameState.profile["emotes"] = {"v": 1, "wheels": DEFAULT_WHEELS.duplicate(true), "wheel": 0}
	bus().wheels_changed.emit()

# ------------------------------------------------------------------ keybind (rebindable, saved in settings.cfg)
const ACTION := "emote_wheel"
const SETTINGS := "user://settings.cfg"
const DEFAULT_KEY := KEY_T

static func ensure_action() -> void:
	if not InputMap.has_action(ACTION):
		InputMap.add_action(ACTION)
	if InputMap.action_get_events(ACTION).is_empty():
		var cf := ConfigFile.new()
		var key: int = DEFAULT_KEY
		if cf.load(SETTINGS) == OK:
			key = int(cf.get_value("controls", "emote_wheel_key", DEFAULT_KEY))
		_bind(key)

static func _bind(key: int) -> void:
	InputMap.action_erase_events(ACTION)
	var e := InputEventKey.new()
	e.physical_keycode = key
	InputMap.action_add_event(ACTION, e)

static func current_key() -> int:
	ensure_action()
	for e in InputMap.action_get_events(ACTION):
		if e is InputEventKey: return int((e as InputEventKey).physical_keycode)
	return DEFAULT_KEY

static func key_label() -> String:
	if not InputMap.has_action(ACTION): return OS.get_keycode_string(DEFAULT_KEY)
	return OS.get_keycode_string(current_key())

## Which other input action already uses this physical key ("" = free).
static func key_conflict(key: int) -> String:
	for a in InputMap.get_actions():
		if String(a) == ACTION or String(a).begins_with("ui_"): continue
		for e in InputMap.action_get_events(a):
			if e is InputEventKey and int((e as InputEventKey).physical_keycode) == key: return String(a)
	return ""

## Rebinds the wheel key and saves it. Returns "" on success or a short reason.
static func rebind(key: int) -> String:
	if key in [KEY_ESCAPE, KEY_ENTER, KEY_TAB, KEY_NONE]: return "That key is reserved."
	var c := key_conflict(key)
	if c != "": return "%s is already used by %s." % [OS.get_keycode_string(key), c.capitalize()]
	_bind(key)
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("controls", "emote_wheel_key", key)
	cf.save(SETTINGS)
	return ""
