extends RefCounted
## Player profile data model (SPEC v22). Pure logic over one Dictionary that is saved with the character
## (GameState.profile["social_profile"]) plus the photo files in `dir` (user://gallery/<character>/).
## The same shape is what a future server would own; the Profiles node only syncs a public card made from it.
##
## d = {v, title, flair, bio, rev,
##      unlocked: {title: [ids], flair: [ids]}  (only used when the v24 Codex is absent), seen: {events: {id: unix}},
##      photos: {seq, order: [ids, oldest first], items: {id: {t, w, h, cap, pub, pub_t, bytes}}}}
## Public card (synced, shown on inspect): see public_card().

const TF := preload("res://src/social/text_filter.gd")
const UNLOCKS := preload("res://src/social/profile/profile_unlocks.gd")
const PHOTOS := preload("res://src/social/profile/profile_photos.gd")

const VERSION := 1
const DEFAULT_PRIVATE_CAP := 300
const PUBLIC_CAP := 100
const BIO_MAX := 300
const CAPTION_MAX := 80

var d: Dictionary
var dir: String
var private_cap := DEFAULT_PRIVATE_CAP

func _init(data: Dictionary, photo_dir: String) -> void:
	d = data
	dir = photo_dir
	ensure()

func ensure() -> void:
	if int(d.get("v", 0)) < VERSION: d["v"] = VERSION
	if not (d.get("bio") is String): d["bio"] = ""
	if not (d.get("unlocked") is Dictionary): d["unlocked"] = {}
	for k in ["title", "flair"]:
		if not (d.unlocked.get(k) is Array): d.unlocked[k] = []
		for id in UNLOCKS.defaults(k):
			if not d.unlocked[k].has(id): d.unlocked[k].append(id)
	if not (d.get("title") is String) or not has_unlocked("title", d.title): d["title"] = UNLOCKS.default_id("title")
	if not (d.get("flair") is String) or not has_unlocked("flair", d.flair): d["flair"] = UNLOCKS.default_id("flair")
	if not (d.get("seen") is Dictionary): d["seen"] = {}
	if not (d.seen.get("events") is Dictionary): d.seen["events"] = {}
	if not (d.get("photos") is Dictionary): d["photos"] = {}
	var p: Dictionary = d.photos
	if not (p.get("items") is Dictionary): p["items"] = {}
	if not (p.get("order") is Array): p["order"] = []
	p["seq"] = int(p.get("seq", 0))
	# order and items must agree (a crash between file and index writes)
	var clean := []
	for id in p.order:
		if p.items.has(id) and not clean.has(id): clean.append(id)
	for id in p.items:
		if not clean.has(id): clean.append(id)
	p["order"] = clean
	d["rev"] = int(d.get("rev", 0))

func _touch() -> void:
	d.rev = int(d.rev) + 1

# ------------------------------------------------------------------ bio / title / flair
## Returns the TextFilter result; stores the cleaned bio when ok. An empty bio is allowed (clears it).
func set_bio(text: String, own_name: String = "") -> Dictionary:
	if TF.clean(text, "bio") == "":
		d.bio = ""
		_touch()
		return {"ok": true, "reason": "ok", "message": "", "text": ""}
	var r := TF.check(text, "bio", {"own_name": own_name})
	if r.ok:
		d.bio = r.text
		_touch()
	return r

func has_unlocked(kind: String, id: String) -> bool:
	return (d.unlocked.get(kind, []) as Array).has(id)

func set_title(id: String) -> bool:
	if not has_unlocked("title", id): return false
	d.title = id
	_touch()
	return true

func set_flair(id: String) -> bool:
	if not has_unlocked("flair", id): return false
	d.flair = id
	_touch()
	return true

## Unlocks an id ("title"/"flair"). Returns true when it is new.
func unlock(kind: String, id: String) -> bool:
	if not UNLOCKS.exists(kind, id) or has_unlocked(kind, id): return false
	d.unlocked[kind].append(id)
	return true

## Facts plus the events this character has taken part in.
func with_seen(facts: Dictionary) -> Dictionary:
	var f := facts.duplicate()
	var ev: Dictionary = (f.get("events", {}) as Dictionary).duplicate()
	for k in d.seen.events: ev[k] = true
	f["events"] = ev
	return f

