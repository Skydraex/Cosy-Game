extends RefCounted
## SPEC v23 fishing finds: cozy, realistic oddities that sometimes come up on the line instead of a fish.
## Pure data + pure rolls (headless-testable). FishingManager rolls `roll(ctx, rng)` when a bite is hooked.
##
## How a find plays: the bobber dips like any bite, the "fight" is a short, easy, heavy-and-lazy reel (a boot doesn't
## fight back), then the find comes up and the character shows it (FishingShowcase custom mode: own model, own
## caption and pose timings per find), then it goes into the bag.
##
## Every number a designer may want to tune is in this file:
##   FIND_CHANCE        chance a hooked bite is a find, by where you cast (open water / pool)
##   CATEGORIES         category weights (junk, bottle, treasure, lost, seasonal)
##   FINDS              every find: category, weight, sell, recycle output, showcase pose + caption, journal text
##   BOTTLE_*           message-in-a-bottle contents (lore notes, recipe cards)
##   CHEST_*            small treasure chest contents
##   LOST_ITEMS         villagers' lost things (give it back as a gift for a small favour)
##   SEASONAL           real-calendar finds (SPEC v17, SeasonCalendar windows)
## Icons are placeholders (assets/icons/<id>.png when Props makes them): see team/inbox/props notes.

const ICON_DIR := "res://assets/icons/"

## Chance that a hooked bite is a find instead of a fish.
const FIND_CHANCE := {"water": 0.07, "pool": 0.035}
## No bait: fish ignore the empty hook a little more, so oddities snag slightly more often.
const NO_BAIT_MULT := 1.3

## Category weights (renormalised when a category has nothing to give, e.g. no season on, all lost items returned).
const CATEGORIES := {"junk": 66.0, "bottle": 12.0, "treasure": 8.0, "lost": 7.0, "seasonal": 7.0}

## id -> {cat, name, weight (inside its category), sell, desc, recycle [[item, qty], ...] per 1 find (or per `recycle_n`),
##        pose: showcase timings + badge + caption flavour, model: placeholder shape}
const FINDS := {
	# ---------------------------------------------------------------- junk (recyclable at the workbench)
	"worn_boot": {"cat": "junk", "name": "Worn Boot", "weight": 26.0, "sell": 1,
		"desc": "Somebody's left boot, soaked through. The laces are still good.",
		"recycle": [["fiber", 2]], "recycle_n": 1, "pose": {"badge": "Junk", "line": "Not quite a fish...", "times": {"lift": 0.35, "present": 0.5, "hold": 0.9, "tuck": 0.4}},
		"model": "boot"},
	"tangled_line": {"cat": "junk", "name": "Tangled Line", "weight": 24.0, "sell": 1,
		"desc": "A bird's nest of old fishing line. Patiently unpicked, it's good twine.",
		"recycle": [["fiber", 3]], "recycle_n": 1, "pose": {"badge": "Junk", "line": "What a knot!", "times": {"lift": 0.3, "present": 0.45, "hold": 0.8, "tuck": 0.35}},
		"model": "tangle"},
	"driftwood": {"cat": "junk", "name": "Driftwood", "weight": 22.0, "sell": 3,
		"desc": "Silver-grey and smooth from years in the water. Dries into a fine plank.",
		"recycle": [["plank", 1]], "recycle_n": 2, "pose": {"badge": "Driftwood", "line": "Smooth as a pebble.", "times": {"lift": 0.35, "present": 0.5, "hold": 0.9, "tuck": 0.4}},
		"model": "driftwood"},
	"rusty_can": {"cat": "junk", "name": "Rusty Can", "weight": 15.0, "sell": 1,
		"desc": "An old tin can, orange with rust. Brann can melt the iron back out of it.",
		"recycle": [["iron_ore", 1]], "recycle_n": 2, "pose": {"badge": "Junk", "line": "Tinny.", "times": {"lift": 0.3, "present": 0.45, "hold": 0.75, "tuck": 0.35}},
		"model": "can"},
	"old_bottle": {"cat": "junk", "name": "Old Bottle", "weight": 13.0, "sell": 2,
		"desc": "An empty green bottle with a chipped neck. Tumbled glass makes lovely sea glass.",
		"recycle": [["sea_glass", 1]], "recycle_n": 1, "pose": {"badge": "Junk", "line": "Empty, sadly.", "times": {"lift": 0.3, "present": 0.45, "hold": 0.8, "tuck": 0.35}},
		"model": "bottle_empty"},
	# ---------------------------------------------------------------- message in a bottle (contents rolled: note or recipe card)
	"message_bottle": {"cat": "bottle", "name": "Message in a Bottle", "weight": 1.0, "sell": 0,
		"desc": "A corked bottle with a rolled paper inside.",
		"pose": {"badge": "Message in a Bottle", "line": "There's paper inside!", "times": {"lift": 0.4, "present": 0.65, "hold": 1.3, "tuck": 0.45}},
		"model": "bottle_note", "virtual": true},
	# ---------------------------------------------------------------- treasure (contents rolled)
	"small_treasure_chest": {"cat": "treasure", "name": "Small Treasure Chest", "weight": 1.0, "sell": 0,
		"desc": "A little iron-banded chest, heavier than it looks.",
		"pose": {"badge": "Treasure!", "line": "It rattles...", "times": {"lift": 0.5, "present": 0.75, "hold": 1.6, "tuck": 0.5}, "full": true},
		"model": "chest", "virtual": true},
}

