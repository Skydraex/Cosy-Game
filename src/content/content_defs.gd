class_name ContentDefs
extends RefCounted
## SPEC v19 + v21 data: rare-node families, tracking tonics, rare materials, rare recipes, loot/party tunables.
## Every number that a designer may want to tune lives in this file. Timers are REAL seconds (SPEC v17).

## ---- rare-node families (one per gathering skill) ----
##   kind      tree | rock | pool | bug | creature (how the node is built / harvested)
##   base      GameplayNodeDefs kind whose model and feel the rare node reuses (tree / rock)
##   (population, respawn and placement rules: MAPS + TUNING below, SPEC v19.1)
##   spots_from  World spawn kinds used as anchors for the curated spot list
##   spots     optional explicit [[x, z], ...] curated list; empty = generated from spots_from (deterministic)
##   enabled   false = data + hooks only (hunting: no weapon yet)
const FAMILIES := {
	"woodcutting": {
		"kind": "tree", "name": "Wishwood Tree", "skill": "woodcutting", "base": "tree_oak", "tool": "axe",
		"tier": 2, "level": 4, "hp": 9.0, "xp": 90, "material": "wishwood", "mat_min": 1, "mat_max": 2,
		"tint": Color("f4dca0"), "glow": Color("ffe7a3"), "icon": "tree", "tonic": "woodsense_tonic",
		"spots_from": ["tree_oak", "tree_maple", "tree_birch", "tree_elder"], "spots": [], "enabled": true,
		"drops": [["oak_log", 2, 3, 1.0]],
	},
	"mining": {
		"kind": "rock", "name": "Skyglass Vein", "skill": "mining", "base": "rock_crystal", "tool": "pickaxe",
		"tier": 2, "level": 4, "hp": 10.0, "xp": 95, "height": 0.85, "material": "skyglass_ore", "mat_min": 1, "mat_max": 2,
		"tint": Color("b8e6ff"), "glow": Color("8fd8ff"), "vein": Color("7fd6ff"), "icon": "crystal", "tonic": "oreseeker_tonic",
		"spots_from": ["rock_iron", "rock_copper", "rock_gold", "rock_stone"], "spots": [], "enabled": true,
		"drops": [["stone", 1, 2, 1.0], ["iron_ore", 1, 1, 0.5]],
	},
	"fishing": {
		"kind": "pool", "name": "Moonscale Shoal", "skill": "fishing", "material": "moonscale", "mat_min": 1, "mat_max": 2,
		"pool_kind": "moon", "charges": 3, "bonus": 2, "radius": 2.4, "xp": 60,
		# for Fishing's v23 aimed casting: pool type + catch-table bias (higher-tier fish) + finds multiplier
		"ptype": "rare", "finds_mult": 1.5,
		"table": {"species": {"salmon": 1.5, "catfish": 1.5, "koi": 2.0, "sturgeon": 2.0, "moonfish": 2.0, "sunscale": 2.0}},
		"spacing": 70.0,   # the waters are smaller than the land: shoals keep 70 m apart instead of 120
		"glow": Color("b9a8ff"), "icon": "fish", "tonic": "anglers_brew",
		"spots_from": ["fish_spot"], "spots": [], "enabled": true,
	},
	"bug_catching": {
		"kind": "bug", "name": "Glimmerwing Swarm", "skill": "bug_catching", "tool": "net", "tier": 2, "level": 4, "xp": 70,
		"material": "glimmerwing_dust", "mat_min": 1, "mat_max": 2, "reach": 3.0,
		"tint": Color("9ff0d6"), "glow": Color("b6ffe8"), "icon": "bug", "tonic": "buzzseeker_tonic",
		"spots_from": ["bug", "flower", "berry_bush"], "spots": [], "enabled": true,
	},
	"hunting": {
		"kind": "creature", "name": "Moonhare", "skill": "hunting", "tier": 1, "level": 1, "hp": 3.0, "xp": 80,
		"material": "silverfleece", "mat_min": 1, "mat_max": 2, "model": "res://assets/custom/wildlife/rabbit_cream.glb",
		"leniency": 2.5,   # m around the animal where a near-miss still makes you a contributor (SPEC v21)
		"tint": Color("e6ecff"), "glow": Color("dfe6ff"), "icon": "paw", "tonic": "hunters_draught",
		"spots_from": ["berry_bush", "mushroom", "flower", "tree_birch"], "spots": [], "enabled": false,   # PENDING: hunting not built
		"drops": [],
	},
}

