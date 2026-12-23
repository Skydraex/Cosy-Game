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

## Recipes marked "unlock": "quest" are learned when a quest adds their id to
## GameState.profile.unlocks.recipes (Quests team).
static func is_learned(id: String) -> bool:
	var r := get_recipe(id)
	var tag := String(r.get("unlock", ""))
	if tag == "":
		return true
	# v13 interiors hook: "quest" / "chef" recipes are learned by id; "tooltier_N" needs the smith's manual (ToolWear)
	var key := id if tag in ["quest", "chef"] else tag
	var unl = GameState.profile.get("unlocks", {})
	return unl is Dictionary and key in Array(unl.get("recipes", []))

## Recipe groups that are made in the smithy (Forge / Anvil), not at a plain workbench (v13).
const SMITHY_GROUPS := ["Smelting", "Tools"]

static func for_station(station: String) -> Array:
	return all().filter(func(r): return r.station == station)

static func _r(id: String, station: String, inputs: Dictionary, out_item: String, out_qty: int,
		level: int, xp: int, group: String, time := 1.4, skill := "", quest := false) -> void:
	if not ItemDB.has(out_item):
		return   # partner item not in this build
	for k in inputs:
		if not ItemDB.has(k):
			return
	if skill == "":
		skill = "cooking" if station == "cooking" else "building"
	var r := {"id": id, "station": station, "inputs": inputs, "output": {"item": out_item, "qty": out_qty},
		"skill": skill, "xp": xp, "level": level, "group": group, "time": time,
		"name": ItemDB.display_name(out_item)}
	if quest:
		r["unlock"] = "quest"
	_all.append(r)
	_by_id[id] = r