# ------------------------------------------------------------------------------ items the finds produce
## Extra items (contents of chests and bottles, recycling outputs, keepsakes). [id, name, category, sell, desc, extra]
const EXTRA_ITEMS := [
	["sea_glass", "Sea Glass", "resource", 6, "Tumbled glass, frosted and soft-edged. Crafters and bundles love it.", {}],
	["old_coin_pouch", "Pouch of Old Coins", "treasure", 0, "Waterlogged coins from long ago. Use it to count them into your purse (60 coins).", {"coins": 60, "usable": true}],
	["pearl_button", "Pearl Button", "curio", 45, "A mother-of-pearl button from a very fine coat.", {"rare_find": true}],
	["brass_compass", "Brass Compass", "curio", 90, "Its needle still finds north, slowly and with great dignity.", {"rare_find": true}],
	["lucky_penny", "Lucky Penny", "curio", 25, "Heads up, of course.", {"rare_find": true}],
	["river_pearl", "River Pearl", "curio", 140, "A small, lopsided, perfectly lovely freshwater pearl.", {"rare_find": true, "rarity": "rare"}],
	["anglers_cap", "Angler's Cap", "cosmetic", 0, "A sun-faded fishing cap with a lure pinned to the band. A wardrobe piece.", {"cosmetic": true, "wardrobe_piece": "hat_anglers_cap"}],
	["lily_hairpin", "Water-Lily Hairpin", "cosmetic", 0, "An enamel water lily on a silver pin. A wardrobe piece.", {"cosmetic": true, "wardrobe_piece": "acc_lily_hairpin"}],
	# cooked / crafted outputs of the bottle recipes
	["herb_grilled_trout", "Herb-Grilled Trout", "food", 90, "Trout grilled with sweet herbs, the way the old pier anglers liked it.", {"energy": 8}],
	["lakeside_chowder", "Lakeside Chowder", "food", 120, "A creamy potato-and-perch chowder that tastes like a cold evening by the water.", {"energy": 10}],
]

## Recipe cards: item ids "recipe_card_<recipe>". Using one teaches the recipe (GameState.profile.unlocks.recipes).
## [recipe id, station, inputs, output item, qty, level, xp, group, skill, card name, card desc]
const BOTTLE_RECIPES := [
	["fishermans_stew", "cooking", {"bass": 1, "potato": 1, "onion": 1}, "fishermans_stew", 1, 4, 20, "Meals", "cooking",
		"Recipe: Fisherman's Stew", "A water-stained card in an old angler's hand: \"Bass, potato, onion. Low and slow. Share it.\""],
	["herb_grilled_trout", "cooking", {"trout": 1, "sweet_herb": 2}, "herb_grilled_trout", 1, 3, 18, "Meals", "cooking",
		"Recipe: Herb-Grilled Trout", "\"Two sprigs of sweet herb inside, one hot flame outside. Don't poke it.\""],
	["lakeside_chowder", "cooking", {"perch": 2, "potato": 2, "onion": 1}, "lakeside_chowder", 1, 6, 30, "Meals", "cooking",
		"Recipe: Lakeside Chowder", "\"For the night the ice came early, and everyone came to the boathouse.\""],
	["sea_glass_lure", "workbench", {"sea_glass": 2, "fiber": 1, "copper_bar": 1}, "star_lure", 2, 6, 22, "Bait", "fishing",
		"Recipe: Sea-Glass Lure", "A sketch of a lure made from frosted glass. \"Flashes like a star. The big ones can't help themselves.\""],
]
## Chance a bottle holds a recipe card (only while some bottle recipe is still unlearned), else a lore note.
const BOTTLE_RECIPE_CHANCE := 0.3

