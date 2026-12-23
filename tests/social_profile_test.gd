extends Node
## Logic tests for SPEC v22 profiles (src/social/profile): data model save/load round trip, gallery caps
## (publish / unpublish / delete), photo encoding, host-side card sanitising, titles/flairs unlock rules (own store and
## the v24 Codex bridge when present), nameplate decoration.
##   tools/godot.sh --headless res://tests/social_profile_test.tscn

const STORE := preload("res://src/social/profile/profile_store.gd")
const UNLOCKS := preload("res://src/social/profile/profile_unlocks.gd")
const PHOTOS := preload("res://src/social/profile/profile_photos.gd")
const DIRECTORY := preload("res://src/social/profile/profile_directory.gd")
const ART := preload("res://src/social/profile/flair_art.gd")
const PLATE := preload("res://src/social/profile/profile_nameplate.gd")

const DIR := "user://test_gallery/ProfileTester"
var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)

func _img(i: int, w := 640, h := 360) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color.from_hsv(fmod(i * 0.137, 1.0), 0.5, 0.8))
	img.fill_rect(Rect2i(w / 4, h / 4, w / 2, h / 2), Color(1, 1, 1))
	return img

func _wipe(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files(): d.remove(f)

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	_wipe(DIR)
	UNLOCKS.use_codex = false
	_test_store()
	_test_caps()
	_test_sanitize()
	_test_unlocks()
	_test_codex_bridge()
	await _test_art()
	_wipe(DIR)
	print("[profile] checks=%d fails=%d (%d ms)" % [checks, fails, Time.get_ticks_msec() - t0])
	print("RESULT fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

# ------------------------------------------------------------------ save/load round trip
func _test_store() -> void:
	var d := {}
	var s = STORE.new(d, DIR)
	ok(d.title == UNLOCKS.default_id("title") and d.flair == UNLOCKS.default_id("flair"), "defaults equipped")
	ok(s.has_unlocked("title", "title_seedling") and s.has_unlocked("flair", "flair_little_leaf"), "starter unlocks")
	ok(s.set_bio("Night fishing and pumpkin pie. Come visit my plot!", "Pip").ok, "bio ok")
	var bad: Dictionary = s.set_bio("call me 07700 900123", "Pip")
	ok(not bad.ok and bad.reason == "personal_phone", "bio phone blocked")
	ok(d.bio.begins_with("Night fishing"), "blocked bio leaves the old one")
	ok(s.set_title("title_cozy_soul") and not s.set_title("title_hearthkeeper"), "title must be unlocked")
	ok(s.set_flair("flair_hearth_glow"), "flair")
	var r: Dictionary = s.add_photo(_img(1), 1766500000)
	ok(r.ok, "add photo")
	var id: String = r.id
	ok(FileAccess.file_exists(s.path_of(id, "full")) and FileAccess.file_exists(s.path_of(id, "thumb")), "files written")
	var full := FileAccess.get_file_as_bytes(s.path_of(id, "full"))
	var thumb := FileAccess.get_file_as_bytes(s.path_of(id, "thumb"))
	ok(full.size() > 0 and thumb.size() > 0 and thumb.size() < full.size(), "thumb smaller than full (%d < %d)" % [thumb.size(), full.size()])
	ok(PHOTOS.image_from(full) != null and PHOTOS.image_from(full).get_width() == 640, "full decodes")
	ok(PHOTOS.image_from(thumb).get_width() == PHOTOS.THUMB_W, "thumb width")
	var big = PHOTOS.encode(_img(2, 1920, 1080))
	ok(big.w == PHOTOS.FULL_W and big.h == 900 and (big.full as PackedByteArray).size() < PHOTOS.FULL_MAX_BYTES, "1080p downscaled + compressed (%d B)" % (big.full as PackedByteArray).size())
	ok(s.set_caption(id, "First koi of the season").ok, "caption")
	ok(not s.set_caption(id, "visit www.example.com").ok, "caption link blocked")
	ok(s.publish(id, true, 1766500100).ok, "publish")
	# JSON round trip (the character file is JSON)
	var json := JSON.stringify({"profile": {"social_profile": d}})
	var back: Dictionary = JSON.parse_string(json).profile.social_profile
	var s2 = STORE.new(back, DIR)
	ok(back.bio == d.bio and back.title == "title_cozy_soul" and back.flair == "flair_hearth_glow", "round trip fields")
	ok(s2.photo_count() == 1 and s2.published_count() == 1, "round trip photos")
	ok(String(s2.photo(id).cap) == "First koi of the season", "round trip caption")
	ok(s2.photo_bytes(id, "thumb").size() == thumb.size(), "round trip files")
	var card: Dictionary = s2.public_card("Pip", {"fishing": 12, "farming": 3})
	ok(card.total == 15 and (card.photos as Array).size() == 1 and card.photos[0].id == id, "public card")
	ok(not card.has("unlocked") and not card.has("seen"), "card has no private internals")
	# crash between file and index: index entry missing its order slot is repaired
	back.photos.order.clear()
	STORE.new(back, DIR)
	ok(back.photos.order == [id], "order repaired")
	ok(s2.delete_photo(id) and not FileAccess.file_exists(s2.path_of(id, "full")), "delete removes files")

# ------------------------------------------------------------------ caps
func _test_caps() -> void:
	_wipe(DIR)
	var d := {}
	var s = STORE.new(d, DIR)
	s.private_cap = 6
	var ids := []
	for i in 6:
		var r: Dictionary = s.add_photo(_img(i, 96, 54), 1766500000 + i)
		ok(r.ok, "add %d" % i)
		ids.append(r.id)
	var full: Dictionary = s.add_photo(_img(9, 96, 54), 1766500099)
	ok(not full.ok and full.reason == "gallery_full" and String(full.message).contains("full"), "private cap message")
	ok(s.delete_photo(ids[0]), "delete frees a slot")
	ok(s.add_photo(_img(10, 96, 54), 1766500200).ok, "add after delete")
	# public cap: fake a large published index (no need to encode 100 files)
	s.private_cap = 300
	for i in STORE.PUBLIC_CAP - 1:
		d.photos.items["pfake_%d" % i] = {"t": 1, "w": 1, "h": 1, "cap": "", "pub": true, "pub_t": 1}
		d.photos.order.append("pfake_%d" % i)
	ok(s.publish(ids[1], true).ok and s.published_count() == STORE.PUBLIC_CAP, "publish up to the cap")
	var over: Dictionary = s.publish(ids[2], true)
	ok(not over.ok and over.reason == "public_full" and String(over.message).contains("Unpublish"), "public cap message")
	ok(s.publish(ids[1], false).ok and s.publish(ids[2], true).ok, "unpublish frees a public slot")
	ok(s.photos(true).size() == STORE.PUBLIC_CAP and s.photos(false).size() == s.photo_count(), "lists")
	ok(s.photo_bytes(ids[1], "thumb", true).is_empty() and not s.photo_bytes(ids[2], "thumb", true).is_empty(),
		"only published photos are served")
	var card: Dictionary = s.public_card("Pip", {})
	ok((card.photos as Array).size() == STORE.PUBLIC_CAP, "card lists the public photos")
	ok(s.photos(false)[0].t >= s.photos(false)[1].t, "newest first")
	_wipe(DIR)

# ------------------------------------------------------------------ host-side sanitising
func _test_sanitize() -> void:
	var raw := {"title": "title_not_real", "flair": "flair_little_leaf", "bio": "text me 07700 900123",
		"skills": {"fishing": 9999, "x": -3}, "photos": [{"id": "../../etc", "cap": "hi"}, {"id": "p1_2", "cap": "follow @me", "w": 99999}],
		"rev": 4, "secret": "nope"}
	var c := STORE.sanitize_card(raw, "Mira")
	ok(c.name == "Mira" and c.title == UNLOCKS.default_id("title") and c.flair == "flair_little_leaf", "ids validated")
	ok(c.bio == "" and c.get("bio_rejected", "") == "personal_phone", "host re-moderates bio")
	ok(c.skills.fishing == 999 and c.skills.x == 0, "skills clamped")
	ok((c.photos as Array).size() == 1 and c.photos[0].id == "p1_2" and c.photos[0].cap == "" and c.photos[0].w == 8192, "photos cleaned")
	ok(not c.has("secret"), "unknown keys dropped")
	var dir = DIRECTORY.new()
	var tag: Dictionary = dir.put("Mira", c)
	ok(tag.flair == "flair_little_leaf" and dir.card("Mira").rev == 4 and dir.tags().has("Mira"), "directory")
	dir.remove("Mira")
	ok(dir.card("Mira").is_empty(), "directory remove")

# ------------------------------------------------------------------ unlock rules (own store)
func _test_unlocks() -> void:
	var d := {}
	var s = STORE.new(d, DIR)
	var none := {"skills": {}, "collection": {"": 10.0, "bug": 20.0}, "groups": {}, "events": {}}
	ok(s.refresh_unlocks(none).is_empty(), "nothing new at start")
	var f := {"skills": {"farming": 15}, "collection": {"": 55.0, "bug": 60.0}, "groups": {"g2": true}, "events": {}}
	var got := {}
	for e in s.refresh_unlocks(f): got[e.id] = true
	ok(got.has("title_bug_whisperer") and got.has("title_timberwright") and got.has("flair_moonlit"), "collection/bundle unlocks")
	ok(not got.has("title_valley_curator") and not got.has("title_hearthkeeper"), "unmet stay locked")
	s.note_event("lantern_night", 1766500000)
	got = {}
	for e in s.refresh_unlocks(f): got[e.id] = true
	ok(got.has("title_lantern_keeper") and got.has("flair_lantern_light") and got.size() == 2, "event unlocks once")
	ok(s.refresh_unlocks(f).is_empty(), "no repeats")
	ok(UNLOCKS.evaluate({"any": [{"type": "skill", "skill": "fishing", "level": 5}, {"type": "event", "id": "x"}]}, {"skills": {"fishing": 5}}), "any rule")
	ok(UNLOCKS.list("title").size() >= 6 and UNLOCKS.list("flair").size() >= 6, "6+ of each")
	var look := UNLOCKS.flair_look("flair_golden_frame")
	ok(look.plate and look.icon == "star" and not look.plain, "frame flair look")
	ok(UNLOCKS.flair_look("flair_plain").plain and UNLOCKS.title_text("title_stargazer") == "Stargazer", "plain flair / title text")

# ------------------------------------------------------------------ v24 Codex bridge
func _test_codex_bridge() -> void:
	UNLOCKS.use_codex = true
	var cx = UNLOCKS.codex()
	if cx == null:
		print("[profile] Codex not present: bridge checks skipped")
		UNLOCKS.use_codex = false
		return
	var saved: Dictionary = GameState.profile.duplicate(true)
	GameState.profile = {"name": "ProfileTester", "appearance": {}}
	ok(cx.has("title_timberwright") and cx.has("flair_moonlit"), "our entries registered in the Codex")
	ok(UNLOCKS.exists("title", "title_newcomer") and UNLOCKS.list("title").size() > 10, "Codex titles listed")
	ok(cx.unlock("title_stargazer", "event") and cx.equip("title_stargazer") and cx.equipped("title") == "title_stargazer", "unlock + equip via Codex")
	var look := UNLOCKS.flair_look("flair_ember_glow")
	ok(look.icon == "flame" and not look.plain, "Progression flair maps to an icon")
	GameState.profile = saved
	UNLOCKS.use_codex = false

# ------------------------------------------------------------------ art + nameplate
func _test_art() -> void:
	for shape in UNLOCKS.SHAPES:
		var t := ART.icon(shape)
		ok(t != null and t.get_width() == ART.SIZE, "icon " + shape)
		if t:
			var img := t.get_image()
			ok(img.get_pixel(32, 32).a > 0.5 or img.get_pixel(32, 40).a > 0.5, "icon %s has ink" % shape)
	var p := Node3D.new()
	add_child(p)
	var tag := Label3D.new()
	tag.name = "NameTag"
	tag.text = "Mira"
	tag.font_size = 64
	tag.pixel_size = 0.0045
	p.add_child(tag)
	PLATE.apply(p, {"title": "title_stargazer", "flair": "flair_golden_frame"})
	ok(tag.get_node_or_null("ProfileTitle") != null and String(tag.get_node("ProfileTitle").text).contains("Stargazer"), "title line")
	ok(tag.get_node_or_null("FlairIcon") != null and tag.get_node_or_null("FlairPlate") != null, "icon + plate")
	PLATE.apply(p, {"title": "title_newcomer", "flair": "flair_plain"})
	await get_tree().process_frame
	ok(tag.get_node_or_null("ProfileTitle") == null and tag.get_node_or_null("FlairIcon") == null, "plain removes extras")
	p.queue_free()
