class_name Recipes
extends RefCounted
## Crafting + cooking recipes. Shape (SPEC):
##   {id, station: "workbench"|"cooking", inputs: {item: qty}, output: {item, qty}, skill, xp, level}
## Extra fields: name (output display name), time (seconds the craft animation plays), group (UI sort).

static var _all: Array = []
static var _by_id: Dictionary = {}

static func all() -> Array:
	if _all.is_empty():
		_build()
	return _all

static func get_recipe(id: String) -> Dictionary:
	if _all.is_empty():
		_build()
	return _by_id.get(id, {})

static func for_station(station: String) -> Array:
	return all().filter(func(r): return r.station == station)

static func _r(id: String, station: String, inputs: Dictionary, out_item: String, out_qty: int,
		level: int, xp: int, group: String, time := 1.4) -> void:
	var skill := "cooking" if station == "cooking" else "building"
	var r := {"id": id, "station": station, "inputs": inputs, "output": {"item": out_item, "qty": out_qty},
		"skill": skill, "xp": xp, "level": level, "group": group, "time": time,
		"name": ItemDB.display_name(out_item)}
	_all.append(r)
	_by_id[id] = r

static func _build() -> void:
	_all.clear()
	_by_id.clear()
	# ---------------------------------------------------------- materials
	_r("plank", "workbench", {"log": 2}, "plank", 1, 1, 5, "Materials", 1.0)
	_r("copper_bar", "workbench", {"copper_ore": 3, "log": 1}, "copper_bar", 1, 1, 10, "Materials")
	_r("iron_bar", "workbench", {"iron_ore": 3, "log": 1}, "iron_bar", 1, 3, 18, "Materials")
	_r("gold_bar", "workbench", {"gold_ore": 3, "log": 2}, "gold_bar", 1, 5, 28, "Materials")
	# ---------------------------------------------------------- farm & building pieces
	_r("fence", "workbench", {"plank": 1}, "fence", 2, 1, 3, "Farm")
	_r("fence_gate", "workbench", {"plank": 3, "fiber": 2}, "fence_gate", 1, 1, 6, "Farm")
	_r("crate", "workbench", {"plank": 3}, "crate", 1, 1, 5, "Farm")
	_r("scarecrow", "workbench", {"plank": 3, "fiber": 6, "wildflower": 1}, "scarecrow", 1, 1, 8, "Farm")
	_r("chest", "workbench", {"plank": 6, "copper_bar": 1}, "chest", 1, 2, 12, "Farm")
	_r("barrel", "workbench", {"plank": 4, "copper_bar": 1}, "barrel", 1, 2, 10, "Farm")
	_r("tent", "workbench", {"plank": 4, "fiber": 10}, "tent", 1, 2, 12, "Farm")
	_r("workbench", "workbench", {"plank": 8, "stone": 4}, "workbench", 1, 2, 15, "Farm")
	_r("lamp_post", "workbench", {"plank": 3, "copper_bar": 1, "stone": 2}, "lamp_post", 1, 3, 14, "Farm")
	_r("cooking_station", "workbench", {"stone": 10, "copper_bar": 2, "plank": 4}, "cooking_station", 1, 3, 20, "Farm")
	_r("wheelbarrow", "workbench", {"plank": 4, "iron_bar": 1}, "wheelbarrow", 1, 4, 18, "Farm")
	# ---------------------------------------------------------- furniture
	_r("potted_plant", "workbench", {"stone": 3, "sweet_herb": 1}, "potted_plant", 1, 1, 5, "Furniture")
	_r("chair", "workbench", {"plank": 3}, "chair", 1, 2, 8, "Furniture")
	_r("rug", "workbench", {"fiber": 12, "wildflower": 3}, "rug", 1, 2, 10, "Furniture")
	_r("flag", "workbench", {"plank": 2, "fiber": 4, "wildflower": 2}, "flag", 1, 2, 8, "Furniture")
	_r("table", "workbench", {"plank": 5}, "table", 1, 3, 12, "Furniture")
	_r("lamp", "workbench", {"plank": 2, "copper_bar": 2}, "lamp", 1, 3, 14, "Furniture")
	_r("shelf", "workbench", {"plank": 6, "stone": 2}, "shelf", 1, 4, 16, "Furniture")
	_r("bed", "workbench", {"plank": 8, "fiber": 10}, "bed", 1, 4, 20, "Furniture")
	_r("couch", "workbench", {"plank": 8, "fiber": 16, "iron_bar": 1}, "couch", 1, 5, 30, "Furniture")
	# ---------------------------------------------------------- tool upgrades
	var tools := [["axe", "plank"], ["pickaxe", "plank"], ["hoe", "plank"], ["watering_can", "stone"],
		["fishing_rod", "fiber"], ["bug_net", "fiber"], ["hammer", "plank"]]
	for t in tools:
		var base: String = t[0]
		var extra: String = t[1]
		_r(base + "_copper", "workbench", {base: 1, "copper_bar": 3, extra: 2}, base + "_copper", 1, 2, 30, "Tools", 2.0)
		_r(base + "_iron", "workbench", {base + "_copper": 1, "iron_bar": 3, extra: 3}, base + "_iron", 1, 4, 60, "Tools", 2.0)
	# ---------------------------------------------------------- cooking
	_r("baked_potato", "cooking", {"potato": 2}, "baked_potato", 1, 1, 8, "Meals")
	_r("mushroom_soup", "cooking", {"mushroom": 3, "sweet_herb": 1}, "mushroom_soup", 1, 1, 10, "Meals")
	_r("grilled_fish", "cooking", {"trout": 1, "sweet_herb": 1}, "grilled_fish", 1, 1, 10, "Meals")
	_r("grilled_fish_minnow", "cooking", {"minnow": 2, "sweet_herb": 1}, "grilled_fish", 1, 1, 10, "Meals")
	_r("berry_pie", "cooking", {"wild_berries": 4, "wheat": 2}, "berry_pie", 1, 3, 16, "Meals")
	_r("veggie_stew", "cooking", {"carrot": 2, "potato": 1, "onion": 1}, "veggie_stew", 1, 4, 20, "Meals")
	_r("pumpkin_soup", "cooking", {"pumpkin": 1, "onion": 1, "sweet_herb": 1}, "pumpkin_soup", 1, 5, 30, "Meals")
