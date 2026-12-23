class_name HousingCatalogue
extends RefCounted
## SPEC v24 (Housing): placeable starter props, home showcases, wallpapers and floors.
## Farm's BuildCatalogue pulls `buildables()` in (its _add_external hook), so every entry here is an ordinary
## Farm building: build mode moves / rotates / picks it up (grid snap, Z free), per-visitor permissions apply.
## Gameplay's Recipes pull `recipes()` (workbench) the same way. Progression references the ids in SHOWCASES / FINISHES.
##
## Extra entry fields used here (BuildCatalogue keeps unknown keys):
##   wall: bool      — hangs on a wall (curtains, frames, clock). Never blocks, or is blocked by, other objects.
##   clutter: bool   — small tuck-in pieces (plants, basket, books): same overlap rule as wall pieces.
##   tabletop: bool  — may stand on a SURFACES piece (table, bedside table, dresser): placed on its top.
##   glow_at_night   — FarmBuilding adds a warm night light.
##   showcase: String — "fish" | "bug": a HousingShowcase (src/housing/housing_showcase.gd) with `slots` species.

const KIT := "res://assets/custom/housing/"
const KAYKIT_FURN := "res://assets/kaykit/furniture/"
const SHOWCASE_DIR := "res://src/housing/showcase/"

## Old baked starter furniture id (HouseRoom.FURN / house data "furn") -> buildable id.
const STARTER_MAP := {
	"bed": "bed", "table": "table", "chair": "chair", "dresser": "dresser", "armchair": "armchair", "lamp": "lamp",
	"rug_pattern": "rug_pattern", "bedside": "bedside_table", "basket": "yarn_basket", "plant_floor": "floor_plant",
	"curtains": "curtains", "clock": "wall_clock", "shelf_books": "wall_shelf_books", "herbs": "herb_bundle",
	"frame_a": "painting_meadow", "frame_b": "painting_harbour", "hydrangea_blue": "hydrangea_blue",
	"hydrangea_pink": "hydrangea_pink", "chest": "chest",
	# KayKit leftovers from the very first starter set
	"rug": "rug", "shelf": "shelf", "plant": "potted_plant", "books": "book_stack",
}

## Surfaces small "tabletop" decor can stand on: buildable id -> top height above the floor (m).
const SURFACES := {"table": 0.78, "bedside_table": 0.55, "dresser": 0.95}

## Wall pieces were authored with their back on the wall line (|x| or |z| = 1.95 in a 3×3 room). Moved 3 cm into the
## room on migration so "inside the house" (floor height) is never decided by float noise on the boundary.
const WALL_INSET := 0.03

## Showcases (SPEC v24 part 5). slots = species it can hold. size: inner volume (m) the creatures move in.
const SHOWCASES := {
	"aquarium_tabletop": {"name": "Tabletop Aquarium", "kind": "fish", "slots": 3, "category": "furniture",
		"desc": "A little glass tank on a slim stand. Pick up to 3 kinds of fish you've caught and watch them swim."},
	"aquarium_large": {"name": "Large Aquarium", "kind": "fish", "slots": 8, "category": "furniture",
		"desc": "A long oak-framed tank with plants and bubbles. Holds 8 kinds of fish you've caught."},
	"aquarium_grand": {"name": "Grand Aquarium", "kind": "fish", "slots": 16, "category": "decor",
		"desc": "A big walk-past display for your plot, on a stone plinth. Holds 16 kinds of fish you've caught."},
	"terrarium_small": {"name": "Bug Terrarium Jar", "kind": "bug", "slots": 4, "category": "furniture",
		"desc": "A mossy glass terrarium on a stand. Pick up to 4 kinds of bugs you've caught."},
	"bug_house": {"name": "Bug House", "kind": "bug", "slots": 12, "category": "decor",
		"desc": "A little glasshouse you can walk through, full of flowers. Holds 12 kinds of bugs you've caught."},
}