## Fallback (no Codex): evaluates every rule against `facts`; returns [{kind, id}] newly unlocked.
func refresh_unlocks(facts: Dictionary) -> Array:
	var f := with_seen(facts)
	var out := []
	for kind in ["title", "flair"]:
		for id in UNLOCKS.met(kind, f):
			if unlock(kind, id): out.append({"kind": kind, "id": id})
	return out

func note_event(id: String, unix: int) -> void:
	if not d.seen.events.has(id): d.seen.events[id] = unix

# ------------------------------------------------------------------ gallery
func photo_count() -> int: return (d.photos.items as Dictionary).size()

func published_count() -> int:
	var n := 0
	for id in d.photos.items:
		if d.photos.items[id].get("pub", false): n += 1
	return n

func is_full() -> bool: return photo_count() >= private_cap

func photo(id: String) -> Dictionary: return d.photos.items.get(id, {})

## Newest first. Each entry is a copy with "id".
func photos(published_only := false) -> Array:
	var out := []
	var order: Array = d.photos.order
	for i in range(order.size() - 1, -1, -1):
		var id: String = order[i]
		var e: Dictionary = d.photos.items.get(id, {})
		if e.is_empty() or (published_only and not e.get("pub", false)): continue
		var c := e.duplicate()
		c["id"] = id
		out.append(c)
	return out

func path_of(id: String, kind: String = "full") -> String:
	return "%s/%s%s.%s" % [dir, id, "_t" if kind == "thumb" else "", String(photo(id).get("ext", "webp"))]

## Adds a capture: encodes full + thumbnail, writes both files, records the entry. {ok, id, reason, message}
func add_photo(img: Image, unix: int) -> Dictionary:
	if img == null or img.is_empty(): return {"ok": false, "reason": "invalid", "message": "That photo didn't come out."}
	if is_full():
		return {"ok": false, "reason": "gallery_full",
			"message": "Your gallery is full (%d photos). Delete a few to make room for new ones." % private_cap}
	var enc := PHOTOS.encode(img)
	if enc.is_empty(): return {"ok": false, "reason": "invalid", "message": "That photo couldn't be saved."}
	DirAccess.make_dir_recursive_absolute(dir)
	d.photos.seq = int(d.photos.seq) + 1
	var id := "p%d_%d" % [unix, int(d.photos.seq)]
	var e := {"t": unix, "w": enc.w, "h": enc.h, "cap": "", "pub": false, "pub_t": 0, "ext": enc.ext,
		"bytes": (enc.full as PackedByteArray).size()}
	d.photos.items[id] = e
	if not _write(path_of(id, "full"), enc.full) or not _write(path_of(id, "thumb"), enc.thumb):
		d.photos.items.erase(id)
		DirAccess.remove_absolute(path_of(id, "full"))
		return {"ok": false, "reason": "io", "message": "That photo couldn't be saved."}
	d.photos.order.append(id)
	return {"ok": true, "id": id, "reason": "ok", "message": ""}

func publish(id: String, on: bool, unix: int = 0) -> Dictionary:
	var e := photo(id)
	if e.is_empty(): return {"ok": false, "reason": "missing", "message": "That photo is gone."}
	if bool(e.get("pub", false)) == on: return {"ok": true, "reason": "ok", "message": ""}
	if on and published_count() >= PUBLIC_CAP:
		return {"ok": false, "reason": "public_full",
			"message": "Your public gallery is full (%d photos). Unpublish one to make room." % PUBLIC_CAP}
	e["pub"] = on
	e["pub_t"] = unix if on else 0
	_touch()
	return {"ok": true, "reason": "ok", "message": ""}

func delete_photo(id: String) -> bool:
	var e := photo(id)
	if e.is_empty(): return false
	DirAccess.remove_absolute(path_of(id, "full"))
	DirAccess.remove_absolute(path_of(id, "thumb"))
	d.photos.items.erase(id)
	d.photos.order.erase(id)
	if e.get("pub", false): _touch()
	return true

func set_caption(id: String, text: String, own_name: String = "") -> Dictionary:
	var e := photo(id)
	if e.is_empty(): return {"ok": false, "reason": "missing", "message": "That photo is gone."}
	if TF.clean(text, "caption") == "":
		e["cap"] = ""
		if e.get("pub", false): _touch()
		return {"ok": true, "reason": "ok", "message": "", "text": ""}
	var r := TF.check(text, "caption", {"own_name": own_name})
	if r.ok:
		e["cap"] = r.text
		if e.get("pub", false): _touch()
	return r

