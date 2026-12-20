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
	# v13: tool tiers also need the smith's manual (ToolWear); a worn tool is weaker
	ok(not Crafting.craft("axe_copper"), "copper axe locked without Brann's Copper Toolmaking manual")
	Inv.add_coins(300)
	ok(ToolWear.buy_manual(2), "buy the Copper Toolmaking manual")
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

	# ---------------------------------------------------------- rare finds, chests, displays (v7.3)
	for kind in GameplayNodeDefs.RARE:
		ok(GameplayNodeDefs.DEFS.has(kind), "rare table kind exists " + kind)
		for r in GameplayNodeDefs.RARE[kind]:
			var it: Dictionary = ItemDBn.get_item(r[0])
			ok(not it.is_empty() and it.category in ["gem", "curio"] and it.sell >= 40, "rare item %s" % r[0])
			ok(float(r[1]) <= 0.05, "rare chance stays low " + r[0])
	for g in ["garnet", "jade", "amethyst", "topaz", "sapphire", "starheart", "bird_nest", "amber", "golden_acorn", "maple_sugar", "heartwood_knot", "star_sap"]:
		ok(ItemDBn.has(g), "v7.3 item " + g)
	ok(GameplayNodeDefs.rare_chance(0.03, 15, 2) > GameplayNodeDefs.rare_chance(0.03, 1, 0) * 2.0, "rare chance boosted by level + tier")
	ok(GameplayNodeDefs.rare_chance(0.03, 50, 4) <= GameplayNodeDefs.RARE_MAX, "rare chance capped")
	var cap := {"chest": 40, "chest_sturdy": 80, "chest_ironbound": 150, "chest_grand": 250, "chest_starlight": 400}
	for c in cap:
		ok(ItemDBn.get_item(c).get("capacity", 0) == cap[c] and ItemDBn.get_item(c).get("buildable", "") == c, "chest capacity " + c)
		ok(not Recipes.get_recipe(c).is_empty(), "chest recipe " + c)
	for d in ["bug_terrarium", "aquarium", "gem_cabinet", "curio_shelf"]:
		for t in ["", "_t2", "_t3"]:
			ok(ItemDBn.has(d + t) and not Recipes.get_recipe(d + t).is_empty(), "display + recipe " + d + t)
	ok(Recipes.get_recipe("chest_starlight").level == 15 and Recipes.get_recipe("gem_cabinet_t3").level == 10, "storage recipe level gates")

	# ---------------------------------------------------------- unknown ids are kept, not deleted (QA blocker 3)
	var saved: Dictionary = Inv.to_dict()
	var d2: Dictionary = saved.duplicate(true)
	d2.slots[35] = {"id": "zz_not_registered_yet", "qty": 4}
	Inv.from_dict(d2)
	ok(Inv.pending.size() == 1, "unknown stack kept pending")
	ok(Inv.to_dict().slots.any(func(x): return x is Dictionary and x.get("id", "") == "zz_not_registered_yet"), "pending stack saved back")
	ItemDBn.register({"id": "zz_not_registered_yet", "name": "Late Item", "category": "resource"})
	Inv.retry_pending()
	ok(Inv.pending.is_empty() and Inv.count("zz_not_registered_yet") == 4, "pending stack restored once registered")
	Inv.from_dict(saved)
	for id in ["tulip_bed", "cosy_birdhouse", "hydrangea_bush", "painted_boat", "star_globe", "hearth_brazier"]:
		ok(ItemDBn.has(id), "world-build item registered statically: " + id)

	# ---------------------------------------------------------- buffs
	ok(not GameplayBuffs.well_fed(), "not fed")
	GameplayBuffs.feed(4)
	ok(GameplayBuffs.well_fed() and GameplayBuffs.gather_mult() > 1.0, "well fed")
	ok(GameplayBuffs.well_fed_seconds_left() > 230, "buff duration")
	GameplayBuffs.well_fed_until_ms = 0

	# ---------------------------------------------------------- depletion + respawn
	GS.new_world("LogicTest")
	var mgr: Node3D = load("res://src/gameplay/resource_manager.gd").new()
	mgr.name = "Resources"
	get_tree().root.add_child(mgr)
	await get_tree().process_frame
	ok(mgr.nodes.size() > 100, "spawned %d nodes (fallback scatter)" % mgr.nodes.size())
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
	ok(tree_n.state == ResourceNode.GRACE, "felled tree enters the shared harvest window")
	ok(GS.world.node_grace.has("tree_birch_0") and not GS.world.nodes.has("tree_birch_0"), "grace saved in world, no respawn timer yet")
	ok(Inv.count("log") > logs_before, "logs granted")
	ok(tree_n.get_interact_text(null) == "", "I already harvested: no prompt for me")
	var wc_xp: int = SkillsN.xp.woodcutting
	ok(wc_xp > 0, "woodcutting xp")
	mgr.send_hit("tree_birch_0", 5.0)
	ok(SkillsN.xp.woodcutting == wc_xp, "no reward from hitting a felled tree again")
	mgr.send_grace_harvest("tree_birch_0")
	ok(SkillsN.xp.woodcutting == wc_xp, "can't take a second share in the grace window")
	# another player (peer 7) arrives during the window and takes exactly one share
	mgr._host_grace_harvest("tree_birch_0", 7)
	mgr._host_grace_harvest("tree_birch_0", 7)
	ok(GS.world.node_grace["tree_birch_0"].who.count(7) == 1 and tree_n.harvested_by.has(7), "other player's single share recorded")
	ok(SkillsN.xp.woodcutting == wc_xp, "other player's share isn't granted to me")
	# a player who arrives late (not a contributor) sees a prompt during grace
	tree_n.harvested_by.erase(1)
	ok(tree_n.get_interact_text(null).begins_with("Gather Logs"), "grace prompt for non-harvesters: " + tree_n.get_interact_text(null))
	tree_n.harvested_by.append(1)
	# grace still open before the deadline
	mgr.tick_grace(Time.get_ticks_msec())
	ok(tree_n.state == ResourceNode.GRACE, "still lying there inside the window")
	# window closes -> despawn for everyone + respawn timer (birch 1 day)
	var t_now: int = GS.total_minutes()
	mgr.tick_grace(Time.get_ticks_msec() + 61000)
	ok(tree_n.state == ResourceNode.GONE and not GS.world.node_grace.has("tree_birch_0"), "despawned after grace")
	ok(int(GS.world.nodes["tree_birch_0"]) == t_now + GameplayNodeDefs.respawn_minutes("tree_birch"), "birch respawn timer 1 day")
	ok(GameplayNodeDefs.respawn_minutes("tree_starwood") > GameplayNodeDefs.respawn_minutes("tree_oak") and GameplayNodeDefs.respawn_minutes("tree_oak") > GameplayNodeDefs.respawn_minutes("tree_birch"), "higher tier trees respawn slower")
	# bush: grace then regrows at 6am next day
	var bush = mgr.nodes["berry_bush_0"]
	mgr.send_hit("berry_bush_0", 1.0)
	ok(bush.state == ResourceNode.GRACE and Inv.count("wild_berries") >= 2, "berries picked (grace)")
	mgr.tick_grace(Time.get_ticks_msec() + 61000)
	ok(int(GS.world.nodes["berry_bush_0"]) == 2 * 1440 + 360, "bush respawn next morning")
	# solo: once everyone present has harvested, the window shortens
	var rock = mgr.nodes["rock_stone_0"]
	for i in 10:
		mgr.send_hit("rock_stone_0", 1.0)
	ok(rock.state == ResourceNode.GRACE and Inv.count("stone") >= 2, "rock broken + mined")
	mgr.tick_grace(Time.get_ticks_msec() + 7000)
	ok(rock.state == ResourceNode.GONE, "grace shortened when all players have harvested")
	# respawn waits while a player stands on the node
	GS.world.time = {"day": 2, "minute": 400}
	var blocker := Node3D.new()
	get_tree().root.add_child(blocker)
	blocker.global_position = rock.global_position + Vector3(0.3, 0, 0)
	Net.player_nodes[99] = blocker
	mgr._check_respawns()
	ok(not bush.depleted and rock.state == ResourceNode.GONE, "bush back; rock waits for the player to step off")
	blocker.global_position = rock.global_position + Vector3(20, 0, 0)
	mgr._check_respawns()
	ok(rock.state == ResourceNode.READY, "rock regrows once clear")
	Net.player_nodes.erase(99)
	blocker.queue_free()
	GS.world.time = {"day": 3, "minute": 500}
	mgr._check_respawns()
	ok(tree_n.state == ResourceNode.READY and not GS.world.nodes.has("tree_birch_0"), "tree regrew")
	ok(tree_n.harvested_by.is_empty(), "harvest set reset on respawn")
	# partial damage heals
	mgr._host_hit("tree_birch_1", 1.0, 1)
	ok(mgr._hp.has("tree_birch_1"), "partial hp tracked")
	# rebuild from snapshot: grace + despawned states restored (late join / save)
	mgr.send_hit("mushroom_0", 1.0)
	mgr.send_hit("mushroom_1", 1.0)
	mgr.tick_grace(Time.get_ticks_msec() + 61000)
	mgr.send_hit("mushroom_2", 1.0)
	var snap: Dictionary = GS.world.duplicate(true)
	mgr.queue_free()
	await get_tree().process_frame
	GS.load_world_snapshot(snap)
	var mgr2: Node3D = load("res://src/gameplay/resource_manager.gd").new()
	get_tree().root.add_child(mgr2)
	await get_tree().process_frame
	ok(mgr2.nodes["mushroom_0"].state == ResourceNode.GONE and mgr2.nodes["mushroom_2"].state == ResourceNode.GRACE and mgr2.nodes["mushroom_3"].state == ResourceNode.READY, "snapshot restores grace/gone/ready")
	ok(mgr2.nodes["mushroom_2"].harvested_by.has(1), "snapshot restores who harvested")
	ok(GameplayNodeDefs.TUNING.grace_seconds == 60.0, "grace tunable 60 s")
	# rare rolls are per harvesting player and independent (each call = one player's roll)
	var oak2 = mgr2.nodes["tree_oak_1"]
	var rrng := RandomNumberGenerator.new()
	rrng.seed = 42
	var acorns := 0
	var any_rare := 0
	for i in 5000:
		var got: Array = oak2.roll_rare(rrng)
		if "golden_acorn" in got: acorns += 1
		if not got.is_empty(): any_rare += 1
	var expect := GameplayNodeDefs.rare_chance(0.025, SkillsN.level("woodcutting"), GameplayTiers.usable_tier("axe") - 2) * 5000.0
	ok(absf(acorns - expect) < expect * 0.35 + 10, "golden acorn rate %d vs %.0f expected" % [acorns, expect])
	ok(any_rare < 5000 * 0.15, "rare finds stay rare (%d/5000)" % any_rare)
	# grace share: the late player's own grant includes its own rare roll (grant_rewards runs per harvester)
	var bush2 = mgr2.nodes["berry_bush_3"]
	mgr2.send_hit("berry_bush_3", 1.0)
	var berries_before: int = Inv.count("wild_berries")
	bush2.harvested_by.erase(1)
	GS.world.node_grace["berry_bush_3"].who.erase(1)
	mgr2.send_grace_harvest("berry_bush_3")
	ok(Inv.count("wild_berries") > berries_before, "grace share grants the late player's own full harvest")
	# eating
	var fed_before := GameplayBuffs.well_fed()
	ok(not fed_before, "not fed before eating")
	mgr2.queue_free()
	await get_tree().process_frame

	print("[gameplay-test] %d checks, %d failures" % [checks, fails])
	print("[gameplay-test] RESULT: ", "PASS" if fails == 0 else "FAIL")
	get_tree().quit(1 if fails > 0 else 0)