static func _build() -> void:
	_all.clear()
	_by_id.clear()
	# ---------------------------------------------------------- materials + smelting (Mining levels)
	_r("plank", "workbench", {"log": 2}, "plank", 1, 1, 5, "Materials", 1.0)
	_r("plank_oak", "workbench", {"oak_log": 1}, "plank", 1, 1, 5, "Materials", 1.0)
	_r("copper_bar", "workbench", {"copper_ore": 3, "log": 1}, "copper_bar", 1, 1, 10, "Smelting", 1.4, "mining")
	_r("iron_bar", "workbench", {"iron_ore": 3, "log": 1}, "iron_bar", 1, 3, 18, "Smelting", 1.4, "mining")
	_r("gold_bar", "workbench", {"gold_ore": 3, "oak_log": 1}, "gold_bar", 1, 6, 28, "Smelting", 1.4, "mining")
	_r("starsteel_bar", "workbench", {"starsteel_ore": 3, "crystal": 1, "maple_log": 1}, "starsteel_bar", 1, 15, 60, "Smelting", 1.8, "mining")
	# ---------------------------------------------------------- farm & building pieces
	_r("fence", "workbench", {"plank": 1}, "fence", 2, 1, 3, "Farm")
	_r("fence_gate", "workbench", {"plank": 3, "fiber": 2}, "fence_gate", 1, 1, 6, "Farm")
	_r("crate", "workbench", {"plank": 3}, "crate", 1, 1, 5, "Farm")
	_r("scarecrow", "workbench", {"plank": 3, "fiber": 6, "wildflower": 1}, "scarecrow", 1, 1, 8, "Farm")
	# chests + collector displays: same costs/levels as Farm's BuildCatalogue (Building level gates)
	_r("chest", "workbench", {"plank": 8, "log": 2}, "chest", 1, 1, 20, "Storage")
	_r("chest_sturdy", "workbench", {"plank": 10, "copper_bar": 3}, "chest_sturdy", 1, 3, 35, "Storage")
	_r("chest_ironbound", "workbench", {"plank": 12, "iron_bar": 4}, "chest_ironbound", 1, 6, 60, "Storage")
	_r("chest_grand", "workbench", {"plank": 16, "gold_bar": 4, "crystal": 1}, "chest_grand", 1, 10, 100, "Storage")
	_r("chest_starlight", "workbench", {"plank": 20, "starsteel_bar": 4, "crystal": 3}, "chest_starlight", 1, 15, 160, "Storage")
	var disp := {"bug_terrarium": {"plank": 6, "crystal": 1}, "aquarium": {"plank": 6, "crystal": 2},
		"gem_cabinet": {"plank": 8, "copper_bar": 1}, "curio_shelf": {"plank": 8, "log": 2}}
	var dtiers := [["", 2], ["_t2", 6], ["_t3", 10]]
	for base in disp:
		for i in dtiers.size():
			var cost := {}
			for k in disp[base]:
				cost[k] = int(disp[base][k]) * (1 + i * 2)
			var did: String = base + dtiers[i][0]
			_r(did, "workbench", cost, did, 1, dtiers[i][1], 30 * (1 + i), "Displays", 2.0)
	_r("barrel", "workbench", {"plank": 4, "copper_bar": 1}, "barrel", 1, 2, 10, "Farm")
	_r("tent", "workbench", {"plank": 4, "fiber": 10}, "tent", 1, 2, 12, "Farm")
	_r("workbench", "workbench", {"plank": 8, "stone": 4}, "workbench", 1, 2, 15, "Farm")
	_r("lamp_post", "workbench", {"plank": 3, "copper_bar": 1, "stone": 2}, "lamp_post", 1, 3, 14, "Farm")
	_r("cooking_station", "workbench", {"stone": 10, "copper_bar": 2, "plank": 4}, "cooking_station", 1, 3, 20, "Farm")
	_r("wheelbarrow", "workbench", {"plank": 4, "iron_bar": 1}, "wheelbarrow", 1, 4, 18, "Farm")
	# ---------------------------------------------------------- furniture
	_r("potted_plant", "workbench", {"stone": 3, "sweet_herb": 1}, "potted_plant", 1, 1, 5, "Furniture")
	_r("chair", "workbench", {"plank": 3}, "chair", 1, 2, 8, "Furniture")
	_r("armchair", "workbench", {"plank": 6, "fiber": 12}, "armchair", 1, 4, 22, "Furniture")
	_r("dresser", "workbench", {"plank": 10, "copper_bar": 1}, "dresser", 1, 4, 20, "Furniture")
	_r("rug", "workbench", {"fiber": 12, "wildflower": 3}, "rug", 1, 2, 10, "Furniture")
	_r("flag", "workbench", {"plank": 2, "fiber": 4, "wildflower": 2}, "flag", 1, 2, 8, "Furniture")
	_r("table", "workbench", {"plank": 5}, "table", 1, 3, 12, "Furniture")
	_r("lamp", "workbench", {"plank": 2, "copper_bar": 2}, "lamp", 1, 3, 14, "Furniture")
	_r("shelf", "workbench", {"plank": 6, "stone": 2}, "shelf", 1, 4, 16, "Furniture")
	_r("bed", "workbench", {"plank": 8, "fiber": 10}, "bed", 1, 4, 20, "Furniture")
	_r("couch", "workbench", {"plank": 8, "fiber": 16, "iron_bar": 1}, "couch", 1, 5, 30, "Furniture")
	# ---------------------------------------------------------- tiered tools (unlock at the tool's skill level)
	# Material chains avoid deadlocks: each tier only needs what the previous tier can gather.
	var mats := {
		2: {"copper_bar": 3, "log": 6},
		3: {"iron_bar": 4, "oak_log": 5},
		4: {"gold_bar": 5, "maple_log": 5, "maple_sap": 2},
		5: {"gold_bar": 4, "crystal": 6, "elder_log": 6},
	}
	var xp_by_tier := {2: 40, 3: 80, 4: 150, 5: 260}
	for base in GameplayTiers.TOOLS:
		var skill: String = GameplayTiers.TOOLS[base][2]
		for tier in range(2, 6):
			var inputs: Dictionary = {GameplayTiers.tool_id(base, tier - 1): 1}
			inputs.merge(mats[tier])
			if base in ["fishing_rod", "bug_net"]:
				inputs["fiber"] = 4 * tier
			var id := GameplayTiers.tool_id(base, tier)
			_r(id, "workbench", inputs, id, 1, GameplayTiers.level_for(tier), xp_by_tier[tier], "Tools", 2.2, skill)
			if _by_id.has(id):
				_by_id[id]["unlock"] = ToolWear.manual_key(tier)   # v13: needs Brann's manual for the tier
	# ---------------------------------------------------------- soil + bait
	_r("quality_bed", "workbench", {"maple_log": 4, "plank": 6, "stone": 6}, "quality_bed", 1, 4, 30, "Farm", 1.4, "", true)
	_r("star_lure", "workbench", {"gold_bar": 1, "crystal": 1}, "star_lure", 3, 8, 20, "Bait", 1.4, "fishing")
	_r("moonbait", "workbench", {"glow_grub": 2, "crystal": 1, "firefly": 1}, "moonbait", 2, 12, 35, "Bait", 1.6, "fishing")
	# ---------------------------------------------------------- story recipes (Narrative), learned from quests
	_r("hearth_lantern", "workbench", {"plank": 1, "copper_bar": 1, "fiber": 2}, "hearth_lantern", 1, 2, 12, "Furniture", 1.6, "", true)
	_r("star_telescope", "workbench", {"copper_bar": 3, "crystal": 1, "plank": 2}, "star_telescope", 1, 6, 40, "Furniture", 2.0, "", true)
	# ---------------------------------------------------------- event materials (Events)
	_r("starsteel_bar_shards", "workbench", {"starsteel_ore": 2, "starstone_shard": 2, "maple_log": 1}, "starsteel_bar", 1, 15, 60, "Smelting", 1.8, "mining")
	# ---------------------------------------------------------- cooking
	_r("baked_potato", "cooking", {"potato": 2}, "baked_potato", 1, 1, 8, "Meals")
	_r("mushroom_soup", "cooking", {"mushroom": 3, "sweet_herb": 1}, "mushroom_soup", 1, 1, 10, "Meals")
	_r("grilled_fish", "cooking", {"trout": 1, "sweet_herb": 1}, "grilled_fish", 1, 1, 10, "Meals")
	_r("grilled_fish_minnow", "cooking", {"minnow": 2, "sweet_herb": 1}, "grilled_fish", 1, 1, 10, "Meals")
	_r("berry_pie", "cooking", {"wild_berries": 4, "wheat": 2}, "berry_pie", 1, 3, 16, "Meals")
	_r("veggie_stew", "cooking", {"carrot": 2, "potato": 1, "onion": 1}, "veggie_stew", 1, 4, 20, "Meals")
	_r("pumpkin_soup", "cooking", {"pumpkin": 1, "onion": 1, "sweet_herb": 1}, "pumpkin_soup", 1, 5, 30, "Meals")
	for cid in ToolWear.CHEF_RECIPES:   # v13: taught by the chef at the kitchen pass
		if _by_id.has(cid):
			_by_id[cid]["unlock"] = "chef"
	_r("starlight_tea", "cooking", {"sweet_herb": 2, "wildflower": 1}, "starlight_tea", 1, 2, 10, "Meals", 1.4, "", true)
	_r("sunrise_loaf", "cooking", {"wheat": 3, "wild_berries": 2, "sweet_herb": 1}, "sunrise_loaf", 1, 3, 16, "Meals", 1.4, "", true)
	_r("fishermans_stew", "cooking", {"bass": 1, "potato": 1, "onion": 1}, "fishermans_stew", 1, 4, 20, "Meals", 1.4, "", true)
	# Housing SPEC v24 showcases (aquariums, bug displays): workbench recipes from src/housing/housing_catalogue.gd
	var hc = load("res://src/housing/housing_catalogue.gd") if ResourceLoader.exists("res://src/housing/housing_catalogue.gd") else null
	if hc and hc.has_method("recipes"):
		for x in hc.recipes():
			_r(x[0], x[1], x[2], x[3], x[4], x[5], x[6], x[7], 2.0, x[8])
	# ---------------------------------------------------------- SPEC v19 tracking tonics + rare crafts (Content Systems data)
	# Housing SPEC v24 showcases (aquariums, bug displays): workbench recipes from src/housing/housing_catalogue.gd
	var hc = load("res://src/housing/housing_catalogue.gd") if ResourceLoader.exists("res://src/housing/housing_catalogue.gd") else null
	if hc and hc.has_method("recipes"):
		for x in hc.recipes():
			_r(x[0], x[1], x[2], x[3], x[4], x[5], x[6], x[7], 2.0, x[8])
	var cd = load("res://src/content/content_defs.gd") if ResourceLoader.exists("res://src/content/content_defs.gd") else null
	if cd and cd.has_method("recipes"):
		for x in cd.recipes():
			_r(x[0], x[1], x[2], x[3], x[4], x[5], x[6], x[7], 1.6, x[8])
	_r("hearth_cake", "cooking", {"wheat": 2, "strawberry": 3, "maple_sap": 1}, "hearth_cake", 1, 6, 34, "Meals", 1.6, "", true)
