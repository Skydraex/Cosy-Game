extends RefCounted
## Hearthvale item table. Loaded once by the ItemDB autoload (static func items()).
## Field reference: autoload/item_db.gd.  Balancing notes: src/gameplay/README.md.
##
## Model paths mirror tools/art/item_models.json (Art team). If that file exists at runtime its
## entries override MODELS, so Art can repoint models without touching this table.

const ICON_DIR := "res://assets/icons/"
const ART_MAP := "res://tools/art/item_models.json"

const MODELS := {
	"axe": "res://assets/custom/tools/axe.glb",
	"pickaxe": "res://assets/custom/tools/pickaxe.glb",
	"hoe": "res://assets/custom/tools/hoe.glb",
	"watering_can": "res://assets/custom/tools/watering_can.glb",
	"fishing_rod": "res://assets/custom/tools/fishing_rod.glb",
	"bug_net": "res://assets/custom/tools/bug_net.glb",
	"hammer": "res://assets/custom/tools/hammer.glb",
	"log": "res://assets/custom/items/log.glb",
	"plank": "res://assets/custom/items/plank.glb",
	"stone": "res://assets/custom/items/stone.glb",
	"copper_ore": "res://assets/custom/items/copper_ore.glb",
	"iron_ore": "res://assets/custom/items/iron_ore.glb",
	"gold_ore": "res://assets/custom/items/gold_ore.glb",
	"crystal": "res://assets/custom/items/crystal.glb",
	"copper_bar": "res://assets/custom/items/copper_bar.glb",
	"iron_bar": "res://assets/custom/items/iron_bar.glb",
	"gold_bar": "res://assets/custom/items/gold_bar.glb",
	"fiber": "res://assets/custom/items/fiber.glb",
	"mushroom": "res://assets/custom/items/mushroom.glb",
	"wild_berries": "res://assets/custom/items/wild_berries.glb",
	"wildflower": "res://assets/custom/items/wildflower.glb",
	"sweet_herb": "res://assets/custom/items/sweet_herb.glb",
	"grilled_fish": "res://assets/custom/food/grilled_fish.glb",
	"veggie_stew": "res://assets/kaykit/restaurant/stew_bowl.gltf",
	"baked_potato": "res://assets/custom/food/baked_potato.glb",
	"berry_pie": "res://assets/custom/food/berry_pie.glb",
	"mushroom_soup": "res://assets/custom/food/mushroom_soup.glb",
	"pumpkin_soup": "res://assets/custom/food/pumpkin_soup.glb",
	"house_cottage": "res://assets/kaykit/medieval/buildings/blue/building_home_A_blue.gltf",
	"house_farmhouse": "res://assets/kaykit/medieval/buildings/red/building_home_B_red.gltf",
	"windmill": "res://assets/kaykit/medieval/buildings/yellow/building_windmill_yellow.gltf",
	"well": "res://assets/kaykit/medieval/buildings/blue/building_well_blue.gltf",
	"fence": "res://assets/custom/farm/fence.glb",
	"fence_gate": "res://assets/custom/farm/fence_gate.glb",
	"chest": "res://assets/custom/farm/chest.glb",
	"workbench": "res://assets/custom/farm/workbench.glb",
	"cooking_station": "res://assets/kaykit/restaurant/stove_single.gltf",
	"scarecrow": "res://assets/custom/farm/scarecrow.glb",
	"lamp_post": "res://assets/custom/farm/lamp_post.glb",
	"bed": "res://assets/kaykit/furniture/bed_single_A.gltf",
	"chair": "res://assets/kaykit/furniture/chair_A_wood.gltf",
	"table": "res://assets/kaykit/furniture/table_medium.gltf",
	"couch": "res://assets/kaykit/furniture/couch_pillows.gltf",
	"rug": "res://assets/kaykit/furniture/rug_oval_A.gltf",
	"shelf": "res://assets/kaykit/furniture/shelf_B_large_decorated.gltf",
	"lamp": "res://assets/kaykit/furniture/lamp_standing.gltf",
	"potted_plant": "res://assets/kaykit/furniture/cactus_medium_A.gltf",
	"barrel": "res://assets/kaykit/medieval/decoration/props/barrel.gltf",
	"crate": "res://assets/kaykit/medieval/decoration/props/crate_A_big.gltf",
	"flag": "res://assets/kaykit/medieval/decoration/props/flag_green.gltf",
	"tent": "res://assets/kaykit/medieval/decoration/props/tent.gltf",
	"wheelbarrow": "res://assets/kaykit/medieval/decoration/props/wheelbarrow.gltf",
}

