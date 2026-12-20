class_name GameplayNodeDefs
extends RefCounted
## Gatherable node types. Keys == World spawn-point kinds (World.get_spawn_points(kind)).
##   hp       damage needed (a level-1, tier-1 hit does ~1.0)
##   drops    [item, min, max, chance]   (+ skill bonus rolls, see ResourceNode.roll_drops)
##   respawn  in-game minutes, or -1 = "regrows at 6am next day"
##   level    minimum skill level

const MINUTES_DAY := 1440

const DEFS := {
	"tree": {
		"script": "res://src/gameplay/node_tree.gd", "skill": "woodcutting", "tool": "axe", "tool_name": "Axe",
		"verb": "Chop", "anim": "1H_Melee_Attack_Chop", "held": "res://assets/custom/tools/axe.glb",
		"impact": 0.42, "hp": 5.0, "xp": 18, "level": 1, "respawn": 2 * MINUTES_DAY,
		"drops": [["log", 2, 3, 1.0], ["fiber", 1, 1, 0.3]],
	},
	"rock": {
		"script": "res://src/gameplay/node_rock.gd", "skill": "mining", "tool": "pickaxe", "tool_name": "Pickaxe",
		"verb": "Mine", "name": "Boulder", "anim": "2H_Melee_Attack_Chop", "held": "res://assets/custom/tools/pickaxe.glb",
		"impact": 0.78, "hp": 4.0, "xp": 12, "level": 1, "respawn": MINUTES_DAY,
		"model": "res://assets/custom/nodes/rock_stone.glb", "vein": Color("a9a39a"),
		"drops": [["stone", 2, 4, 1.0]],
	},
	"ore_copper": {
		"script": "res://src/gameplay/node_rock.gd", "skill": "mining", "tool": "pickaxe", "tool_name": "Pickaxe",
		"verb": "Mine", "name": "Copper Vein", "anim": "2H_Melee_Attack_Chop", "held": "res://assets/custom/tools/pickaxe.glb",
		"impact": 0.78, "hp": 5.0, "xp": 18, "level": 1, "respawn": MINUTES_DAY,
		"model": "res://assets/custom/nodes/ore_copper.glb", "vein": Color("e08a4a"),
		"drops": [["copper_ore", 1, 2, 1.0], ["stone", 1, 1, 0.6]],
	},
	"ore_iron": {
		"script": "res://src/gameplay/node_rock.gd", "skill": "mining", "tool": "pickaxe", "tool_name": "Pickaxe",
		"verb": "Mine", "name": "Iron Vein", "anim": "2H_Melee_Attack_Chop", "held": "res://assets/custom/tools/pickaxe.glb",
		"impact": 0.78, "hp": 6.0, "xp": 28, "level": 3, "respawn": MINUTES_DAY,
		"model": "res://assets/custom/nodes/ore_iron.glb", "vein": Color("b9a7a0"),
		"drops": [["iron_ore", 1, 2, 1.0], ["stone", 1, 1, 0.5]],
	},
	"ore_gold": {
		"script": "res://src/gameplay/node_rock.gd", "skill": "mining", "tool": "pickaxe", "tool_name": "Pickaxe",
		"verb": "Mine", "name": "Gold Vein", "anim": "2H_Melee_Attack_Chop", "held": "res://assets/custom/tools/pickaxe.glb",
		"impact": 0.78, "hp": 7.0, "xp": 42, "level": 5, "respawn": MINUTES_DAY,
		"model": "res://assets/custom/nodes/ore_gold.glb", "vein": Color("f2c94c"),
		"drops": [["gold_ore", 1, 2, 1.0], ["stone", 1, 1, 0.4]],
	},
	"ore_crystal": {
		"script": "res://src/gameplay/node_rock.gd", "skill": "mining", "tool": "pickaxe", "tool_name": "Pickaxe",
		"verb": "Mine", "name": "Crystal Cluster", "anim": "2H_Melee_Attack_Chop", "held": "res://assets/custom/tools/pickaxe.glb",
		"impact": 0.78, "hp": 8.0, "xp": 65, "level": 8, "respawn": MINUTES_DAY,
		"model": "res://assets/custom/nodes/ore_crystal.glb", "vein": Color("9fd8ff"),
		"drops": [["crystal", 1, 2, 1.0]],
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
	"tree": ["FOREST", 70], "rock": ["QUARRY", 22], "ore_copper": ["QUARRY", 14], "ore_iron": ["QUARRY", 9],
	"ore_gold": ["QUARRY", 5], "ore_crystal": ["QUARRY", 3], "berry_bush": ["MEADOW", 14],
	"mushroom": ["FOREST", 16], "flower": ["MEADOW", 18], "herb": ["FOREST", 10], "fiber": ["MEADOW", 16],
	"fish_spot": ["LAKE", 6], "bug": ["MEADOW", 10],
}
