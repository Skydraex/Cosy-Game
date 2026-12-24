# QA sweep v4 (24 Dec): re-run on origin/main `562c043c` after the producer's routing

**Run:** same as v3: `tests/qa_sweep_all.tscn` on a fresh private copy, GL compatibility under xvfb, `HV_HEAVY=1`, `-- --no-world-perf`. Raw data is in `team/qa/raw_v4/`. It uses the same severity calls as v3: cliff-rim trees are S2 World, the observatory is S2 Interiors.

**Status: none of the v3 village blockers had been pushed yet when this ran** (main `562c043c`, about 70 min after routing), so the village count hasn't moved.

## Village gate (v0.3): S1/S2 within 60 m = **14** (v3: 14), FAIL
- **S1 overlaps:**
  - stations clipping props (Systems): smithy forge 5.5 / 33.4, carpenter-yard sacks -41.1 / -0.7, herb-garden raised bed -5.7 / 20.7;
  - urn planters inside lamp posts (Props): 41.2 / 15.5 and 33.6 / -32.1;
  - general-store SackPile9 inside DecorPlant20 (Interiors): -16.3 / -6.9.
- **S2:**
  - topiary vs raised bed (Props): -46.7 / 2.0;
  - observatory deck with no walkable access, 2 markers (Interiors / World);
  - Brann's tavern-stool legs, 3 legs (Systems);
  - dining_seat_1 and dining_seat_2 markers inside their chairs (Interiors).

## Map-wide counts per owner (S1 / S2 / S3)
| owner | S1 | S2 | S3 |
|---|---|---|---|
| world | 0 | 139 | 663 |
| lookdev | 0 | 0 | 1893 |
| props | 2 | 6 | 110 |
| interiors | 1 | 4 | 4 |
| systems | 3 | 3 | 1 |
| content | 0 | 1 | 48 |
| housing | 0 | 0 | 0 |
| wardrobe | 0 | 0 | 0 |

## Changes to the sweep since v3
1. **AD walk now includes the bakery.** The bakery isn't a walk-in building, so its door now comes from World's village plan (`WorldVillage.buildings`, role "bakery", 1.2 m out from the door). The walk is south arrival → fountain → Great Hearth → **bakery door (9.4 / 12.1)** → notice board → well → tree bench → east road: **7 legs, 0 issues.**
2. **The climb probe ignores** World's scatter tree/rock cylinders (50 cells) and the landform Features pieces (25 cells). They're counted in the stats but not reported. Climbable cells on water or waterfalls: 0. Buildings, walls, fences, bridges, piers or props on climbable ground: 0.
3. **Steep dry patches: these should be climbable** under SPEC v36.1, which lists "the land around waterfalls (not the water)" and steep slopes. 17 of the 25 cells are in two clusters beside the waterfall (-300 / 216, D20 and -300 / 224, D21). `TerrainGen._build_climb` skips everything within 7 m of `WorldFeatures.FALLS`, which also removes the dry rock beside the curtain. Routed to World as S2: limit the opt-out to the water curtain itself (`water_kind_at == "waterfall"`), not a 7 m disc. The other 8 cells are scattered single cells and aren't reported.

## Other S2 outside the village
- World: 135 cliff-rim trees and bushes above the terrain collider. pier_bench has no bench model. The tunnel orb still floats.
- Content: the starwing bug is 0.18 m long.
- Props: two Square apple-basket displays are 1.2 m tall (inside 60 m, but scale doesn't count for the gate).
