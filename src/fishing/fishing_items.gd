class_name FishingItems
extends RefCounted
const FishingFinds := preload("res://src/fishing/fishing_finds.gd")
## Item definitions the fishing feature needs (baits, the five new fish species, rod tiers 4-5).
## Format = ItemDB fields (autoload/item_db.gd). Gameplay's item_data.gd is asked to append
## FishingItems.items() so they exist before a saved character is loaded; until then
## FishingManager.ensure_registered() adds whatever is missing at world start.

const ICON_DIR := "res://assets/icons/"
const FISH_DIR := "res://assets/custom/fish/"
const BAIT_DIR := "res://assets/custom/fish/bait/"

## [id, name, buy, sell, desc]
const BAIT_ITEMS := [
	["worm", "Wriggly Worm", 4, 1, "Fresh from the garden. Tier-1 fish can't resist it, and bites come quicker."],
	["cricket", "Cricket", 10, 3, "A chirpy morsel that tempts trout and bass (tier 2)."],
	["glow_grub", "Glow Grub", 26, 8, "Softly glowing larva. Salmon and catfish follow its light (tier 3)."],
	["star_lure", "Star Lure", 70, 22, "A hand-tied lure flecked with crystal. Lures koi and sturgeon (tier 4)."],
	["moonbait", "Moonbait", 0, 45, "Bottled moonlight. The only thing legendary fish will bite (tier 5)."],
]
## [id, name, sell, desc]
const NEW_FISH := [
	["perch", "Perch", 16, "Striped and spiny, perch patrol the reeds in little gangs."],
	["catfish", "Catfish", 70, "A whiskered night-prowler that loves a rainy evening."],
	["sturgeon", "Sturgeon", 165, "An ancient armoured giant from the deep, cold channels."],
	["moonfish", "Moonfish", 260, "Glows like a lantern under the night lake. Some say it's made of moonlight."],
	["sunscale", "Sunscale", 420, "A blazing golden fish seen only on bright days. Wishes are made on its scales."],
]
const ROD_DESC := {
	"fishing_rod_gold": ["Gold Fishing Rod", "A gleaming rod that can land epic fish (tier 4). Needs Fishing 10.", 4],
	"fishing_rod_starsteel": ["Starsteel Fishing Rod", "Forged from fallen stars. Strong enough for legends (tier 5). Needs Fishing 15.", 5],
}

static func items() -> Array:
	var out: Array = []
	for b in BAIT_ITEMS:
		out.append({"id": b[0], "name": b[1], "category": "bait", "buy": b[2], "sell": b[3], "desc": b[4],
			"stack": 99, "icon": ICON_DIR + b[0] + ".png", "model": _first([BAIT_DIR + b[0] + ".glb"]),
			"bait_tier": FishingSpecies.bait_tier(b[0])})
	for f in NEW_FISH:
		var sp := FishingSpecies.get_fish(f[0])
		out.append({"id": f[0], "name": f[1], "category": "fish", "sell": f[2], "desc": f[3], "stack": 30,
			"rarity": String(FishingSpecies.RARITY[int(sp.stars)]).to_lower(), "stars": int(sp.stars), "tier": int(sp.tier),
			"icon": ICON_DIR + f[0] + ".png", "model": _first([FISH_DIR + f[0] + ".glb"])})
	for id in ROD_DESC:
		var r: Array = ROD_DESC[id]
		out.append({"id": id, "name": r[0], "category": "tool", "tool": "rod", "tier": r[2], "desc": r[1],
			"buy": 0, "sell": 16 * r[2] * 2, "stack": 1, "icon": ICON_DIR + "fishing_rod.png",
			"model": _first(["res://assets/custom/tools/%s.glb" % id, "res://assets/custom/tools/fishing_rod.glb"]),
			"base_tool": "fishing_rod"})
	out.append_array(FishingFinds.items())     # SPEC v23 finds, keepsakes, recipe cards, chest contents
	return out

static func _first(paths: Array) -> String:
	for p in paths:
		if ResourceLoader.exists(p): return p
	return String(paths[0])

## Registers every fishing item ItemDB doesn't know yet. Returns how many were added.
static func ensure_registered() -> int:
	var n := 0
	for d in items():
		if not ItemDB.has(d.id):
			ItemDB.register(d)
			n += 1
	return n

static func is_bait(id: String) -> bool:
	return FishingSpecies.bait_tier(id) > 0
