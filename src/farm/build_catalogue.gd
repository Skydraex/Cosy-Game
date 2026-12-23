class_name BuildCatalogue
extends RefCounted
## Everything a player can place on their plot. item id == buildable id.
##
## Entry fields (the SPEC contract is the first seven):
##   id, name, category ("building" | "furniture" | "decor"), cost {item: qty}, model (res path),
##   footprint: Vector2i  — size in whole metres (x = width along local X, y = depth along local Z)
##   level: int           — Building skill level needed
##   scale: float         — uniform model scale (KayKit medieval kit is tiny; furniture is 1:1)
##   xp: int              — Building XP when placed
##   display: String      — collector display category ("bug" | "fish" | "gem" | "curio"); types: kinds it holds
##   capacity: int        — chests: storage stack slots this chest adds to its placer's personal pool
##   use: String          — "" | "sleep" (a bed: lie down only, no sleeping since SPEC v11) | "chest" | "workbench" | "cooking" | "sit" | "well"
## Houses are NOT here: they come from the Housing team's blueprint rooms (SPEC v2 D).
##   collide: bool        — gets a collision box (rugs don't)
##   floor: bool          — flat item that may sit under furniture (rugs)
##   fence: bool          — fence piece, ends snap to other fences
##   soil: int            — soil bed size in tiles (1 or 3); creates plantable tiles. Snaps to the tile grid.
##   item_only: bool      — can only be placed from the bag (shop/crafted items), never from materials
##   source: String       — where an item_only thing comes from: "shop" (default) | "craft" (workbench; `cost` mirrors the recipe)
##                          Chests and collector displays are crafted-then-placed (decision 2026-12-20).
##   grow_bonus: float    — extra growth per watered day for crops in this bed (quality_bed 0.25)
##   desc: String

const MED := "res://assets/kaykit/medieval/buildings/"
const PROPS := "res://assets/kaykit/medieval/decoration/props/"
const FURN := "res://assets/kaykit/furniture/"
const CUSTOM := "res://assets/custom/farm/"
const HOUSING := "res://assets/custom/housing/"
const HOUSE_COLOUR := "blue"

static var _cache: Array = []
static var _by_id: Dictionary = {}

static func all() -> Array:
	if _cache.is_empty():
		_build()
	return _cache

static func get_entry(id: String) -> Dictionary:
	if _cache.is_empty():
		_build()
	return _by_id.get(id, {})

static func has(id: String) -> bool:
	return not get_entry(id).is_empty()

## Friendly "you need the item" line for item_only placeables (crafted at the workbench or bought).
static func need_item_text(id: String) -> String:
	var e := get_entry(id)
	if String(e.get("source", "shop")) == "craft":
		return "Craft a %s at a workbench first" % e.get("name", id)
	return "Buy a %s at the shop first" % e.get("name", id)

## Housing SPEC v24 Decor Storage, reached by path (Farm still compiles and runs without Housing's scripts):
## owned(id) = bag + Decor Storage; decor_add / decor_take are Farm's grant hooks (false = not decor / not handled).
static var _decor = null
static var _decor_checked := false
static func _decor_script():
	if not _decor_checked:
		_decor_checked = true
		var p := "res://src/housing/housing_decor.gd"
		if ResourceLoader.exists(p):
			var s = load(p)
			if s and s.has_method("owned") and s.has_method("take_owned"): _decor = s
	return _decor

static func owned(id: String) -> int:
	var d = _decor_script()
	return int(d.owned(id)) if d else Inventory.count(id)

static func decor_add(id: String, n: int) -> bool:
	var d = _decor_script()
	return bool(d.add(id, n)) if d else false

static func decor_take(id: String, n: int) -> bool:
	var d = _decor_script()
	return bool(d.take_owned(id, n)) if d else false

static func by_category(cat: String) -> Array:
	return all().filter(func(e): return e.category == cat)

