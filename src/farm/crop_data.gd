class_name CropData
extends RefCounted
## Crop table + growth rules. Pure data/helpers (no scene access) so tests and UI can use it.
##
## days:   in-game days of watered growth from planting to ripe
## regrow: 0 = the plant is removed on harvest; N = after harvest it needs N more watered days
## yield:  [min, max] produce per harvest
## xp:     Farming XP per harvest (planting/tilling/watering give small fixed XP, see Farm)
## seed_chance: base chance of an extra seed on harvest (+1% per Farming level)

const CROPS := {
	"carrot":     {"name": "Carrot",     "days": 2, "regrow": 0, "yield": [1, 2], "xp": 10, "seed_chance": 0.20, "level": 1},
	"potato":     {"name": "Potato",     "days": 3, "regrow": 0, "yield": [1, 3], "xp": 14, "seed_chance": 0.20, "level": 1},
	"onion":      {"name": "Onion",      "days": 3, "regrow": 0, "yield": [1, 2], "xp": 14, "seed_chance": 0.20, "level": 2},
	"wheat":      {"name": "Wheat",      "days": 3, "regrow": 0, "yield": [2, 3], "xp": 12, "seed_chance": 0.25, "level": 2},
	"tomato":     {"name": "Tomato",     "days": 4, "regrow": 2, "yield": [2, 3], "xp": 18, "seed_chance": 0.10, "level": 4},
	"strawberry": {"name": "Strawberry", "days": 4, "regrow": 2, "yield": [2, 4], "xp": 20, "seed_chance": 0.10, "level": 6},
	"corn":       {"name": "Corn",       "days": 5, "regrow": 3, "yield": [1, 2], "xp": 26, "seed_chance": 0.10, "level": 8},
	"pumpkin":    {"name": "Pumpkin",    "days": 6, "regrow": 0, "yield": [1, 1], "xp": 45, "seed_chance": 0.25, "level": 10},
}

## Farming tool tiers (index = tier 1..5). Pattern = area shape in front of the player.
##   "1" single tile, "row3" three tiles in a line, "sq3" 3x3, "sq5" 5x5
const HOE_PATTERN := ["", "1", "row3", "sq3", "sq3", "sq5"]
const CAN_PATTERN := ["", "1", "row3", "sq3", "sq5", "sq5"]
const CAN_CAPACITY := [0, 10, 20, 40, 80, -1]           # -1 = never runs dry
const TOOL_SPEED := [1.0, 1.0, 0.85, 0.72, 0.55, 0.45]  # animation time multiplier per tier
const TIER_LEVEL := [0, 1, 3, 6, 10, 15]                 # Farming level to use the tier (SPEC v2 B)

## v0.1 playtest pacing (SPEC v11): every crop has 2 growth steps and a watered crop takes one step every
## PLAYTEST_STAGE_MINUTES game minutes (300 = 5 real minutes), so a first harvest takes about 10 real minutes.
## There is no sleep shortcut. On unless GameState.playtest / ProjectSettings "hearthvale/playtest" says false.
const PLAYTEST_MAX_DAYS := 2
const PLAYTEST_STAGE_MINUTES := 300
static func playtest() -> bool:
	var gs = Engine.get_main_loop().root.get_node_or_null("/root/GameState") if Engine.get_main_loop() else null
	if gs and "playtest" in gs: return bool(gs.playtest)
	return bool(ProjectSettings.get_setting("hearthvale/playtest", true))

## Watered days a crop needs (playtest caps it).
static func grow_days(crop: String) -> int:
	var d := int(CROPS.get(crop, {}).get("days", 1))
	return mini(d, PLAYTEST_MAX_DAYS) if playtest() else d

## Seed's Farming level requirement.
static func level_for(crop: String) -> int:
	return int(CROPS.get(crop, {}).get("level", 1))

## Tiles (relative to the aimed tile, in "forward / right" units) covered by a pattern.
## Rows extend away from the player; squares start at the aimed tile and grow forward.
static func pattern_offsets(pattern: String) -> Array:
	var out := []
	match pattern:
		"row3":
			for f in 3: out.append(Vector2i(0, f))
		"sq3":
			for f in 3:
				for r in range(-1, 2): out.append(Vector2i(r, f))
		"sq5":
			for f in 5:
				for r in range(-2, 3): out.append(Vector2i(r, f))
		_:
			out.append(Vector2i.ZERO)
	return out

const XP_TILL := 2
const XP_PLANT := 3
const XP_WATER := 1

static func has(crop: String) -> bool:
	return CROPS.has(crop)

static func get_crop(crop: String) -> Dictionary:
	return CROPS.get(crop, {})

static func seed_for(crop: String) -> String:
	return "seed_" + crop

## Seed item id -> crop id ("" if not a seed). Prefers the item's `crop` field.
static func crop_for_seed(item_id: String) -> String:
	var it: Dictionary = ItemDB.get_item(item_id) if ItemDB.has(item_id) else {}
	var c: String = String(it.get("crop", ""))
	if c == "" and item_id.begins_with("seed_"):
		c = item_id.substr(5)
	return c if CROPS.has(c) else ""

## Visual stage 0..3 for a crop that has `days` of growth (float: quality beds add 1.25/day). 3 = ripe.
static func stage_for(crop: String, days: float) -> int:
	var total := float(grow_days(crop))
	if days >= total - 0.001: return 3
	if playtest(): return clampi(int(days) + 1, 1, 2) if days >= 1.0 else 0   # one visible stage per day
	return clampi(int(floor(days / total * 3.0)), 0, 2)

static func is_ripe(crop: String, days: float) -> bool:
	return CROPS.has(crop) and days >= float(grow_days(crop)) - 0.001

## Days value a crop goes back to after harvest (-1 = remove the crop).
static func days_after_harvest(crop: String) -> float:
	var c: Dictionary = CROPS.get(crop, {})
	if int(c.get("regrow", 0)) <= 0: return -1
	if playtest(): return float(maxi(0, grow_days(crop) - 1))
	return float(max(0, int(c.days) - int(c.regrow)))

static func model_path(crop: String, stage: int) -> String:
	return "res://assets/custom/crops/%s_stage%d.glb" % [crop, clampi(stage, 0, 3)]

## Item definitions for seeds/crops, in ItemDB field format. Gameplay's item table is the
## source of truth; Farm only registers these if an id is missing.
static func item_defs() -> Array:
	var out := []
	var prices := {"carrot": [12, 20], "potato": [18, 30], "onion": [18, 28], "wheat": [14, 22],
		"tomato": [30, 24], "strawberry": [34, 26], "corn": [45, 34], "pumpkin": [60, 120]}
	for id in CROPS:
		var c: Dictionary = CROPS[id]
		var p: Array = prices.get(id, [20, 20])
		out.append({"id": "seed_" + id, "name": c.name + " Seeds", "category": "seed", "crop": id,
			"desc": "Plant on tilled soil. Ripe in %d days%s." % [c.days, (", then regrows every %d" % c.regrow) if c.regrow > 0 else ""],
			"buy": p[0], "sell": int(p[0] / 2), "icon": "res://assets/icons/seed_%s.png" % id,
			"model": "res://assets/custom/farm/seed_bag.glb"})
		out.append({"id": id, "name": c.name, "category": "crop", "desc": "Fresh from the farm.",
			"sell": p[1], "icon": "res://assets/icons/%s.png" % id,
			"model": "res://assets/custom/crops/%s_item.glb" % id})
	return out
