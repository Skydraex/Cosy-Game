extends Node
## Progression (SPEC v24): Unlock Codex + Accomplishments logic, rewards -> codex locks, tiers, save/load, hooks, UI smoke.
##   tools/godot.sh --headless res://tests/progression_test.tscn      exit 0 = all passed

var _pass := 0
var _fail := 0
const NAME := "zz_progression_test"

func ok(c: bool, what: String) -> void:
	if c: _pass += 1
	else:
		_fail += 1
		print("[prog] FAIL ", what)

func _ready() -> void:
	await get_tree().process_frame
	GameState.profile = {"name": NAME, "appearance": {}}
	Inventory.from_dict({})
	Codex.ensure_loaded()

	# ---------------------------------------------------------------- data integrity
	var ids := {}
	var stats: Dictionary = Accomplishments.data().stats
	var secs := {}
	for s in Accomplishments.sections(): secs[String(s.id)] = true
	for a in Accomplishments.all():
		ok(not ids.has(a.id), "unique accomplishment id %s" % a.id)
		ids[a.id] = true
		ok(stats.has(a.stat), "stat %s of %s is declared" % [a.stat, a.id])
		ok(secs.has(a.section), "section %s of %s exists" % [a.section, a.id])
		for r in a.rewards:
			ok(Codex.has(String(r)), "reward %s of %s is in the codex" % [r, a.id])
	for cat in Codex.CATEGORIES:
		ok(Codex.entries(cat).size() > 0, "codex has %s entries" % cat)
	ok(Codex.is_unlocked("title_newcomer") and Codex.is_unlocked("flair_plain"), "defaults unlocked")
	ok(Codex.equipped("title") == "title_newcomer", "default title worn")
	ok(ItemDB.has("wallpaper_rippling_reeds") and ItemDB.get_item("floor_woodland_moss").get("decor", false), "surfaces registered as decor items")
	ok(Codex.entries("", "timber").size() >= 1, "search finds Timberheart")
	ok(Codex.entries("title", "zzqq").is_empty(), "search miss is empty")

	# ---------------------------------------------------------------- tiers + rewards -> codex
	ok(not Codex.is_unlocked("title_timberheart"), "Timberheart starts locked")
	ok(not Codex.equip("title_timberheart"), "can't equip a locked title")
	var got := Accomplishments.report("trees_cut", 99)
	ok(got == ["first_tree"], "99 trees completes only the first (got %s)" % [got])
	ok(not Accomplishments.is_done("trees_cut_100"), "100 tier not yet")
	got = Accomplishments.report("trees_cut", 1)
	ok(got == ["trees_cut_100"], "the 100th tree crosses 100 exactly")
	ok(Codex.is_unlocked("title_woodcutter"), "Woodcutter title unlocked by the 100 tier")
	got = Accomplishments.report("trees_cut", 4900)
	ok(got == ["trees_cut_1000", "trees_cut_5000"], "one big report crosses two tiers in order (got %s)" % [got])
	ok(Accomplishments.value("trees_cut") == 5000, "counter is 5000")
	ok(not Accomplishments.is_done("trees_cut_10000"), "10,000 not yet")
	ok(Codex.is_unlocked("title_timberheart") and Codex.is_unlocked("flair_bark_ring") and Codex.is_unlocked("floor_woodland_moss"),
		"5000 tier rewards unlocked in the codex")
	ok(Inventory.count("floor_woodland_moss") == 1, "floor reward granted once (no Decor Storage node in the test -> bag)")
	ok(Codex.unlocked_at("title_timberheart") > 1700000000, "unlock has a real unix timestamp")
	ok(Accomplishments.done_at("trees_cut_5000") > 1700000000, "completion has a real unix timestamp")
	ok(Accomplishments.recent()[0] == "trees_cut_5000", "most recent first")
	ok(Accomplishments.report("trees_cut", 0).is_empty(), "zero qty is a no-op")
	ok(Accomplishments.reconcile().is_empty(), "reconcile finds nothing extra")
	ok(Codex.equip("title_timberheart") and Codex.title_text() == "Timberheart", "equip Timberheart")
	ok(Codex.equip("flair_bark_ring") and Codex.equipped("flair") == "flair_bark_ring", "equip flair")
	ok(not Codex.unlock("title_timberheart"), "unlocking twice is a no-op")
	ok(Inventory.count("floor_woodland_moss") == 1, "item not granted twice")
	ok(Accomplishments.progress("trees_cut_10000") == 0.5, "progress 5000/10000 = 0.5")
	ok(Accomplishments.next_tier("trees_cut").get("id", "") == "trees_cut_10000", "next tier")
	var sig := [0]
	var cb := func(_id): sig[0] += 1
	Accomplishments.bus().completed.connect(cb)
	Accomplishments.report("fish_caught", 100)
	ok(sig[0] == 2, "fish 100 fires first + 100 (%d)" % sig[0])
	ok(Codex.is_unlocked("aquarium_tabletop"), "aquarium reward unlocked")
	Accomplishments.bus().completed.disconnect(cb)

	# ---------------------------------------------------------------- manager hooks
	var root := Node.new()
	root.name = "WorldRootFake"
	add_child(root)
	var fishing := Node.new()
	fishing.name = "Fishing"
	fishing.add_user_signal("fish_landed", [{"name": "info", "type": TYPE_DICTIONARY}])
	root.add_child(fishing)
	var farm := Node.new()
	farm.name = "Farm"
	farm.add_user_signal("crop_harvested", [{"name": "c", "type": TYPE_STRING}, {"name": "q", "type": TYPE_INT}])
	root.add_child(farm)
	var mgr := ProgressionManager.new()
	mgr.name = "Progression"
	root.add_child(mgr)
	var f0 := Accomplishments.value("fish_caught")
	fishing.emit_signal("fish_landed", {"id": "koi", "stars": 4, "in_pool": true})
	ok(Accomplishments.value("fish_caught") == f0 + 1 and Accomplishments.value("epic_fish") == 1 and Accomplishments.value("pool_fish") == 1,
		"fish_landed hook counts fish, epic and pool")
	ok(Accomplishments.is_done("first_epic_fish") and Codex.is_unlocked("title_ember_angler"), "first epic fish -> Ember Angler")
	farm.emit_signal("crop_harvested", "carrot", 3)
	ok(Accomplishments.value("crops_harvested") == 3, "harvest hook counts qty")
	mgr.on_loot({"skill": "mining", "rares": ["sapphire"], "items": []}, true)
	mgr.on_loot({"skill": "mining", "rares": [], "items": []}, false)
	ok(Accomplishments.value("ore_mined") == 1 and Accomplishments.value("rare_resources") == 1, "loot hook: own share counts, party copy doesn't")
	ok(Codex.is_unlocked("title_lucky_finder"), "first rare -> Lucky Finder")
	# v30 emote rewards
	ok(Codex.has("emote_peace") and Codex.get_entry("emote_peace").get("accomplishment", "") == "photos_taken_10", "emote rewards linked to accomplishments")
	ok(Codex.is_unlocked("emote_st_sparkle"), "first rare also unlocks the sparkle sticker")
	ok(not Codex.is_unlocked("emote_bow"), "bow starts locked")
	var gifts := Node.new()
	gifts.name = "NPCs"
	gifts.add_user_signal("gift_given", [{"name": "n", "type": TYPE_STRING}, {"name": "i", "type": TYPE_STRING}, {"name": "r", "type": TYPE_STRING}])
	root.add_child(gifts)
	mgr._hook_all()
	for i in 10: gifts.emit_signal("gift_given", "mayor", "apple", "like")
	ok(Codex.is_unlocked("emote_heart"), "10 gifts -> Heart Hands emote")
	mgr.report("bundles_done", 1)
	ok(Codex.is_unlocked("emote_bow"), "first bundle -> Bow")
	mgr.report("festivals_joined", 5)
	ok(Codex.is_unlocked("emote_cute") and Codex.is_unlocked("emote_dance"), "festivals -> Cute + Dance")
	# bulk speed: 10k reports must be cheap
	var t0 := Time.get_ticks_usec()
	for i in 10000: Accomplishments.report("bugs_caught", 1)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	print("[prog] 10000 reports: %.1f ms" % ms)
	ok(ms < 400.0, "10k reports under 400 ms (%.1f)" % ms)
	ok(Accomplishments.is_done("bugs_caught_10000"), "bug ladder complete")

	# ---------------------------------------------------------------- save / load round trip
	var before_c: Dictionary = (Accomplishments.state().counters as Dictionary).duplicate(true)
	var before_d: Array = (Accomplishments.state().done as Dictionary).keys()
	GameState.save_character()
	GameState.profile = {"name": "", "appearance": {}}
	ok(Accomplishments.value("trees_cut") == 0 and not Codex.is_unlocked("title_timberheart"), "blank profile is blank")
	ok(GameState.load_character(NAME), "character loads")
	ok(Accomplishments.value("trees_cut") == 5000, "counter survives save/load")
	var after_c: Dictionary = Accomplishments.state().counters
	var same := true
	for k in before_c:
		if int(after_c.get(k, -1)) != int(before_c[k]): same = false
	ok(same, "all counters identical after load")
	ok((Accomplishments.state().done as Dictionary).size() == before_d.size(), "done set identical after load")
	ok(Codex.is_unlocked("title_timberheart") and Codex.equipped("title") == "title_timberheart", "codex unlock + equip survive")
	ok(Accomplishments.report("trees_cut", 5000) == ["trees_cut_10000"], "counting continues after load")
	GameState.delete_character(NAME)

	# ---------------------------------------------------------------- UI smoke
	var cv := CodexView.new()
	cv.size = Vector2(1000, 600)
	add_child(cv)
	var av := AccomplishmentsView.new()
	add_child(av)
	await get_tree().process_frame
	await get_tree().process_frame
	ok(cv._cells.size() == Codex.entries().size(), "codex grid shows every entry (%d)" % cv._cells.size())
	cv.set_category("title")
	ok(cv._cells.size() == Codex.entries("title").size(), "category filter")
	var locked := 0
	for c in cv._cells:
		if not c.unlocked: locked += 1
	ok(locked > 0 and locked < cv._cells.size(), "mix of locked and unlocked titles")
	cv._search.text = "angler"
	cv._rebuild()
	ok(cv._cells.size() >= 2, "search 'angler' finds titles")
	ok(CodexCell.tooltip_for(Codex.get_entry("title_tidecaller"), false, false) is Control, "tooltip builds")
	av.set_section("woodcutting")
	ok(av._body.get_child_count() >= 3, "accomplishment section renders rows")
	cv.queue_free()
	av.queue_free()
	root.queue_free()
	print("[prog] passed=%d failed=%d" % [_pass, _fail])
	get_tree().quit(1 if _fail else 0)
