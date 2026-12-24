# QA sweep v5 (24 Dec): after the v3/v4 fix batch, on origin/main `07418b7b`

**Run:** `tests/qa_sweep_all.tscn` on a fresh private copy, GL compatibility under xvfb, `HV_HEAVY=1`, `-- --no-world-perf`, plus `tests/npc_routes_test.tscn` (headless) on the same copy. Raw data is in `team/qa/raw_v5/`. It uses the same severity calls as v3 (cliff-rim tree floats are S2 World).

## Village gate (v0.3): S1/S2 within 60 m = **6** (v4: 14), FAIL
| # | sev | what | x / z (cell) | owner |
|---|---|---|---|---|
| 1 | S1 | Carpenter-yard bench **work station** goes 0.42 m into a sack pile | -41.1 / -0.7 (L13) | Systems |
| 2 | S1 | Herb-garden bench **work station** goes 0.41 m into raised_bed_warm | -5.7 / 20.7 (M14) | Systems |
| 3 | S2 | **Orrin's route observatory_deck → home_orrin drops 8.5 m in one step.** His route goes straight down from the deck instead of using World's new stair (route = deck → (0, -15.3)). npc_routes_test agrees. | -4.0 / -24.8 (M13) | Systems |
| 4 | S2 | **AD walk, great hearth → bakery door: the player capsule doesn't fit** at 8.9 / 6.2, beside the tree ring bench. The navmesh path squeezes past the ring bench / tree. | 8.9 / 6.2 (N14) | Props (village layout) |
| 5 | S2 | **AD walk, tree bench → east road: the capsule doesn't fit** at 11.1 / 5.4, the same ring-bench pinch. | 11.1 / 5.4 (N14) | Props |
| 6 | S2 | **tree_bench_b's seat marker is inside the RingBench footprint**, so the sit starts standing in the seat. | 9.6 / 5.1 (N14) | Props |

Items 4–6 are one spot: the blossom-tree ring bench at about 9–11 / 5–6 sits in the walking line between the hearth/bakery and the east road, and its second seat marker is inside it.

## Checks asked for
- **AD walk (with the bakery):** 7 legs: south arrival → fountain → Great Hearth → bakery door (9.4 / 12.1) → notice board → well → tree bench → east road. **2 issues**, items 4–5 above. The other 5 legs are clean.
- **npc_routes_test: FAIL, 147 of 152 legs walkable.**
  - The 4 Barnaby pier legs walk into water (0.26–0.30 m) or drop 1.52 m at the pier foot (-201.5 / 179.6, G19). That's the regression from 246b4d76, which World already reported to Systems.
  - Orrin's observatory leg drops 8.5 m (item 3).
  - The sweep's own route check matches these 5 and also flags Brann's pier_bench → playground leg.
- **Observatory reachability: fixed.** observatory, observatory_deck and observatory_lookout (-5.0, 8.6, -27.0) are all reachable on foot via World's stair (stair foot -3.6 / -26.1, landing 5.6 / -27.0 at 4.3 m, top -3.3 / -28.0). Only Orrin's NPC route still skips the stair.
- **Home Gate:** still passes. The prompt shows at the gate, never on the road, and there's no trigger.

## Map-wide counts per owner (S1 / S2 / S3)
| owner | v4 S1 | v4 S2 | v5 S1 | v5 S2 | v5 S3 |
|---|---|---|---|---|---|
| world | 0 | 139 | 0 | 62 | 418 |
| lookdev | 0 | 0 | 0 | 0 | 1800 |
| props | 2 | 6 | 1 | 4 | 82 |
| interiors | 1 | 4 | 0 | 0 | 0 |
| systems | 3 | 3 | 5 | 4 | 0 |
| content | 0 | 1 | 0 | 0 | 48 |
| housing / wardrobe | 0 | 0 | 0 | 0 | 0 |

**Fixed since v4:**
- Interiors: all items, 0 findings now.
- Props: urns × lamp posts, topiary × raised bed, rune stone, log pile.
- Content: the starwing bug.
- World: the observatory stair, pier_bench and the bluff benches; rim floats 135 → 60.
- Waterfall climb mask: 17 → 12 cells.

## New or remaining outside the village
- **S1 Props:** a waystone goes 0.73 m into the ruin_arch at 43.7 / -328.0 (O3). New, with the North cliff POI.
- **S1 Systems:** the 4 Barnaby pier legs (water / 1.5 m drop at G19). **S2:** Brann's pier_bench → playground drops 1.54 m.
- **S2 World:**
  - 52 scenery trees and 8 bushes still sit 0.2–4 m above the terrain (clusters C14, O3, X14, X17, J4, D20);
  - the tunnel glow orb (-197.5 / -231.5);
  - 12 steep dry cells at D21 (-298 / 224) aren't climbable. They're inside the river/lake mask (`river_sd < 0.5`) though dry, so the waterfall-side climb opt-out now comes from the river mask instead of the 7 m disc.
- **S2 Props (scale, not gate):** one Square apple-basket display at 1.2 m (10.4 / -0.3).
- **S3:**
  - perch_watchtower can't be walked to (it's a climb perch by design);
  - poi_old_mill and forest_cabin_inside are 3.4 m from walkable floor;
  - 2 climb-only spots.