## Lore notes found in bottles. Original writing for Hearthvale. [id, title, text]
const BOTTLE_NOTES := [
	["note_lantern", "A note about lanterns", "If you find this, the lanterns on the pier were lit by me tonight, all forty of them. Nobody asked. It just looked like the kind of evening that wanted it."],
	["note_heron", "A note about the heron", "The grey heron by the reeds has been there every morning for a week. I've named him Sir Reginald. He has not agreed to this."],
	["note_wish", "A wish", "I wish for a good harvest, a dry roof, and for my brother to finally admit my pie is better than his. In that order."],
	["note_boathouse", "Boathouse memories", "We used to row out from the old boathouse at dawn with a flask of tea and no plan at all. Best days I ever had. Somebody should fix that roof."],
	["note_map", "Half a map", "Torn map, half of it: a crooked river, three pines and an X drawn in a hurry. The other half is somewhere else entirely."],
	["note_frog", "Frog census", "Frog census, east pond: 14 frogs, 2 newts, 1 very large toad who I believe is in charge."],
	["note_stars", "Under the stars", "Lay on the jetty and counted falling stars until I lost count. Made the same wish every time. I think that's allowed."],
	["note_thanks", "A thank-you", "To whoever left the extra worms on the pier step: thank you. I caught my first trout. I named him too, then let him go."],
]

## Small treasure chest: coin pouches always, maybe a trinket, rarely a cosmetic.
const CHEST_POUCHES := [1, 2]               # min, max pouches (60 coins each)
const CHEST_TRINKET_CHANCE := 0.5
const CHEST_TRINKETS := {"lucky_penny": 40.0, "pearl_button": 30.0, "brass_compass": 18.0, "river_pearl": 12.0}
const CHEST_COSMETIC_CHANCE := 0.15
const CHEST_COSMETICS := ["anglers_cap", "lily_hairpin"]

## Villagers' lost things. Give it back (as a gift, from the talk menu) for a small favour: friendship, coins, a thank-you.
## Each one turns up once per character until it's returned. [id, owner npc id, name, desc, thank-you line, reward]
const LOST_ITEMS := [
	["lost_barnabys_lure", "barnaby", "Barnaby's Lucky Lure", "A hand-painted red-and-white lure with tooth marks. Barnaby at the pier will want this back.",
		"My lucky lure! Snapped off on a monster last spring. Here, these grubs are yours. Don't tell the fish.", {"friendship": 60, "items": [["glow_grub", 3]]}],
	["lost_pips_sailboat", "pip", "Pip's Toy Sailboat", "A little wooden sailboat with a handkerchief sail. It must be Pip's.",
		"You found the Explorer! She sailed away in the big wind! You can be an honorary member of the club. Honorary means you don't get a badge yet.", {"friendship": 60, "coins": 20}],
	["lost_posys_thimble", "posy", "Posy's Silver Thimble", "A silver thimble engraved with a tiny daisy. Posy at Thimble & Thread will be glad of it.",
		"My grandmother's thimble! I've been sewing with a spoon handle for weeks. Thank you, truly.", {"friendship": 60, "coins": 40}],
	["lost_rowans_rule", "rowan", "Rowan's Folding Rule", "A brass-jointed folding rule, warped a little by the water. Rowan's initials are on it.",
		"Ha! Wondered where that went. Measure twice, lose once. Thanks, friend.", {"friendship": 60, "items": [["plank", 4]]}],
	["lost_orrins_spectacles", "orrin", "Orrin's Spectacles Case", "A small velvet-lined case. Inside, round reading glasses. Orrin the librarian, surely.",
		"Oh, thank goodness. I have been reading the star charts from a great distance and a great squint.", {"friendship": 60, "coins": 40}],
	["lost_marigolds_tankard", "marigold", "Marigold's Pewter Tankard", "A dented pewter tankard stamped with a lantern. It belongs to the Snug Lantern.",
		"That's the house tankard! Somebody's been rowing with it, haven't they? First drink's on me, love.", {"friendship": 60, "coins": 30}],
	["lost_maples_tin", "maple", "Maple's Recipe Tin", "A tightly sealed tin, still dry inside, full of flour-dusted recipe cards. Maple's, from the bakery.",
		"My recipe tin! Every one of Grandma's cards, still dry. You're a treasure. Take a loaf, take two.", {"friendship": 60, "items": [["sunrise_loaf", 2]]}],
]