static func _add(id: String, name: String, category: String, cost: Dictionary, model: String,
		footprint: Vector2i, level: int, extra: Dictionary = {}) -> void:
	var e := {"id": id, "name": name, "category": category, "cost": cost, "model": model,
		"footprint": footprint, "level": level, "scale": 1.0, "xp": 10, "use": "",
		"collide": true, "floor": false, "fence": false, "desc": ""}
	e.merge(extra, true)
	_cache.append(e)
	_by_id[id] = e

## Textured Props&Housing furniture if its GLB is there, else the KayKit model.
static func _furn(kit: String, kaykit: String) -> String:
	var p := HOUSING + kit + ".glb"
	return p if ResourceLoader.exists(p) else FURN + kaykit

## Interiors' textured kitchen range (same piece as the Lantern Kitchen) if present, else the KayKit stove.
static func _range_model() -> String:
	var p := "res://assets/custom/interiors/range.glb"
	return p if ResourceLoader.exists(p) else "res://assets/kaykit/restaurant/stove_multi.gltf"

static func _build() -> void:
	_cache = []
	_by_id = {}
	var c := HOUSE_COLOUR
	# --- buildings -----------------------------------------------------------------------
	# --- soil (bought at the shop / crafted; placed from the bag, snapped to the 2 m tile grid) ---
	_add("garden_plot", "Garden Plot", "soil", {}, CUSTOM + "garden_plot.glb", Vector2i(2, 2), 1,
		{"xp": 4, "soil": 1, "item_only": true, "collide": false, "desc": "A 1×1 patch of soil to plant in."})
	_add("garden_bed", "Garden Bed", "soil", {}, CUSTOM + "garden_bed.glb", Vector2i(6, 6), 1,
		{"xp": 15, "soil": 3, "item_only": true, "collide": false, "desc": "A 3×3 raised wooden bed."})
	_add("quality_bed", "Quality Bed", "soil", {}, CUSTOM + "quality_bed.glb", Vector2i(6, 6), 1,
		{"xp": 30, "soil": 3, "item_only": true, "collide": false, "grow_bonus": 0.25,
		"desc": "A 3×3 bed of composted soil: crops grow 25% faster."})
	_add("windmill", "Windmill", "building", {"log": 40, "plank": 60, "stone": 40, "copper_bar": 8}, MED + "%s/building_windmill_%s.gltf" % [c, c],
		Vector2i(7, 6), 6, {"scale": 7.0, "xp": 420, "desc": "A proud landmark for any farm."})
	_add("well", "Well", "building", {"stone": 30, "plank": 10, "copper_bar": 2}, MED + "%s/building_well_%s.gltf" % [c, c],
		Vector2i(3, 3), 3, {"scale": 4.5, "xp": 90, "use": "well", "desc": "A stone well with a little roof. Refill your watering can here."})
	# --- farm structures (custom models) -----------------------------------------------------
	_add("fence", "Wooden Fence", "building", {"plank": 2}, CUSTOM + "fence.glb",
		Vector2i(2, 1), 1, {"xp": 6, "fence": true, "desc": "Fence pieces snap together end to end."})
	_add("fence_gate", "Fence Gate", "building", {"plank": 4, "copper_bar": 1}, CUSTOM + "fence_gate.glb",
		Vector2i(2, 1), 1, {"xp": 10, "fence": true, "collide": false, "desc": "Walk-through gate that lines up with fences."})
	# chests = storage access points + capacity (stack slots) for the placer's personal pool (SPEC v7.2)
	_add("chest", "Small Chest", "furniture", {"plank": 8, "log": 2}, CUSTOM + "chest.glb",
		Vector2i(1, 1), 1, {"xp": 20, "use": "chest", "item_only": true, "source": "craft", "capacity": 40, "desc": "Opens your storage. +40 storage slots (each holds 999 of one item) when placed on your plot."})
	_add("chest_sturdy", "Sturdy Chest", "furniture", {"plank": 10, "copper_bar": 3}, CUSTOM + "chest_sturdy.glb",
		Vector2i(1, 1), 3, {"xp": 35, "use": "chest", "item_only": true, "source": "craft", "capacity": 80, "desc": "Copper-banded. +80 storage slots."})
	_add("chest_ironbound", "Ironbound Chest", "furniture", {"plank": 12, "iron_bar": 4}, CUSTOM + "chest_ironbound.glb",
		Vector2i(1, 1), 6, {"xp": 60, "use": "chest", "item_only": true, "source": "craft", "capacity": 150, "desc": "Iron-bound oak. +150 storage slots."})
	_add("chest_grand", "Grand Chest", "furniture", {"plank": 16, "gold_bar": 4, "crystal": 1}, CUSTOM + "chest_grand.glb",
		Vector2i(2, 1), 10, {"xp": 100, "use": "chest", "item_only": true, "source": "craft", "capacity": 250, "desc": "A gilded heirloom. +250 storage slots."})
	_add("chest_starlight", "Starlight Chest", "furniture", {"plank": 20, "starsteel_bar": 4, "crystal": 3}, CUSTOM + "chest_starlight.glb",
		Vector2i(2, 1), 15, {"xp": 160, "use": "chest", "item_only": true, "source": "craft", "capacity": 400, "desc": "Glimmers with starlight. +400 storage slots."})
	# collector displays (SPEC v7.3): store their own category outside main storage and show one of each item
	var disp := [["bug_terrarium", "Bug Terrarium", "bug", "A glass terrarium where your bugs flutter about.", {"plank": 6, "crystal": 1}],
		["aquarium", "Aquarium", "fish", "A bubbling tank for your favourite catches.", {"plank": 6, "crystal": 2}],
		["gem_cabinet", "Gem Cabinet", "gem", "Velvet-lined shelves that make gems sparkle.", {"plank": 8, "copper_bar": 1}],
		["curio_shelf", "Curio Shelf", "curio", "Little nooks for nests, amber and other rare finds.", {"plank": 8, "log": 2}]]
	var tiers := [["", "", 24, 2, 1.0], ["_t2", "Fine ", 48, 6, 1.15], ["_t3", "Grand ", 96, 10, 1.3]]
	for d in disp:
		for t in tiers:
			var cost := {}
			for k in d[4]: cost[k] = int(d[4][k]) * (1 + tiers.find(t) * 2)
			_add(d[0] + t[0], t[1] + d[1], "decor", cost, CUSTOM + "displays/" + d[0] + t[0] + ".glb",
				Vector2i(2, 1), t[3], {"xp": 30 * (1 + tiers.find(t)), "display": d[2], "types": t[2], "item_only": true, "source": "craft",
				"desc": "%s Holds %d kinds (999 each), outside your main storage." % [d[3], t[2]]})
	_add("workbench", "Workbench", "building", {"log": 6, "plank": 10, "stone": 4}, CUSTOM + "workbench.glb",
		Vector2i(2, 1), 1, {"xp": 30, "use": "workbench", "desc": "Craft tools and furniture at home."})
	_add("cooking_station", "Cooking Stove", "building", {"stone": 12, "copper_bar": 3, "plank": 4}, _range_model(),
		Vector2i(2, 2), 2, {"xp": 40, "use": "cooking", "scale": 1.0 if _range_model().ends_with(".glb") else 0.9, "desc": "Cook meals on your own farm."})
	_add("scarecrow", "Scarecrow", "decor", {"log": 3, "fiber": 6, "plank": 2}, CUSTOM + "scarecrow.glb",
		Vector2i(1, 1), 2, {"xp": 15, "desc": "Keeps an eye on the crops."})
	_add("lamp_post", "Lamp Post", "decor", {"log": 2, "copper_bar": 2, "crystal": 1}, CUSTOM + "lamp_post.glb",
		Vector2i(1, 1), 2, {"xp": 20, "desc": "Glows warmly after dark."})
	_add("hearth_lantern", "Hearth Lantern", "decor", {"copper_bar": 2, "plank": 3, "crystal": 1}, CUSTOM + "hearth_lantern.glb",
		Vector2i(1, 1), 3, {"xp": 25, "desc": "Copper and timber lantern with dragonfly-glass panes. Glows warmly at night."})
	_add("star_telescope", "Star Telescope", "decor", {"copper_bar": 4, "plank": 4, "crystal": 2}, CUSTOM + "star_telescope.glb",
		Vector2i(1, 1), 5, {"xp": 40, "desc": "A brass telescope on a tripod, for counting stars on clear nights."})
	# --- furniture (Props&Housing textured set, 1:1; KayKit Furniture Bits as fallback) -------
	_add("bed", "Cosy Bed", "furniture", {"plank": 12, "fiber": 10}, _furn("furn_bed", "bed_double_A.gltf"),
		Vector2i(2, 3) if ResourceLoader.exists(HOUSING + "furn_bed.glb") else Vector2i(3, 3), 1,
		{"xp": 25, "use": "sleep", "desc": "A quilted wooden bed. Lie down for a cosy rest."})
	_add("chair", "Wooden Chair", "furniture", {"plank": 4}, _furn("furn_chair", "chair_A_wood.gltf"),
		Vector2i(1, 1), 1, {"xp": 8, "use": "sit"})
	_add("table", "Table", "furniture", {"plank": 8}, _furn("furn_table", "table_medium.gltf"),
		Vector2i(2, 2), 1, {"xp": 12})
	_add("armchair", "Cosy Armchair", "furniture", {"plank": 6, "fiber": 12}, _furn("furn_armchair", "armchair_pillows.gltf"),
		Vector2i(1, 1), 2, {"xp": 20, "use": "sit", "desc": "A plump teal armchair with a mustard cushion."})
	_add("dresser", "Painted Dresser", "furniture", {"plank": 10, "copper_bar": 1}, _furn("furn_dresser", "cabinet_medium.gltf"),
		Vector2i(1, 1), 2, {"xp": 20, "use": "wardrobe", "desc": "Three painted drawers, brass knobs and a little mirror. Your home wardrobe: change and save outfits here."})   # UI v18: home wardrobe
	_add("couch", "Comfy Couch", "furniture", {"plank": 10, "fiber": 16}, FURN + "couch_pillows.gltf",
		Vector2i(3, 2), 3, {"xp": 30, "use": "sit"})
	_add("rug", "Striped Rug", "furniture", {"fiber": 12}, FURN + "rug_rectangle_stripes_A.gltf",
		Vector2i(3, 2), 1, {"xp": 8, "collide": false, "floor": true})
	_add("shelf", "Bookshelf", "furniture", {"plank": 10}, FURN + "shelf_B_large_decorated.gltf",
		Vector2i(2, 1), 3, {"xp": 18})
	_add("lamp", "Standing Lamp", "furniture", {"plank": 2, "copper_bar": 1}, _furn("furn_lamp", "lamp_standing.gltf"),
		Vector2i(1, 1), 3, {"xp": 15})
	_add("potted_plant", "Potted Cactus", "furniture", {"stone": 2, "fiber": 2}, FURN + "cactus_medium_A.gltf",
		Vector2i(1, 1), 1, {"xp": 6})
	# --- props (KayKit Medieval props, scaled up) ------------------------------------------
	_add("barrel", "Barrel", "decor", {"plank": 4}, PROPS + "barrel.gltf",
		Vector2i(1, 1), 1, {"xp": 6, "scale": 6.0})
	_add("crate", "Crate", "decor", {"plank": 3}, PROPS + "crate_A_big.gltf",
		Vector2i(1, 1), 1, {"xp": 5, "scale": 6.0})
	_add("flag", "Farm Flag", "decor", {"log": 1, "fiber": 6}, PROPS + "flag_green.gltf",
		Vector2i(1, 1), 2, {"xp": 10, "scale": 9.0})
	_add("tent", "Canvas Tent", "decor", {"log": 4, "fiber": 20}, PROPS + "tent.gltf",
		Vector2i(4, 4), 3, {"xp": 35, "scale": 7.0})
	_add("wheelbarrow", "Wheelbarrow", "decor", {"plank": 6, "iron_bar": 1}, PROPS + "wheelbarrow.gltf",
		Vector2i(2, 3), 2, {"xp": 15, "scale": 5.0})
	_add_external()

