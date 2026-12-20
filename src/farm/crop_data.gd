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
	"carrot":     {"name": "Carrot",     "days": 2, "regrow": 0, "yield": [1, 2], "xp": 10, "seed_chance": 0.20},
	"potato":     {"name": "Potato",     "days": 3, "regrow": 0, "yield": [1, 3], "xp": 14, "seed_chance": 0.20},
	"onion":      {"name": "Onion",      "days": 3, "regrow": 0, "yield": [1, 2], "xp": 14, "seed_chance": 0.20},
	"wheat":      {"name": "Wheat",      "days": 3, "regrow": 0, "yield": [2, 3], "xp": 12, "seed_chance": 0.25},
	"tomato":     {"name": "Tomato",     "days": 4, "regrow": 2, "yield": [2, 3], "xp": 18, "seed_chance": 0.10},
	"strawberry": {"name": "Strawberry", "days": 4, "regrow": 2, "yield": [2, 4], "xp": 18, "seed_chance": 0.10},
	"corn":       {"name": "Corn",       "days": 5, "regrow": 3, "yield": [1, 2], "xp": 24, "seed_chance": 0.10},
	"pumpkin":    {"name": "Pumpkin",    "days": 6, "regrow": 0, "yield": [1, 1], "xp": 45, "seed_chance": 0.25},
}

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

## Visual stage 0..3 for a crop that has `days` of growth. 3 = ripe.
static func stage_for(crop: String, days: int) -> int:
	var total: int = CROPS.get(crop, {}).get("days", 1)
	if days >= total: return 3
	return clampi(int(floor(float(days) / float(total) * 3.0)), 0, 2)

static func is_ripe(crop: String, days: int) -> bool:
	return CROPS.has(crop) and days >= int(CROPS[crop].days)

## Days value a crop goes back to after harvest (-1 = remove the crop).
static func days_after_harvest(crop: String) -> int:
	var c: Dictionary = CROPS.get(crop, {})
	if int(c.get("regrow", 0)) <= 0: return -1
	return max(0, int(c.days) - int(c.regrow))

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