## ---- SPEC v19.1 + v31 population per map (data-tunable per map) ----
## Live rares per family = f(players in the session): `target` up to `full_at` players (owner, v31: always 3 on map 1),
## then +1 per `extra_per` players. Tonic assists (below) may add up to `assist_extra` more for players who are
## searching with a tonic. `slots` = node slots per family (the absolute ceiling).
const MAPS := {
	"map1": {"area_m2": 640000.0, "solo": 3, "full_at": 10, "target": 3, "extra_per": 15, "assist_extra": 6, "slots": 20},
	"map2": {"area_m2": 640000.0, "solo": 3, "full_at": 10, "target": 4, "extra_per": 12, "assist_extra": 6, "slots": 22},
	"map3": {"area_m2": 640000.0, "solo": 3, "full_at": 10, "target": 4, "extra_per": 12, "assist_extra": 6, "slots": 22},
}
const CURRENT_MAP := "map1"

## Live target for a family on `map` with `players` in the session.
static func target_live(players: int, map := CURRENT_MAP) -> int:
	var m: Dictionary = MAPS.get(map, MAPS.map1)
	var n := maxi(1, players)
	var t: float
	if n >= int(m.full_at):
		t = float(m.target) + floorf(float(n - int(m.full_at)) / float(m.extra_per))
	else:
		t = lerpf(float(m.solo), float(m.target), float(n - 1) / maxf(1.0, float(int(m.full_at) - 1)))
	return clampi(int(round(t)), 1, int(m.slots))

## Most rares of one family alive at once (target + tonic assists), for `players`.
static func live_cap(players: int, map := CURRENT_MAP) -> int:
	var m: Dictionary = MAPS.get(map, MAPS.map1)
	return mini(int(m.slots), target_live(players, map) + int(m.assist_extra))

## Node slots per family.
static func hard_max(map := CURRENT_MAP) -> int:
	return int(MAPS.get(map, MAPS.map1).slots)

const TUNING := {
	# ---- respawn + placement (SPEC v19.1) ----
	"respawn_min_s": 150.0,         # a replacement appears 2.5-5 real minutes after the harvest window closes
	"respawn_max_s": 300.0,
	"family_spacing": 120.0,        # m from every other live rare of the same family
	"player_clear": 80.0,           # m from every player when it appears (never pops into view)
	"recent_spots": 4,              # not one of the family's last N spots
	"relax_after_s": 240.0,         # if no spot satisfies everything for this long, drop the recent-spot rule, then
	"player_clear_min": 50.0,       # shrink player clearance (busy servers) down to this, never lower
	"grace_s": 60.0,                # SPEC v5 shared harvest window for bug / creature slots (trees/rocks use Gameplay's)
	"candidates": 140,              # curated spots per family (800 m map, v31)
	"spot_spacing": 18.0,           # m between curated spots of one family
	"village_clear": 46.0,          # m from the village centre kept free (buildings, plaza)
	"node_clearance": 3.0,          # m from any other gatherable
	"tick_s": 1.0,                  # host state check
	# ---- soft pity (per player, per skill) ----
	"pity_start_s": 900.0,          # 15 min of active gathering in a skill without a rare before pity starts
	"pity_rate_per_min": 0.05,      # chance per minute grows by this for every minute past the start
	"pity_max_chance": 0.6,
	"pity_near_min": 90.0,          # the pity rare appears in the player's wider area: 90-200 m away,
	"pity_near_max": 200.0,         # never closer than player_clear to anyone
	"activity_window_s": 90.0,      # gathering XP within this window counts as active time
	# ---- tonic assist (owner, v31: a focused player must find >= 2 rares per 15-min tonic) ----
	"assist_min_finds": 2,          # per tonic window
	"assist_after_s": 180.0,        # no find for this long in the window and nothing tracked in reach -> ask the host
	"assist_min": 90.0,             # the assisted rare appears 90-140 m away (outside view, just past the tonic range edge),
	"assist_max": 140.0,
	"assist_cone_deg": 60.0,        # ahead of where the player is heading
	"assist_spacing": 60.0,         # m from other live rares of the family (looser than the 120 m population rule)
	"assist_poll_s": 30.0,
	# tonics
	"tonic_seconds": 900.0,         # 15 real minutes (owner, v31)
	"tonic_range": 110.0,           # m: rare nodes show on the compass only inside this (sim-tuned for the 800 m map)
	"greater_seconds": 1200.0,      # 20 real minutes
	"greater_range": 140.0,
	# compass
	"compass_fov_deg": 180.0,       # degrees across the bar
	"quest_range": 100000.0,        # always shown (clamped to the edge when behind you)
	"home_range": 320.0,
	"party_range": 220.0,
	"fade_band": 0.15,              # markers fade out over the last 15% of their range
	# loot (SPEC v21)
	"party_range_m": 40.0,          # a party member this close to a node (or a contributor) gets the duplicate loot
}

