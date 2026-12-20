class_name SocialItems
extends RefCounted
## Hearth Token vendor stock: exclusive cosy decor you can only get by helping neighbours.
## ItemDB format (see autoload/item_db.gd). Gameplay's item table can load these like the fishing items:
##   var so = load("res://src/social/social_items.gd"); extra.append_array(so.items())
## Until it does, SocialManager registers any that are missing at runtime (ItemDB.register).
## Farm can make them placeable from `SocialItems.buildables()` (BuildCatalogue entry format, item_only).

const ENV := "res://assets/custom/environment/decor/"

## [id, name, token price, model, footprint (m), desc, scale]
const STOCK := [
	["friendship_bunting", "Friendship Bunting", 12, ENV + "bunting.glb", Vector2i(3, 1),
		"Patchwork pennants stitched from everyone's scraps. Strings happily between posts.", 1.0],
	["twinkle_lights", "Twinkle Lights", 18, ENV + "string_lights.glb", Vector2i(3, 1),
		"A garland of warm fairy lights that glow softly once the sun sets.", 1.0],
	["cosy_birdhouse", "Cosy Birdhouse", 10, ENV + "birdhouse.glb", Vector2i(1, 1),
		"A tiny house with a round door. The finches say thank you.", 1.0],
	["glowcap_ring", "Glowcap Ring", 14, ENV + "mushrooms_glow.glb", Vector2i(1, 1),
		"A fairy ring of softly glowing mushrooms. Lovely by moonlight.", 1.0],
	["neighbour_mailbox", "Neighbour's Mailbox", 8, ENV + "mailbox.glb", Vector2i(1, 1),
		"A cheerful painted mailbox for thank-you notes.", 1.0],
	["picnic_blanket", "Gingham Picnic Blanket", 10, ENV + "picnic_blanket.glb", Vector2i(2, 2),
		"Soft checked blanket for lazy afternoons. Furniture can sit on it.", 1.0],
	["tulip_bed", "Tulip Bed", 9, ENV + "flowers_tulips.glb", Vector2i(1, 1),
		"A bright drift of tulips that never needs watering.", 1.0],
	["rose_arch", "Climbing Rose Arch", 26, ENV + "garden_arch.glb", Vector2i(2, 1),
		"A garden arch wrapped in climbing roses. Walk through it every morning.", 1.0],
	["garden_swing", "Garden Swing", 30, ENV + "swing.glb", Vector2i(2, 2),
		"A gentle wooden swing for two. Best enjoyed at golden hour.", 1.0],
	["picnic_set", "Picnic Table Set", 22, ENV + "picnic_table.glb", Vector2i(2, 2),
		"A sturdy table with benches, for long lunches with friends.", 1.0],
	["lantern_post_cosy", "Hearth Lantern Post", 16, ENV + "lantern_post.glb", Vector2i(1, 1),
		"A curly iron lantern post with a warm hearth-fire glow at night.", 1.0],
	["hydrangea_bush", "Hydrangea Bush", 7, ENV + "bush_hydrangea.glb", Vector2i(1, 1),
		"Big pom-pom flowers in blue and lilac.", 1.0],
]

static func price(id: String) -> int:
	for e in STOCK:
		if e[0] == id:
			return int(e[2])
	return 0

static func is_vendor_item(id: String) -> bool:
	return price(id) > 0

static func ids() -> Array:
	return STOCK.map(func(e): return e[0])

## ItemDB entries. Not sellable at the shop (exclusive), stack 10, category "furniture" so the build menu
## and Farm's placement treat them as decor; `token_price` is informational for tooltips.
static func items() -> Array:
	var out := []
	for e in STOCK:
		out.append({"id": e[0], "name": e[1], "category": "furniture", "desc": e[5], "stack": 10,
			"sell": 0, "buy": 0, "buildable": e[0], "icon": "res://assets/icons/%s.png" % e[0],
			"model": e[3], "token_price": e[2], "exclusive": "Hearth Token reward"})
	return out

## BuildCatalogue-format entries for Farm (all item_only: placed from the bag, never built from materials).
static func buildables() -> Array:
	var out := []
	for e in STOCK:
		out.append({"id": e[0], "name": e[1], "category": "decor", "cost": {}, "model": e[3],
			"footprint": e[4], "level": 1, "scale": e[6], "xp": 5, "use": "", "collide": e[0] != "picnic_blanket",
			"floor": e[0] == "picnic_blanket", "fence": false, "item_only": true, "desc": e[5],
			"glow_at_night": e[0] in ["twinkle_lights", "glowcap_ring", "lantern_post_cosy"]})
	return out

## Adds any vendor item ItemDB doesn't know yet (until Gameplay's item table loads social_items.gd itself).
static func register_missing() -> void:
	for d in items():
		if not ItemDB.has(d.id):
			ItemDB.register(d)
