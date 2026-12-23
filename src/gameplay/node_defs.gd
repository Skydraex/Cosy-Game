class_name GameplayNodeDefs
extends RefCounted
## Gatherable node types. Keys == World spawn-point kinds (World.get_spawn_points(kind)).
##   hp       damage needed (a level-1, tier-1 hit does ~1.0)
##   drops    [item, min, max, chance]   (+ skill bonus rolls, see ResourceNode.roll_drops)
##   respawn  in-game minutes, or -1 = "regrows at 6am next day"
##   level    minimum skill level

const MINUTES_DAY := 1440

## ---- DESIGN v5 tunables (all node timing lives here) ----
const TUNING := {
	"grace_seconds": 60.0,        # felled log / cracked rock / picked-over patch stays harvestable by others (real s)
	"grace_all_done_seconds": 6.0,# once every player in the session has harvested, despawn after this instead
	"respawn_clearance": 1.2,     # m beyond the node's radius that must be free of players before it regrows
	"respawn_check_minutes": 2,   # host re-checks respawns every N game minutes
	"hit_heal_ms": 30000,         # a partially chopped node heals after this long untouched
	# ---- DESIGN v14: damage per hit + the node health bar ----
	"tier_damage_step": 0.6,      # +60% damage per tool tier above Worn (worn 1.0, copper 1.6, iron 2.2, gold 2.8, starsteel 3.4)
	"level_damage_step": 0.03,    # +3% damage per skill level above 1
	"weak_tool_damage": 0.0,      # damage of a tool below the node's tier (0 = a thunk and a hint, no progress)
	# health bar v2 (slim pill, one soft colour, no numbers/ticks); bar_style picks the AD variant
	"bar_style": "node",          # "node" (over the node), "strike" (small, at the strike point), "player" (screen, under you)
	"bar_hold_seconds": 1.5,      # the bar stays this long after the last hit, then fades
	"bar_fade_seconds": 0.4,
	"bar_fade_in_seconds": 0.1,
	"bar_drain_seconds": 0.25,    # the fill eases down to the new health over this long (cubic out)
	"bar_drain_delay": 0.06,      # P68: the fill holds through the player's hit-stop, then dips
	"bar_dip_px": 4.0,            # P68: the bar is knocked down this far on a hit and springs back
	"bar_pop_seconds": 0.24,      # P68: the final hit pops the bar (swell, flash, specks) over this long
	"bar_chunk_delay": 0.14,      # the trailing ghost segment waits this long ...
	"bar_ghost_seconds": 0.3,     # ... then eases down after the fill
	"bar_almost_done": 0.25,      # at or below this the bar goes quietly warm and breathes
	"bar_max_distance": 30.0,     # m; further away the bar is not drawn
	# ---- chopping / mining feel ----
	"fell_lean_seconds": 0.38,    # creak: slow lean before the tree lets go
	"fell_lean_degrees": 7.0,
	"fell_fall_seconds": 1.05,    # accelerating fall to the ground
	"crack_stages": 4,            # crack growth steps between full health and broken
}

## Damage of one hit (DESIGN v14). A tool below the node's tier does `weak_tool_damage`.
static func hit_damage(tool_tier: int, node_tier: int, level: int, buff := 1.0) -> float:
	if tool_tier < node_tier:
		return float(TUNING.weak_tool_damage)
	return (1.0 + (maxi(1, tool_tier) - 1) * float(TUNING.tier_damage_step)) \
		* (1.0 + (maxi(1, level) - 1) * float(TUNING.level_damage_step)) * buff

## Hits still needed to empty `hp_left` at `dmg` per hit (-1 = this tool can't do it).
static func hits_left(hp_left: float, dmg: float) -> int:
	if dmg <= 0.0:
		return -1
	return maxi(0, int(ceil(hp_left / dmg - 0.0005)))

## Fraction of the bar one hit removes (0..1).
static func chunk_fraction(kind: String, dmg: float) -> float:
	return clampf(dmg / maxf(0.001, float(DEFS.get(kind, {}).get("hp", 1.0))), 0.0, 1.0)
## Respawn after despawn, in game minutes (-1 = 6am next morning).
const RESPAWN := {
	"tree_birch": 1440, "tree_oak": 1800, "tree_maple": 2160, "tree_elder": 2880, "tree_starwood": 4320,
	"rock_stone": 1440, "rock_copper": 1440, "rock_iron": 1440, "rock_gold": 1440, "rock_crystal": 2160, "rock_starstone": 2880,
	"berry_bush": -1, "mushroom": -1, "flower": -1, "herb": -1, "fiber": -1, "moonpetal": 2 * MINUTES_DAY,
}

## Rare finds (DESIGN v7.3): [item, base chance] rolled independently for EVERY harvesting player
## (felling/breaking contributors and grace-window shares alike). Boosted by skill level + tool tiers above the node.
const RARE := {
	"tree_birch": [["bird_nest", 0.04]],
	"tree_oak": [["bird_nest", 0.03], ["golden_acorn", 0.025], ["amber", 0.015]],
	"tree_maple": [["maple_sugar", 0.03], ["amber", 0.02]],
	"tree_elder": [["heartwood_knot", 0.025], ["amber", 0.02]],
	"tree_starwood": [["star_sap", 0.025], ["heartwood_knot", 0.01]],
	"rock_stone": [["garnet", 0.03]],
	"rock_copper": [["garnet", 0.04]],
	"rock_iron": [["jade", 0.035], ["garnet", 0.02]],
	"rock_gold": [["amethyst", 0.03], ["jade", 0.02]],
	"rock_crystal": [["topaz", 0.03], ["amethyst", 0.02]],
	"rock_starstone": [["sapphire", 0.025], ["starheart", 0.006], ["topaz", 0.02]],
}
const RARE_LEVEL_BONUS := 0.04   # +4% of the base chance per skill level above 1
const RARE_TIER_BONUS := 0.25    # +25% of the base chance per tool tier above the node's tier
const RARE_MAX := 0.35

static func rare_chance(base: float, level: int, tiers_over: int) -> float:
	return minf(RARE_MAX, base * (1.0 + RARE_LEVEL_BONUS * (level - 1)) * (1.0 + RARE_TIER_BONUS * maxi(0, tiers_over)))

static func respawn_minutes(kind: String) -> int:
	return int(RESPAWN.get(kind, DEFS.get(kind, {}).get("respawn", MINUTES_DAY)))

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
