extends Node
## Headless logic tests for src/gameplay (no rendering needed).
##   tools/godot.sh --headless res://tests/gameplay_logic_test.tscn

var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("  FAIL: ", what)

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var ItemDBn = get_tree().root.get_node("ItemDB")
	var Inv = get_tree().root.get_node("Inventory")
	var SkillsN = get_tree().root.get_node("Skills")
	var GS = get_tree().root.get_node("GameState")
	print("[gameplay-test] items: ", ItemDBn.all().size())

	# ---------------------------------------------------------- item table
	var canon := ["axe", "pickaxe", "hoe", "watering_can", "fishing_rod", "bug_net", "hammer",
		"seed_carrot", "seed_tomato", "seed_potato", "seed_wheat", "seed_pumpkin", "seed_strawberry", "seed_corn", "seed_onion",
		"carrot", "tomato", "potato", "wheat", "pumpkin", "strawberry", "corn", "onion",
		"log", "plank", "stone", "copper_ore", "iron_ore", "gold_ore", "crystal", "copper_bar", "iron_bar", "gold_bar", "fiber",
		"mushroom", "wild_berries", "wildflower", "sweet_herb", "minnow", "trout", "bass", "carp", "salmon", "koi",
		"butterfly", "beetle", "dragonfly", "ladybug", "firefly", "moth",
		"grilled_fish", "veggie_stew", "baked_potato", "berry_pie", "mushroom_soup", "pumpkin_soup",
		"house_cottage", "house_farmhouse", "windmill", "well", "fence", "fence_gate", "chest", "workbench",
		"cooking_station", "scarecrow", "lamp_post", "bed", "chair", "table", "couch", "rug", "shelf", "lamp",
		"potted_plant", "barrel", "crate", "flag", "tent", "wheelbarrow"]
	for id in canon:
		ok(ItemDBn.has(id), "item exists: " + id)
		var it: Dictionary = ItemDBn.get_item(id)
		ok(it.get("name", "") != "" and it.get("desc", "") != "", "name+desc: " + id)
		ok(String(it.get("icon", "")).begins_with("res://assets/icons/"), "icon path: " + id)
		if it.get("buy", 0) > 0 and it.get("sell", 0) > 0:
			ok(it.sell < it.buy, "sell < buy (no arbitrage): " + id)
	for it in ItemDBn.all():
		if it.category == "seed":
			ok(ItemDBn.has(it.crop), "seed crop exists " + it.id)
			ok(it.get("buy", 0) * 1.5 < ItemDBn.get_item(it.crop).sell * 2.0, "seed profitable " + it.id)
		if it.category == "tool":
			ok(it.stack == 1 and it.has("tool") and it.has("tier"), "tool fields " + it.id)
		if it.category in ["furniture", "building"]:
			ok(it.get("buildable", "") == it.id, "buildable id " + it.id)

	# ---------------------------------------------------------- starting kit
	StartingKit.give()
	ok(Inv.count("axe") == 1 and Inv.count("hammer") == 1, "kit tools")
	ok(Inv.count("seed_carrot") == 15 and Inv.count("seed_potato") == 10, "kit seeds")
	ok(Inv.coins == 200, "kit coins")
	ok(not Inv.best_tool("rod").is_empty() and not Inv.best_tool("net").is_empty(), "rod+net kinds")

	# ---------------------------------------------------------- shop
	ok(Shop.buy("seed_carrot", 2), "buy carrot seeds")
	ok(Inv.coins == 200 - 20 and Inv.count("seed_carrot") == 17, "coins after buy")
	ok(not Shop.buy("couch", 5), "can't afford 5 couches")
	ok(not Shop.buy("log", 1), "logs not sold")
	var slot := -1
	for i in Inv.slots.size():
		if Inv.slots[i].get("id", "") == "seed_carrot": slot = i
	ok(Shop.sell_slot(slot, 1), "sell slot")
	ok(Inv.count("seed_carrot") == 16 and Inv.coins == 180 + 5, "coins after sell")
	ok(Shop.sell_price("koi") == 150, "koi price")
	ok(Shop.stock().size() > 10, "stock list")
	ok(Shop.stock()[0].category == "seed", "stock sorted")

	# ---------------------------------------------------------- recipes + crafting
	for r in Recipes.all():
		ok(ItemDBn.has(r.output.item), "recipe output exists " + r.id)
		for k in r.inputs:
			ok(ItemDBn.has(k), "recipe input %s in %s" % [k, r.id])
		ok(r.station in ["workbench", "cooking"] and SkillsN.SKILLS.has(r.skill), "recipe station/skill " + r.id)
		# crafting should add value (except tools)
		var inv_val := 0
		for k in r.inputs: inv_val += ItemDBn.get_item(k).sell * r.inputs[k]
		var out_val: int = ItemDBn.get_item(r.output.item).sell * r.output.qty
		if r.group in ["Materials", "Meals"]:
			ok(out_val >= inv_val, "value-add %s (%d -> %d)" % [r.id, inv_val, out_val])
	ok(not Crafting.craft("plank"), "plank needs logs")
	Inv.add("log", 5)
	ok(Crafting.craft("plank") and Inv.count("plank") == 1 and Inv.count("log") == 3, "craft plank")
	ok(Crafting.max_crafts("plank") == 1, "max crafts")
	ok(not Crafting.craft("couch"), "couch level-gated")
	Inv.add("copper_bar", 3)
	Inv.add("log", 6)
	ok(not Crafting.craft("axe_copper"), "copper axe locked below Woodcutting 3")
	SkillsN.add_xp("woodcutting", SkillsN.xp_for_level(3))
	ok(Crafting.craft("axe_copper"), "craft copper axe")
	ok(Inv.count("axe") == 0 and Inv.count("axe_copper") == 1 and GameplayTiers.usable_tier("axe") == 2, "axe upgraded")
	# every tool has 5 tiers + a recipe chain
	for base in GameplayTiers.TOOLS:
		for t in range(1, 6):
			var tid := GameplayTiers.tool_id(base, t)
			ok(ItemDBn.has(tid) and ItemDBn.get_item(tid).tier == t, "tool tier item " + tid)
			if t > 1: ok(not Recipes.get_recipe(tid).is_empty(), "tool recipe " + tid)
	for id in ["oak_log", "maple_log", "maple_sap", "elder_log", "starwood_log", "starsteel_ore", "starsteel_bar",
			"perch", "catfish", "sturgeon", "moonfish", "sunscale", "jewel_beetle", "starwing", "garden_plot", "garden_bed",
			"quality_bed", "blueprint_room_3x3", "blueprint_room_5x5", "blueprint_room_10x10", "worm", "cricket", "glow_grub", "star_lure", "moonbait"]:
		ok(ItemDBn.has(id), "v2 item " + id)
	ok(Shop.is_locked("seed_pumpkin") and not Shop.is_locked("seed_carrot"), "seed level locks")
	ok(not Shop.buy("seed_pumpkin", 1), "locked seed not buyable")
	ok(Shop.buy_price("garden_plot") > 0 and Shop.buy_price("blueprint_room_3x3") > 0 and Shop.buy_price("worm") > 0, "shop soil/blueprint/bait")
	ok(Shop.buy_price("axe_copper") == 0, "tier 2 tools are crafted not sold")
	Inv.add("potato", 2)
	ok(Crafting.craft("baked_potato") and Inv.count("baked_potato") == 1, "cook baked potato")
	ok(SkillsN.xp.cooking > 0 and SkillsN.xp.building > 0, "craft xp")

	# ---------------------------------------------------------- buffs
	ok(not GameplayBuffs.well_fed(), "not fed")
	GameplayBuffs.feed(4)
	ok(GameplayBuffs.well_fed() and GameplayBuffs.gather_mult() > 1.0, "well fed")
	ok(GameplayBuffs.well_fed_seconds_left() > 230, "buff duration")
	GameplayBuffs.well_fed_until_ms = 0

	# ---------------------------------------------------------- fishing table
	for where in ["lake", "river"]:
		for night in [false, true]:
			for lvl in [1, 5, 10]:
				var f := FishingData.roll(where, night, lvl)
				ok(ItemDBn.has(f.id), "fish roll %s %s %d" % [where, night, lvl])
	var koi := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 2000:
		if FishingData.roll("lake", true, 10, rng).id == "koi": koi += 1
	ok(koi > 20 and koi < 600, "koi rare but possible (%d/2000)" % koi)
	var day_koi := 0
	for i in 300:
		if FishingData.roll("lake", false, 10, rng).id == "koi": day_koi += 1
	ok(day_koi == 0, "no koi by day")
	# ---------------------------------------------------------- depletion + respawn
	GS.new_world("LogicTest")
	var mgr: Node3D = load("res://src/gameplay/resource_manager.gd").new()
	mgr.name = "Resources"
	get_tree().root.add_child(mgr)
	await get_tree().process_frame
	ok(mgr.nodes.size() > 100, "spawned %d nodes (fallback scatter)" % mgr.nodes.size())
	ok(mgr.fish_spots.size() > 0, "fish spots")
	ok(mgr.nodes.has("tree_birch_0") and mgr.nodes.has("rock_crystal_0") and mgr.nodes.has("berry_bush_0"), "node ids")
	var oak = mgr.nodes["tree_oak_0"]
	ok(oak.blocked_requirement() == "", "oak choppable with copper axe at Woodcutting 3")
	var elder = mgr.nodes["tree_elder_0"]
	ok(elder.blocked_requirement() == "Gold Axe (Woodcutting 10)", "elder gate: " + elder.blocked_requirement())
	var tree_n = mgr.nodes["tree_birch_0"]
	ok(tree_n.get_interact_text(null).begins_with("Chop"), "tree prompt: " + tree_n.get_interact_text(null))
	var crystal = mgr.nodes["rock_crystal_0"]
	ok("Gold Pickaxe (Mining 10)" in crystal.get_interact_text(null), "crystal gate prompt: " + crystal.get_interact_text(null))
	var logs_before: int = Inv.count("log")
	var hits := 0
	while not tree_n.depleted and hits < 20:
		mgr.send_hit("tree_birch_0", tree_n.hit_damage())
		hits += 1
	ok(tree_n.depleted, "tree felled")
	ok(hits >= 2 and hits <= 3, "birch hits with copper axe: %d" % hits)
	ok(GS.world.nodes.has("tree_birch_0"), "depletion saved in world")
	ok(Inv.count("log") > logs_before, "logs granted")
	ok(tree_n.get_interact_text(null) == "", "felled tree not interactable")
	var wc_xp: int = SkillsN.xp.woodcutting
	ok(wc_xp > 0, "woodcutting xp")
	mgr.send_hit("tree_birch_0", 5.0)
	ok(SkillsN.xp.woodcutting == wc_xp, "no reward from hitting a stump")
	# bush: regrows at 6am next day
	var bush = mgr.nodes["berry_bush_0"]
	mgr.send_hit("berry_bush_0", 1.0)
	ok(bush.depleted and Inv.count("wild_berries") >= 2, "berries picked")
	ok(int(GS.world.nodes["berry_bush_0"]) == 2 * 1440 + 360, "bush respawn next morning")
	# rock
	var rock = mgr.nodes["rock_stone_0"]
	for i in 10:
		mgr.send_hit("rock_stone_0", 1.0)
	ok(rock.depleted and Inv.count("stone") >= 2, "rock mined")
	# advance a day -> bush/rock back, tree still down
	GS.world.time = {"day": 2, "minute": 400}
	mgr._check_respawns()
	ok(not bush.depleted and not rock.depleted, "bush+rock respawned")
	ok(tree_n.depleted, "tree still a stump after 1 day")
	GS.world.time = {"day": 3, "minute": 500}
	mgr._check_respawns()
	ok(not tree_n.depleted and not GS.world.nodes.has("tree_birch_0"), "tree regrew after 2 days")
	# partial damage heals
	mgr._host_hit("tree_birch_1", 1.0, 1)
	ok(mgr._hp.has("tree_birch_1"), "partial hp tracked")
	# rebuild from snapshot: depleted state restored
	mgr.send_hit("mushroom_0", 1.0)
	var snap: Dictionary = GS.world.duplicate(true)
	mgr.queue_free()
	await get_tree().process_frame
	GS.load_world_snapshot(snap)
	var mgr2: Node3D = load("res://src/gameplay/resource_manager.gd").new()
	get_tree().root.add_child(mgr2)
	await get_tree().process_frame
	ok(mgr2.nodes["mushroom_0"].depleted and not mgr2.nodes["mushroom_1"].depleted, "late-join snapshot restores depletion")
	# eating
	var fed_before := GameplayBuffs.well_fed()
	ok(not fed_before, "not fed before eating")
	mgr2.queue_free()
	await get_tree().process_frame

	print("[gameplay-test] %d checks, %d failures" % [checks, fails])
	print("[gameplay-test] RESULT: ", "PASS" if fails == 0 else "FAIL")
	get_tree().quit(1 if fails > 0 else 0)