## Real-calendar seasonal finds (SPEC v17): only while that window is on (UTC dates via SeasonCalendar).
## [id, season id, name, desc, sell, weight]
const SEASONAL := [
	["frostlight_bauble", "winter", "Frostlight Bauble", "A hand-blown glass bauble from a Frostlight long ago, still bright under the frost.", 60, 1.0],
	["blossom_paper_boat", "spring_blossom", "Blossom Paper Boat", "A tiny paper boat full of petals. Children float them downstream in blossom season for luck.", 40, 1.0],
	["midsummer_lantern", "summer_festival", "Spent River Lantern", "A paper river lantern from Midsummer night, its candle long out. Someone made a wish on it.", 40, 1.0],
	["prize_ribbon", "harvest_fair", "Soggy Prize Ribbon", "A blue rosette from the Harvest Fair. \"Best Marrow\", it says, rather proudly.", 40, 1.0],
	["soggy_witch_hat", "halloween", "Soggy Witch Hat", "A pointed hat, very wet and slightly sad. Possibly from a broom accident.", 50, 1.0],
]
## Fallback windows if Events' SeasonCalendar is not in this build ([m1, d1, m2, d2], wraps the new year).
const SEASON_FALLBACK := {"winter": [12, 1, 1, 6], "spring_blossom": [3, 20, 4, 30], "summer_festival": [6, 21, 7, 31],
	"harvest_fair": [9, 15, 10, 15], "halloween": [10, 20, 11, 2]}

# ================================================================================== rolls (pure)
## ctx: {in_pool: bool, finds_mult: float, bait_tier: int, seasons: Array (active season ids),
##       lost_open: Array (lost item ids still findable), recipes_open: Array (bottle recipe ids not learned)}
static func find_chance(ctx: Dictionary) -> float:
	var c := float(FIND_CHANCE.pool if bool(ctx.get("in_pool", false)) else FIND_CHANCE.water)
	c *= float(ctx.get("finds_mult", 1.0))
	if int(ctx.get("bait_tier", 1)) <= 0: c *= NO_BAIT_MULT
	return clampf(c, 0.0, 0.5)

## Category weights available for this ctx (empty categories dropped).
static func category_weights(ctx: Dictionary) -> Dictionary:
	var out := CATEGORIES.duplicate()
	if (ctx.get("seasons", []) as Array).filter(func(s): return not seasonal_for(String(s)).is_empty()).is_empty():
		out.erase("seasonal")
	if (ctx.get("lost_open", []) as Array).is_empty():
		out.erase("lost")
	return out

