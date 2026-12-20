class_name GameplayNodeDefs
extends RefCounted
## Gatherable node types. Keys == World spawn-point kinds (World.get_spawn_points(kind)).
##   hp       damage needed (a level-1, tier-1 hit does ~1.0)
##   drops    [item, min, max, chance]   (+ skill bonus rolls, see ResourceNode.roll_drops)
##   respawn  in-game minutes, or -1 = "regrows at 6am next day"
##   level    minimum skill level

const MINUTES_DAY := 1440

## tier = minimum usable tool tier, level = minimum skill level (SPEC DESIGN v2 §B).
const TREE_DIR := "res://assets/custom/environment/trees/"
const ROCK_DIR := "res://assets/custom/environment/rocks/"

const DEFS := {
	"tree_birch": {
		"script": "res://src/gameplay/node_tree.gd", "species": "birch", "trunk_r": 0.25, "name": "Birch Tree", "skill": "woodcutting",
		"tool": "axe", "tier": 1, "level": 1, "verb": "Chop", "anim": "1H_Melee_Attack_Chop", "impact": 0.42,
		"hp": 4.0, "xp": 15, "respawn": 2 * MINUTES_DAY, "scale": 0.95,
		"model": TREE_DIR + "birch.glb", "stump": TREE_DIR + "birch_stump.glb", "fallback": "tree_single_B.gltf",
		"trunk": Color("e9e2c8"), "leaf": Color("9fcf6a"),
		"drops": [["log", 2, 3, 1.0], ["fiber", 1, 1, 0.3]],
	},
	"tree_oak": {
		"script": "res://src/gameplay/node_tree.gd", "species": "oak", "trunk_r": 0.6, "name": "Oak Tree", "skill": "woodcutting",
		"tool": "axe", "tier": 2, "level": 3, "verb": "Chop", "anim": "1H_Melee_Attack_Chop", "impact": 0.42,
		"hp": 6.0, "xp": 28, "respawn": 2 * MINUTES_DAY, "scale": 1.15,
		"model": TREE_DIR + "oak.glb", "stump": TREE_DIR + "oak_stump.glb", "fallback": "tree_single_A.gltf",
		"trunk": Color("b9824f"), "leaf": Color("5f9e3e"),
		"drops": [["oak_log", 2, 3, 1.0], ["log", 1, 1, 0.4]],
	},
	"tree_maple": {
		"script": "res://src/gameplay/node_tree.gd", "species": "maple", "trunk_r": 0.4, "name": "Maple Tree", "skill": "woodcutting",
		"tool": "axe", "tier": 3, "level": 6, "verb": "Chop", "anim": "1H_Melee_Attack_Chop", "impact": 0.42,
		"hp": 8.0, "xp": 45, "respawn": 2 * MINUTES_DAY, "scale": 1.2,
		"model": TREE_DIR + "maple.glb", "stump": TREE_DIR + "maple_stump.glb", "fallback": "tree_single_A.gltf",
		"trunk": Color("a8643f"), "leaf": Color("e0743c"),
		"drops": [["maple_log", 2, 3, 1.0], ["maple_sap", 1, 1, 0.6]],
	},
	"tree_elder": {
		"script": "res://src/gameplay/node_tree.gd", "species": "elder", "trunk_r": 1.3, "name": "Elder Tree", "skill": "woodcutting",
		"tool": "axe", "tier": 4, "level": 10, "verb": "Chop", "anim": "1H_Melee_Attack_Chop", "impact": 0.42,
		"hp": 10.0, "xp": 70, "respawn": 3 * MINUTES_DAY, "scale": 1.45,
		"model": TREE_DIR + "elder.glb", "stump": TREE_DIR + "elder_stump.glb", "fallback": "tree_single_A.gltf",
		"trunk": Color("6e4a35"), "leaf": Color("3f6f4a"),
		"drops": [["elder_log", 2, 3, 1.0], ["fiber", 1, 2, 0.4]],
	},
	"tree_starwood": {
		"script": "res://src/gameplay/node_tree.gd", "species": "starwood", "trunk_r": 0.35, "name": "Starwood Tree", "skill": "woodcutting",
		"tool": "axe", "tier": 5, "level": 15, "verb": "Chop", "anim": "1H_Melee_Attack_Chop", "impact": 0.42,
		"hp": 12.0, "xp": 110, "respawn": 3 * MINUTES_DAY, "scale": 1.25,
		"model": TREE_DIR + "starwood.glb", "stump": TREE_DIR + "starwood_stump.glb", "fallback": "tree_single_B.gltf",
		"trunk": Color("cfd8ff"), "leaf": Color("8f7cff"),
		"drops": [["starwood_log", 1, 2, 1.0], ["crystal", 1, 1, 0.2]],
	},
	"rock_stone": {
		"script": "res://src/gameplay/node_rock.gd", "species": "stone", "name": "Boulder", "skill": "mining",
		"tool": "pickaxe", "tier": 1, "level": 1, "verb": "Mine", "anim": "2H_Melee_Attack_Chop", "impact": 0.78,
		"hp": 4.0, "xp": 12, "respawn": MINUTES_DAY, "vein": Color("a9a39a"),
		"model": ROCK_DIR + "stone.glb", "fallback": "res://assets/custom/nodes/rock_stone.glb",
		"drops": [["stone", 2, 4, 1.0]],
	},
	"rock_copper": {
		"script": "res://src/gameplay/node_rock.gd", "species": "copper", "name": "Copper Vein", "skill": "mining",
		"tool": "pickaxe", "tier": 1, "level": 1, "verb": "Mine", "anim": "2H_Melee_Attack_Chop", "impact": 0.78,
		"hp": 5.0, "xp": 18, "respawn": MINUTES_DAY, "vein": Color("e08a4a"),
		"model": ROCK_DIR + "copper.glb", "fallback": "res://assets/custom/nodes/ore_copper.glb",
		"drops": [["copper_ore", 1, 2, 1.0], ["stone", 1, 1, 0.5]],
	},
	"rock_iron": {
		"script": "res://src/gameplay/node_rock.gd", "species": "iron", "name": "Iron Vein", "skill": "mining",
		"tool": "pickaxe", "tier": 2, "level": 3, "verb": "Mine", "anim": "2H_Melee_Attack_Chop", "impact": 0.78,
		"hp": 7.0, "xp": 30, "respawn": MINUTES_DAY, "vein": Color("b9c7da"),
		"model": ROCK_DIR + "iron.glb", "fallback": "res://assets/custom/nodes/ore_iron.glb",
		"drops": [["iron_ore", 1, 2, 1.0], ["stone", 1, 1, 0.5]],
	},
	"rock_gold": {
		"script": "res://src/gameplay/node_rock.gd", "species": "gold", "name": "Gold Vein", "skill": "mining",
		"tool": "pickaxe", "tier": 3, "level": 6, "verb": "Mine", "anim": "2H_Melee_Attack_Chop", "impact": 0.78,
		"hp": 9.0, "xp": 48, "respawn": MINUTES_DAY, "vein": Color("f2c94c"),
		"model": ROCK_DIR + "gold.glb", "fallback": "res://assets/custom/nodes/ore_gold.glb",
		"drops": [["gold_ore", 1, 2, 1.0], ["stone", 1, 1, 0.4]],
	},
	"rock_crystal": {
		"script": "res://src/gameplay/node_rock.gd", "species": "crystal", "name": "Crystal Cluster", "skill": "mining",
		"tool": "pickaxe", "tier": 4, "level": 10, "verb": "Mine", "anim": "2H_Melee_Attack_Chop", "impact": 0.78,
		"hp": 11.0, "xp": 75, "respawn": MINUTES_DAY, "vein": Color("9fd8ff"),
		"model": ROCK_DIR + "crystal.glb", "fallback": "res://assets/custom/nodes/ore_crystal.glb",
		"drops": [["crystal", 1, 2, 1.0]],
	},
	"rock_starstone": {
		"script": "res://src/gameplay/node_rock.gd", "species": "starstone", "name": "Starstone", "skill": "mining",
		"tool": "pickaxe", "tier": 5, "level": 15, "verb": "Mine", "anim": "2H_Melee_Attack_Chop", "impact": 0.78,
		"hp": 13.0, "xp": 120, "respawn": MINUTES_DAY, "vein": Color("9b8cff"),
		"model": ROCK_DIR + "starstone.glb", "fallback": "res://assets/custom/nodes/ore_crystal.glb",
		"drops": [["starsteel_ore", 1, 2, 1.0], ["crystal", 1, 1, 0.25]],
	},
	"moonpetal": {
		"script": "res://src/gameplay/node_forage.gd", "skill": "foraging", "tool": "", "verb": "Pick",
		"name": "Moonpetal", "anim": "PickUp", "held": "", "impact": 0.6, "hp": 1.0, "xp": 30, "level": 1,
		"respawn": 2 * MINUTES_DAY, "model": "res://assets/custom/nodes/moonpetal.glb", "fx": Color("e8f0ff"),
		"glow": Color("cfe0ff"), "drops": [["moonpetal", 1, 1, 1.0]],
	},
	"berry_bush": {
		"script": "res://src/gameplay/node_forage.gd", "skill": "foraging", "tool": "", "verb": "Pick",
		"name": "Wild Berries", "anim": "PickUp", "held": "", "impact": 0.6, "hp": 1.0, "xp": 10, "level": 1,
		"respawn": -1, "model": "res://assets/custom/nodes/berry_bush.glb",
		"model_empty": "res://assets/custom/nodes/berry_bush_empty.glb", "fx": Color("c8344c"),
		"drops": [["wild_berries", 2, 4, 1.0]], "solid": true,
	},
	"mushroom": {
		"script": "res://src/gameplay/node_forage.gd", "skill": "foraging", "tool": "", "verb": "Gather",
		"name": "Mushrooms", "anim": "PickUp", "held": "", "impact": 0.6, "hp": 1.0, "xp": 9, "level": 1,
		"respawn": MINUTES_DAY, "model": "res://assets/custom/nodes/mushroom_cluster.glb", "fx": Color("d0583c"),
		"drops": [["mushroom", 1, 2, 1.0]],
	},
	"flower": {
		"script": "res://src/gameplay/node_forage.gd", "skill": "foraging", "tool": "", "verb": "Pick",
		"name": "Wildflowers", "anim": "PickUp", "held": "", "impact": 0.6, "hp": 1.0, "xp": 8, "level": 1,
		"respawn": MINUTES_DAY, "model": "res://assets/custom/nodes/flower_patch.glb", "fx": Color("f2a6c8"),
		"drops": [["wildflower", 1, 2, 1.0]],
	},
	"herb": {
		"script": "res://src/gameplay/node_forage.gd", "skill": "foraging", "tool": "", "verb": "Gather",
		"name": "Sweet Herbs", "anim": "PickUp", "held": "", "impact": 0.6, "hp": 1.0, "xp": 10, "level": 1,
		"respawn": MINUTES_DAY, "model": "res://assets/custom/nodes/herb_patch.glb", "fx": Color("8cc063"),
		"drops": [["sweet_herb", 1, 2, 1.0]],
	},
	"fiber": {
		"script": "res://src/gameplay/node_forage.gd", "skill": "foraging", "tool": "", "verb": "Gather",
		"name": "Fiber Grass", "anim": "PickUp", "held": "", "impact": 0.6, "hp": 1.0, "xp": 6, "level": 1,
		"respawn": MINUTES_DAY, "model": "res://assets/custom/nodes/fiber_grass.glb", "fx": Color("b7c46a"),
		"drops": [["fiber", 2, 3, 1.0]],
	},
}

## Fallback scatter (used only when the World part is missing or returns nothing): biome + count.
const FALLBACK := {
	"tree_birch": ["MEADOW", 20], "tree_oak": ["FOREST", 22], "tree_maple": ["FOREST", 14], "tree_elder": ["FOREST", 8],
	"tree_starwood": ["FOREST", 4], "rock_stone": ["QUARRY", 16], "rock_copper": ["QUARRY", 14], "rock_iron": ["QUARRY", 9],
	"rock_gold": ["QUARRY", 5], "rock_crystal": ["QUARRY", 4], "rock_starstone": ["QUARRY", 3], "berry_bush": ["MEADOW", 14],
	"mushroom": ["FOREST", 16], "flower": ["MEADOW", 18], "herb": ["FOREST", 10], "fiber": ["MEADOW", 16],
	"fish_spot": ["LAKE", 6], "bug": ["MEADOW", 10],
}
