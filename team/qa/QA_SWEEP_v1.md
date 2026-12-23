# QA sweep v1: world polish net (23 Dec, after the owner's v0.2.2 "full polish check")

World QA & polish sweeper. This is a systematic net over the whole of map 1, run on **committed HEAD** (`0ae76e05`, v31 800 m map; uncommitted work in the shared tree is NOT measured, e.g. Content's P64 `node_scale.gd`, World's v33 layout).
Specific owner items (P49–P84) already have owners: this report doesn't redo them. Where a sweep confirms one, the P-number is given.

## How to re-run (gate for SPEC v35)
```
xvfb-run -a -s "-screen 0 640x360x24" /home/claude/tools/godot.bin --audio-driver Dummy --path <repo> \
  --rendering-driver opengl3 --rendering-method gl_compatibility --resolution 320x180 \
  res://tests/qa_sweep_all.tscn -- --qa-out=/tmp/qa_out
python3 tools/qa/qa_report.py /tmp/qa_out team/qa/QA_SWEEP_vN.md
```
- One world boot runs all four sweeps (about 3 min of engine time). Each sweep also runs alone: `res://tests/qa_<name>_sweep.tscn`.
- **Not `--headless`**: the headless renderer can't read MultiMesh transforms back (every tree, boulder and bush would sit at the origin) and it skips the navmesh bake. 3D drawing is switched off while sweeping, so the GL run is cheap. On a busy box it can still be OOM-killed while Forward+ jobs run; just re-queue.
- Offline asset check (no engine): `python3 tools/qa/glb_parts_audit.py assets/custom/environment assets/custom/nodes` (part AABBs from glTF bounds: crowns vs trunks, bulbs vs lamps).
- Evidence shots: `tests/qa_shots.gd` (World-only boot) with a JSON list of positions; shots are in `team/review/qa/` (13 shots, 800×450 JPEG). qa01–qa05 are Forward+. Forward+ boots were OOM-killed three times on the shared box today, so qa07–qa15 are GL compatibility: fine for placement, not for lighting. Resource nodes, NPCs, stations and Social boards aren't in World-only frames.
- This run's data is the run-3 output of the committed tests. Later ownership routing and severity calls made after looking at the shots (bridge and tunnel orbs S1→S2, pier_end S2→S1, bench band, golden_shoal is open water by design) were applied to the JSON in `team/qa/raw_v1/`. They are in the committed code too, but a full re-run with it was OOM-killed twice.

| test | what it checks |
|---|---|
| `tests/qa_floating_sweep.gd` | Every placed object (888 node objects, 247,682 MultiMesh instances: trees, boulders, bushes, reeds) probed down from its lowest vertex band. FLOAT: no base vertex within 8 cm of the surface, and no wall/post/prop contact or ceiling holding it. SUNK: median base more than 15 cm under. DETACHED PART: a mesh part touching neither the ground nor another part. TREE CROWNS: 3,817 MultiMesh scenery trees regrouped per tree from World's part cache (all parts present, crown touches trunk, same fade distance). Choppable trees: one of each species felled and regrown with the real animations, then re-checked. |
| `tests/qa_overlap_sweep.gd` | Static props (span < 8 m): sampled vertices of one prop tested against each mesh part box of the other (2+ vertices deeper than 10 cm = overlap); each prop's box shrunk by 10 cm against static colliders (walls, other props). Allowlist: foliage, rugs, lights/FX, chairs under tables, flowers in planters, rock formations built from overlapping rocks (Features). |
| `tests/qa_reachability_sweep.gd` | Walking-only flood fill from the plaza spawn (4 m terrain cells, 50° slope, swim on in this build) then a 0.5 m physics fill near anything that fails: knee ray (0.42 m step), chest ray, floor ray, player capsule. 314 targets: all interactables, village doors, World markers (piers, benches, lookouts, work spots), NPC talk spots. Plus every villager schedule leg routed with the villagers' own `NpcPlaces.route()` and walked every 0.5 m: water under the walker with no deck, or a drop of more than 0.6 m in one step. |
| `tests/qa_scale_sweep.gd` | World-space height of every gatherable type, bug (every species spawned and measured), pet, villager (hidden ones too), fishing pool radius, prop category and scenery boulder, against the player (measured 1.92 m with hair) and an expected band per category. |

Severity: **S1** the owner will see it at once. **S2** visible on a look. **S3** minor, or "check by eye". Positions are world x / z with the map grid cell (v16 grid: 20 × 20 cells of 40.6 m, columns A→T west→east, rows A→T north→south).

