extends Node
## Unit test for src/social/text_filter.gd (SPEC v22 moderation).
##   tools/godot.sh --headless res://tests/social_text_filter_test.tscn
## Blocked-term samples are BUILT from the data file at run time (obfuscated in many ways), so no offensive word is
## written in this test. The normalisation path is also tested with an innocuous made-up term ("bramblecake").

const TF := preload("res://src/social/text_filter.gd")

var fails := 0
var checks := 0
const OWN := "Pip Applewhistle"

func expect(text: String, ctx: String, want_ok: bool, want_reason: String = "", show := true) -> void:
	checks += 1
	var r: Dictionary = TF.check(text, ctx, {"own_name": OWN})
	var good: bool = bool(r.ok) == want_ok and (want_reason == "" or String(r.reason) == want_reason \
		or (want_reason.ends_with("*") and String(r.reason).begins_with(want_reason.trim_suffix("*"))))
	if not good:
		fails += 1
		print("  FAIL [%s] want %s %s got %s (%s): %s" % [ctx, "ok" if want_ok else "blocked", want_reason, r.reason,
			r.message, text if show else "<generated sample>"])

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	# ---------------------------------------------------------------- allowed cozy text (low false positives)
	var allowed := [
		"Catching fish at the lake every morning! 10/10 would recommend.",
		"I love spicy pumpkin soup and a cup of tea by the fire.",
		"Scunthorpe pie enthusiast and part-time bug catcher.",
		"I have 1000000 coins lol",
		"Level 12 angler, 3 cats, 2 dogs and one very grumpy goose.",
		"Soooo cozy in here",
		"hahahaha that's so cute",
		"I live in my little cottage by the river.",
		"I'm from the valley, born and raised under the old oak.",
		"My name is Pip and I grow the best carrots.",
		"Pip Applewhistle here! Come say hi at the plaza.",
		"2023-2024 harvest champion",
		"Rated 5/5 stars by the ducks.",
		"Took 12 photos by the road at sunset.",
		"Meet me @ the fountain after the festival!",
		"Best fishing time: 10:30pm on a clear night.",
		"Top 3 fish: carp, trout, pike.",
		"<3 my friends and my farm",
		"I'm Very Sleepy today.",
		"HELLO friends! Welcome to my farm.",
		"Pip is always tardy for the lantern night.",
		"Doctor Who fan, the TARDIS is basically my house.",
		"I live in hope that the rare koi bites today.",
		"Collecting all 120 bugs. 87 down, 33 to go!",
		"Summer 2024: 5 giant pumpkins grown.",
		"Ask me about my 2 favourite fishing spots in grid DJ.",
		"I walk 3 miles a day around the valley.",
		"A Japan-inspired garden with koi and maples.",
		"This bio has some line breaks.\nSecond line here.\nThird.",
		"Fav colours: sage & cream ~ cottagecore forever ~",
		"Gardening, baking bread, and night fishing under the stars.",
		"Rainy days are the best days for crafting.",
	]
	for s in allowed: expect(s, "bio", true)
	for s in ["Pip Applewhistle", "Ember Bright", "Hazel", "Moss & Fern"]: expect(s, "name", true)
	for s in ["Lantern Night Look", "Rainy Day Fit", "Sunday Best 2"]: expect(s, "outfit", true)
	for s in ["Golden hour at the pond", "Me and Mira at the festival!", "First koi :)"]: expect(s, "caption", true)

	# ---------------------------------------------------------------- personal details
	var personal := [
		["Text me on 07700 900123", "personal_*"], ["+44 7700 900123", "personal_phone"],
		["(555) 123-4567 anytime", "personal_phone"], ["call 555-1234", "personal_phone"],
		["five five five one two three four", "personal_phone"],
		["email me: pip.cozy@mail.com", "personal_email"], ["pipcozy at mailbox dot com", "personal_email"],
		["pipcozy (at) mailbox (dot) com", "personal_email"],
		["visit www.example.org", "personal_link"], ["https://example.com/me", "personal_link"],
		["my blog is cozyfarm.net", "personal_link"], ["cozyfarm dot com", "personal_link"],
		["follow @cozypip for more", "personal_handle"], ["add me on discord!", "personal_handle"],
		["discord: cozypip", "personal_handle"], ["insta: cozy.pip", "personal_handle"],
		["my number is secret lol", "personal_handle"], ["cozypip#1234", "personal_handle"],
		["My postcode is SN15 1AB", "personal_postcode"], ["zip code 90210", "personal_postcode"],
		["Springfield, IL 62704", "personal_postcode"], ["sw1a 1aa", "personal_postcode"],
		["I live at 12 Willow Road", "personal_*"], ["42 Acacia Avenue is home", "personal_address"],
		["12 elm street", "personal_address"], ["7 Rosemary Close, come visit", "personal_address"],
		["my home address is far away", "personal_address"],
		["My name is John Smith", "personal_name"], ["Hi, I'm Sarah Jones!", "personal_name"],
		["my real name is a secret", "personal_name"], ["Name: Robert", "personal_name"],
		["I live in Manchester", "personal_location"], ["im from london", "personal_location"],
		["I'm 14 years old", "personal_age"], ["age: 12", "personal_age"], ["born in 2011", "personal_age"],
		["I am 9 yo", "personal_age"],
	]
	for p in personal: expect(p[0], "bio", false, p[1])
	expect("Pip 07700900123", "name", false, "personal_phone")
	expect("Find me @cozypip", "caption", false, "personal_handle")
	expect("12 Elm Street", "outfit", false, "personal_address")

	# ---------------------------------------------------------------- spam
	for s in ["aaaaaaaaaaaaa so cozy", "wow!!!!!!!!!!!!!", "buy buy buy buy buy buy", "lolololololololololol",
			"THIS IS MY FARM COME AND VISIT IT RIGHT NOW PLEASE"]:
		expect(s, "bio", false, "spam_*")

	# ---------------------------------------------------------------- limits / cleaning
	expect("", "bio", false, "empty")
	expect("   \n  ", "bio", false, "empty")
	expect("x".repeat(301), "bio", false, "too_long")
	expect("A name that is far too long", "name", false, "too_long")
	expect("one\ntwo\nthree\nfour\nfive\nsix\nseven", "bio", false, "too_many_lines")
	checks += 1
	var c := TF.clean("hi\u200b there\u202e  friend\n\n\n\nbye", "bio")
	if c != "hi there friend\n\nbye":
		fails += 1
		print("  FAIL clean -> %s" % c.c_escape())

	# ---------------------------------------------------------------- normalisation path with an innocuous term
	TF.set_extra_terms(["bramblecake"])
	for s in ["bramblecake", "Br4mbl3c4k3", "b r a m b l e c a k e", "b.r.a.m.b.l.e.c.a.k.e", "bramble-cake",
			"bramble cake", "brаmblecаke", "braaaamblecaaaake", "ｂｒａｍｂｌｅｃａｋｅ", "bramble\u200bcake",
			"𝐛𝐫𝐚𝐦𝐛𝐥𝐞𝐜𝐚𝐤𝐞", "BRAMBLECAKES", "ⓑⓡⓐⓜⓑⓛⓔⓒⓐⓚⓔ", "brámblécáké", "8r4m8l3 c4k3"]:
		expect("so " + s + " today", "bio", false, "slur")
	for s in ["brambles and cakes", "a bramble, a cake", "blackberry bramble jam cake"]:
		expect(s, "bio", true)
	TF.set_extra_terms([])
	expect("bramblecake", "bio", true)

	# ---------------------------------------------------------------- the real list, obfuscated from data
	var n_terms := 0
	for e in TF.data_terms():
		var w: String = e.t
		n_terms += 1
		for v in _variants(w, e.m == "any"):
			expect("you are a %s ok" % v, "bio", false, "slur", false)
	for ph in TF.data_phrases():
		expect(ph, "bio", false, "slur", false)
		expect(_leet(ph).to_upper(), "bio", false, "slur", false)
		expect(ph.replace(" ", ""), "bio", false, "slur", false)
	expect("1488", "bio", false, "slur", false)
	print("[filter] blocklist terms=%d phrases=%d" % [n_terms, TF.data_phrases().size()])

	# speed: a full-length bio should be quick
	var t1 := Time.get_ticks_msec()
	for i in 50: TF.check("Catching fish at the lake every morning! ".repeat(7).left(300), "bio")
	var per := float(Time.get_ticks_msec() - t1) / 50.0
	print("[filter] %.2f ms per 300-char bio" % per)
	checks += 1
	if per > 25.0:
		fails += 1
		print("  FAIL slow filter")
	print("[filter] checks=%d fails=%d (%d ms)" % [checks, fails, Time.get_ticks_msec() - t0])
	print("RESULT fails=%d" % fails)
	get_tree().quit(1 if fails else 0)

func _leet(w: String) -> String:
	return w.replace("a", "4").replace("e", "3").replace("i", "1").replace("o", "0").replace("s", "5").replace("t", "7")

func _variants(w: String, anywhere: bool) -> Array:
	var out := [w, w.capitalize(), w.to_upper(), _leet(w), " ".join(w.split("")), ".".join(w.split("")),
		w.left(1) + w.substr(1, 1).repeat(4) + w.substr(2), w + "s",
		w.replace("a", "а").replace("e", "е").replace("o", "о").replace("c", "с").replace("p", "р"),
		"\u200b".join(w.split(""))]
	var fw := ""
	for ch in w: fw += String.chr(ch.unicode_at(0) + 0xFEE0) if ch >= "a" and ch <= "z" else ch
	out.append(fw)
	if anywhere and w.length() >= 6:
		out.append(w.left(3) + " " + w.substr(3))
		out.append(w.left(3) + "-" + w.substr(3))
	return out