## Tracking tonics: item id -> {family, seconds, range}
const TONICS := {
	"woodsense_tonic": {"family": "woodcutting", "greater": false},
	"oreseeker_tonic": {"family": "mining", "greater": false},
	"anglers_brew": {"family": "fishing", "greater": false},
	"buzzseeker_tonic": {"family": "bug_catching", "greater": false},
	"hunters_draught": {"family": "hunting", "greater": false},
	"greater_woodsense_tonic": {"family": "woodcutting", "greater": true},
	"greater_oreseeker_tonic": {"family": "mining", "greater": true},
	"greater_anglers_brew": {"family": "fishing", "greater": true},
	"greater_buzzseeker_tonic": {"family": "bug_catching", "greater": true},
}

static func tonic_seconds(id: String) -> float:
	return float(TUNING.greater_seconds if bool(TONICS.get(id, {}).get("greater", false)) else TUNING.tonic_seconds)

static func tonic_range(id: String) -> float:
	return float(TUNING.greater_range if bool(TONICS.get(id, {}).get("greater", false)) else TUNING.tonic_range)

static func enabled(family: String) -> bool:
	return bool(FAMILIES.get(family, {}).get("enabled", false))

## Item rows (ItemDB format). Registered through item_data.gd's partner list.
static func items() -> Array:
	var out: Array = []
	var mats := [
		["wishwood", "Wishwood Heart", "resource", 120, "A warm, honey-gold heartwood that hums faintly. Only Wishwood Trees grow it."],
		["skyglass_ore", "Skyglass Ore", "ore", 120, "Pale blue ore, clear as a winter sky. Found in rare Skyglass Veins."],
		["moonscale", "Moonscale", "resource", 110, "A shimmering scale shed in Moonscale Shoals. It glows like moonlight on water."],
		["glimmerwing_dust", "Glimmerwing Dust", "resource", 110, "Soft, glittering dust left by a Glimmerwing Swarm."],
		["silverfleece", "Silverfleece", "resource", 120, "A silvery tuft from a Moonhare's winter coat. (Hunting is coming soon.)"],
	]
	for m in mats:
		out.append({"id": m[0], "name": m[1], "category": m[2], "sell": m[3], "buy": 0, "stack": 99, "desc": m[4],
			"rarity": "rare", "rare_material": true})
	var tonics := [
		["woodsense_tonic", "Woodsense Tonic", "Drink to sense Wishwood Trees within %d m on your compass for %d minutes."],
		["oreseeker_tonic", "Oreseeker Tonic", "Drink to sense Skyglass Veins within %d m on your compass for %d minutes."],
		["anglers_brew", "Angler's Brew", "Drink to sense Moonscale Shoals within %d m on your compass for %d minutes."],
		["buzzseeker_tonic", "Buzzseeker Tonic", "Drink to sense Glimmerwing Swarms within %d m on your compass for %d minutes."],
		["hunters_draught", "Hunter's Draught", "Drink to sense Moonhares within %d m on your compass for %d minutes. (Hunting is coming soon.)"],
		["greater_woodsense_tonic", "Greater Woodsense Tonic", "A stronger brew: Wishwood Trees within %d m, for %d minutes."],
		["greater_oreseeker_tonic", "Greater Oreseeker Tonic", "A stronger brew: Skyglass Veins within %d m, for %d minutes."],
		["greater_anglers_brew", "Greater Angler's Brew", "A stronger brew: Moonscale Shoals within %d m, for %d minutes."],
		["greater_buzzseeker_tonic", "Greater Buzzseeker Tonic", "A stronger brew: Glimmerwing Swarms within %d m, for %d minutes."],
	]
	for t in tonics:
		var id: String = t[0]
		var greater := bool(TONICS[id].greater)
		# category "food" with no energy: the bag's right-click and left-click "use" route it to Events.use_item,
		# and Gameplay's eat() ignores it (energy 0). ContentManager drinks it.
		out.append({"id": id, "name": t[1], "category": "food", "energy": 0, "tonic": TONICS[id].family,
			"sell": 150 if greater else 55, "buy": 0, "stack": 20,
			"desc": String(t[2]) % [int(tonic_range(id)), int(tonic_seconds(id) / 60.0)], "rarity": "rare" if greater else "uncommon"})
	return out