## Roll whether this bite is a find. Returns {} for a normal fish, else a find dict (see roll_find).
static func roll(ctx: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if rng.randf() >= find_chance(ctx):
		return {}
	return roll_find(ctx, rng)

## Which find (assuming one happens). {id, cat, name, items: [[id, qty]], note_id, recipe, lost, season, pose, model}
static func roll_find(ctx: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var cat := _pick(category_weights(ctx), rng)
	match cat:
		"junk":
			var ws := {}
			for id in FINDS:
				if String(FINDS[id].cat) == "junk": ws[id] = float(FINDS[id].weight)
			var id := _pick(ws, rng)
			return _base(id, [[id, 1]])
		"bottle":
			return roll_bottle(ctx, rng)
		"treasure":
			return roll_chest(rng)
		"lost":
			var open: Array = ctx.get("lost_open", [])
			var lid := String(open[rng.randi_range(0, open.size() - 1)])
			var l := lost_item(lid)
			var d := _base("lost", [[lid, 1]])
			d.id = lid
			d.cat = "lost"
			d.name = String(l[2])
			d.lost = String(l[1])
			d.pose = {"badge": "Lost Property", "line": "This belongs to someone...", "times": {"lift": 0.4, "present": 0.6, "hold": 1.2, "tuck": 0.45}}
			d.model = "lost"
			return d
		"seasonal":
			var ws2 := {}
			for s in ctx.get("seasons", []):
				for e in seasonal_for(String(s)):
					ws2[String(e[0])] = float(e[5])
			var sid := _pick(ws2, rng)
			var e2 := seasonal_entry(sid)
			var d2 := _base("seasonal", [[sid, 1]])
			d2.id = sid
			d2.cat = "seasonal"
			d2.name = String(e2[2])
			d2.season = String(e2[1])
			d2.pose = {"badge": "Seasonal Find", "line": "A little piece of the season.", "times": {"lift": 0.4, "present": 0.6, "hold": 1.2, "tuck": 0.45}}
			d2.model = sid
			return d2
	return _base("worn_boot", [["worn_boot", 1]])

static func roll_bottle(ctx: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var open: Array = ctx.get("recipes_open", [])
	var d := _base("message_bottle", [])
	if not open.is_empty() and rng.randf() < BOTTLE_RECIPE_CHANCE:
		var rid := String(open[rng.randi_range(0, open.size() - 1)])
		d.recipe = rid
		d.items = [["recipe_card_" + rid, 1]]
		d.caption = String(bottle_recipe(rid)[9])
	else:
		var unseen: Array = ctx.get("notes_unseen", [])
		var pool: Array = unseen if not unseen.is_empty() else BOTTLE_NOTES.map(func(n): return n[0])
		var nid := String(pool[rng.randi_range(0, pool.size() - 1)])
		d.note_id = nid
		d.items = [["bottle_" + nid, 1]]
		d.caption = String(note(nid)[1])
	return d

static func roll_chest(rng: RandomNumberGenerator) -> Dictionary:
	var items: Array = [["old_coin_pouch", rng.randi_range(int(CHEST_POUCHES[0]), int(CHEST_POUCHES[1]))]]
	if rng.randf() < CHEST_TRINKET_CHANCE:
		items.append([_pick(CHEST_TRINKETS, rng), 1])
	if rng.randf() < CHEST_COSMETIC_CHANCE:
		items.append([String(CHEST_COSMETICS[rng.randi_range(0, CHEST_COSMETICS.size() - 1)]), 1])
	var d := _base("small_treasure_chest", items)
	var names: Array = items.map(func(it): return ("%s x%d" % [_name(String(it[0])), int(it[1])]) if int(it[1]) > 1 else _name(String(it[0])))
	d.caption = ", ".join(names)
	return d

static func _base(id: String, items: Array) -> Dictionary:
	var f: Dictionary = FINDS.get(id, {})
	return {"id": id, "cat": String(f.get("cat", "")), "name": String(f.get("name", id.capitalize())), "items": items,
		"note_id": "", "recipe": "", "lost": "", "season": "", "caption": "", "pose": f.get("pose", {}), "model": String(f.get("model", id))}

static func _pick(ws: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in ws: total += float(ws[k])
	if total <= 0.0: return String(ws.keys()[0]) if not ws.is_empty() else ""
	var r := rng.randf() * total
	for k in ws:
		r -= float(ws[k])
		if r <= 0.0: return String(k)
	return String(ws.keys()[ws.size() - 1])

# ================================================================================== lookups
static func note(id: String) -> Array:
	for n in BOTTLE_NOTES:
		if n[0] == id: return n
	return []

static func bottle_recipe(id: String) -> Array:
	for r in BOTTLE_RECIPES:
		if r[0] == id: return r
	return []

static func lost_item(id: String) -> Array:
	for l in LOST_ITEMS:
		if l[0] == id: return l
	return []

static func lost_for_npc(npc_id: String) -> Array:
	return LOST_ITEMS.filter(func(l): return l[1] == npc_id)

static func seasonal_for(season: String) -> Array:
	return SEASONAL.filter(func(e): return e[1] == season)

static func seasonal_entry(id: String) -> Array:
	for e in SEASONAL:
		if e[0] == id: return e
	return []

## Active real-calendar seasons (UTC). Uses Events' SeasonCalendar when present.
static func active_seasons(when: Dictionary = {}) -> Array:
	var path := "res://src/events/season_calendar.gd"
	if ResourceLoader.exists(path):
		var sc = load(path)
		if sc and sc.has_method("active"):
			return Array(sc.active(when))
	var d := when if not when.is_empty() else Time.get_date_dict_from_system(true)
	var out := []
	for id in SEASON_FALLBACK:
		var w: Array = SEASON_FALLBACK[id]
		var x := int(d.month) * 100 + int(d.day)
		var a := int(w[0]) * 100 + int(w[1])
		var b := int(w[2]) * 100 + int(w[3])
		if (a <= b and x >= a and x <= b) or (a > b and (x >= a or x <= b)): out.append(id)
	return out

## Recycling: [[out_item, qty]] for recycling `recycle_n` of a junk id (workbench "Recycling" recipes).
static func recycle_of(id: String) -> Array:
	return FINDS.get(id, {}).get("recycle", [])

static func is_find_item(id: String) -> bool:
	if FINDS.has(id) and not bool(FINDS[id].get("virtual", false)): return true
	if not lost_item(id).is_empty() or not seasonal_entry(id).is_empty(): return true
	if id.begins_with("bottle_note_") or id.begins_with("recipe_card_"): return true
	for e in EXTRA_ITEMS:
		if e[0] == id: return true
	return false

static func _name(id: String) -> String:
	if FINDS.has(id): return String(FINDS[id].name)
	for e in EXTRA_ITEMS:
		if e[0] == id: return String(e[1])
	var l := lost_item(id)
	if not l.is_empty(): return String(l[2])
	var s := seasonal_entry(id)
	if not s.is_empty(): return String(s[2])
	return id.capitalize()

# ================================================================================== ItemDB + recipes
## Item dicts for everything a find can put in your bag (FishingItems.items() appends these).
static func items() -> Array:
	var out: Array = []
	for id in FINDS:
		var f: Dictionary = FINDS[id]
		if bool(f.get("virtual", false)): continue
		out.append({"id": id, "name": f.name, "category": "junk", "sell": int(f.sell), "desc": f.desc, "stack": 99,
			"icon": ICON_DIR + id + ".png", "fishing_find": "junk", "recyclable": true})
	for e in EXTRA_ITEMS:
		var d := {"id": e[0], "name": e[1], "category": e[2], "sell": int(e[3]), "desc": e[4], "stack": 99 if e[2] != "food" else 20,
			"icon": ICON_DIR + String(e[0]) + ".png", "fishing_find": "extra"}
		d.merge(e[5])
		out.append(d)
	for n in BOTTLE_NOTES:
		out.append({"id": "bottle_" + String(n[0]), "name": "Bottle Note: " + String(n[1]).capitalize(), "category": "curio", "sell": 5,
			"desc": "A note that washed up in a bottle. Use it to read it again.", "stack": 1, "icon": ICON_DIR + "message_bottle.png",
			"fishing_find": "note", "usable": true})
	for r in BOTTLE_RECIPES:
		out.append({"id": "recipe_card_" + String(r[0]), "name": String(r[9]), "category": "recipe", "sell": 20, "desc": String(r[10]) + "  Use it to learn the recipe.",
			"stack": 9, "icon": ICON_DIR + "recipe_card.png", "fishing_find": "recipe", "teaches": String(r[0]), "usable": true})
	for l in LOST_ITEMS:
		out.append({"id": l[0], "name": l[2], "category": "quest", "sell": 0, "desc": l[3], "stack": 1, "icon": ICON_DIR + String(l[0]) + ".png",
			"fishing_find": "lost", "owner_npc": l[1], "no_sell": true, "return_line": l[4]})
	for e in SEASONAL:
		out.append({"id": e[0], "name": e[2], "category": "curio", "sell": int(e[4]), "desc": e[3], "stack": 99, "icon": ICON_DIR + String(e[0]) + ".png",
			"fishing_find": "seasonal", "season": e[1], "rare_find": true})
	return out

## Recipe dicts (Recipes shape). Bottle recipes are "unlock": "quest" (learned by id). Recycling recipes at the workbench.
static func recipes() -> Array:
	var out: Array = []
	for r in BOTTLE_RECIPES:
		out.append({"id": r[0], "station": r[1], "inputs": r[2], "output": {"item": r[3], "qty": int(r[4])}, "skill": r[8], "xp": int(r[6]),
			"level": int(r[5]), "group": r[7], "time": 1.4, "unlock": "quest"})
	for id in FINDS:
		var f: Dictionary = FINDS[id]
		if String(f.cat) != "junk": continue
		for o in f.get("recycle", []):
			out.append({"id": "recycle_" + id, "station": "workbench", "inputs": {id: int(f.get("recycle_n", 1))},
				"output": {"item": String(o[0]), "qty": int(o[1])}, "skill": "building", "xp": 2, "level": 1, "group": "Recycling", "time": 0.8})
	return out