## Placeables owned by other teams' data (added if their scripts/items exist).
static func _add_external() -> void:
	for x in [["painted_boat", "Painted Boat", "A little rowing boat, freshly painted.", false],
			["star_globe", "Star Globe", "A brass globe of the night sky. Glows after dark.", true],
			["hearth_brazier", "Hearth Brazier", "A crackling brazier for chilly evenings.", true]]:
		if ItemDB.has(x[0]) and not _by_id.has(x[0]):
			var it := ItemDB.get_item(x[0])
			var model := String(it.get("model", ""))
			if model == "" or not ResourceLoader.exists(model): model = CUSTOM + x[0] + ".glb"
			_add(x[0], String(it.get("name", x[1])), "decor", {}, model, Vector2i(1, 1), 1,
				{"xp": 15, "item_only": true, "desc": x[2], "glow_at_night": x[3]})
	# Housing (SPEC v24): placeable starter props + showcases (src/housing/housing_catalogue.gd), by path so Farm
	# still compiles when Housing's script is missing.
	var housing := "res://src/housing/housing_catalogue.gd"
	if ResourceLoader.exists(housing):
		var hc = load(housing)
		if hc and hc.has_method("buildables"):
			for e in hc.buildables():
				if e is Dictionary and e.has("id") and not _by_id.has(e.id):
					_cache.append(e)
					_by_id[e.id] = e
	var social := "res://src/social/social_items.gd"
	if ResourceLoader.exists(social):
		var sc = load(social)
		if sc and sc.has_method("buildables"):
			for e in sc.buildables():
				if e is Dictionary and e.has("id") and not _by_id.has(e.id):
					var full := {"id": e.id, "name": e.get("name", e.id), "category": e.get("category", "decor"), "cost": e.get("cost", {}),
						"model": e.get("model", ""), "footprint": e.get("footprint", Vector2i(1, 1)), "level": int(e.get("level", 1)),
						"scale": 1.0, "xp": 5, "use": "", "collide": true, "floor": false, "fence": false, "desc": ""}
					full.merge(e, true)
					if not (full.footprint is Vector2i):
						var fpa = full.footprint
						full.footprint = Vector2i(int(fpa[0]), int(fpa[1])) if fpa is Array and fpa.size() >= 2 else Vector2i(1, 1)
					_cache.append(full)
					_by_id[full.id] = full

## Item definitions for every buildable (ItemDB field format). Gameplay's item table may include
## these directly: `items.append_array(BuildCatalogue.item_defs())`. Farm registers any missing.
static func item_defs() -> Array:
	var out := []
	for e in all():
		if e.category == "soil":
			continue  # soil items are defined by Gameplay (shop) — see item_data.gd
		var value := 0
		for k in e.cost:
			value += int(e.cost[k]) * 3
		out.append({"id": e.id, "name": e.name, "category": "building" if e.category == "building" else "furniture",
			"desc": e.desc if e.desc != "" else "Place it on your farm plot.", "stack": 20,
			"sell": max(1, value / 3), "buy": 0, "buildable": e.id,
			"icon": "res://assets/icons/%s.png" % e.id, "model": e.model})
	return out

## Human readable cost, e.g. "30 Logs, 40 Planks".
static func cost_text(id: String) -> String:
	var e := get_entry(id)
	var parts := []
	for k in e.get("cost", {}):
		parts.append("%d %s" % [e.cost[k], ItemDB.display_name(k)])
	return ", ".join(parts)
