
## [from world] 2026-12-23 SPEC v20 / P43 tier distribution: where node placement lives
World owns where gatherable trees/rocks spawn (`src/world/world_spawns.gd`, `World.get_spawn_points(kind)`); Gameplay spawns the nodes
there. Changed: tiers are now sprinkled valley-wide via `_sprinkle()` over 12 regions in different biomes (`SPRINKLE_REGIONS`), with
per-map counts in `WorldSpawns.TIER_COUNTS` (map 1 now; maps 2/3 already listed with the top tiers heavier) and `map_id`. Map 1:
birch 30, oak 22, maple 8, elder 4, starwood 4 (2 stay in the hidden glade), stone 22, copper 18, iron 10, gold 4, crystal 3, starstone 2.
For your rare nodes: if they should use World spawn points, tell me the kind names and counts and I'll add them to TIER_COUNTS; if you
place them yourself, `World.get_spawn_points()` for the tier near them plus `WorldSpawns.land_ok(x, z)` keeps them off paths/village.
