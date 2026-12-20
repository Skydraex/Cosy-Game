extends RefCounted
## World-event catalogue + event-only items (Events team). Pure data; see README.md for the design.
##
## Event fields:
##   id, name, blurb (banner subtitle), hint (where to go), color (banner/beacon tint), icon (banner glyph)
##   script         res:// path of the event node script (extends event_base.gd)
##   slots          day parts the event may START in: dawn 5-7, morning 7-11, afternoon 11-16,
##                  evening 16-20, night 20-26 (26 = 2am next day)
##   duration       game minutes it lasts (1 game minute = 1 real second)
##   weight         relative pick chance
##   cooldown       days before it can be rolled again
##   radius         metres: players inside count as participants
##   needs          "" | "crops" (a planted tile on a claimed plot) | "rain" (it rained today) | "day7" (festival day)

const SLOTS := {
	"dawn": [5 * 60, 7 * 60],
	"morning": [7 * 60 + 30, 11 * 60],
	"afternoon": [11 * 60 + 30, 16 * 60],
	"evening": [16 * 60 + 30, 19 * 60 + 30],
	"night": [20 * 60 + 30, 24 * 60 + 90],
}

const EVENTS := {
	"starfall": {
		"name": "Starfall Shower", "blurb": "Shooting stars are falling over the valley!",
		"hint": "Mine the glowing starstones where they land", "color": Color("9fb8ff"), "icon": "star",
		"script": "res://src/events/ev_starfall.gd", "slots": ["night"], "duration": 150,
		"weight": 1.2, "cooldown": 2, "radius": 70.0, "needs": "",
	},
	"grand_oak": {
		"name": "The Grand Old Oak", "blurb": "An ancient oak has woken at the edge of Whisperwood.",
		"hint": "Chop it down together for elder and starwood logs", "color": Color("9fd36a"), "icon": "tree",
		"script": "res://src/events/ev_grand_oak.gd", "slots": ["morning", "afternoon"], "duration": 180,
		"weight": 1.0, "cooldown": 3, "radius": 22.0, "needs": "",
	},
	"golden_shoal": {
		"name": "Golden Shoal", "blurb": "A shimmering school of golden fish has surfaced!",
		"hint": "Cast into the golden water at Glimmerwater Lake", "color": Color("ffd25e"), "icon": "fish",
		"script": "res://src/events/ev_golden_shoal.gd", "slots": ["dawn", "morning", "evening"], "duration": 120,
		"weight": 1.1, "cooldown": 1, "radius": 24.0, "needs": "",
	},
	"wisp_chase": {
		"name": "Wisp Chase", "blurb": "A mischievous wisp is giggling near the village...",
		"hint": "Follow it - it knows where treasure hides", "color": Color("8ff3ff"), "icon": "wisp",
		"script": "res://src/events/ev_wisp_chase.gd", "slots": ["afternoon", "evening", "night"], "duration": 120,
		"weight": 1.0, "cooldown": 1, "radius": 18.0, "needs": "",
	},
	"merchant": {
		"name": "The Wandering Wagon", "blurb": "A Wandering Wagon has rolled in along the Old Trade Road!",
		"hint": "Madame Saffi has rare seeds, bait and curiosities - today only", "color": Color("e98bb5"), "icon": "cart",
		"script": "res://src/events/ev_merchant.gd", "slots": ["morning"], "duration": 480,
		"weight": 1.0, "cooldown": 3, "radius": 14.0, "needs": "",
	},
	"rainbow_bloom": {
		"name": "Rainbow Bloom", "blurb": "The rain has passed and rainbow flowers are blooming!",
		"hint": "Pick them in Honeyhill Meadow before they fade", "color": Color("ff9ccf"), "icon": "flower",
		"script": "res://src/events/ev_rainbow_bloom.gd", "slots": ["morning", "afternoon"], "duration": 150,
		"weight": 0.9, "cooldown": 2, "radius": 40.0, "needs": "",
	},
	"lantern_night": {
		"name": "Lantern Night", "blurb": "The village is lighting lanterns under the stars.",
		"hint": "Gather in the plaza, release a lantern and swap gifts", "color": Color("ffb35c"), "icon": "lantern",
		"script": "res://src/events/ev_lantern_night.gd", "slots": ["evening"], "duration": 300,
		"weight": 0.0, "cooldown": 6, "radius": 30.0, "needs": "day7",
	},
	"giant_crop": {
		"name": "Giant Crop", "blurb": "Something on a farm grew ENORMOUS overnight!",
		"hint": "Harvest it together for a huge haul", "color": Color("b6e36b"), "icon": "crop",
		"script": "res://src/events/ev_giant_crop.gd", "slots": ["dawn"], "duration": 360,
		"weight": 1.0, "cooldown": 2, "radius": 20.0, "needs": "crops",
	},
	"ore_surge": {
		"name": "Ore Vein Surge", "blurb": "Tumblestone Quarry rumbles - glittering veins have burst open!",
		"hint": "Mine the surging veins at Tumblestone Quarry", "color": Color("ffcf7a"), "icon": "gem",
		"script": "res://src/events/ev_ore_surge.gd", "slots": ["morning", "afternoon"], "duration": 150,
		"weight": 1.0, "cooldown": 1, "radius": 26.0, "needs": "",
	},
	"mushroom_ring": {
		"name": "Fairy Ring", "blurb": "A ring of glowing mushrooms appeared in Whisperwood.",
		"hint": "Dance inside the ring - more dancers, more magic", "color": Color("c59bff"), "icon": "mushroom",
		"script": "res://src/events/ev_mushroom_ring.gd", "slots": ["evening", "night"], "duration": 150,
		"weight": 1.0, "cooldown": 1, "radius": 16.0, "needs": "",
	},
	"lost_pet": {
		"name": "Lost Pup", "blurb": "Biscuit has wandered off again! Pip is very worried.",
		"hint": "Listen for happy barks and carry Biscuit home to Pip", "color": Color("ffb88f"), "icon": "paw",
		"script": "res://src/events/ev_lost_pet.gd", "slots": ["morning", "afternoon", "evening"], "duration": 180,
		"weight": 1.0, "cooldown": 2, "radius": 18.0, "needs": "",
	},
}