## Tool tiers: base id, display name, Skills tool kind, buy price of tier 1.
const TOOLS := [
	["axe", "Axe", "axe", "Fells trees for logs. Swing true, and mind your toes.", 60],
	["pickaxe", "Pickaxe", "pickaxe", "Cracks boulders and ore veins in the quarry.", 60],
	["hoe", "Hoe", "hoe", "Turns tired ground into soft, seed-ready soil.", 40],
	["watering_can", "Watering Can", "watering_can", "A dented old can that never seems to run dry.", 40],
	["fishing_rod", "Fishing Rod", "rod", "Cast near rippling water and wait for a nibble.", 80],
	["bug_net", "Bug Net", "net", "A soft mesh net for catching critters gently.", 50],
	["hammer", "Hammer", "hammer", "Builds, places and tidies things on your plot.", 50],
]
const TIER_NAMES := {2: "Copper", 3: "Iron"}
const TIER_DESC := {2: "Copper-banded: works noticeably faster.", 3: "Iron-forged: a seasoned gatherer's favourite."}

## [crop id, name, seed buy, crop sell, seed desc, crop desc]
const CROPS := [
	["carrot", "Carrot", 10, 22, "Quick-growing and forgiving. A first farm's best friend.", "Crunchy, sweet and very orange."],
	["potato", "Potato", 12, 26, "Plant the eyes and let the soil do the rest.", "Earthy and dependable. Bakes beautifully."],
	["onion", "Onion", 15, 32, "Patient bulbs that reward a little care.", "Brings a tear to the eye and flavour to the pot."],
	["wheat", "Wheat", 8, 16, "Golden stalks that sway in the valley breeze.", "A bundle of golden grain."],
	["tomato", "Tomato", 20, 30, "Climbing vines heavy with summer fruit.", "Sun-warm and bursting with juice."],
	["strawberry", "Strawberry", 25, 34, "Low runners that fruit in tidy little clusters.", "The sweetest thing in the valley."],
	["corn", "Corn", 30, 55, "Grows taller than you. Give it room.", "Plump golden kernels on the cob."],
	["pumpkin", "Pumpkin", 40, 95, "A slow, sprawling vine with a big payoff.", "A hefty, round prize-winner."],
]

