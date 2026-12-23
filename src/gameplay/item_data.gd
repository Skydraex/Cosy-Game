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

## Tools: base id, display noun, ItemDB tool kind, description, tier-1 shop price.
## Tiers 2-5 (Copper/Iron/Gold/Starsteel) are crafted at the workbench; see GameplayTiers.
const TOOLS := [
	["axe", "Axe", "axe", "Fells trees for logs. Swing true, and mind your toes.", 60],
	["pickaxe", "Pickaxe", "pickaxe", "Cracks boulders and ore veins in the quarry.", 60],
	["hoe", "Hoe", "hoe", "Turns soft soil into neat, seed-ready rows.", 40],
	["watering_can", "Watering Can", "watering_can", "A dented old can. Refill it at the well or any water.", 40],
	["fishing_rod", "Fishing Rod", "rod", "Cast near rippling water and wait for a nibble.", 80],
	["bug_net", "Bug Net", "net", "A soft mesh net for catching critters gently.", 50],
]
const TIER_DESC := {
	2: "Copper-banded and quicker to work with. Needs level 3.",
	3: "Iron-forged and sturdy. Needs level 6.",
	4: "Gilded and gleaming; handles almost anything. Needs level 10.",
	5: "Starsteel hums with faint starlight. Needs level 15.",
}
## Farming tool reach per tier (for the Farm team): hoe tiles / watering pattern + can capacity.
const FARM_TIER := {
	1: {"area": "1", "capacity": 10}, 2: {"area": "3 in a row", "capacity": 20}, 3: {"area": "3x3", "capacity": 40},
	4: {"area": "3x3 fast", "capacity": 80}, 5: {"area": "5x5", "capacity": -1},
}