## Bytes of a photo file (owner side). Published-only when `published_only`.
func photo_bytes(id: String, kind: String, published_only := true) -> PackedByteArray:
	var e := photo(id)
	if e.is_empty() or (published_only and not e.get("pub", false)): return PackedByteArray()
	var p := path_of(id, kind)
	if not FileAccess.file_exists(p): return PackedByteArray()
	return FileAccess.get_file_as_bytes(p)

func load_texture(id: String, kind: String = "thumb") -> Texture2D:
	return PHOTOS.texture_from(photo_bytes(id, kind, false))

static func _write(path: String, bytes: PackedByteArray) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return false
	f.store_buffer(bytes)
	f.close()
	return true

# ------------------------------------------------------------------ public card
## What other players see. skills = {skill: level}. Never contains files, private photos or unlock internals.
func public_card(char_name: String, skills: Dictionary, title: String = "", flair: String = "") -> Dictionary:
	var pub := []
	for e in photos(true):
		pub.append({"id": e.id, "cap": String(e.get("cap", "")), "t": int(e.get("t", 0)), "w": int(e.get("w", 0)), "h": int(e.get("h", 0))})
	var total := 0
	for k in skills: total += int(skills[k])
	return {"v": VERSION, "name": char_name, "title": title if title != "" else d.title, "flair": flair if flair != "" else d.flair, "bio": d.bio,
		"skills": skills.duplicate(), "total": total, "photos": pub, "rev": int(d.rev)}

## Host / server side: makes an incoming card safe (types, lengths, caps, moderation). Returns {} when unusable.
static func sanitize_card(c: Dictionary, char_name: String) -> Dictionary:
	if not (c is Dictionary): return {}
	var out := {"v": VERSION, "name": char_name, "rev": int(c.get("rev", 0))}
	var t := String(c.get("title", "")).left(64)
	out["title"] = t if UNLOCKS.exists("title", t) else UNLOCKS.default_id("title")
	var f := String(c.get("flair", "")).left(64)
	out["flair"] = f if UNLOCKS.exists("flair", f) else UNLOCKS.default_id("flair")
	var bio := String(c.get("bio", "")).left(BIO_MAX + 20)
	out["bio"] = ""
	if bio != "":
		var r := TF.check(bio, "bio", {"own_name": char_name})
		out["bio"] = r.text if r.ok else ""
		if not r.ok: out["bio_rejected"] = String(r.reason)
	var sk := {}
	var src = c.get("skills", {})
	if src is Dictionary:
		for k in src:
			if sk.size() >= 24: break
			sk[String(k).left(24)] = clampi(int(src[k]), 0, 999)
	out["skills"] = sk
	var total := 0
	for k in sk: total += int(sk[k])
	out["total"] = total
	var ph := []
	var srcp = c.get("photos", [])
	if srcp is Array:
		for e in srcp:
			if ph.size() >= PUBLIC_CAP: break
			if not (e is Dictionary): continue
			var id := String(e.get("id", ""))
			if not _valid_id(id): continue
			var cap := String(e.get("cap", "")).left(CAPTION_MAX + 10)
			if cap != "":
				var r := TF.check(cap, "caption", {"own_name": char_name})
				cap = r.text if r.ok else ""
			ph.append({"id": id, "cap": cap, "t": int(e.get("t", 0)), "w": clampi(int(e.get("w", 0)), 0, 8192),
				"h": clampi(int(e.get("h", 0)), 0, 8192)})
	out["photos"] = ph
	return out

static func _valid_id(id: String) -> bool:
	if id.length() < 2 or id.length() > 40 or not id.begins_with("p"): return false
	for ch in id:
		if not ((ch >= "0" and ch <= "9") or (ch >= "a" and ch <= "z") or ch == "_"): return false
	return true

## Compact nameplate tag (broadcast to everyone; full cards are fetched on inspect).
static func tag_of(card: Dictionary) -> Dictionary:
	return {"title": String(card.get("title", "")), "flair": String(card.get("flair", "")), "rev": int(card.get("rev", 0))}