## Top 15 (worst first)
| # | sev | what | where (x / z, cell) | owner | evidence |
|---|---|---|---|---|---|
| 1 | S1 | **Bugs are giant**: every species is 0.85–1.80 m long (ladybug 0.85, butterfly 1.46, dragonfly 1.80; target 2–13 cm). P64 confirmed on HEAD. | spawned per species | Content | scale.json `category:bug` |
| 2 | S1 | **Rock and ore nodes 1.49–2.77 m tall**, median 1.72 m (0.9× the player), all 59 of them; target 0.45–0.95 m (knee to hip). Crystal 2.77, starstone 2.44. P64. | e.g. rock_crystal_2 105.6 / 43.0 (ML) | Content | scale.json |
| 3 | S1 | **Pip's dog is 1.45 m tall** (0.75× the player); a corgi or shiba should be 0.3–0.7 m overall. P59/P61. | NPCs/Pet_pip 8.8 / 12.8 (KK) | Systems | scale.json |
| 4 | S1 | **Villagers walk into the lake at the pier**: 7 schedule legs to and from pier_end, pier_bench and lake_shore_west go through water up to 1.28 m deep (Barnaby ×4, Posy, Marigold, Juniper). P78. | -201…-203 / 179…184 (FO) | Systems + World (pier nav) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| 5 | S1 | **The pier end can't be stood on from the shore**: the closest floor you can walk to is 5.7 m away, in the lake. Barnaby's work spot (pier_end) and Barnaby himself are unreachable on foot. P78. | pier_end -206.1 / 186.0 (EO) | World | [shot](../review/qa/qa10_pier_side.jpg) |
| 6 | S1 | **Marker `lake_shore_east` is 1.2 m under the lake** (y -2.42). Every schedule that uses it walks a villager into the water: Brann, Juniper and Rowan, 3 legs, up to 1.26 m deep. | -181.1 / 223.7 (FP) | World (marker) | [shot](../review/qa/qa15_lake_shore_east_marker.jpg) |
| 7 | S1 | **Help Board stands inside the plaza blossom tree's ring bench**: the tree trunk, bench legs and tree-pit stones go 0.27–0.53 m into it. This is the composition problem from P61/P84. | 11.4 / 7.4 (KK) | Props (village layout) | [shot](../review/qa/qa08_helpboard_in_tree_ring.jpg) (World-only frame: the board itself isn't built there, so this shows its spot in the ring) |
| 8 | S1 | **Tavern porch and the patio bench station go 0.74 m into each other** (199 vertices). | -7.5 / 38.7 (JK) | Interiors (+ Props for the station) | [shot](../review/qa/qa09_tavern_porch_bench.jpg) (the porch; the bench station isn't in World-only frames) |
| 9 | S1 | **Fishing pools are 2.2–5.5 m in radius** (median 3.1 m, pool_8 5.46 m); the target is 1.5–2.5 m rings. P67, still the case on HEAD. | pool_8 -238.5 / 239.4 (EP) | Content / Fishing | scale.json |
| 10 | S1 | **Waterfall**: a flat rock slab juts out mid-fall, pale rocks float at the lip and base, and the water sheet is a narrow flat strip. P75, so this is evidence, not a new item. | -283 / 230 (DP) | Lookdev | [shot](../review/qa/qa04_waterfall.jpg) |
| 11 | S1 | **Starfall ruin**: rune stone Rune8 sits 0.65 m inside the ruin arch, and the starfall orb floats 0.30 m above the ground. The shot also shows the rune slabs stacked in mid-air beside the column. | 207.2 / 180.6 (PO) | Props | [shot](../review/qa/qa12_ruin_rune_arch.jpg), [shot](../review/qa/qa07_starfall_orb.jpg) |
| 12 | S1 | **Market barrel and sack pile go 0.35 m into each other.** | 55.2 / 11.0 (LK) | Props | [shot](../review/qa/qa13_market_barrel_sacks.jpg) |
| 13 | S2 | **Glowing blue orbs float 3.0–3.3 m up at both ends of the hill tunnel**, with no lantern, chain or bracket. They read as stray balls. A similar orb floats in the waterfall cave. | -197.5 / -231.5 (FE), -217 / -249 (ED), -319 / 219 (CP) | World | [shot](../review/qa/qa02_tunnel_orb_a.jpg), [shot](../review/qa/qa03_tunnel_orb_b.jpg) |
| 14 | S2 | **25 villager route legs in the village run over solid props or ledges** (drops of 0.6–1.4 m in one step), so villagers walk through props. Hotspots: -10.5 / 19.0 store→tavern, 10.7 / 15.6 herb garden→meadow hill, -200 / 179 pier ramp. P54/P84. | village JK/KK, pier FO | Systems | reachability.json |
| 15 | S2 | **River bridge deck**: 24 stepped planks with no stringer under them (0.3–3.4 m of air to the river bed). From the side it reads as steps on posts. Add beams or make it a solid arched deck. | 1.9 / 272–288 (KQ/KR) | World | [shot](../review/qa/qa01_river_bridge_planks.jpg) |

## What the net did NOT find (good news, and limits)
- **Tree crowns (P80): 0 detached** across 3,817 MultiMesh scenery trees, 68 choppable trees, and one fell-and-regrow cycle per species; all parts present and on one fade distance. The GLB audit of all 232 environment, node and housing models is clean too (only `topiary_cone` has its hedge 6 cm above its pot). P80 is not a placement or asset gap on HEAD. Next suspects for Lookdev: the trunk's automatic mesh LOD thinning the top of the trunk where it enters the crown (seen only at some distances), or the crown sway shader moving the crown base sideways in wind. Both need a Forward+ look at mid range in wind.
- **Floating village props: 0** at S1/S2 within 60 m of the fountain (14 S3 "sunk" kerb, wall and step pieces). The plaza's problems are overlaps (Help Board in the tree ring, below) and NPC routes through props.
- **Reachability**: 305 of 313 targets are reachable on foot (the 8 that aren't: the pier end and Barnaby on it, three observatory-deck markers, forest_cabin_inside, and lake_shore_east, which is under water). Climbing (P82, SPEC v36) isn't in yet, so this is walking only.
- **Not covered**: garment layering (Wardrobe's P49 poke-through test), interiors of the instanced home plots (Housing's own tests), runtime NPC feet (tests/npc_grounding_test.gd), light/culling (P50/P79, Perf). The Village team's `tests/village_polish_gate.gd` (P84) is the stricter 5 cm gate for the plaza; this sweep is the map-wide net.
- **Build hygiene, found on the way:** main's `.godot/global_script_class_cache.cfg` (04:36) is missing `WorldLandforms`, `UiBuildReticle` and `UiInspectScreen`, which are committed `class_name`s. A main-repo or freshly copied run fails to compile `world_builder.gd` until an editor scan or import rebuilds the cache. I patched only my own copy.

<!-- GENERATED -->
## Counts per owner (raw findings, before folding)

| owner | S1 | S2 | S3 | total |
|---|---|---|---|---|
| World: terrain, scatter, cliffs, piers | 2 | 28 | 125 | 155 |
| Lookdev: trees, waterfall | 0 | 1 | 687 | 688 |
| Props | 4 | 1 | 53 | 58 |
| Interiors | 1 | 1 | 2 | 4 |
| Systems: NPCs, events | 15 | 25 | 0 | 40 |
| Content: nodes, bugs | 17 | 1 | 26 | 44 |
| Housing | 0 | 0 | 0 | 0 |
| Wardrobe | 0 | 0 | 0 | 0 |
| **all** | | | | **989** |

## Village centre (SPEC v35 gate: floating, overlap and reachability must be 0 within 60 m of the fountain)

| sweep | S1 | S2 | S3 |
|---|---|---|---|
| floating | 0 | 0 | 14 |
| overlap | 4 | 2 | 27 |
| reachability | 0 | 19 | 3 |
| scale | 0 | 0 | 0 |

## Sweep stats

- **floating**: `{"checked": 248551, "contact_ok": 81, "detached": 24, "fell_regrow_new_findings": 0, "fell_regrow_species": ["tree_birch", "tree_oak", "tree_maple", "tree_elder", "tree_starwood"], "float": 8, "hung_ok": 10, "mm_instances": 247682, "mm_tree_issues": {"crown_gap": 0, "fade_mismatch": 0, "missing_part": 0}, "mm_tree_species": {"blossom_tree": 25, "boulder_l": 118, "boulder_m": 48, "boulder_s": 259, "bush_flowering": 119, "bush_hydrangea": 106, "bush_round": 241, "bush_small": 134, "lily_pads": 231, "reeds": 431, "scenery_autumn": 9, "scenery_broadleaf_a": 23, "scenery_broadleaf_b": 14, "scenery_broadleaf_c": 19, "scenery_fir": 2026, "willow": 14}, "mm_trees": 3817, "ms": 82211, "objects": 888, "sunk": 839, "water_ok": 239}`
- **overlap**: `{"ms": 330, "prop_overlaps": 36, "prop_pairs_tested": 271, "props": 667, "wall_hits": 99}`
- **reachability**: `{"fine_ok": 8, "key_markers": {"cave_inside": [-319.1, -0.4, 218.7], "forest_cabin_door": [-85.9, 0.6, -133.4], "forest_cabin_inside": [-81.5, 0.6, -135.9], "lake_cottage_door": [-198.1, 0.3, 175.4], "observatory": [-4.5, 8.5, -20.6], "observatory_deck": [-4.5, 8.5, -20.6], "pier_bench": [-203.9, -0.4, 181.9], "pier_end": [-206.1, -0.4, 186.0], "pier_start": [-198.0, 0.3, 175.3], "river_bridge": [1.9, 1.1, 278.8], "secret_waterfall_cave": [-317.1, -0.4, 218.7], "waterfall": [-283.1, -3.4, 229.7], "waterfall_pool": [-285.1, -3.3, 228.2]}, "ms": 2230, "nav_ok": 138, "npc_route_bad": 37, "npc_route_segments": 139, "skipped_water": 0, "swimming_enabled": true, "targets": 314, "terrain_cells_reachable": 39601, "terrain_cells_total": 39601, "terrain_ok": 159, "unreachable": 9}`
- **scale**: `{"ms": 825, "player_height": 1.92}`

## Scale table (world-space, at spawn; player = 1.92 m)

| category | n | min | median | max | expected | median / player | types |
|---|---|---|---|---|---|---|---|
| barrel (h) | 7 | 0.86 | 1.01 | 1.01 | 0.7-1.3 | 0.53 | barrel 4, barrel_water 3 |
| basket (h) | 2 | 0.47 | 0.5 | 0.5 | 0.15-0.7 | 0.26 | DecorBasket14 1, basket_apples 1 |
| bed (h) | 5 | 0.94 | 0.94 | 0.94 | 0.4-1.5 | 0.49 | raised_bed 4, raised_bed_warm 1 |
| bench (h) | 25 | 0.41 | 0.86 | 1.08 | 0.4-1.3 | 0.45 | trestle_table 10, bench 5, Bench16 1, Bench17 1, Bench19 1, Bench20 1 |
| boulder (h) | 233 | 0.32 | 0.78 | 4.32 | 0.3-3.0 | 0.4 | boulder_s_Body 130, boulder_l_Body 66, boulder_m_Body 37 |
| bug (long) | 8 | 0.85 | 1.46 | 1.8 | 0.02-0.13 | 0.76 | beetle 1, butterfly 1, dragonfly 1, firefly 1, jewel_beetle 1, ladybug 1 |
| bush (h) | 390 | 0.57 | 1.51 | 2.49 | 0.3-2.2 | 0.79 | bush_round_Bush 120, bush_small_Bush 91, bush_flowering_Bush 86, bush_hydrangea_Bush 77, bush_flowering 8, bush_hydrangea 7 |
| cart (h) | 1 | 1.45 | 1.45 | 1.45 | 0.8-2.2 | 0.75 | cart 1 |
| chair (h) | 9 | 1.09 | 1.1 | 1.1 | 0.75-1.25 | 0.57 | FurnArmchair12 1, FurnArmchair13 1, FurnArmchair67 1, FurnChair59 1, FurnChair60 1, FurnChair61 1 |
| crate (h) | 8 | 0.72 | 1.45 | 1.45 | 0.3-1.6 | 0.75 | crate_stack 4, crate 2, crate_produce 2 |
| fence (h) | 7 | 1.02 | 1.02 | 1.06 | 0.5-1.6 | 0.53 | fence_picket 6, fence 1 |
| fishing_pool (r) | 8 | 2.21 | 3.12 | 5.46 | 1.0-2.8 | 1.62 | pool_1 1, pool_2 1, pool_3 1, pool_4 1, pool_5 1, pool_6 1 |
| forage_node (h) | 80 | 0.41 | 0.74 | 1.32 | 0.12-1.1 | 0.39 | flower 18, fiber 16, berry_bush 14, mushroom 14, herb 12, moonpetal 6 |
| lamp (h) | 22 | 4.27 | 4.28 | 4.28 | 0.3-4.6 | 2.23 | lamp_post 20, lamp_globe 2 |
| npc_adult (h) | 10 | 1.89 | 1.92 | 2.09 | 1.45-2.05 | 1.0 | barnaby 1, brann 1, fennick 1, juniper 1, maple 1, marigold 1 |
| npc_child (h) | 1 | 1.38 | 1.38 | 1.38 | 0.95-1.45 | 0.72 | pip 1 |
| pet (h) | 1 | 1.45 | 1.45 | 1.45 | 0.3-0.7 | 0.75 | Pet_pip 1 |
| rock (h) | 11 | 0.66 | 0.88 | 1.11 | 0.2-2.5 | 0.46 | rock_small 6, rock_cluster 5 |
| rock_node (h) | 59 | 1.49 | 1.72 | 2.77 | 0.45-0.95 | 0.89 | rock_stone 22, rock_copper 18, rock_iron 10, rock_gold 4, rock_crystal 3, rock_starstone 2 |
| sign (h) | 5 | 1.16 | 2.85 | 2.85 | 0.5-3.0 | 1.49 | signpost 4, EaselSign2 1 |
| stool (h) | 10 | 0.56 | 0.58 | 0.79 | 0.4-0.85 | 0.3 | stool 2, Stool37 1, Stool38 1, Stool39 1, Stool4 1, Stool40 1 |
| table (h) | 12 | 0.9 | 1.05 | 1.23 | 0.65-1.1 | 0.55 | picnic_table 2, DiceTable36 1, DiningTable56 1, DiningTable57 1, DiningTable58 1, PrepTable75 1 |
| tree_node (h) | 68 | 12.23 | 15.72 | 30.53 | 6.0-24.0 | 8.19 | tree_birch 30, tree_oak 22, tree_maple 8, tree_elder 4, tree_starwood 4 |
| well (h) | 1 | 3.92 | 3.92 | 3.92 | 1.2-4.0 | 2.04 | well 1 |

## Findings by owner

Columns: severity, kind, position x / z (map grid cell), object path, detail. Folded rows show `xN` for near-duplicates within 3 m.

### World: terrain, scatter, cliffs, piers (155)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S1 | unreachable | -206.1 / 185.9 (EO) | `marker:pier_end` | marker can't be reached on foot from the plaza (closest reachable floor 5.7 m away, floor y -2.09 vs target y -0.40; 765 cells searched) | [shot](../review/qa/qa10_pier_side.jpg) |
| S1 | float | 392.6 / 362.9 (TS) | `World/Scenery/Features/@MeshInstance3D@3688` | prop base 0.97 m above the surface (h 0.92 m) |  |
| S2 | scale_outlier | 193.2 / -123.5 (OG) | `World/Scenery/Batches/@MultiMeshInstance3D@4223#0` | boulder 'boulder_l_Body' h 4.32 m (2.25x the player); expected 0.30-3.00 m; 21 of this type outside |  |
| S2 | detached_part x9 | 1.9 / 279.7 (KQ) | `World/Scenery/Bridge/@MeshInstance3D@1561` | part '@MeshInstance3D@1561' of World/Scenery/Bridge (bridge) touches nothing: 3.38 m gap to the part/ground under it [shot check: stepped plank deck on rail posts, no stringers under it; reads as steps] | [shot](../review/qa/qa01_river_bridge_planks.jpg) |
| S2 | float | -217.0 / -249.0 (ED) | `World/Scenery/Features/@MeshInstance3D@3478 {sphere}` | prop base 3.34 m above the surface (h 0.32 m) [shot check: glowing orb with no lantern body or chain] | [shot](../review/qa/qa03_tunnel_orb_b.jpg) |
| S2 | float | -197.5 / -231.5 (FE) | `World/Scenery/Features/@MeshInstance3D@3377 {sphere}` | prop base 3.04 m above the surface (h 0.32 m) [shot check: glowing orb with no lantern body or chain] | [shot](../review/qa/qa02_tunnel_orb_a.jpg) |
| S2 | detached_part x5 | 1.9 / 283.7 (KQ) | `World/Scenery/Bridge/@MeshInstance3D@1607` | part '@MeshInstance3D@1607' of World/Scenery/Bridge (bridge) touches nothing: 2.64 m gap to the part/ground under it [shot check: stepped plank deck on rail posts, no stringers under it; reads as steps] | [shot](../review/qa/qa01_river_bridge_planks.jpg) |
| S2 | detached_part x5 | 1.9 / 276.3 (KQ) | `World/Scenery/Bridge/@MeshInstance3D@1523` | part '@MeshInstance3D@1523' of World/Scenery/Bridge (bridge) touches nothing: 2.47 m gap to the part/ground under it [shot check: stepped plank deck on rail posts, no stringers under it; reads as steps] | [shot](../review/qa/qa01_river_bridge_planks.jpg) |
| S2 | detached_part x3 | 1.9 / 287.1 (KR) | `World/Scenery/Bridge/@MeshInstance3D@1645` | part '@MeshInstance3D@1645' of World/Scenery/Bridge (bridge) touches nothing: 0.87 m gap to the part/ground under it [shot check: stepped plank deck on rail posts, no stringers under it; reads as steps] | [shot](../review/qa/qa01_river_bridge_planks.jpg) |
| S2 | detached_part x2 | 1.9 / 272.9 (KQ) | `World/Scenery/Bridge/@MeshInstance3D@1485` | part '@MeshInstance3D@1485' of World/Scenery/Bridge (bridge) touches nothing: 0.62 m gap to the part/ground under it [shot check: stepped plank deck on rail posts, no stringers under it; reads as steps] | [shot](../review/qa/qa01_river_bridge_planks.jpg) |
| S2 | prop_in_collider | 2.5 / 36.9 (KK) | `Wildlife/rabbit_46  x  World/Scenery/Village/Interior_smithy/Room_store/Body/@CollisionShape3D@763` | rabbit_46 (wl_critter) sits more than 10 cm inside collider World/Scenery/Village/Interior_smithy/Room_store/Body/@CollisionShape3D@763 |  |
| S3 | unreachable | -206.1 / 185.9 (EO) | `marker:work_barnaby` | marker can't be reached on foot from the plaza (closest reachable floor 5.7 m away, floor y -2.09 vs target y -0.40; 765 cells searched) | [shot](../review/qa/qa10_pier_side.jpg) |
| S3 | unreachable | -81.5 / -135.9 (HG) | `marker:forest_cabin_inside` | marker can't be reached on foot from the plaza (closest reachable floor 3.4 m away, floor y 0.60 vs target y 0.60; 2577 cells searched) |  |
| S3 | unreachable | -181.1 / 223.7 (FP) | `marker:lake_shore_east` | marker can't be reached on foot from the plaza (closest reachable floor 1.6 m away, floor y -2.09 vs target y -2.42; 1412 cells searched) | [shot](../review/qa/qa15_lake_shore_east_marker.jpg) |
| S3 | unreachable | -4.5 / -20.6 (JJ) | `marker:observatory_deck` | marker can't be reached on foot from the plaza (closest reachable floor inf m away, ; 2404 cells searched) |  |
| S3 | unreachable | -4.5 / -20.6 (JJ) | `marker:work_orrin` | marker can't be reached on foot from the plaza (closest reachable floor inf m away, ; 2404 cells searched) |  |
| S3 | unreachable | -4.5 / -20.6 (JJ) | `marker:observatory` | marker can't be reached on foot from the plaza (closest reachable floor inf m away, ; 2404 cells searched) |  |
| S3 | sunk x3 | -200.7 / -229.7 (FE) | `World/Scenery/Features/@MeshInstance3D@3330` | prop base 0.76 m under the surface (34% of its 2.23 m height) | [shot](../review/qa/qa02_tunnel_orb_a.jpg) |
| S3 | sunk | 268.6 / -221.5 (QE) | `World/Scenery/Batches/@MultiMeshInstance3D@4350#3` | boulder base 0.75 m under the surface (104% of its 0.72 m height) |  |
| S3 | sunk | -70.6 / -344.1 (IB) | `World/Scenery/Batches/@MultiMeshInstance3D@4316#0` | boulder base 0.71 m under the surface (18% of its 3.97 m height) |  |
| S3 | sunk | 193.2 / -123.5 (OG) | `World/Scenery/Batches/@MultiMeshInstance3D@4223#0` | boulder base 0.70 m under the surface (16% of its 4.32 m height) |  |
| S3 | sunk | 157.6 / -253.3 (ND) | `World/Scenery/Batches/@MultiMeshInstance3D@4222#3` | boulder base 0.68 m under the surface (17% of its 3.99 m height) |  |
| S3 | sunk | 152.2 / -206.6 (NE) | `World/Scenery/Batches/@MultiMeshInstance3D@4222#4` | boulder base 0.67 m under the surface (17% of its 4.03 m height) |  |
| S3 | sunk | -319.8 / -29.2 (CJ) | `World/Scenery/Batches/@MultiMeshInstance3D@4273#0` | boulder base 0.66 m under the surface (18% of its 3.64 m height) |  |
| S3 | sunk | -280.4 / 81.8 (DM) | `World/Scenery/Batches/@MultiMeshInstance3D@4311#0` | boulder base 0.65 m under the surface (18% of its 3.55 m height) |  |
| S3 | sunk | 156.3 / -165.9 (NF) | `World/Scenery/Batches/@MultiMeshInstance3D@4225#1` | boulder base 0.64 m under the surface (16% of its 4.00 m height) |  |
| S3 | sunk x2 | -191.3 / -221.4 (FE) | `World/Scenery/Features/@MeshInstance3D@3365` | prop base 0.64 m under the surface (43% of its 1.48 m height) |  |
| S3 | sunk | -191.0 / 324.9 (FS) | `World/Scenery/Batches/@MultiMeshInstance3D@4285#1` | boulder base 0.64 m under the surface (17% of its 3.82 m height) |  |
| S3 | sunk | -189.7 / -300.1 (FC) | `World/Scenery/Batches/@MultiMeshInstance3D@4236#0` | boulder base 0.63 m under the surface (19% of its 3.24 m height) |  |
| S3 | sunk | 10.1 / 302.5 (KR) | `World/Scenery/Batches/@MultiMeshInstance3D@4278#0` | boulder base 0.63 m under the surface (17% of its 3.60 m height) |  |
| S3 | sunk | 185.3 / -263.1 (OD) | `World/Scenery/Batches/@MultiMeshInstance3D@4229#0` | boulder base 0.63 m under the surface (15% of its 4.06 m height) |  |
| S3 | sunk | 197.9 / -101.4 (OH) | `World/Scenery/Batches/@MultiMeshInstance3D@4223#5` | boulder base 0.62 m under the surface (16% of its 3.99 m height) |  |
| S3 | sunk | 224.1 / 34.5 (PK) | `World/Scenery/Batches/@MultiMeshInstance3D@6230#0` | bush base 0.62 m under the surface (25% of its 2.47 m height) |  |
| S3 | sunk | 118.1 / -199.8 (MF) | `World/Scenery/Batches/@MultiMeshInstance3D@4226#0` | boulder base 0.61 m under the surface (16% of its 3.78 m height) |  |
| S3 | sunk | 63.5 / -319.7 (LC) | `World/Scenery/Batches/@MultiMeshInstance3D@4307#1` | boulder base 0.61 m under the surface (18% of its 3.39 m height) |  |
| S3 | sunk | 286.0 / -127.8 (RG) | `World/Scenery/Batches/@MultiMeshInstance3D@4227#2` | boulder base 0.60 m under the surface (15% of its 4.09 m height) |  |
| S3 | sunk | 190.2 / -95.3 (OH) | `World/Scenery/Batches/@MultiMeshInstance3D@4224#2` | boulder base 0.60 m under the surface (15% of its 3.95 m height) |  |
| S3 | sunk | 376.0 / -143.1 (TG) | `World/Scenery/Batches/@MultiMeshInstance3D@6105#1` | bush base 0.59 m under the surface (34% of its 1.76 m height) |  |
| S3 | sunk | 6.8 / -133.3 (KG) | `World/Scenery/Batches/@MultiMeshInstance3D@4303#0` | boulder base 0.59 m under the surface (18% of its 3.38 m height) |  |
| S3 | sunk | 189.4 / -108.9 (OH) | `World/Scenery/Batches/@MultiMeshInstance3D@4224#1` | boulder base 0.59 m under the surface (15% of its 4.05 m height) |  |

... 88 more folded rows in the JSON (team/qa/raw_v1/).

### Lookdev: trees, waterfall (688)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S2 | float | -319.1 / 218.7 (CP) | `World/Scenery/Features/@MeshInstance3D@3605 {sphere}` | prop base 1.94 m above the surface (h 0.32 m) [shot check: glowing orb with no lantern body or chain] | [shot](../review/qa/qa05_cave_orb.jpg) |
| S3 | sunk | -325.0 / 220.8 (BP) | `World/Scenery/Features/@MeshInstance3D@3579` | prop base 0.80 m under the surface (35% of its 2.31 m height) |  |
| S3 | sunk | -325.1 / 216.5 (BP) | `World/Scenery/Features/@MeshInstance3D@3582` | prop base 0.80 m under the surface (41% of its 1.96 m height) |  |
| S3 | sunk x2 | -304.5 / 216.3 (CP) | `World/Scenery/Features/@MeshInstance3D@3519` | prop base 0.79 m under the surface (59% of its 1.34 m height) |  |
| S3 | sunk x3 | -314.3 / 214.7 (CP) | `World/Scenery/Features/@MeshInstance3D@3591` | prop base 0.73 m under the surface (32% of its 2.31 m height) |  |
| S3 | sunk x4 | -314.2 / 222.8 (CP) | `World/Scenery/Features/@MeshInstance3D@3570` | prop base 0.70 m under the surface (36% of its 1.96 m height) |  |
| S3 | sunk | -316.1 / 220.7 (CP) | `World/Scenery/Features/@MeshInstance3D@3596 {prism}` | prop base 0.69 m under the surface (38% of its 1.83 m height) | [shot](../review/qa/qa05_cave_orb.jpg) |
| S3 | sunk | -312.8 / 218.8 (CP) | `World/Scenery/Features/@MeshInstance3D@3567` | prop base 0.69 m under the surface (30% of its 2.31 m height) |  |
| S3 | sunk x2 | -299.7 / 216.8 (CP) | `World/Scenery/Features/@MeshInstance3D@3505` | prop base 0.67 m under the surface (26% of its 2.57 m height) |  |
| S3 | sunk | -392.7 / -397.6 (AA) | `World/Scenery/Batches/@MultiMeshInstance3D@3746#13` | fir base 0.66 m under the surface (3% of its 24.51 m height) |  |
| S3 | sunk | -412.1 / 333.0 (AS) | `World/Scenery/Batches/@MultiMeshInstance3D@4176#2` | fir base 0.65 m under the surface (2% of its 26.05 m height) |  |
| S3 | sunk | -318.4 / 216.3 (CP) | `World/Scenery/Features/@MeshInstance3D@3603 {prism}` | prop base 0.65 m under the surface (37% of its 1.75 m height) | [shot](../review/qa/qa05_cave_orb.jpg) |
| S3 | sunk | -343.2 / 316.0 (BR) | `World/Scenery/Batches/@MultiMeshInstance3D@4134#22` | fir base 0.64 m under the surface (2% of its 25.63 m height) |  |
| S3 | sunk | -322.0 / 221.6 (CP) | `World/Scenery/Features/@MeshInstance3D@3601 {prism}` | prop base 0.63 m under the surface (38% of its 1.68 m height) | [shot](../review/qa/qa05_cave_orb.jpg) |
| S3 | sunk | -66.2 / 413.3 (IT) | `World/Scenery/Batches/@MultiMeshInstance3D@4204#15` | fir base 0.63 m under the surface (2% of its 26.25 m height) |  |
| S3 | sunk | -53.4 / -76.3 (II) | `World/Scenery/Batches/@MultiMeshInstance3D@3942#0` | autumn base 0.62 m under the surface (4% of its 14.94 m height) |  |
| S3 | sunk | -417.8 / -105.6 (AH) | `World/Scenery/Batches/@MultiMeshInstance3D@3910#10` | fir base 0.62 m under the surface (2% of its 26.16 m height) |  |
| S3 | sunk | 131.2 / 422.0 (NT) | `World/Scenery/Batches/@MultiMeshInstance3D@4212#10` | fir base 0.62 m under the surface (3% of its 21.47 m height) |  |
| S3 | sunk | -412.0 / -199.1 (AF) | `World/Scenery/Batches/@MultiMeshInstance3D@3838#17` | fir base 0.61 m under the surface (2% of its 29.09 m height) |  |
| S3 | sunk | -264.5 / 303.1 (DR) | `World/Scenery/Batches/@MultiMeshInstance3D@4162#0` | willow base 0.61 m under the surface (9% of its 6.94 m height) |  |
| S3 | sunk | -14.6 / -378.0 (JA) | `World/Scenery/Batches/@MultiMeshInstance3D@3786#3` | fir base 0.61 m under the surface (2% of its 27.50 m height) |  |
| S3 | sunk | -321.5 / 215.5 (CP) | `World/Scenery/Features/@MeshInstance3D@3598 {prism}` | prop base 0.61 m under the surface (37% of its 1.62 m height) | [shot](../review/qa/qa05_cave_orb.jpg) |
| S3 | sunk | -207.3 / 158.5 (EN) | `World/Scenery/Batches/@MultiMeshInstance3D@4084#1` | willow base 0.60 m under the surface (9% of its 6.52 m height) |  |
| S3 | sunk | -211.5 / 288.2 (ER) | `World/Scenery/Batches/@MultiMeshInstance3D@4154#0` | willow base 0.60 m under the surface (10% of its 6.28 m height) |  |
| S3 | sunk | 14.9 / -232.7 (KE) | `World/Scenery/Batches/@MultiMeshInstance3D@3856#0` | autumn base 0.60 m under the surface (4% of its 14.83 m height) |  |
| S3 | sunk | -161.5 / 201.5 (GO) | `World/Scenery/Batches/@MultiMeshInstance3D@4114#0` | willow base 0.60 m under the surface (9% of its 6.51 m height) |  |
| S3 | sunk | -390.5 / 432.1 (AT) | `World/Scenery/Batches/@MultiMeshInstance3D@4198#16` | fir base 0.60 m under the surface (2% of its 25.22 m height) |  |
| S3 | sunk | 337.9 / 359.6 (SS) | `World/Scenery/Batches/@MultiMeshInstance3D@4172#11` | fir base 0.60 m under the surface (2% of its 28.01 m height) |  |
| S3 | sunk | 311.3 / 368.5 (RT) | `World/Scenery/Batches/@MultiMeshInstance3D@4170#10` | fir base 0.60 m under the surface (2% of its 25.71 m height) |  |
| S3 | sunk | -370.8 / 337.5 (AS) | `World/Scenery/Batches/@MultiMeshInstance3D@4178#4` | fir base 0.59 m under the surface (2% of its 24.19 m height) |  |
| S3 | sunk | 374.4 / 325.2 (TS) | `World/Scenery/Batches/@MultiMeshInstance3D@4172#2` | fir base 0.59 m under the surface (2% of its 26.65 m height) |  |
| S3 | sunk | -150.5 / 205.7 (GP) | `World/Scenery/Batches/@MultiMeshInstance3D@4114#1` | willow base 0.59 m under the surface (9% of its 6.77 m height) |  |
| S3 | sunk | 164.9 / -4.3 (OJ) | `World/Scenery/Batches/@MultiMeshInstance3D@3988#0` | tree base 0.59 m under the surface (6% of its 9.62 m height) |  |
| S3 | sunk | -112.0 / -362.2 (HB) | `World/Scenery/Batches/@MultiMeshInstance3D@3784#5` | fir base 0.59 m under the surface (2% of its 28.54 m height) |  |
| S3 | sunk | -308.2 / -336.1 (CB) | `World/Scenery/Batches/@MultiMeshInstance3D@3780#16` | fir base 0.59 m under the surface (2% of its 28.67 m height) |  |
| S3 | sunk | 421.3 / 144.9 (TN) | `World/Scenery/Batches/@MultiMeshInstance3D@4078#6` | fir base 0.58 m under the surface (3% of its 22.28 m height) |  |
| S3 | sunk | 399.3 / 95.5 (TM) | `World/Scenery/Batches/@MultiMeshInstance3D@4024#11` | fir base 0.58 m under the surface (2% of its 24.92 m height) |  |
| S3 | sunk | -139.4 / -267.6 (GD) | `World/Scenery/Batches/@MultiMeshInstance3D@3822#10` | fir base 0.58 m under the surface (2% of its 28.63 m height) |  |
| S3 | sunk | 18.9 / -428.1 (KA) | `World/Scenery/Batches/@MultiMeshInstance3D@3756#1` | fir base 0.58 m under the surface (3% of its 18.60 m height) |  |
| S3 | sunk | -222.6 / 302.7 (ER) | `World/Scenery/Batches/@MultiMeshInstance3D@4154#1` | willow base 0.58 m under the surface (8% of its 6.92 m height) |  |

... 638 more folded rows in the JSON (team/qa/raw_v1/).

### Props (58)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S1 | prop_overlap | 207.2 / 180.6 (PO) | `World/Scenery/Village/Rune8  x  World/Scenery/Village/ruin_arch` | Rune8 pokes 0.65 m into ruin_arch (37 sample vertices deeper than 10 cm) | [shot](../review/qa/qa12_ruin_rune_arch.jpg) |
| S1 | prop_overlap | 11.4 / 7.4 (KK) | `World/Scenery/Village/blossom_tree  x  Social/Site/HelpBoard` | HelpBoard pokes 0.44 m into blossom_tree (81 sample vertices deeper than 10 cm) | [shot](../review/qa/qa08_helpboard_in_tree_ring.jpg) |
| S1 | prop_overlap | 55.2 / 11.0 (LK) | `World/Scenery/Village/@Node3D@934 {barrel}  x  World/Scenery/Village/@Node3D@942 {sack_pile}` | @Node3D@942 {sack_pile} pokes 0.35 m into @Node3D@934 {barrel} (121 sample vertices deeper than 10 cm) | [shot](../review/qa/qa13_market_barrel_sacks.jpg) |
| S1 | prop_overlap | 12.1 / 8.7 (KK) | `World/Scenery/Village/Leg2  x  Social/Site/HelpBoard` | Leg2 pokes 0.34 m into HelpBoard (22 sample vertices deeper than 10 cm) | [shot](../review/qa/qa08_helpboard_in_tree_ring.jpg) |
| S2 | float | 206.2 / 187.0 (PO) | `World/Scenery/Village/@MeshInstance3D@1448 {sphere}` | prop base 0.30 m above the surface (h 0.60 m) | [shot](../review/qa/qa07_starfall_orb.jpg) |
| S3 | sunk | 39.4 / 11.0 (KK) | `World/Scenery/Village/@MeshInstance3D@1176 {box}` | prop base 0.78 m under the surface (74% of its 1.05 m height) |  |
| S3 | prop_overlap | -107.4 / -244.4 (HD) | `World/Scenery/Village/hollow_oak  x  World/Scenery/Village/@MeshInstance3D@1416 {cylinder}` | @MeshInstance3D@1416 {cylinder} pokes 0.72 m into hollow_oak (37 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | -108.4 / -244.7 (HD) | `World/Scenery/Village/hollow_oak  x  World/Scenery/Village/@MeshInstance3D@1414 {cylinder}` | @MeshInstance3D@1414 {cylinder} pokes 0.70 m into hollow_oak (37 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | -107.9 / -244.6 (HD) | `World/Scenery/Village/hollow_oak  x  World/Scenery/Village/@MeshInstance3D@1412 {cylinder}` | @MeshInstance3D@1412 {cylinder} pokes 0.69 m into hollow_oak (37 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | -108.7 / -245.3 (HD) | `World/Scenery/Village/hollow_oak  x  World/Scenery/Village/@MeshInstance3D@1410 {cylinder}` | @MeshInstance3D@1410 {cylinder} pokes 0.67 m into hollow_oak (37 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | -107.8 / -244.8 (HD) | `World/Scenery/Village/hollow_oak  x  World/Scenery/Village/@MeshInstance3D@1408 {cylinder}` | @MeshInstance3D@1408 {cylinder} pokes 0.66 m into hollow_oak (37 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | 207.1 / 180.6 (PO) | `World/Scenery/Village/@MeshInstance3D@1440 {cylinder}  x  World/Scenery/Village/ruin_arch` | @MeshInstance3D@1440 {cylinder} pokes 0.63 m into ruin_arch (22 sample vertices deeper than 10 cm) | [shot](../review/qa/qa12_ruin_rune_arch.jpg) |
| S3 | sunk | 38.7 / 10.7 (KK) | `World/Scenery/Village/@MeshInstance3D@1174 {box}` | prop base 0.60 m under the surface (68% of its 0.87 m height) |  |
| S3 | sunk | 25.4 / -29.0 (KJ) | `World/Scenery/Village/@MeshInstance3D@1217 {box}` | prop base 0.59 m under the surface (58% of its 1.03 m height) |  |
| S3 | prop_overlap | 11.3 / 8.9 (KK) | `World/Scenery/Village/@MeshInstance3D@982 {box}  x  Social/Site/HelpBoard` | @MeshInstance3D@982 {box} pokes 0.53 m into HelpBoard (18 sample vertices deeper than 10 cm) | [shot](../review/qa/qa08_helpboard_in_tree_ring.jpg) |
| S3 | prop_overlap | 11.5 / 8.9 (KK) | `World/Scenery/Village/@MeshInstance3D@984 {box}  x  Social/Site/HelpBoard` | @MeshInstance3D@984 {box} pokes 0.53 m into HelpBoard (12 sample vertices deeper than 10 cm) | [shot](../review/qa/qa08_helpboard_in_tree_ring.jpg) |
| S3 | sunk | 24.8 / -28.4 (KJ) | `World/Scenery/Village/@MeshInstance3D@1215 {box}` | prop base 0.50 m under the surface (58% of its 0.86 m height) |  |
| S3 | sunk | -202.2 / 180.8 (FO) | `World/Scenery/Village/fishing_hut` | hut base 0.49 m under the surface (5% of its 9.81 m height) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| S3 | prop_overlap | 207.2 / 192.9 (PO) | `World/Scenery/Village/@MeshInstance3D@1425 {cylinder}  x  World/Scenery/Village/Rune3` | Rune3 pokes 0.45 m into @MeshInstance3D@1425 {cylinder} (2 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | 207.2 / 181.1 (PO) | `World/Scenery/Village/@MeshInstance3D@1440 {cylinder}  x  World/Scenery/Village/Rune8` | Rune8 pokes 0.44 m into @MeshInstance3D@1440 {cylinder} (2 sample vertices deeper than 10 cm) | [shot](../review/qa/qa12_ruin_rune_arch.jpg) |
| S3 | prop_overlap | 212.2 / 187.0 (PO) | `World/Scenery/Village/@MeshInstance3D@1419 {cylinder}  x  World/Scenery/Village/Rune` | Rune pokes 0.43 m into @MeshInstance3D@1419 {cylinder} (2 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | 200.6 / 189.1 (OO) | `World/Scenery/Village/@MeshInstance3D@1431 {cylinder}  x  World/Scenery/Village/Rune5` | Rune5 pokes 0.43 m into @MeshInstance3D@1431 {cylinder} (2 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | 200.6 / 184.9 (OO) | `World/Scenery/Village/@MeshInstance3D@1434 {cylinder}  x  World/Scenery/Village/Rune6` | Rune6 pokes 0.43 m into @MeshInstance3D@1434 {cylinder} (2 sample vertices deeper than 10 cm) |  |
| S3 | sunk | 38.0 / 10.4 (KK) | `World/Scenery/Village/@MeshInstance3D@1172 {box}` | prop base 0.43 m under the surface (61% of its 0.70 m height) |  |
| S3 | prop_overlap | 210.8 / 183.1 (PO) | `World/Scenery/Village/@MeshInstance3D@1443 {cylinder}  x  World/Scenery/Village/Rune9` | Rune9 pokes 0.42 m into @MeshInstance3D@1443 {cylinder} (2 sample vertices deeper than 10 cm) | [shot](../review/qa/qa12_ruin_rune_arch.jpg) |
| S3 | sunk | 24.2 / -27.6 (KJ) | `World/Scenery/Village/@MeshInstance3D@1213 {box}` | prop base 0.41 m under the surface (58% of its 0.69 m height) |  |
| S3 | sunk | -6.5 / 49.9 (JL) | `World/Scenery/Village/@MeshInstance3D@1159 {box}` | prop base 0.38 m under the surface (73% of its 0.52 m height) |  |
| S3 | sunk | 37.2 / 10.0 (KK) | `World/Scenery/Village/@MeshInstance3D@1170 {box}` | prop base 0.33 m under the surface (62% of its 0.53 m height) |  |
| S3 | sunk | 23.9 / -26.9 (KJ) | `World/Scenery/Village/@MeshInstance3D@1211 {box}` | prop base 0.32 m under the surface (61% of its 0.53 m height) |  |
| S3 | prop_overlap | 13.2 / 6.6 (KK) | `World/Scenery/Village/@MeshInstance3D@980 {box}  x  Social/Site/HelpBoard` | @MeshInstance3D@980 {box} pokes 0.30 m into HelpBoard (12 sample vertices deeper than 10 cm) | [shot](../review/qa/qa08_helpboard_in_tree_ring.jpg) |
| S3 | prop_overlap | -5.1 / 19.7 (JK) | `World/Scenery/Village/@MeshInstance3D@1130 {box}  x  World/Station_herb_garden_bench` | @MeshInstance3D@1130 {box} pokes 0.29 m into Station_herb_garden_bench (12 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | 13.0 / 6.3 (KK) | `World/Scenery/Village/@MeshInstance3D@990 {box}  x  Social/Site/HelpBoard` | @MeshInstance3D@990 {box} pokes 0.27 m into HelpBoard (6 sample vertices deeper than 10 cm) | [shot](../review/qa/qa08_helpboard_in_tree_ring.jpg) |
| S3 | prop_overlap | 210.8 / 190.9 (PO) | `World/Scenery/Village/@MeshInstance3D@1422 {cylinder}  x  World/Scenery/Village/Rune2` | Rune2 pokes 0.26 m into @MeshInstance3D@1422 {cylinder} (2 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | 203.2 / 192.2 (PO) | `World/Scenery/Village/@MeshInstance3D@1428 {cylinder}  x  World/Scenery/Village/Rune4` | Rune4 pokes 0.26 m into @MeshInstance3D@1428 {cylinder} (2 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | 203.2 / 181.8 (PO) | `World/Scenery/Village/@MeshInstance3D@1437 {cylinder}  x  World/Scenery/Village/Rune7` | Rune7 pokes 0.26 m into @MeshInstance3D@1437 {cylinder} (2 sample vertices deeper than 10 cm) | [shot](../review/qa/qa12_ruin_rune_arch.jpg) |
| S3 | sunk | -6.9 / -19.4 (JJ) | `World/Scenery/Village/flower_pot_yellow` | flower base 0.23 m under the surface (29% of its 0.79 m height) |  |
| S3 | sunk | -6.3 / 49.2 (JL) | `World/Scenery/Village/@MeshInstance3D@1157 {box}` | prop base 0.23 m under the surface (63% of its 0.36 m height) |  |
| S3 | sunk | -2.4 / 49.6 (JL) | `World/Scenery/Village/low_wall` | prop base 0.21 m under the surface (42% of its 0.51 m height) |  |
| S3 | prop_overlap | -5.5 / 21.2 (JK) | `World/Scenery/Village/@MeshInstance3D@1129 {box}  x  World/Station_herb_garden_bench` | @MeshInstance3D@1129 {box} pokes 0.19 m into Station_herb_garden_bench (6 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | -3.7 / 49.4 (JL) | `World/Scenery/Village/@MeshInstance3D@1157 {box}  x  World/Scenery/Village/low_wall` | @MeshInstance3D@1157 {box} pokes 0.19 m into low_wall (3 sample vertices deeper than 10 cm) |  |

... 18 more folded rows in the JSON (team/qa/raw_v1/).

### Interiors (4)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S1 | prop_overlap | -7.5 / 38.7 (JK) | `World/Scenery/Village/Interior_tavern/Fixtures/Porch0  x  World/Station_tavern_patio_bench` | Station_tavern_patio_bench pokes 0.74 m into Porch0 (199 sample vertices deeper than 10 cm) | [shot](../review/qa/qa09_tavern_porch_bench.jpg) |
| S2 | prop_in_collider | -20.2 / 23.7 (JK) | `World/Scenery/Village/Interior_tavern/Fixtures/PantryShelf73  x  World/Scenery/Village/Interior_tavern/Room_kitchen/Body/@CollisionShape3D@505` | PantryShelf73 (shelf) sits more than 10 cm inside collider World/Scenery/Village/Interior_tavern/Room_kitchen/Body/@CollisionShape3D@505 |  |
| S3 | prop_in_collider | -17.7 / -3.2 (JJ) | `World/Scenery/Village/Interior_store/Fixtures/ProduceStand8  x  World/Scenery/Village/Interior_store/Fixtures/ApronPeg21/@StaticBody3D@323/@CollisionShape3D@322` | ProduceStand8 (prop) sits more than 10 cm inside collider World/Scenery/Village/Interior_store/Fixtures/ApronPeg21/@StaticBody3D@323/@CollisionShape3D@322 |  |
| S3 | prop_in_collider | -7.4 / 39.4 (JK) | `World/Scenery/Village/Interior_tavern/Fixtures/Porch0  x  World/Station_tavern_patio_bench/Collider/@CollisionShape3D@7194` | Porch0 (prop) sits more than 10 cm inside collider World/Station_tavern_patio_bench/Collider/@CollisionShape3D@7194 | [shot](../review/qa/qa09_tavern_porch_bench.jpg) |

### Systems: NPCs, events (40)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S1 | unreachable | -206.1 / 185.9 (EO) | `NPCs/barnaby` | npc_villager can't be reached on foot from the plaza (closest reachable floor 5.7 m away, floor y -2.09 vs target y -0.45; 765 cells searched) | [shot](../review/qa/qa10_pier_side.jpg) |
| S1 | scale_category | 8.8 / 12.8 (KK) | `category:pet` | pet median h 1.45 m (0.75x the player) is outside 0.30-0.70 m P59: corgi/shiba 0.35-0.45 m at the shoulder (n=1, 1.45-1.45) | [shot](../review/qa/qa08_helpboard_in_tree_ring.jpg) |
| S1 | scale_outlier | 8.8 / 12.8 (KK) | `NPCs/Pet_pip` | pet 'Pet_pip' h 1.45 m (0.75x the player); expected 0.30-0.70 m; 1 of this type outside | [shot](../review/qa/qa08_helpboard_in_tree_ring.jpg) |
| S1 | npc_route_water | -202.8 / 183.7 (FO) | `NPCs/barnaby schedule: pier_end -> tavern_hearth` | barnaby's route pier_end -> tavern_hearth walks into water 1.28 m deep (no deck or bridge under it) | [shot](../review/qa/qa10_pier_side.jpg) |
| S1 | npc_route_water | -181.3 / 223.2 (FP) | `NPCs/brann restday_schedule: lake_shore_east -> pier_bench` | brann's route lake_shore_east -> pier_bench walks into water 1.26 m deep (no deck or bridge under it) | [shot](../review/qa/qa15_lake_shore_east_marker.jpg) |
| S1 | npc_route_water | -180.8 / 223.3 (FP) | `NPCs/juniper restday_schedule: lake_shore_east -> playground` | juniper's route lake_shore_east -> playground walks into water 1.17 m deep (no deck or bridge under it) | [shot](../review/qa/qa15_lake_shore_east_marker.jpg) |
| S1 | npc_route_water | -180.8 / 223.3 (FP) | `NPCs/rowan restday_schedule: lake_shore_east -> tavern_dice_1` | rowan's route lake_shore_east -> tavern_dice_1 walks into water 1.17 m deep (no deck or bridge under it) | [shot](../review/qa/qa15_lake_shore_east_marker.jpg) |
| S1 | npc_route_water | -202.4 / 182.1 (FO) | `NPCs/barnaby schedule: lake_shore_west -> pier_end` | barnaby's route lake_shore_west -> pier_end walks into water 0.98 m deep (no deck or bridge under it) | [shot](../review/qa/qa10_pier_side.jpg) |
| S1 | npc_route_water | -201.7 / 181.4 (FO) | `NPCs/posy restday_schedule: lake_shore_west -> tavern_dice_2` | posy's route lake_shore_west -> tavern_dice_2 walks into water 0.76 m deep (no deck or bridge under it) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| S1 | npc_route_water | -202.0 / 179.6 (FO) | `NPCs/marigold restday_schedule: home_marigold -> pier_bench` | marigold's route home_marigold -> pier_bench walks into water 0.37 m deep (no deck or bridge under it) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| S1 | npc_route_water | -29.2 / 63.6 (JL) | `NPCs/brann restday_schedule: smithy_forge -> lake_shore_east` | brann's route smithy_forge -> lake_shore_east walks into water 0.31 m deep (no deck or bridge under it) |  |
| S1 | npc_route_water | -201.4 / 179.7 (FO) | `NPCs/barnaby schedule: home_barnaby -> pier_end` | barnaby's route home_barnaby -> pier_end walks into water 0.29 m deep (no deck or bridge under it) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| S1 | npc_route_water | -23.6 / 71.6 (JL) | `NPCs/rowan schedule: river_bridge -> carpenter_yard` | rowan's route river_bridge -> carpenter_yard walks into water 0.27 m deep (no deck or bridge under it) |  |
| S1 | npc_route_water | -194.6 / 186.3 (FO) | `NPCs/juniper restday_schedule: forest_gate -> lake_shore_east` | juniper's route forest_gate -> lake_shore_east walks into water 0.26 m deep (no deck or bridge under it) |  |
| S1 | npc_route_water | -201.3 / 179.6 (FO) | `NPCs/barnaby restday_schedule: plaza_bench_4 -> pier_end` | barnaby's route plaza_bench_4 -> pier_end walks into water 0.25 m deep (no deck or bridge under it) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| S2 | npc_route_ledge | -15.8 / 11.3 (JK) | `NPCs/rowan restday_schedule: home_rowan -> meadow_hill` | rowan's route home_rowan -> meadow_hill drops 1.43 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | 10.7 / 15.6 (KK) | `NPCs/posy restday_schedule: picnic_lawn -> lake_shore_west` | posy's route picnic_lawn -> lake_shore_west drops 1.20 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | 10.7 / 15.6 (KK) | `NPCs/rowan restday_schedule: meadow_hill -> lake_shore_east` | rowan's route meadow_hill -> lake_shore_east drops 1.20 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | 10.7 / 15.6 (KK) | `NPCs/orrin restday_schedule: meadow_hill -> pier_bench` | orrin's route meadow_hill -> pier_bench drops 1.20 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -9.1 / 14.9 (JK) | `NPCs/tansy schedule: store_counter -> kitchen_range` | tansy's route store_counter -> kitchen_range drops 1.20 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -4.8 / -12.1 (JJ) | `NPCs/orrin schedule: tavern_seat_7 -> observatory_deck` | orrin's route tavern_seat_7 -> observatory_deck drops 1.07 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -13.0 / 36.2 (JK) | `NPCs/juniper rain_schedule: tavern_seat_3 -> home_juniper` | juniper's route tavern_seat_3 -> home_juniper drops 1.05 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -13.4 / 36.1 (JK) | `NPCs/tansy schedule: tavern_seat_2 -> tavern_inside` | tansy's route tavern_seat_2 -> tavern_inside drops 1.05 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | 10.7 / 15.6 (KK) | `NPCs/juniper schedule: herb_garden -> meadow_hill` | juniper's route herb_garden -> meadow_hill drops 1.00 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -5.5 / 18.9 (JK) | `NPCs/maple restday_schedule: herb_garden -> pier_bench` | maple's route herb_garden -> pier_bench drops 0.86 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -5.5 / 18.9 (JK) | `NPCs/juniper schedule: herb_garden -> forest_gate` | juniper's route herb_garden -> forest_gate drops 0.86 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -10.5 / 18.9 (JK) | `NPCs/maple schedule: store_counter -> tavern_seat_8` | maple's route store_counter -> tavern_seat_8 drops 0.80 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -10.5 / 18.9 (JK) | `NPCs/fennick rain_schedule: market_stall -> tavern_dice_3` | fennick's route market_stall -> tavern_dice_3 drops 0.80 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -10.5 / 18.9 (JK) | `NPCs/marigold schedule: store_counter -> tavern_door` | marigold's route store_counter -> tavern_door drops 0.80 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -19.4 / 42.0 (JL) | `NPCs/brann schedule: tavern_stool_1 -> home_brann` | brann's route tavern_stool_1 -> home_brann drops 0.79 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -17.2 / 42.5 (JL) | `NPCs/brann rain_schedule: tavern_stool_2 -> home_brann` | brann's route tavern_stool_2 -> home_brann drops 0.79 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -200.2 / 179.3 (FO) | `NPCs/maple restday_schedule: pier_bench -> tavern_patio` | maple's route pier_bench -> tavern_patio drops 0.76 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| S2 | npc_route_ledge | -200.2 / 179.3 (FO) | `NPCs/brann restday_schedule: pier_bench -> playground` | brann's route pier_bench -> playground drops 0.76 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| S2 | npc_route_ledge | -200.2 / 179.3 (FO) | `NPCs/tansy restday_schedule: pier_bench -> kitchen_pass` | tansy's route pier_bench -> kitchen_pass drops 0.76 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| S2 | npc_route_ledge | -200.3 / 179.2 (FO) | `NPCs/barnaby schedule: pier_bench -> bakery_counter` | barnaby's route pier_bench -> bakery_counter drops 0.74 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| S2 | npc_route_ledge | -200.3 / 179.2 (FO) | `NPCs/orrin restday_schedule: pier_bench -> library_door` | orrin's route pier_bench -> library_door drops 0.74 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| S2 | npc_route_ledge | -200.3 / 179.2 (FO) | `NPCs/marigold restday_schedule: pier_bench -> herb_garden` | marigold's route pier_bench -> herb_garden drops 0.74 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) | [shot](../review/qa/qa11_pier_from_shore.jpg) |
| S2 | npc_route_ledge | -12.0 / 20.7 (JK) | `NPCs/fennick schedule: market_stall -> village_gate` | fennick's route market_stall -> village_gate drops 0.65 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -14.7 / 11.9 (JK) | `NPCs/barnaby schedule: bakery_counter -> lake_shore_west` | barnaby's route bakery_counter -> lake_shore_west drops 0.65 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | 46.9 / 27.8 (LK) | `NPCs/posy schedule: wardrobe -> meadow_hill` | posy's route wardrobe -> meadow_hill drops 0.60 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |

### Content: nodes, bugs (44)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S1 | scale_outlier | -238.5 / 239.4 (EP) | `Fishing/pool_8` | fishing_pool 'pool_8' r 5.46 m (2.84x the player); expected 1.00-2.80 m; 1 of this type outside |  |
| S1 | scale_outlier | 105.6 / 43.0 (ML) | `Resources/Nodes/rock_crystal_2` | rock_node 'rock_crystal' h 2.77 m (1.44x the player); expected 0.45-0.95 m; 3 of this type outside |  |
| S1 | scale_outlier | 83.3 / 51.4 (ML) | `Resources/Nodes/rock_starstone_1` | rock_node 'rock_starstone' h 2.44 m (1.27x the player); expected 0.45-0.95 m; 2 of this type outside |  |
| S1 | scale_outlier | 187.0 / -168.4 (OF) | `Resources/Nodes/rock_iron_2` | rock_node 'rock_iron' h 1.97 m (1.03x the player); expected 0.45-0.95 m; 10 of this type outside |  |
| S1 | scale_outlier | 286.7 / 12.1 (RK) | `Resources/Nodes/rock_gold_1` | rock_node 'rock_gold' h 1.88 m (0.98x the player); expected 0.45-0.95 m; 4 of this type outside |  |
| S1 | scale_outlier | 256.4 / -198.3 (QF) | `Resources/Nodes/rock_copper_0` | rock_node 'rock_copper' h 1.85 m (0.96x the player); expected 0.45-0.95 m; 18 of this type outside |  |
| S1 | scale_outlier | 0.0 / 0.0 (KK) | `BugCritter.new(dragonfly) (model only, no glint)` | bug 'dragonfly' long 1.80 m (0.94x the player); expected 0.02-0.13 m; 1 of this type outside |  |
| S1 | scale_outlier | 175.2 / -175.3 (OF) | `Resources/Nodes/rock_stone_9` | rock_node 'rock_stone' h 1.77 m (0.92x the player); expected 0.45-0.95 m; 22 of this type outside |  |
| S1 | scale_category | 173.0 / -208.9 (OE) | `category:rock_node` | rock_node median h 1.72 m (0.89x the player) is outside 0.45-0.95 m P64: knee to hip at most (n=59, 1.49-2.77) |  |
| S1 | scale_outlier | 0.0 / 0.0 (KK) | `BugCritter.new(starwing) (model only, no glint)` | bug 'starwing' long 1.63 m (0.85x the player); expected 0.02-0.13 m; 1 of this type outside |  |
| S1 | scale_outlier | 0.0 / 0.0 (KK) | `BugCritter.new(moth) (model only, no glint)` | bug 'moth' long 1.53 m (0.80x the player); expected 0.02-0.13 m; 1 of this type outside |  |
| S1 | scale_category | 0.0 / 0.0 (KK) | `category:bug` | bug median long 1.46 m (0.76x the player) is outside 0.02-0.13 m P64: real-insect scale (n=8, 0.85-1.80) |  |
| S1 | scale_outlier | 0.0 / 0.0 (KK) | `BugCritter.new(butterfly) (model only, no glint)` | bug 'butterfly' long 1.46 m (0.76x the player); expected 0.02-0.13 m; 1 of this type outside |  |
| S1 | scale_outlier | 0.0 / 0.0 (KK) | `BugCritter.new(beetle) (model only, no glint)` | bug 'beetle' long 1.16 m (0.60x the player); expected 0.02-0.13 m; 1 of this type outside |  |
| S1 | scale_outlier | 0.0 / 0.0 (KK) | `BugCritter.new(jewel_beetle) (model only, no glint)` | bug 'jewel_beetle' long 1.16 m (0.60x the player); expected 0.02-0.13 m; 1 of this type outside |  |
| S1 | scale_outlier | 0.0 / 0.0 (KK) | `BugCritter.new(firefly) (model only, no glint)` | bug 'firefly' long 0.89 m (0.46x the player); expected 0.02-0.13 m; 1 of this type outside |  |
| S1 | scale_outlier | 0.0 / 0.0 (KK) | `BugCritter.new(ladybug) (model only, no glint)` | bug 'ladybug' long 0.85 m (0.44x the player); expected 0.02-0.13 m; 1 of this type outside |  |
| S2 | scale_category | 195.5 / 316.9 (OR) | `category:fishing_pool` | fishing_pool median r 3.12 m (1.62x the player) is outside 1.00-2.80 m P67: 1.5-2.5 m rings (Fishing team) (n=8, 2.21-5.46) |  |
| S3 | scale_outlier | -298.4 / 9.0 (CK) | `Resources/Nodes/tree_elder_2` | tree_node 'tree_elder' h 30.53 m (15.90x the player); expected 6.00-24.00 m; 3 of this type outside |  |
| S3 | scale_outlier | 177.1 / 106.0 (OM) | `Resources/Nodes/fiber_1` | forage_node 'fiber' h 1.32 m (0.69x the player); expected 0.12-1.10 m; 4 of this type outside |  |
| S3 | sunk | -298.4 / 9.0 (CK) | `Resources/Nodes/tree_elder_2` | node_tree base 0.65 m under the surface (2% of its 30.53 m height) |  |
| S3 | sunk | 86.0 / 87.0 (MM) | `Resources/Nodes/tree_elder_0` | node_tree base 0.59 m under the surface (2% of its 29.45 m height) |  |
| S3 | sunk | -98.8 / -257.7 (HD) | `Resources/Nodes/tree_oak_16` | node_tree base 0.53 m under the surface (3% of its 18.82 m height) |  |
| S3 | sunk | -84.7 / 69.3 (HL) | `Resources/Nodes/tree_elder_3` | node_tree base 0.52 m under the surface (2% of its 27.75 m height) |  |
| S3 | sunk | -229.4 / -246.4 (ED) | `Resources/Nodes/rare_woodcutting_2` | prop base 0.52 m under the surface (3% of its 18.56 m height) |  |
| S3 | sunk | 18.7 / -246.0 (KD) | `Resources/Nodes/tree_oak_12` | node_tree base 0.51 m under the surface (3% of its 18.07 m height) |  |
| S3 | sunk | 14.4 / -281.3 (KD) | `Resources/Nodes/tree_oak_0` | node_tree base 0.50 m under the surface (3% of its 19.20 m height) |  |
| S3 | sunk | 165.5 / 227.2 (OP) | `Resources/Nodes/tree_oak_3` | node_tree base 0.50 m under the surface (3% of its 17.93 m height) |  |
| S3 | sunk | 285.9 / -12.1 (RJ) | `Resources/Nodes/tree_oak_5` | node_tree base 0.48 m under the surface (3% of its 17.81 m height) |  |
| S3 | sunk | 268.0 / -0.2 (QJ) | `Resources/Nodes/tree_oak_13` | node_tree base 0.48 m under the surface (3% of its 18.77 m height) |  |
| S3 | sunk | -226.8 / -250.6 (ED) | `Resources/Nodes/tree_oak_19` | node_tree base 0.48 m under the surface (3% of its 17.15 m height) |  |
| S3 | sunk | 230.1 / 152.6 (PN) | `Resources/Nodes/tree_oak_7` | node_tree base 0.48 m under the surface (3% of its 18.73 m height) |  |
| S3 | sunk | -145.0 / -134.7 (GG) | `Resources/Nodes/tree_oak_15` | node_tree base 0.47 m under the surface (2% of its 18.95 m height) |  |
| S3 | sunk | -180.9 / -120.8 (FH) | `Resources/Nodes/tree_oak_18` | node_tree base 0.46 m under the surface (2% of its 18.68 m height) |  |
| S3 | sunk | 253.8 / 61.7 (QL) | `Resources/Nodes/tree_oak_9` | node_tree base 0.45 m under the surface (2% of its 19.01 m height) |  |
| S3 | sunk | 49.4 / -263.1 (LD) | `Resources/Nodes/tree_oak_8` | node_tree base 0.44 m under the surface (3% of its 17.14 m height) |  |
| S3 | sunk | -100.8 / -215.7 (HE) | `Resources/Nodes/tree_oak_21` | node_tree base 0.43 m under the surface (2% of its 17.55 m height) |  |
| S3 | sunk | -88.2 / -47.7 (HI) | `Resources/Nodes/tree_oak_2` | node_tree base 0.43 m under the surface (2% of its 18.23 m height) |  |
| S3 | sunk | 41.4 / 198.6 (LO) | `Resources/Nodes/rare_woodcutting_0` | prop base 0.42 m under the surface (2% of its 17.08 m height) |  |
| S3 | sunk | 29.3 / -265.3 (KD) | `Resources/Nodes/tree_oak_4` | node_tree base 0.41 m under the surface (3% of its 15.87 m height) |  |

... 4 more folded rows in the JSON (team/qa/raw_v1/).

### Housing (0)

No findings from these sweeps.

### Wardrobe (0)

No findings from these sweeps.