## Farming level needed to buy each seed (SPEC DESIGN v2 §C).
const SEED_LEVEL := {"carrot": 1, "potato": 1, "onion": 2, "wheat": 2, "tomato": 4, "strawberry": 6, "corn": 8, "pumpkin": 10}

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

	# ---------------------------------------------------------------- tools (5 tiers)
	for t in TOOLS:
		var base: String = t[0]
		var skill: String = GameplayTiers.TOOLS[base][2]
		for tier in range(1, 6):
			var ti := GameplayTiers.info(tier)
			var id := GameplayTiers.tool_id(base, tier)
			var model := "res://assets/custom/tools/%s.glb" % id
			if not ResourceLoader.exists(model):
				model = models.get(id, models.get(base, ""))
				if not ResourceLoader.exists(model):
					model = models.get(base, "")
			var icon := ICON_DIR + id + ".png"
			if tier > 1 and not ResourceLoader.exists(icon):
				icon = ICON_DIR + base + ".png"
			add.call({"id": id, "name": GameplayTiers.tool_name(base, tier), "category": "tool", "tool": t[2],
				"tier": tier, "level": ti.level, "skill": skill, "base_tool": base, "tier_name": ti.name,
				"desc": t[3] + ("" if tier == 1 else " " + TIER_DESC[tier]),
				"buy": t[4] if tier == 1 else 0, "sell": int(t[4] / 5) if tier == 1 else int(t[4] / 5) * tier * tier,
				"stack": 1, "icon": icon, "model": model})
	add.call({"id": "hammer", "name": "Hammer", "category": "tool", "tool": "hammer", "tier": 1, "level": 1,
		"skill": "building", "base_tool": "hammer", "desc": "Builds, places and tidies things on your plot.",
		"buy": 50, "sell": 10, "stack": 1})

	# ---------------------------------------------------------------- seeds + crops
	for c in CROPS:
		var cid: String = c[0]
		add.call({"id": "seed_" + cid, "name": "%s Seeds" % c[1], "category": "seed", "crop": cid,
			"desc": c[4], "buy": c[2], "sell": max(1, int(c[2] / 2)), "stack": 99,
			"skill": "farming", "level": SEED_LEVEL.get(cid, 1)})
		add.call({"id": cid, "name": c[1], "category": "crop", "desc": c[5], "sell": c[3], "stack": 99,
			"energy": 1 if cid in ["strawberry", "carrot", "tomato"] else 0})

	# ---------------------------------------------------------------- resources
	var res := [
		["log", "Birch Log", "resource", 4, "Pale, papery birch. Light and easy to work."],
		["oak_log", "Oak Log", "resource", 9, "Dense, honey-coloured oak. A builder's favourite."],
		["maple_log", "Maple Log", "resource", 16, "Warm red maple with a lovely grain."],
		["maple_sap", "Maple Sap", "resource", 20, "Sticky, sweet and amber. Cooks love it."],
		["elder_log", "Elder Log", "resource", 30, "Ancient elderwood, dark and fragrant."],
		["starwood_log", "Starwood Log", "resource", 70, "Faintly glowing wood from the hidden glade."],
		["plank", "Plank", "resource", 10, "Planed smooth and ready for building."],
		["stone", "Stone", "resource", 3, "Good honest rock. Builders always need more."],
		["fiber", "Plant Fiber", "resource", 2, "Tough grassy strands for twine and thatch."],
		["copper_ore", "Copper Ore", "ore", 10, "Rock threaded with warm orange veins."],
		["iron_ore", "Iron Ore", "ore", 18, "Heavy, rust-flecked ore from deeper seams."],
		["gold_ore", "Gold Ore", "ore", 35, "It glints even in the shade."],
		["crystal", "Crystal", "ore", 60, "A clear shard humming with quiet light."],
		["starsteel_ore", "Starsteel Ore", "ore", 80, "A cold, glittering ore that fell from the night sky."],
		["copper_bar", "Copper Bar", "resource", 36, "Smelted copper, bright as a sunrise."],
		["iron_bar", "Iron Bar", "resource", 62, "A dense, dark bar of worked iron."],
		["gold_bar", "Gold Bar", "resource", 125, "Gleaming and heavier than it looks."],
		["starsteel_bar", "Starsteel Bar", "resource", 280, "Starlight, folded into metal. Hums when you hold it."],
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
		["firefly", "Firefly", 26, "uncommon", "Carries its own little lantern through the night."],
		["jewel_beetle", "Jewel Beetle", 90, "rare", "Its shell flashes emerald and violet in the light."],
		["starwing", "Starwing", 220, "epic", "A shimmering moth-like wonder trailing stardust."],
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

	# ---------------------------------------------------------------- rare finds (DESIGN v7.3) — collectables
	var gems := [
		["garnet", "Garnet", 60, "common", "A deep red gem tucked inside ordinary stone."],
		["jade", "Jade", 110, "uncommon", "Smooth green jade, cool and lucky to the touch."],
		["amethyst", "Amethyst", 180, "rare", "A violet crystal point that catches the evening light."],
		["topaz", "Topaz", 300, "rare", "Honey-gold and warm, like a captured sunset."],
		["sapphire", "Sapphire", 480, "epic", "A sky-blue gem from the starstone seams."],
		["starheart", "Starheart", 900, "legendary", "A gem with a tiny star turning slowly inside."],
	]
	for g in gems:
		add.call({"id": g[0], "name": g[1], "category": "gem", "sell": g[2], "rarity": g[3], "desc": g[4], "stack": 99, "rare_find": true})
	var finds := [
		["bird_nest", "Bird's Nest", 40, "common", "An empty, beautifully woven nest that fell from the branches."],
		["amber", "Amber", 90, "uncommon", "Golden tree resin, hardened over a hundred summers."],
		["golden_acorn", "Golden Acorn", 140, "rare", "An oak's rare gift. It really is gold."],
		["maple_sugar", "Maple Sugar Crystal", 160, "rare", "A sweet amber crystal found in old maple sap wells."],
		["heartwood_knot", "Heartwood Knot", 280, "epic", "The ancient, swirling heart of an elder tree."],
		["star_sap", "Star Sap", 450, "legendary", "Glowing sap from starwood. It hums softly."],
	]
	for f in finds:
		add.call({"id": f[0], "name": f[1], "category": "curio", "sell": f[2], "rarity": f[3], "desc": f[4], "stack": 99, "rare_find": true})

	# ---------------------------------------------------------------- chests + collector displays (Farm places them)
	var chests := [["chest_sturdy", "Sturdy Chest", 80, 30], ["chest_ironbound", "Ironbound Chest", 150, 55],
		["chest_grand", "Grand Chest", 250, 90], ["chest_starlight", "Starlight Chest", 400, 150]]
	for c in chests:
		add.call({"id": c[0], "name": c[1], "category": "building", "buildable": c[0], "sell": c[3], "stack": 10,
			"capacity": c[2], "model": models.get("chest", ""), "icon": ICON_DIR + c[0] + ".png",
			"desc": "Opens your storage. +%d storage slots (each holds 999 of one item) when placed on your plot." % c[2]})
	var displays := [["bug_terrarium", "Bug Terrarium", "bug", "A glass terrarium where your bugs flutter about."],
		["aquarium", "Aquarium", "fish", "A bubbling tank for your favourite catches."],
		["gem_cabinet", "Gem Cabinet", "gem", "Velvet-lined shelves that make gems sparkle."],
		["curio_shelf", "Curio Shelf", "curio", "Little nooks for nests, amber and other rare finds."]]
	for d in displays:
		for t in [["", "", 24, 40], ["_t2", "Fine ", 48, 100], ["_t3", "Grand ", 96, 220]]:
			var did: String = d[0] + t[0]
			add.call({"id": did, "name": t[1] + d[1], "category": "furniture", "buildable": did, "sell": t[3], "stack": 5,
				"display": d[2], "types": t[2], "model": "res://assets/custom/farm/%s.glb" % did,
				"desc": "%s Holds %d kinds (999 each), outside your main storage." % [d[3], t[2]]})

	# ---------------------------------------------------------------- bundle reward decor (Narrative bundles; placed via Farm)
	for x in [["painted_boat", "Painted Boat", 120, "A little rowing boat, freshly painted. Lovely by the pond."],
			["star_globe", "Star Globe", 160, "A brass globe of the night sky. Glows after dark."],
			["hearth_brazier", "Hearth Brazier", 140, "A crackling brazier for chilly evenings."]]:
		add.call({"id": x[0], "name": x[1], "category": "furniture", "buildable": x[0], "sell": x[2], "stack": 10,
			"desc": x[3], "model": "res://assets/custom/farm/%s.glb" % x[0], "exclusive": "Bundle reward"})

	# ---------------------------------------------------------------- soil (Farm team places these)
	add.call({"id": "garden_plot", "name": "Garden Plot", "category": "soil", "buildable": "garden_plot",
		"buy": 25, "sell": 5, "stack": 99, "footprint": [1, 1], "desc": "A 1×1 patch of rich soil. Place it on your plot to plant in."})
	add.call({"id": "garden_bed", "name": "Garden Bed", "category": "soil", "buildable": "garden_bed",
		"buy": 120, "sell": 24, "stack": 20, "footprint": [3, 3], "desc": "A 3×3 raised wooden bed full of soft soil."})
	add.call({"id": "quality_bed", "name": "Quality Bed", "category": "soil", "buildable": "quality_bed",
		"buy": 0, "sell": 60, "stack": 20, "footprint": [3, 3], "grow_bonus": 0.25,
		"desc": "A 3×3 maple bed with composted soil. Crops grow 25% faster."})

	# ---------------------------------------------------------------- house blueprints (Housing team)
	add.call({"id": "blueprint_room_3x3", "name": "Cosy Nook Blueprint (3×3)", "category": "blueprint",
		"buy": 400, "sell": 0, "stack": 10, "room": "3x3", "desc": "Plans for a snug 3×3 room to attach to your house."})
	add.call({"id": "blueprint_room_5x5", "name": "Family Room Blueprint (5×5)", "category": "blueprint",
		"buy": 1200, "sell": 0, "stack": 10, "room": "5x5", "desc": "Plans for a roomy 5×5 room with space to decorate."})
	add.call({"id": "blueprint_room_10x10", "name": "Great Hall Blueprint (10×10)", "category": "blueprint",
		"buy": 4000, "sell": 0, "stack": 10, "room": "10x10", "desc": "Plans for a grand 10×10 hall. Dream big!"})

	# ---------------------------------------------------------------- buildables
	# [id, name, category, buy (0 = craft/build only), sell, stack, desc]
	var builds := [
		["house_cottage", "Cosy Cottage", "building", 0, 0, 1, "A snug little home with a blue roof."],
		["house_farmhouse", "Farmhouse", "building", 0, 0, 1, "A roomy red-roofed farmhouse for a growing farm."],
		["windmill", "Windmill", "building", 0, 0, 1, "Sails that turn lazily in the valley wind."],
		["well", "Well", "building", 0, 0, 1, "Cool, clear water drawn straight from the hills."],
		["fence", "Wooden Fence", "building", 6, 2, 99, "Keeps the paths tidy and the crops cosy."],
		["fence_gate", "Fence Gate", "building", 15, 5, 20, "A swinging gate for your fence line."],
		["chest", "Small Chest", "building", 0, 15, 10, "Opens your storage. +40 storage slots (each holds 999 of one item) when placed on your plot."],
		["workbench", "Workbench", "building", 0, 25, 5, "Your own bench for crafting at home."],
		["cooking_station", "Cooking Stove", "building", 0, 30, 5, "A little stove for home cooking."],
		["scarecrow", "Scarecrow", "building", 0, 12, 20, "Keeps the crows guessing."],
		["lamp_post", "Lamp Post", "building", 0, 18, 20, "A warm glow for evening strolls."],
		["tent", "Tent", "building", 0, 20, 5, "A canvas shelter for camping under the stars."],
		["bed", "Single Bed", "furniture", 120, 30, 10, "Crisp sheets and a plump pillow. Sweet dreams."],
		["chair", "Wooden Chair", "furniture", 35, 8, 20, "A simple chair for sitting and sipping tea."],
		["table", "Wooden Table", "furniture", 60, 15, 20, "Room enough for a supper for two."],
		["couch", "Comfy Couch", "furniture", 150, 35, 10, "Squashy cushions you'll sink right into."],
		["armchair", "Cosy Armchair", "furniture", 110, 26, 10, "A plump teal armchair with a mustard cushion."],
		["dresser", "Painted Dresser", "furniture", 95, 22, 10, "Three painted drawers, brass knobs and a little mirror."],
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
		var e := {"id": b[0], "name": b[1], "category": b[2], "buy": b[3], "sell": b[4], "stack": b[5],
			"desc": b[6], "buildable": b[0]}
		if b[0] == "chest":
			e.capacity = 40
		add.call(e)

	# ---------------------------------------------------------------- partner teams' items
	# Loaded dynamically (not by class name) so a parse error elsewhere can never empty the item table.
	var have := {}
	for d in out:
		have[d.id] = true
	var extra: Array = []
	var fish_s = load("res://src/fishing/fishing_items.gd") if ResourceLoader.exists("res://src/fishing/fishing_items.gd") else null
	if fish_s and fish_s.has_method("items"):
		extra.append_array(fish_s.items())            # baits, new fish (rod tiers: ours win)
	var ev_s = load("res://src/events/event_defs.gd") if ResourceLoader.exists("res://src/events/event_defs.gd") else null
	if ev_s:
		extra.append_array(ev_s.get_script_constant_map().get("ITEMS", []))
	extra.append_array(_story_items())
	# Everything other teams register at world build must ALSO exist before a character loads,
	# or Inventory would not recognise saved stacks (QA blocker 3).
	for src in [["res://src/social/social_items.gd", "items"], ["res://src/farm/crop_data.gd", "item_defs"],
			["res://src/housing/house_kit.gd", "item_defs"], ["res://src/content/content_defs.gd", "items"]]:
		var sc = load(src[0]) if ResourceLoader.exists(src[0]) else null
		if sc and sc.has_method(src[1]):
			var arr = sc.call(src[1])
			if arr is Array:
				extra.append_array(arr)
	for d in extra:
		if not (d is Dictionary) or not d.has("id") or have.has(d.id):
			continue
		var e: Dictionary = d.duplicate()
		for k in ["owner", "status"]:
			e.erase(k)
		if e.get("category", "") == "quest":
			e.sell = 0
		if e.get("category", "") in ["furniture", "building"] and not e.has("buildable"):
			e.buildable = e.id
		if not e.has("icon") or e.icon == "":
			e.icon = ICON_DIR + String(e.id) + ".png"
		if not e.has("model"):
			e.model = models.get(e.id, "")
		have[e.id] = true
		out.append(e)
	return out

## Narrative's story items (quest items, story foods, moonpetal, lantern/telescope decor).
static func _story_items() -> Array:
	var path := "res://src/story/data/story_items.json"
	if not FileAccess.file_exists(path):
		return []
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (d is Dictionary):
		return []
	return Array(d.get("items", [])).filter(func(i): return i is Dictionary and String(i.get("owner", "")) != "farm")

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