## Recipes [id, station, inputs, output, qty, level, xp, group, skill]. Added by Recipes._build (one-line hook).
## Tonics are brewed at the stove (kitchen); rare crafts at the workbench.
static func recipes() -> Array:
	var r := [
		["woodsense_tonic", "cooking", {"maple_sap": 1, "sweet_herb": 2, "mushroom": 2}, "woodsense_tonic", 1, 3, 18, "Tonics", "cooking"],
		["oreseeker_tonic", "cooking", {"iron_ore": 2, "sweet_herb": 2, "wild_berries": 2}, "oreseeker_tonic", 1, 3, 18, "Tonics", "cooking"],
		["anglers_brew", "cooking", {"trout": 1, "cricket": 2, "sweet_herb": 1}, "anglers_brew", 1, 3, 18, "Tonics", "cooking"],
		["buzzseeker_tonic", "cooking", {"dragonfly": 1, "wildflower": 3, "wild_berries": 2}, "buzzseeker_tonic", 1, 3, 18, "Tonics", "cooking"],
		["hunters_draught", "cooking", {"carrot": 2, "mushroom": 2, "wild_berries": 2}, "hunters_draught", 1, 3, 18, "Tonics", "cooking"],
		# rare crafts: greater tonics (each needs that family's rare material)
		["greater_woodsense_tonic", "cooking", {"woodsense_tonic": 1, "wishwood": 1, "maple_sap": 1}, "greater_woodsense_tonic", 1, 6, 40, "Tonics", "cooking"],
		["greater_oreseeker_tonic", "cooking", {"oreseeker_tonic": 1, "skyglass_ore": 1, "sweet_herb": 2}, "greater_oreseeker_tonic", 1, 6, 40, "Tonics", "cooking"],
		["greater_anglers_brew", "cooking", {"anglers_brew": 1, "moonscale": 1, "sweet_herb": 2}, "greater_anglers_brew", 1, 6, 40, "Tonics", "cooking"],
		["greater_buzzseeker_tonic", "cooking", {"buzzseeker_tonic": 1, "glimmerwing_dust": 1, "wildflower": 2}, "greater_buzzseeker_tonic", 1, 6, 40, "Tonics", "cooking"],
		# rare crafts: decor + materials
		["rare_garden_swing", "workbench", {"wishwood": 2, "plank": 10, "fiber": 8}, "garden_swing", 1, 4, 45, "Rare Crafts", "building"],
		["rare_curio_shelf", "workbench", {"wishwood": 1, "plank": 8, "log": 2}, "curio_shelf_t2", 1, 6, 50, "Rare Crafts", "building"],
		["rare_star_globe", "workbench", {"skyglass_ore": 2, "gold_bar": 1, "plank": 2}, "star_globe", 1, 6, 55, "Rare Crafts", "building"],
		["rare_crystal_cut", "workbench", {"skyglass_ore": 1, "stone": 4}, "crystal", 2, 4, 25, "Rare Crafts", "mining"],
		["rare_moonbait", "workbench", {"moonscale": 1, "glow_grub": 2}, "moonbait", 3, 6, 30, "Rare Crafts", "fishing"],
		["rare_aquarium", "workbench", {"moonscale": 2, "plank": 10, "crystal": 2}, "aquarium_t2", 1, 6, 55, "Rare Crafts", "building"],
		["rare_twinkle_lights", "workbench", {"glimmerwing_dust": 2, "fiber": 6, "copper_bar": 1}, "twinkle_lights", 1, 4, 35, "Rare Crafts", "building"],
		["rare_bug_terrarium", "workbench", {"glimmerwing_dust": 2, "plank": 10, "crystal": 2}, "bug_terrarium_t2", 1, 6, 55, "Rare Crafts", "building"],
	]
	# Hunting is pending: its tonic is not craftable until hunting exists ("never impossible" for anything we ask of players).
	return r.filter(func(x): return enabled("hunting") or String(x[0]) != "hunters_draught")

## Compass glyph colours per marker kind.
const MARKER_COLORS := {
	"quest": Color("f3bb45"), "home": Color("e9dcc4"), "party": Color("8fd0ff"),
	"tree": Color("ffd98a"), "crystal": Color("9fdcff"), "fish": Color("c6b6ff"), "bug": Color("a8f5dc"), "paw": Color("e6ecff"),
}