## Wallpapers and floors (Decor Storage only; applied to a room from the Decor panel, never used up).
## pattern: the procedural look in house_finish.gdshader (walls 0 stripes, 1 dots, 2 gingham, 3 floral, 4 river fish, 5 butterflies;
## floors 0 planks, 1 tiles, 2 check, 3 herringbone, 4 pebbles). Ids from other teams' registries (Progression) are adopted here.
const FINISHES := {
	# everyday set (shop / crafting)
	"wallpaper_cream_stripe": {"name": "Cream Stripe Wallpaper", "kind": "wallpaper", "pattern": 0, "a": Color("f3e6cc"), "b": Color("e2cfa8")},
	"wallpaper_sage_dots": {"name": "Sage Dot Wallpaper", "kind": "wallpaper", "pattern": 1, "a": Color("b9c9a4"), "b": Color("f1ead2")},
	"wallpaper_rose_floral": {"name": "Rose Floral Wallpaper", "kind": "wallpaper", "pattern": 3, "a": Color("f2d9d2"), "b": Color("d98a8a")},
	"wallpaper_sky_gingham": {"name": "Sky Gingham Wallpaper", "kind": "wallpaper", "pattern": 2, "a": Color("dfeaf2"), "b": Color("9fbdd6")},
	"floor_honey_planks": {"name": "Honey Plank Floor", "kind": "floor", "pattern": 0, "a": Color("c99a5e"), "b": Color("a87a45")},
	"floor_terracotta": {"name": "Terracotta Tile Floor", "kind": "floor", "pattern": 1, "a": Color("d08a62"), "b": Color("b86e4c")},
	"floor_cottage_check": {"name": "Cottage Check Floor", "kind": "floor", "pattern": 2, "a": Color("efe6d4"), "b": Color("6f8f86")},
	# accomplishment rewards (ids + names from Progression's codex.json; Progression registers the items)
	"wallpaper_fern_and_feather": {"name": "Fern and Feather", "kind": "wallpaper", "pattern": 3, "a": Color("e4ead2"), "b": Color("8fa66a")},
	"wallpaper_rippling_reeds": {"name": "Rippling Reeds", "kind": "wallpaper", "pattern": 4, "a": Color("d6e8e8"), "b": Color("6f9fa6")},
	"wallpaper_honeycomb_garden": {"name": "Honeycomb Garden", "kind": "wallpaper", "pattern": 5, "a": Color("f6e7c4"), "b": Color("d9a548")},
	"wallpaper_lantern_night": {"name": "Lantern Night", "kind": "wallpaper", "pattern": 1, "a": Color("3f4a6b"), "b": Color("f2c76a")},
	"floor_woodland_moss": {"name": "Woodland Moss", "kind": "floor", "pattern": 4, "a": Color("6f8a4a"), "b": Color("93ab66")},
	"floor_quarry_slate": {"name": "Quarry Slate", "kind": "floor", "pattern": 1, "a": Color("7c7f86"), "b": Color("666a72")},
	"floor_harvest_parquet": {"name": "Harvest Parquet", "kind": "floor", "pattern": 3, "a": Color("b98a5c"), "b": Color("8f6539")},
	"floor_river_pebble": {"name": "River Pebble", "kind": "floor", "pattern": 4, "a": Color("b3aa9a"), "b": Color("8f9aa0")},
	"floor_hearth_tile": {"name": "Hearth Tile", "kind": "floor", "pattern": 1, "a": Color("b4664a"), "b": Color("9a5038")},
}

static func is_showcase(id: String) -> bool:
	return SHOWCASES.has(id)

static func is_finish(id: String) -> bool:
	return FINISHES.has(id)

static func _kit(name: String, fallback := "") -> String:
	var p := KIT + name + ".glb"
	if ResourceLoader.exists(p) or fallback == "": return p
	return fallback