static func items() -> Array:
	var models := _model_map()
	var out: Array = []
	var add := func(d: Dictionary) -> void:
		var id: String = d.id
		if not d.has("icon"):
			d.icon = ICON_DIR + id + ".png"
		if not d.has("model"):
			d.model = models.get(id, "")
		out.append(d)

	# ---------------------------------------------------------------- tools (3 tiers)
	for t in TOOLS:
		var base: String = t[0]
		add.call({"id": base, "name": t[1], "category": "tool", "tool": t[2], "tier": 1, "desc": t[3],
			"buy": t[4], "sell": int(t[4] / 5), "stack": 1})
		for tier in [2, 3]:
			add.call({"id": "%s_%s" % [base, TIER_NAMES[tier].to_lower()], "name": "%s %s" % [TIER_NAMES[tier], t[1]],
				"category": "tool", "tool": t[2], "tier": tier, "desc": t[3] + " " + TIER_DESC[tier],
				"buy": 0, "sell": int(t[4] / 5) * (tier * 2), "stack": 1,
				"icon": ICON_DIR + base + ".png", "model": models.get(base, ""), "base_tool": base})

	# ---------------------------------------------------------------- seeds + crops
	for c in CROPS:
		var cid: String = c[0]
		add.call({"id": "seed_" + cid, "name": "%s Seeds" % c[1], "category": "seed", "crop": cid,
			"desc": c[4], "buy": c[2], "sell": max(1, int(c[2] / 2)), "stack": 99})
		add.call({"id": cid, "name": c[1], "category": "crop", "desc": c[5], "sell": c[3], "stack": 99,
			"energy": 1 if cid in ["strawberry", "carrot", "tomato"] else 0})

	# ---------------------------------------------------------------- resources
	var res := [
		["log", "Log", "resource", 4, "A sturdy length of timber. Smells like the forest."],
		["plank", "Plank", "resource", 10, "Planed smooth and ready for building."],
		["stone", "Stone", "resource", 3, "Good honest rock. Builders always need more."],
		["fiber", "Plant Fiber", "resource", 2, "Tough grassy strands for twine and thatch."],
		["copper_ore", "Copper Ore", "ore", 10, "Rock threaded with warm orange veins."],
		["iron_ore", "Iron Ore", "ore", 18, "Heavy, rust-flecked ore from deeper seams."],
		["gold_ore", "Gold Ore", "ore", 35, "It glints even in the shade."],
		["crystal", "Crystal", "ore", 60, "A clear shard humming with quiet light."],
		["copper_bar", "Copper Bar", "resource", 36, "Smelted copper, bright as a sunrise."],
		["iron_bar", "Iron Bar", "resource", 62, "A dense, dark bar of worked iron."],
		["gold_bar", "Gold Bar", "resource", 125, "Gleaming and heavier than it looks."],
	]
	for r in res:
		add.call({"id": r[0], "name": r[1], "category": r[2], "sell": r[3], "desc": r[4], "stack": 99})

	# ---------------------------------------------------------------- forage
	var forage := [
		["mushroom", "Mushroom", 12, "A plump forest cap. Lovely in soup."],
		["wild_berries", "Wild Berries", 8, "Tart little berries, warm from the sun."],
		["wildflower", "Wildflower", 10, "A cheerful posy picked from the meadow."],
		["sweet_herb", "Sweet Herb", 14, "Fragrant leaves that brighten any dish."],
	]
	for f in forage:
		add.call({"id": f[0], "name": f[1], "category": "forage", "sell": f[2], "desc": f[3], "stack": 99,
			"energy": 1 if f[0] == "wild_berries" else 0})

	# ---------------------------------------------------------------- fish
	var fish := [
		["minnow", "Minnow", 12, "common", "A tiny silver darter. Everyone's first catch."],
		["trout", "Trout", 28, "common", "Speckled and quick, loves cool running water."],
		["carp", "Carp", 30, "uncommon", "A whiskered old soul of the still lake."],
		["bass", "Bass", 34, "uncommon", "Big-mouthed and bold. Puts up a fight."],
		["salmon", "Salmon", 60, "rare", "Strong swimmer from the river's upper reaches."],
		["koi", "Koi", 150, "epic", "Painted in sunset colours. Said to bring luck."],
	]
	for f in fish:
		add.call({"id": f[0], "name": f[1], "category": "fish", "sell": f[2], "rarity": f[3], "desc": f[4], "stack": 30})

	# ---------------------------------------------------------------- bugs
	var bugs := [
		["butterfly", "Butterfly", 18, "common", "Dances from flower to flower on sunny days."],
		["ladybug", "Ladybug", 16, "common", "A tiny polka-dotted friend to every gardener."],
		["beetle", "Beetle", 14, "common", "A shiny little armoured trundler of the forest floor."],
		["dragonfly", "Dragonfly", 30, "uncommon", "Glittering wings that hum over the water."],
		["moth", "Moth", 22, "uncommon", "A soft, dusky flier drawn to lantern light."],
		["firefly", "Firefly", 26, "rare", "Carries its own little lantern through the night."],
	]
	for b in bugs:
		add.call({"id": b[0], "name": b[1], "category": "bug", "sell": b[2], "rarity": b[3], "desc": b[4], "stack": 30})

	# ---------------------------------------------------------------- food (cooking)
	# energy == minutes of the "Well-Fed" buff (gather faster).
	var food := [
		["baked_potato", "Baked Potato", 60, 4, "Fluffy inside, crispy skin, a pinch of herbs."],
		["grilled_fish", "Grilled Fish", 62, 5, "Charred over an open flame with sweet herbs."],
		["mushroom_soup", "Mushroom Soup", 58, 5, "Creamy, earthy and warming to the toes."],
		["berry_pie", "Berry Pie", 75, 6, "Golden crust, jammy wild berry filling."],
		["veggie_stew", "Veggie Stew", 118, 7, "A hearty pot of garden veg. Tastes like home."],
		["pumpkin_soup", "Pumpkin Soup", 165, 10, "Velvety, spiced and the colour of autumn."],
	]
	for f in food:
		add.call({"id": f[0], "name": f[1], "category": "food", "sell": f[2], "energy": f[3], "desc": f[4], "stack": 20})

	# ---------------------------------------------------------------- buildables
	# [id, name, category, buy (0 = craft/build only), sell, stack, desc]
	var builds := [
		["house_cottage", "Cosy Cottage", "building", 0, 0, 1, "A snug little home with a blue roof."],
		["house_farmhouse", "Farmhouse", "building", 0, 0, 1, "A roomy red-roofed farmhouse for a growing farm."],
		["windmill", "Windmill", "building", 0, 0, 1, "Sails that turn lazily in the valley wind."],
		["well", "Well", "building", 0, 0, 1, "Cool, clear water drawn straight from the hills."],
		["fence", "Wooden Fence", "building", 6, 2, 99, "Keeps the paths tidy and the crops cosy."],
		["fence_gate", "Fence Gate", "building", 15, 5, 20, "A swinging gate for your fence line."],
		["chest", "Storage Chest", "building", 0, 20, 20, "A sturdy chest for everything that won't fit in your bag."],
		["workbench", "Workbench", "building", 0, 25, 5, "Your own bench for crafting at home."],
		["cooking_station", "Cooking Stove", "building", 0, 30, 5, "A little stove for home cooking."],
		["scarecrow", "Scarecrow", "building", 0, 12, 20, "Keeps the crows guessing."],
		["lamp_post", "Lamp Post", "building", 0, 18, 20, "A warm glow for evening strolls."],
		["tent", "Tent", "building", 0, 20, 5, "A canvas shelter for camping under the stars."],
		["bed", "Single Bed", "furniture", 120, 30, 10, "Crisp sheets and a plump pillow. Sweet dreams."],
		["chair", "Wooden Chair", "furniture", 35, 8, 20, "A simple chair for sitting and sipping tea."],
		["table", "Wooden Table", "furniture", 60, 15, 20, "Room enough for a supper for two."],
		["couch", "Comfy Couch", "furniture", 150, 35, 10, "Squashy cushions you'll sink right into."],
		["rug", "Oval Rug", "furniture", 45, 10, 20, "Soft underfoot, warm in the winter."],
		["shelf", "Bookshelf", "furniture", 90, 22, 10, "Lined with well-loved books and trinkets."],
		["lamp", "Standing Lamp", "furniture", 55, 12, 20, "A soft pool of light for reading corners."],
		["potted_plant", "Potted Cactus", "furniture", 25, 6, 20, "Low-maintenance and full of personality."],
		["barrel", "Barrel", "furniture", 0, 6, 20, "Holds rainwater, apples or secrets."],
		["crate", "Crate", "furniture", 0, 5, 20, "Stack them up. Farm life is mostly crates."],
		["flag", "Banner Flag", "furniture", 30, 6, 20, "Fly your colours proudly over your plot."],
		["wheelbarrow", "Wheelbarrow", "furniture", 0, 15, 10, "Squeaky wheel, endless uses."],
	]
	for b in builds:
		add.call({"id": b[0], "name": b[1], "category": b[2], "buy": b[3], "sell": b[4], "stack": b[5],
			"desc": b[6], "buildable": b[0]})
	return out

static func _model_map() -> Dictionary:
	var m: Dictionary = MODELS.duplicate()
	for c in CROPS:
		m["seed_" + c[0]] = "res://assets/custom/farm/seed_%s.glb" % c[0]
		m[c[0]] = "res://assets/custom/crops/%s_item.glb" % c[0]
	for f in ["minnow", "trout", "bass", "carp", "salmon", "koi"]:
		m[f] = "res://assets/custom/fish/%s.glb" % f
	for b in ["butterfly", "beetle", "dragonfly", "ladybug", "firefly", "moth"]:
		m[b] = "res://assets/custom/bugs/%s.glb" % b
	if FileAccess.file_exists(ART_MAP):
		var f := FileAccess.open(ART_MAP, FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				for k in d:
					if String(d[k]) != "":
						m[k] = String(d[k])
	return m