## Stable ordering (UI lists, tests).
const ORDER := ["starfall", "grand_oak", "golden_shoal", "wisp_chase", "merchant", "rainbow_bloom",
	"lantern_night", "giant_crop", "ore_surge", "mushroom_ring", "lost_pet"]

## Old / other teams' names for our ids.
const ALIASES := {"lost_kitten": "lost_pet", "shooting_stars": "starfall", "wandering_merchant": "merchant",
	"fairy_ring": "mushroom_ring", "wishing_lanterns": "lantern_night", "golden_tree": "grand_oak", "crystal_bloom": "ore_surge"}

static func canonical(id: String) -> String:
	return ALIASES.get(id, id)

static func get_def(id: String) -> Dictionary:
	id = canonical(id)
	var d: Dictionary = EVENTS.get(id, {})
	if d.is_empty(): return d
	d = d.duplicate()
	d["id"] = id
	return d

## Co-op reward multiplier: +35% per extra helper, capped at 8 players (x3.45).
static func coop_mult(participants: int) -> float:
	return 1.0 + 0.35 * float(clampi(participants, 1, 8) - 1)

# ------------------------------------------------------------------------------ event items
## Registered into ItemDB at runtime ONLY if Gameplay's item table doesn't already define them
## (canonical tier items like elder_log are Gameplay's; these are just safe fallbacks).
const ITEMS := [
	{"id": "starstone_shard", "name": "Starstone Shard", "category": "resource", "rarity": "rare", "sell": 45, "stack": 99,
		"desc": "A warm, humming shard of fallen star. Smiths pay well for it.", "model": "res://assets/custom/items/starsteel_ore.glb"},
	{"id": "stardust", "name": "Stardust", "category": "resource", "rarity": "uncommon", "sell": 12, "stack": 99,
		"desc": "Glittering dust left where a star landed. Tingles."},
	{"id": "elder_acorn", "name": "Elder Acorn", "category": "resource", "rarity": "epic", "sell": 150, "stack": 20,
		"desc": "Dropped by the Grand Old Oak. Some say a new oak sleeps inside."},
	{"id": "golden_scale", "name": "Golden Scale", "category": "resource", "rarity": "rare", "sell": 55, "stack": 99,
		"desc": "Shed by the Golden Shoal. It never quite stops shimmering."},
	{"id": "bottled_wisplight", "name": "Bottled Wisplight", "category": "resource", "rarity": "epic", "sell": 120, "stack": 20,
		"desc": "A giggle of light in a jar. It seems happy to be with you."},
	{"id": "rainbow_petal", "name": "Rainbow Petal", "category": "forage", "rarity": "uncommon", "sell": 22, "stack": 99,
		"desc": "Every colour of the sky after rain, folded into one petal."},
	{"id": "rainbow_rose", "name": "Rainbow Rose", "category": "forage", "rarity": "rare", "sell": 80, "stack": 20,
		"desc": "Blooms only in the hour after a rainbow. A treasured gift."},
	{"id": "sky_lantern", "name": "Sky Lantern", "category": "resource", "rarity": "uncommon", "sell": 15, "stack": 20,
		"desc": "Paper and a little candle. Make a wish and let it go on Lantern Night."},
	{"id": "lantern_charm", "name": "Lantern Charm", "category": "resource", "rarity": "rare", "sell": 70, "stack": 20,
		"desc": "A keepsake from the gift exchange, warm to the touch."},
	{"id": "prize_ribbon", "name": "Prize Ribbon", "category": "resource", "rarity": "rare", "sell": 100, "stack": 20,
		"desc": "Awarded for harvesting a truly giant crop. Very shiny."},
	{"id": "glowcap", "name": "Glowcap", "category": "forage", "rarity": "uncommon", "sell": 28, "stack": 99,
		"desc": "A mushroom that glows softly violet. Grows only in fairy rings."},
	{"id": "fairy_dust", "name": "Fairy Dust", "category": "resource", "rarity": "epic", "sell": 95, "stack": 50,
		"desc": "What's left when the fairies finish dancing. Smells like rain and sugar."},
	{"id": "silver_bell", "name": "Little Silver Bell", "category": "resource", "rarity": "rare", "sell": 60, "stack": 20,
		"desc": "Biscuit's spare collar bell - a thank-you from Pip."},
	# canonical tier items (Gameplay owns them; fallbacks only)
	{"id": "elder_log", "name": "Elder Log", "category": "resource", "rarity": "rare", "sell": 30, "model": "res://assets/custom/items/elder_log.glb",
		"desc": "Dense, ancient wood."},
	{"id": "starwood_log", "name": "Starwood Log", "category": "resource", "rarity": "epic", "sell": 70, "model": "res://assets/custom/items/starwood_log.glb",
		"desc": "Wood that glows faintly at night."},
	{"id": "starsteel_ore", "name": "Starsteel Ore", "category": "ore", "rarity": "epic", "sell": 60, "model": "res://assets/custom/items/starsteel_ore.glb",
		"desc": "Ore from fallen stars."},
	{"id": "oak_log", "name": "Oak Log", "category": "resource", "rarity": "common", "sell": 6, "model": "res://assets/custom/items/oak_log.glb",
		"desc": "Sturdy oak."},
]

static func register_items() -> void:
	for d in ITEMS:
		if ItemDB.has(d.id): continue
		var it: Dictionary = d.duplicate()
		var icon := "res://assets/icons/%s.png" % d.id
		if not ResourceLoader.exists(icon):
			var own := "res://src/events/icons/%s.png" % d.id
			icon = own if ResourceLoader.exists(own) else ""
		it["icon"] = icon
		ItemDB.register(it)

## Keep only ids that exist in the item table.
static func existing(ids: Array) -> Array:
	return ids.filter(func(i): return ItemDB.has(i))