## Entries in BuildCatalogue's field format (footprint/level/cost like the rest of the furniture).
static func buildables() -> Array:
	var out := []
	var f := func(id: String, nm: String, cat: String, cost: Dictionary, model: String, fp: Vector2i, lvl: int, extra: Dictionary) -> void:
		var e := {"id": id, "name": nm, "category": cat, "cost": cost, "model": model, "footprint": fp, "level": lvl,
			"scale": 1.0, "xp": 8, "use": "", "collide": true, "floor": false, "fence": false, "desc": "", "housing": true}
		e.merge(extra, true)
		out.append(e)
	# --- starter props (Props&Housing decor kit) -------------------------------------------------------
	f.call("rug_pattern", "Patterned Oval Rug", "furniture", {"fiber": 10, "wildflower": 2}, _kit("decor_rug"), Vector2i(2, 2), 1,
		{"collide": false, "floor": true, "desc": "A soft oval rug with a cosy border. Furniture can stand on it."})
	f.call("bedside_table", "Bedside Table", "furniture", {"plank": 4}, _kit("decor_bedside"), Vector2i(1, 1), 1,
		{"glow_at_night": true, "desc": "A little table with a candle for bedtime reading."})
	f.call("yarn_basket", "Yarn Basket", "furniture", {"fiber": 6}, _kit("decor_basket"), Vector2i(1, 1), 1,
		{"clutter": true, "tabletop": true, "desc": "A woven basket of yarn balls, ready for a quiet evening."})
	f.call("floor_plant", "Potted Fern", "furniture", {"stone": 2, "sweet_herb": 1}, _kit("decor_plant"), Vector2i(1, 1), 1,
		{"clutter": true, "tabletop": true, "desc": "A leafy fern in a glazed pot."})
	f.call("curtains", "Cottage Curtains", "furniture", {"fiber": 8}, _kit("decor_curtains"), Vector2i(2, 1), 1,
		{"collide": false, "wall": true, "desc": "Curtains with a scalloped pelmet. Hang them by a window."})
	f.call("wall_clock", "Wall Clock", "furniture", {"plank": 2, "copper_bar": 1}, _kit("decor_clock"), Vector2i(1, 1), 2,
		{"collide": false, "wall": true, "desc": "A round clock with a gentle tick."})
	f.call("wall_shelf_books", "Book Shelf with Candles", "furniture", {"plank": 3}, _kit("decor_shelf_books"), Vector2i(1, 1), 1,
		{"collide": false, "wall": true, "desc": "A wall shelf of well-loved books and two candles."})
	f.call("herb_bundle", "Hanging Herbs", "furniture", {"sweet_herb": 3, "fiber": 1}, _kit("decor_herbs"), Vector2i(1, 1), 1,
		{"collide": false, "wall": true, "desc": "Bundles of herbs drying on a peg."})
	f.call("painting_meadow", "Meadow Painting", "furniture", {"plank": 2, "wildflower": 2}, _kit("decor_frame_a"), Vector2i(1, 1), 1,
		{"collide": false, "wall": true, "desc": "A framed painting of a summer meadow."})
	f.call("painting_harbour", "Harbour Painting", "furniture", {"plank": 2, "wildflower": 2}, _kit("decor_frame_b"), Vector2i(1, 1), 1,
		{"collide": false, "wall": true, "desc": "A framed painting of a sleepy harbour."})
	f.call("hydrangea_blue", "Blue Hydrangea", "decor", {"wildflower": 3, "fiber": 2}, _kit("decor_hydrangea_blue"), Vector2i(1, 1), 1,
		{"collide": false, "clutter": true, "desc": "A plump blue hydrangea bush for the porch."})
	f.call("hydrangea_pink", "Pink Hydrangea", "decor", {"wildflower": 3, "fiber": 2}, _kit("decor_hydrangea_pink"), Vector2i(1, 1), 1,
		{"collide": false, "clutter": true, "desc": "A plump pink hydrangea bush for the porch."})
	f.call("book_stack", "Stack of Books", "furniture", {"plank": 1, "fiber": 2}, KAYKIT_FURN + "book_set.gltf", Vector2i(1, 1), 1,
		{"collide": false, "clutter": true, "tabletop": true, "scale": 0.6, "desc": "A small pile of favourite books."})
	# --- showcases ------------------------------------------------------------------------------------
	var costs := {"aquarium_tabletop": [{"plank": 4, "crystal": 1}, 2, Vector2i(1, 1)],
		"aquarium_large": [{"plank": 10, "crystal": 3, "copper_bar": 2}, 5, Vector2i(2, 1)],
		"aquarium_grand": [{"plank": 16, "stone": 20, "crystal": 6, "iron_bar": 4}, 9, Vector2i(4, 2)],
		"terrarium_small": [{"plank": 4, "crystal": 1, "fiber": 4}, 2, Vector2i(1, 1)],
		"bug_house": [{"plank": 24, "crystal": 6, "fiber": 12, "iron_bar": 2}, 8, Vector2i(4, 3)]}
	for id in SHOWCASES:
		var s: Dictionary = SHOWCASES[id]
		var c: Array = costs[id]
		f.call(id, String(s.name), String(s.category), c[0], SHOWCASE_DIR + id + ".tscn", c[2], int(c[1]),
			{"showcase": String(s.kind), "slots": int(s.slots), "item_only": true, "source": "craft", "xp": 25 + int(s.slots) * 3,
			"collide": id != "bug_house", "desc": String(s.desc)})
	return out

## Workbench recipes in Recipes._r order: [id, station, inputs, output, qty, level, xp, group, skill].
static func recipes() -> Array:
	register_items()   # Recipes skips outputs ItemDB doesn't know yet (it may build before Farm registers buildables)
	var out := []
	for e in buildables():
		if not bool(e.get("item_only", false)): continue
		out.append([String(e.id), "workbench", (e.cost as Dictionary).duplicate(), String(e.id), 1, int(e.level), int(e.xp), "Displays", "building"])
	return out

## Registers every item of this catalogue that ItemDB doesn't know yet (buildables + wallpapers/floors).
static func register_items() -> void:
	for e in buildables():
		if ItemDB.has(String(e.id)): continue
		var value := 0
		for k in e.cost: value += int(e.cost[k]) * 3
		ItemDB.register({"id": e.id, "name": e.name, "category": "furniture", "desc": e.desc, "stack": 20,
			"sell": maxi(1, value / 3), "buy": 0, "buildable": e.id, "icon": "res://assets/icons/%s.png" % e.id, "model": e.model})
	for d in finish_item_defs():
		if not ItemDB.has(String(d.id)): ItemDB.register(d)

## ItemDB entries for wallpapers and floors (they are not buildables; they live in Decor Storage).
static func finish_item_defs() -> Array:
	var out := []
	for id in FINISHES:
		var d: Dictionary = FINISHES[id]
		var kind := String(d.kind)
		out.append({"id": id, "name": String(d.name), "category": kind, "decor": true, "surface": "wall" if kind == "wallpaper" else "floor",
			"desc": String(d.get("desc", "Paint a room's %s with it from Decor Storage. Never used up." % ("walls" if kind == "wallpaper" else "floor"))),
			"stack": 99, "sell": 20, "buy": 0, "icon": "res://assets/icons/%s.png" % id, "model": ""})
	return out
