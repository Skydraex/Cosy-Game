# QA sweep v2: re-run after the v1 fixes (23 Dec, evening)

This is the same four sweeps as v1 (`tests/qa_sweep_all.tscn`), run on a fresh copy of **origin/main `a4fd3073`**. It used GL compatibility under xvfb with `HV_HEAVY=1` (the world boot had the box to itself, so it wasn't OOM-killed). The 4 evidence shots `team/review/qa/qa2_*.jpg` are GL compatibility, World-only boot. The class cache was complete this time, so no patching was needed.

The test changes since v1 (`ae967793`) are allowlist and routing only; no rule got looser:
- **Allowlisted:** the hollow-oak candles (`hollow_oak x cylinder`, per Props) and the starfall rune bands wrapping their columns (`rune x cylinder`, per Props).
- **Severity calls from the v1 shots are now in code:** pier markers are S1, glow orbs are S2, and plank-bridge parts are S2.
- **Routing:** NPC work stations (`World/Station_*`) go to Systems, per Interiors' reply.

How to compare: `python3 tools/qa/qa_compare.py team/qa/raw_v1 team/qa/raw_v2`. Raw data is in `team/qa/raw_v2/`.

## Before / after per owner
| owner | v1 S1 | v1 S2 | v1 S3 | v2 S1 | v2 S2 | v2 S3 |
|---|---|---|---|---|---|---|
| world | 2 | 29 | 158 | 0 | 2 | 134 |
| lookdev | 0 | 0 | 654 | 0 | 0 | 1844 |
| props | 4 | 1 | 53 | 4 | 0 | 23 |
| interiors | 1 | 1 | 2 | 0 | 1 | 0 |
| systems | 15 | 25 | 0 | 1 | 12 | 3 |
| content | 17 | 1 | 26 | 1 | 1 | 52 |
| housing | 0 | 0 | 0 | 0 | 0 | 0 |
| wardrobe | 0 | 0 | 0 | 0 | 0 | 0 |
| **all** | 39 | 57 | 893 | 6 | 16 | 2056 |

The S3 count went up because World's v33 cliffs and scatter added scenery trees (3,817 → 5,901). Most S3s are scenery firs and boulders sunk 0.15–0.7 m into slopes: they're listed, but they don't block anything.

## What's left at S1 / S2 (all of it)
| # | sev | what | where (x / z, cell) | owner |
|---|---|---|---|---|
| 1 | S1 | **Great Hearth and the warm border bed go 0.51 m into each other** (117 vertices), from the Village Square rebuild. The curved planter border runs into the hearth basin's rim ([shot](../review/qa/qa2_02_greathearth_border_bed.jpg)). **Blocks the v35 village gate.** | -3.6 / -15.6 (JJ) | Props / Village Square lead |
| 2 | S1 | **Notice board: one pinned note touches nothing.** It's 1.4 m off the ground and not on the board face, probably hanging off the board's edge or more than 4 cm in front of it (`Resources/Stations/NoticeStation`, the 3 QuadMesh notes in `stations.gd::_notice_board`). **Blocks the v35 village gate.** | 3.9 / 12.8 (KK) | Content (gameplay stations) |
| 3 | S1 | **Starfall ruin: rune bands Rune and Rune9 sit 0.65–0.78 m inside the new `starfall_arch`.** The arch is one concave mesh (3.9 × 3.9 m box, asymmetric: x -1.49…2.42), so this needs an eye check: either the columns beside the arch really clip its legs, or the arch's open passage is fooling the box test. In the [shot](../review/qa/qa2_01_starfall_rune_arch.jpg) the arch still reads as stacked stone discs. | 204–208 / 181 (PO) | Props |
| 4 | S1 | **Old plot land: crate stack 0.33 m inside the cart** ([shot](../review/qa/qa2_03_oldplot_cart_crates.jpg)). | 21.0 / 66.0 (KL) | Props |
| 5 | S1 | **Brann's rest-day route still fords the river** (smithy_forge → lake_shore_east, 0.32 m deep at -28.4 / 63.8). The pier and lake routes are fixed. | -28.4 / 63.8 (JL) | Systems (+ World for a stepping-stone or bridge) |
| 6 | S2 | **11 village route legs still run over a solid object or off a ledge** (0.65–1.43 m drop in one step). **Blocks the v35 village gate.** Hotspots: -15.85 / 11.29 (1.43 m: Brann, Juniper, Rowan; the route runs through the glass greenhouse by the west arch, [shot](../review/qa/qa2_04_route_hotspot_west.jpg)), -10.51 / 18.95 (0.80 m: Maple, Fennick, Marigold), -9.05 / 14.93 (Tansy, 1.20 m), 15.8 / 16.2 (Maple, 1.24 m), -19.3 / 42.0 (Brann, from the tavern stools, 0.79 m), -12.0 / 20.7 (Fennick). | village JK/KK/JL | Systems |
| 7 | S2 | **Pier ramp: Barnaby's pier_bench → bakery_counter drops 1.51 m** at the pier foot. | -200.8 / 179.4 (FO) | Systems / World |
| 8 | S2 | **Tavern PantryShelf73 is still more than 10 cm inside the kitchen wall collider.** 456826aa is in this build, so the 0.35 m move wasn't enough or the collider is thicker than the visible wall. **Blocks the v35 village gate.** | -20.3 / 24.0 (JK) | Interiors |
| 9 | S2 | **A rabbit (wildlife) spawns inside the smithy store wall.** **Blocks the v35 village gate.** | 2.5 / 36.9 (KK) | Systems (wildlife spawn) |
| 10 | S2 | **The glow orb at the hill tunnel still floats 3.0 m up** with no lantern or chain (the second tunnel orb and the cave orb no longer flag). | -197.5 / -231.5 (FE) | World |
| 11 | S2 | **Starwing bug is 0.18 m long** (target ≤ 0.13 m). Every other species is 5–9 cm now. | (spawned) | Content |

Also unreachable (S3, all NPC-only or interior spots): the observatory deck (3 markers) and forest_cabin_inside. 402 of 406 targets are reachable on foot; v1 was 305 of 313, and the pier end is fixed.

## Fixed since v1 (confirmed by the sweep)
- **Content P64:**
  - bugs: 0.85–1.80 m in v1, now 0.05–0.13 m except starwing;
  - rock and ore nodes: median 1.72 m in v1, now 0.79 m (max 1.07 m, S3);
  - fishing pools: median 3.12 m in v1, now 1.95 m (max 3.25 m, S3).
- **Systems:**
  - Pip's dog: 1.45 m in v1, now 0.69 m;
  - pier and lake-shore routes don't enter the water any more (12 legs in v1, now 1);
  - route ledges: 25 in v1, now 12.
- **World P78:** the pier end and Barnaby can now be reached on foot; the lake_shore_east marker is out of the water; the river bridge, one tunnel orb and the cave orb no longer flag.
- **Props:**
  - Help Board in the tree ring: gone (Village Square rebuild);
  - market barrel × sacks: gone;
  - starfall orb: now on its plinth.
- **Interiors:** the produce stand peg is fixed.
- **Tree crowns:** still 0 detached on 5,901 scenery trees and 120 choppable trees, including after a fell-and-regrow per species.

## Village centre (within 60 m of the fountain): SPEC v35 gate
**Village centre (within 60 m of the fountain), v35 gate = S1 + S2 must be 0**

| sweep | v1 S1 | v1 S2 | v2 S1 | v2 S2 | v2 S3 |
|---|---|---|---|---|---|
| floating | 0 | 0 | 1 | 0 | 14 |
| overlap | 4 | 2 | 1 | 2 | 11 |
| reachability | 0 | 19 | 0 | 11 | 3 |

**v35 village gate: FAIL (15 S1/S2 left)**: Great Hearth × border bed, the notice-board note, the pantry shelf, the rabbit in the smithy wall, and 11 village route legs.

## Full findings by owner (generated)

Columns: severity, kind, position x / z (map grid cell), object path, detail. Folded rows show `xN` for near-duplicates within 3 m.

### World: terrain, scatter, cliffs, piers (104)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S2 | float | -197.5 / -231.5 (FE) | `World/Scenery/Features/@MeshInstance3D@5430 {sphere}` | prop base 3.04 m above the surface (h 0.32 m) |  |
| S2 | prop_in_collider | 2.5 / 36.9 (KK) | `Wildlife/rabbit_46  x  World/Scenery/Village/Interior_smithy/Room_store/Body/@CollisionShape3D@1045` | rabbit_46 (wl_critter) sits more than 10 cm inside collider World/Scenery/Village/Interior_smithy/Room_store/Body/@CollisionShape3D@1045 |  |
| S3 | unreachable | -81.5 / -135.9 (HG) | `marker:forest_cabin_inside` | marker can't be reached on foot from the plaza (closest reachable floor 3.4 m away, floor y 0.60 vs target y 0.60; 2595 cells searched) |  |
| S3 | unreachable | -4.5 / -20.6 (JJ) | `marker:observatory_deck` | marker can't be reached on foot from the plaza (closest reachable floor inf m away, ; 2339 cells searched) |  |
| S3 | unreachable | -4.5 / -20.6 (JJ) | `marker:work_orrin` | marker can't be reached on foot from the plaza (closest reachable floor inf m away, ; 2339 cells searched) |  |
| S3 | unreachable | -4.5 / -20.6 (JJ) | `marker:observatory` | marker can't be reached on foot from the plaza (closest reachable floor inf m away, ; 2339 cells searched) |  |
| S3 | sunk x3 | -200.7 / -229.7 (FE) | `World/Scenery/Features/@MeshInstance3D@5381` | prop base 0.76 m under the surface (34% of its 2.23 m height) |  |
| S3 | sunk | -367.3 / -97.1 (AH) | `World/Scenery/Batches/@MultiMeshInstance3D@8725#0` | bush base 0.74 m under the surface (30% of its 2.47 m height) |  |
| S3 | sunk | 280.2 / 361.1 (QS) | `World/Scenery/Batches/@MultiMeshInstance3D@8331#4` | bush base 0.61 m under the surface (27% of its 2.23 m height) |  |
| S3 | sunk x2 | -191.3 / -221.4 (FE) | `World/Scenery/Features/@MeshInstance3D@5416` | prop base 0.60 m under the surface (41% of its 1.48 m height) |  |
| S3 | sunk | 342.7 / -391.8 (SA) | `World/Scenery/Batches/@MultiMeshInstance3D@8464#0` | bush base 0.57 m under the surface (26% of its 2.22 m height) |  |
| S3 | sunk | -86.0 / 376.1 (HT) | `World/Scenery/Batches/@MultiMeshInstance3D@6540#0` | boulder base 0.56 m under the surface (21% of its 2.73 m height) |  |
| S3 | sunk | 213.5 / -280.7 (PD) | `World/Scenery/Batches/@MultiMeshInstance3D@6512#0` | boulder base 0.56 m under the surface (21% of its 2.71 m height) |  |
| S3 | sunk | 325.6 / 162.7 (SO) | `World/Scenery/Batches/@MultiMeshInstance3D@6483#2` | boulder base 0.56 m under the surface (21% of its 2.71 m height) |  |
| S3 | sunk | 220.8 / -354.0 (PB) | `World/Scenery/Batches/@MultiMeshInstance3D@8389#3` | bush base 0.56 m under the surface (22% of its 2.48 m height) |  |
| S3 | sunk | -374.5 / 386.6 (AT) | `World/Scenery/Batches/@MultiMeshInstance3D@6541#0` | boulder base 0.56 m under the surface (21% of its 2.71 m height) |  |
| S3 | sunk | 66.5 / -370.0 (LA) | `World/Scenery/Batches/@MultiMeshInstance3D@8384#1` | bush base 0.52 m under the surface (23% of its 2.31 m height) |  |
| S3 | sunk | 24.8 / -305.3 (KC) | `World/Scenery/Batches/@MultiMeshInstance3D@6472#0` | boulder base 0.52 m under the surface (19% of its 2.77 m height) |  |
| S3 | sunk | 381.2 / -349.6 (TB) | `World/Scenery/Batches/@MultiMeshInstance3D@6510#3` | boulder base 0.51 m under the surface (21% of its 2.49 m height) |  |
| S3 | sunk | 283.7 / 269.8 (QQ) | `World/Scenery/Batches/@MultiMeshInstance3D@6429#1` | boulder base 0.51 m under the surface (19% of its 2.67 m height) |  |
| S3 | sunk | 327.1 / 112.7 (SM) | `World/Scenery/Batches/@MultiMeshInstance3D@6476#0` | boulder base 0.51 m under the surface (19% of its 2.75 m height) |  |
| S3 | sunk | 66.3 / -350.0 (LB) | `World/Scenery/Batches/@MultiMeshInstance3D@8384#3` | bush base 0.50 m under the surface (20% of its 2.48 m height) |  |
| S3 | sunk | -41.6 / -338.9 (IB) | `World/Scenery/Batches/@MultiMeshInstance3D@8433#0` | bush base 0.50 m under the surface (24% of its 2.06 m height) |  |
| S3 | sunk | -160.8 / 302.2 (GR) | `World/Scenery/Batches/@MultiMeshInstance3D@6436#0` | boulder base 0.50 m under the surface (19% of its 2.61 m height) |  |
| S3 | sunk | -295.0 / -249.8 (CD) | `World/Scenery/Batches/@MultiMeshInstance3D@6432#0` | boulder base 0.50 m under the surface (27% of its 1.83 m height) |  |
| S3 | sunk | -327.1 / 2.0 (BK) | `World/Scenery/Batches/@MultiMeshInstance3D@6497#1` | boulder base 0.49 m under the surface (21% of its 2.40 m height) |  |
| S3 | sunk | -36.4 / -378.0 (JA) | `World/Scenery/Batches/@MultiMeshInstance3D@8433#2` | bush base 0.49 m under the surface (22% of its 2.22 m height) |  |
| S3 | sunk | 301.3 / -269.2 (RD) | `World/Scenery/Batches/@MultiMeshInstance3D@6501#0` | boulder base 0.49 m under the surface (18% of its 2.75 m height) |  |
| S3 | sunk | -139.9 / -257.4 (GD) | `World/Scenery/Batches/@MultiMeshInstance3D@6449#0` | boulder base 0.49 m under the surface (20% of its 2.41 m height) |  |
| S3 | sunk | 290.0 / 283.2 (RQ) | `World/Scenery/Batches/@MultiMeshInstance3D@6429#0` | boulder base 0.49 m under the surface (20% of its 2.48 m height) |  |

... 67 more folded rows in the JSON (team/qa/raw/).

### Lookdev: trees, waterfall (1876)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S3 | sunk | -325.0 / 220.8 (BP) | `World/Scenery/Features/@MeshInstance3D@5639` | prop base 0.80 m under the surface (41% of its 1.96 m height) |  |
| S3 | sunk | -325.1 / 216.6 (BP) | `World/Scenery/Features/@MeshInstance3D@5642` | prop base 0.80 m under the surface (52% of its 1.53 m height) |  |
| S3 | sunk x2 | -317.9 / 224.9 (CP) | `World/Scenery/Features/@MeshInstance3D@5633` | prop base 0.78 m under the surface (40% of its 1.96 m height) |  |
| S3 | sunk x4 | -314.3 / 214.7 (CP) | `World/Scenery/Features/@MeshInstance3D@5651` | prop base 0.73 m under the surface (38% of its 1.96 m height) |  |
| S3 | sunk | -314.3 / 222.7 (CP) | `World/Scenery/Features/@MeshInstance3D@5630` | prop base 0.72 m under the surface (47% of its 1.53 m height) |  |
| S3 | sunk | -312.8 / 218.7 (CP) | `World/Scenery/Features/@MeshInstance3D@5627` | prop base 0.69 m under the surface (45% of its 1.53 m height) |  |
| S3 | sunk | 27.5 / 89.0 (KM) | `World/Scenery/Batches/@MultiMeshInstance3D@5801#1` | autumn base 0.66 m under the surface (5% of its 13.37 m height) |  |
| S3 | sunk | -55.3 / 156.5 (IN) | `World/Scenery/Batches/@MultiMeshInstance3D@5787#1` | autumn base 0.66 m under the surface (5% of its 13.31 m height) |  |
| S3 | sunk | -272.2 / -417.7 (DA) | `World/Scenery/Batches/@MultiMeshInstance3D@5813#6` | fir base 0.65 m under the surface (2% of its 27.16 m height) |  |
| S3 | sunk | -47.5 / 174.4 (IO) | `World/Scenery/Batches/@MultiMeshInstance3D@6233#2` | broadleaf base 0.65 m under the surface (5% of its 12.13 m height) |  |
| S3 | sunk | -353.8 / -390.9 (BA) | `World/Scenery/Batches/@MultiMeshInstance3D@5829#8` | fir base 0.65 m under the surface (3% of its 23.84 m height) |  |
| S3 | sunk | 41.0 / 112.7 (LM) | `World/Scenery/Batches/@MultiMeshInstance3D@5805#1` | broadleaf base 0.64 m under the surface (4% of its 14.26 m height) |  |
| S3 | sunk | -159.0 / 187.5 (GO) | `World/Scenery/Batches/@MultiMeshInstance3D@6263#2` | willow base 0.64 m under the surface (9% of its 7.09 m height) |  |
| S3 | sunk | -321.7 / 219.1 (CP) | `World/Scenery/Features/@MeshInstance3D@5660 {prism}` | prop base 0.63 m under the surface (38% of its 1.67 m height) |  |
| S3 | sunk | 11.1 / 371.3 (KT) | `World/Scenery/Batches/@MultiMeshInstance3D@6373#10` | fir base 0.62 m under the surface (2% of its 26.69 m height) |  |
| S3 | sunk | -115.5 / -3.2 (HJ) | `World/Scenery/Batches/@MultiMeshInstance3D@6095#1` | broadleaf base 0.62 m under the surface (4% of its 17.54 m height) |  |
| S3 | sunk | -315.6 / 220.5 (CP) | `World/Scenery/Features/@MeshInstance3D@5664 {prism}` | prop base 0.62 m under the surface (36% of its 1.74 m height) |  |
| S3 | sunk | -235.4 / 327.9 (ES) | `World/Scenery/Batches/@MultiMeshInstance3D@6371#0` | willow base 0.61 m under the surface (9% of its 6.87 m height) |  |
| S3 | sunk | 416.1 / 109.3 (TM) | `World/Scenery/Batches/@MultiMeshInstance3D@6189#11` | fir base 0.61 m under the surface (3% of its 21.62 m height) |  |
| S3 | sunk | -413.0 / 80.4 (AL) | `World/Scenery/Batches/@MultiMeshInstance3D@6181#3` | fir base 0.61 m under the surface (2% of its 26.19 m height) |  |
| S3 | sunk | -322.8 / 219.4 (CP) | `World/Scenery/Features/@MeshInstance3D@5657 {prism}` | prop base 0.61 m under the surface (36% of its 1.67 m height) |  |
| S3 | sunk | -355.9 / 214.5 (BP) | `World/Scenery/Batches/@MultiMeshInstance3D@6275#5` | fir base 0.61 m under the surface (2% of its 28.46 m height) |  |
| S3 | sunk | 17.3 / -140.8 (KG) | `World/Scenery/Batches/@MultiMeshInstance3D@5977#0` | broadleaf base 0.61 m under the surface (3% of its 17.72 m height) |  |
| S3 | sunk | -178.6 / 7.7 (FK) | `World/Scenery/Batches/@MultiMeshInstance3D@5759#2` | broadleaf base 0.61 m under the surface (5% of its 11.91 m height) |  |
| S3 | sunk | 78.1 / 26.5 (LK) | `World/Scenery/Batches/@MultiMeshInstance3D@6149#1` | broadleaf base 0.61 m under the surface (5% of its 12.44 m height) |  |
| S3 | sunk | -383.0 / -33.2 (AJ) | `World/Scenery/Batches/@MultiMeshInstance3D@6049#8` | fir base 0.61 m under the surface (3% of its 22.81 m height) |  |
| S3 | sunk | -186.0 / -24.8 (FJ) | `World/Scenery/Batches/@MultiMeshInstance3D@5785#2` | broadleaf base 0.60 m under the surface (4% of its 13.68 m height) |  |
| S3 | sunk | -246.4 / 310.3 (DR) | `World/Scenery/Batches/@MultiMeshInstance3D@6347#2` | willow base 0.60 m under the surface (9% of its 6.59 m height) |  |
| S3 | sunk | -111.7 / -112.0 (HH) | `World/Scenery/Batches/@MultiMeshInstance3D@6015#0` | broadleaf base 0.60 m under the surface (4% of its 14.16 m height) |  |
| S3 | sunk | -139.9 / 104.9 (GM) | `World/Scenery/Batches/@MultiMeshInstance3D@6213#0` | broadleaf base 0.60 m under the surface (4% of its 13.55 m height) |  |

... 1839 more folded rows in the JSON (team/qa/raw/).

### Props (27)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S1 | prop_overlap | 208.0 / 181.0 (PO) | `World/Scenery/Village/Rune  x  World/Scenery/Village/ruin_arch` | Rune pokes 0.78 m into ruin_arch (47 sample vertices deeper than 10 cm) |  |
| S1 | prop_overlap | 204.4 / 181.0 (PO) | `World/Scenery/Village/Rune9  x  World/Scenery/Village/ruin_arch` | Rune9 pokes 0.65 m into ruin_arch (32 sample vertices deeper than 10 cm) |  |
| S1 | prop_overlap | -3.6 / -15.6 (JJ) | `World/Scenery/Village/Square/GreatHearth  x  World/Scenery/Village/Square/border_bed_warm` | border_bed_warm pokes 0.51 m into GreatHearth (117 sample vertices deeper than 10 cm) |  |
| S1 | prop_overlap | 21.0 / 66.0 (KL) | `World/Scenery/OldPlotLand/cart  x  World/Scenery/OldPlotLand/@Node3D@2221 {crate_stack}` | @Node3D@2221 {crate_stack} pokes 0.33 m into cart (31 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | 208.0 / 180.9 (PO) | `World/Scenery/Village/@MeshInstance3D@1755 {cylinder}  x  World/Scenery/Village/ruin_arch` | @MeshInstance3D@1755 {cylinder} pokes 0.81 m into ruin_arch (36 sample vertices deeper than 10 cm) |  |
| S3 | sunk | 39.4 / 11.0 (KK) | `World/Scenery/Village/@MeshInstance3D@1507 {box}` | prop base 0.78 m under the surface (74% of its 1.05 m height) |  |
| S3 | prop_overlap | 204.4 / 181.1 (PO) | `World/Scenery/Village/@MeshInstance3D@1779 {cylinder}  x  World/Scenery/Village/ruin_arch` | @MeshInstance3D@1779 {cylinder} pokes 0.65 m into ruin_arch (23 sample vertices deeper than 10 cm) |  |
| S3 | sunk | 38.7 / 10.7 (KK) | `World/Scenery/Village/@MeshInstance3D@1505 {box}` | prop base 0.60 m under the surface (68% of its 0.87 m height) |  |
| S3 | sunk | 25.4 / -29.0 (KJ) | `World/Scenery/Village/@MeshInstance3D@1548 {box}` | prop base 0.59 m under the surface (58% of its 1.03 m height) |  |
| S3 | sunk | 24.8 / -28.4 (KJ) | `World/Scenery/Village/@MeshInstance3D@1546 {box}` | prop base 0.50 m under the surface (58% of its 0.86 m height) |  |
| S3 | sunk | 38.0 / 10.4 (KK) | `World/Scenery/Village/@MeshInstance3D@1503 {box}` | prop base 0.43 m under the surface (61% of its 0.70 m height) |  |
| S3 | sunk | 24.2 / -27.6 (KJ) | `World/Scenery/Village/@MeshInstance3D@1544 {box}` | prop base 0.41 m under the surface (58% of its 0.69 m height) |  |
| S3 | sunk | -6.5 / 49.9 (JL) | `World/Scenery/Village/@MeshInstance3D@1491 {box}` | prop base 0.38 m under the surface (73% of its 0.52 m height) |  |
| S3 | sunk | 37.2 / 10.0 (KK) | `World/Scenery/Village/@MeshInstance3D@1501 {box}` | prop base 0.33 m under the surface (62% of its 0.53 m height) |  |
| S3 | sunk | 23.9 / -26.9 (KJ) | `World/Scenery/Village/@MeshInstance3D@1542 {box}` | prop base 0.32 m under the surface (61% of its 0.53 m height) |  |
| S3 | sunk | -107.8 / -244.8 (HD) | `World/Scenery/Village/@MeshInstance3D@1745 {sphere}` | prop base 0.25 m under the surface (276% of its 0.09 m height) |  |
| S3 | sunk | -6.3 / 49.2 (JL) | `World/Scenery/Village/@MeshInstance3D@1489 {box}` | prop base 0.23 m under the surface (63% of its 0.36 m height) |  |
| S3 | sunk | -2.4 / 49.6 (JL) | `World/Scenery/Village/low_wall` | prop base 0.21 m under the surface (42% of its 0.51 m height) |  |
| S3 | prop_overlap | -3.7 / 49.4 (JL) | `World/Scenery/Village/@MeshInstance3D@1489 {box}  x  World/Scenery/Village/low_wall` | @MeshInstance3D@1489 {box} pokes 0.19 m into low_wall (3 sample vertices deeper than 10 cm) |  |
| S3 | sunk | -3.2 / -15.8 (JJ) | `World/Scenery/Village/Square/border_bed_warm` | bed base 0.19 m under the surface (24% of its 0.80 m height) |  |
| S3 | prop_overlap | -3.7 / 49.4 (JL) | `World/Scenery/Village/@MeshInstance3D@1487 {box}  x  World/Scenery/Village/low_wall` | @MeshInstance3D@1487 {box} pokes 0.16 m into low_wall (3 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | 30.5 / -30.6 (KJ) | `World/Scenery/Village/@MeshInstance3D@1559 {box}  x  World/Scenery/Village/@MeshInstance3D@1560 {box}` | @MeshInstance3D@1559 {box} pokes 0.14 m into @MeshInstance3D@1560 {box} (6 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | 26.7 / -26.9 (KJ) | `World/Scenery/Village/@MeshInstance3D@1545 {box}  x  World/Scenery/Village/@MeshInstance3D@1546 {box}` | @MeshInstance3D@1545 {box} pokes 0.13 m into @MeshInstance3D@1546 {box} (6 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | 39.5 / 13.8 (KK) | `World/Scenery/Village/@MeshInstance3D@1510 {box}  x  World/Scenery/Village/@MeshInstance3D@1511 {box}` | @MeshInstance3D@1510 {box} pokes 0.10 m into @MeshInstance3D@1511 {box} (6 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | -3.8 / 49.4 (JL) | `World/Scenery/Village/@MeshInstance3D@1488 {box}  x  World/Scenery/Village/low_wall` | @MeshInstance3D@1488 {box} pokes 0.10 m into low_wall (6 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | -3.8 / 49.4 (JL) | `World/Scenery/Village/@MeshInstance3D@1490 {box}  x  World/Scenery/Village/low_wall` | @MeshInstance3D@1490 {box} pokes 0.10 m into low_wall (6 sample vertices deeper than 10 cm) |  |
| S3 | prop_in_collider | -6.5 / 20.0 (JK) | `World/Scenery/Village/@MeshInstance3D@1462 {box}  x  World/Station_herb_garden_bench/Collider/@CollisionShape3D@10490` | @MeshInstance3D@1462 {box} (prop) sits more than 10 cm inside collider World/Station_herb_garden_bench/Collider/@CollisionShape3D@10490 |  |

### Interiors (1)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S2 | prop_in_collider | -20.3 / 24.0 (JK) | `World/Scenery/Village/Interior_tavern/Fixtures/PantryShelf73  x  World/Scenery/Village/Interior_tavern/Room_kitchen/Body/@CollisionShape3D@712` | PantryShelf73 (shelf) sits more than 10 cm inside collider World/Scenery/Village/Interior_tavern/Room_kitchen/Body/@CollisionShape3D@712 |  |

### Systems: NPCs, events (16)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S1 | npc_route_water | -28.4 / 63.8 (JL) | `NPCs/brann restday_schedule: smithy_forge -> lake_shore_east` | brann's route smithy_forge -> lake_shore_east walks into water 0.32 m deep (no deck or bridge under it) |  |
| S2 | npc_route_ledge | -200.8 / 179.4 (FO) | `NPCs/barnaby schedule: pier_bench -> bakery_counter` | barnaby's route pier_bench -> bakery_counter drops 1.51 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -15.8 / 11.3 (JK) | `NPCs/brann restday_schedule: pier_bench -> playground` | brann's route pier_bench -> playground drops 1.43 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -15.8 / 11.3 (JK) | `NPCs/juniper restday_schedule: lake_shore_east -> playground` | juniper's route lake_shore_east -> playground drops 1.43 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -15.8 / 11.3 (JK) | `NPCs/rowan restday_schedule: home_rowan -> meadow_hill` | rowan's route home_rowan -> meadow_hill drops 1.43 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | 15.8 / 16.2 (KK) | `NPCs/maple schedule: bakery_counter -> playground` | maple's route bakery_counter -> playground drops 1.24 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -9.1 / 14.9 (JK) | `NPCs/tansy schedule: store_counter -> kitchen_range` | tansy's route store_counter -> kitchen_range drops 1.20 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -10.5 / 18.9 (JK) | `NPCs/maple schedule: store_counter -> tavern_seat_8` | maple's route store_counter -> tavern_seat_8 drops 0.80 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -10.5 / 18.9 (JK) | `NPCs/fennick rain_schedule: market_stall -> tavern_dice_3` | fennick's route market_stall -> tavern_dice_3 drops 0.80 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -10.5 / 18.9 (JK) | `NPCs/marigold schedule: store_counter -> tavern_door` | marigold's route store_counter -> tavern_door drops 0.80 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -19.4 / 42.0 (JL) | `NPCs/brann schedule: tavern_stool_1 -> home_brann` | brann's route tavern_stool_1 -> home_brann drops 0.79 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -17.3 / 42.4 (JL) | `NPCs/brann rain_schedule: tavern_stool_2 -> home_brann` | brann's route tavern_stool_2 -> home_brann drops 0.79 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -12.0 / 20.7 (JK) | `NPCs/fennick schedule: market_stall -> village_gate` | fennick's route market_stall -> village_gate drops 0.65 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S3 | prop_overlap | -5.1 / 19.7 (JK) | `World/Scenery/Village/@MeshInstance3D@1463 {box}  x  World/Station_herb_garden_bench` | @MeshInstance3D@1463 {box} pokes 0.29 m into Station_herb_garden_bench (12 sample vertices deeper than 10 cm) |  |
| S3 | prop_overlap | -5.5 / 21.2 (JK) | `World/Scenery/Village/@MeshInstance3D@1462 {box}  x  World/Station_herb_garden_bench` | @MeshInstance3D@1462 {box} pokes 0.19 m into Station_herb_garden_bench (6 sample vertices deeper than 10 cm) |  |
| S3 | prop_in_collider | 5.2 / 33.5 (KK) | `World/Station_smithy_forge_forge  x  World/Scenery/Village/Interior_smithy/Fixtures/Forge1/@StaticBody3D@1126/@CollisionShape3D@1125` | Station_smithy_forge_forge (prop) sits more than 10 cm inside collider World/Scenery/Village/Interior_smithy/Fixtures/Forge1/@StaticBody3D@1126/@CollisionShape3D@1125 |  |

### Content: nodes, bugs (54)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S1 | detached_part | 3.9 / 12.8 (KK) | `Resources/Stations/NoticeStation/@MeshInstance3D@10011` | part '@MeshInstance3D@10011' of Resources/Stations (prop) touches nothing: 1.40 m gap to the part/ground under it |  |
| S2 | scale_outlier | 0.0 / 0.0 (KK) | `BugCritter.new(starwing) (model only, no glint)` | bug 'starwing' long 0.18 m (0.09x the player); expected 0.02-0.13 m; 1 of this type outside |  |
| S3 | scale_outlier | -350.1 / 133.3 (BN) | `Resources/Nodes/tree_elder_9` | tree_node 'tree_elder' h 30.71 m (15.99x the player); expected 6.00-24.00 m; 8 of this type outside |  |
| S3 | scale_outlier | -258.6 / 207.3 (DP) | `Fishing/pool_8` | fishing_pool 'pool_8' r 3.25 m (1.69x the player); expected 1.00-2.80 m; 1 of this type outside |  |
| S3 | scale_outlier | -214.7 / 129.8 (EN) | `Resources/Nodes/fiber_1` | forage_node 'fiber' h 1.32 m (0.69x the player); expected 0.12-1.10 m; 5 of this type outside |  |
| S3 | sunk | -241.8 / -191.7 (EF) | `Resources/Nodes/tree_elder_4` | node_tree base 0.60 m under the surface (2% of its 30.28 m height) |  |
| S3 | sunk | 237.7 / 200.3 (PO) | `Resources/Nodes/tree_elder_2` | node_tree base 0.58 m under the surface (2% of its 30.53 m height) |  |
| S3 | sunk | -248.3 / 15.5 (DK) | `Resources/Nodes/tree_elder_7` | node_tree base 0.57 m under the surface (2% of its 29.09 m height) |  |
| S3 | sunk | -289.9 / -329.4 (CB) | `Resources/Nodes/tree_elder_6` | node_tree base 0.56 m under the surface (2% of its 29.74 m height) |  |
| S3 | sunk | -19.0 / -274.7 (JD) | `Resources/Nodes/tree_elder_10` | node_tree base 0.54 m under the surface (2% of its 26.82 m height) |  |
| S3 | sunk | -316.8 / 90.6 (CM) | `Resources/Nodes/tree_elder_1` | node_tree base 0.53 m under the surface (2% of its 26.51 m height) |  |
| S3 | sunk | 82.1 / 331.3 (MS) | `Resources/Nodes/tree_elder_3` | node_tree base 0.52 m under the surface (2% of its 27.75 m height) |  |
| S3 | sunk | -271.8 / 309.0 (DR) | `Resources/Nodes/tree_elder_5` | node_tree base 0.52 m under the surface (2% of its 26.77 m height) |  |
| S3 | sunk | 145.2 / 331.0 (NS) | `Resources/Nodes/tree_oak_0` | node_tree base 0.51 m under the surface (3% of its 19.20 m height) |  |
| S3 | sunk | 6.0 / 170.5 (KO) | `Resources/Nodes/tree_oak_13` | node_tree base 0.50 m under the surface (3% of its 18.77 m height) |  |
| S3 | sunk | -93.5 / 344.7 (HS) | `Resources/Nodes/tree_oak_18` | node_tree base 0.48 m under the surface (3% of its 18.68 m height) |  |
| S3 | sunk | 77.1 / -109.4 (LH) | `Resources/Nodes/tree_oak_16` | node_tree base 0.48 m under the surface (3% of its 18.82 m height) |  |
| S3 | sunk | 226.1 / 354.1 (PS) | `Resources/Nodes/tree_oak_8` | node_tree base 0.47 m under the surface (3% of its 17.14 m height) |  |
| S3 | sunk | -35.1 / 325.8 (JS) | `Resources/Nodes/tree_oak_19` | node_tree base 0.46 m under the surface (3% of its 17.15 m height) |  |
| S3 | sunk | 199.3 / -159.5 (OG) | `Resources/Nodes/tree_oak_21` | node_tree base 0.46 m under the surface (3% of its 17.55 m height) |  |
| S3 | sunk | -117.0 / 118.6 (HM) | `Resources/Nodes/tree_oak_24` | node_tree base 0.46 m under the surface (2% of its 18.96 m height) |  |
| S3 | sunk | -88.6 / 147.2 (HN) | `Resources/Nodes/tree_oak_9` | node_tree base 0.45 m under the surface (2% of its 19.01 m height) |  |
| S3 | sunk | -163.2 / 59.1 (FL) | `Resources/Nodes/tree_oak_32` | node_tree base 0.45 m under the surface (3% of its 17.58 m height) |  |
| S3 | sunk | -61.4 / 302.0 (IR) | `Resources/Nodes/tree_oak_5` | node_tree base 0.45 m under the surface (3% of its 17.81 m height) |  |
| S3 | sunk | 40.6 / 104.2 (LM) | `Resources/Nodes/tree_oak_15` | node_tree base 0.44 m under the surface (2% of its 18.95 m height) |  |
| S3 | sunk | 213.7 / -333.6 (PB) | `Resources/Nodes/tree_oak_14` | node_tree base 0.44 m under the surface (2% of its 18.00 m height) |  |
| S3 | sunk | -70.6 / 108.5 (IM) | `Resources/Nodes/tree_oak_20` | node_tree base 0.44 m under the surface (3% of its 16.51 m height) |  |
| S3 | sunk | -297.6 / -353.3 (CB) | `Resources/Nodes/tree_maple_0` | node_tree base 0.44 m under the surface (3% of its 16.34 m height) |  |
| S3 | sunk | -174.6 / 31.3 (FK) | `Resources/Nodes/tree_oak_31` | node_tree base 0.43 m under the surface (3% of its 15.93 m height) |  |
| S3 | sunk | 173.5 / -67.2 (OI) | `Resources/Nodes/tree_oak_22` | node_tree base 0.43 m under the surface (3% of its 17.21 m height) |  |

... 24 more folded rows in the JSON (team/qa/raw/).

### Housing (0)

No findings from these sweeps.

### Wardrobe (0)

No findings from these sweeps.

## Scale table (world-space, at spawn; player = 1.92 m)

| category | n | min | median | max | expected | median / player | types |
|---|---|---|---|---|---|---|---|
| barrel (h) | 6 | 0.86 | 1.01 | 1.01 | 0.7-1.3 | 0.53 | barrel 4, barrel_water 2 |
| basket (h) | 3 | 0.47 | 0.47 | 0.5 | 0.15-0.7 | 0.24 | basket_apples 2, DecorBasket14 1 |
| bed (h) | 5 | 0.8 | 0.94 | 0.94 | 0.4-1.5 | 0.49 | raised_bed 2, raised_bed_warm 2, border_bed_warm 1 |
| bench (h) | 18 | 0.41 | 0.46 | 1.08 | 0.4-1.3 | 0.24 | bench 4, trestle_table 3, Bench16 1, Bench17 1, Bench19 1, Bench20 1 |
| boulder (h) | 252 | 0.32 | 1.54 | 2.83 | 0.3-3.0 | 0.8 | boulder_m_Body 107, boulder_s_Body 88, boulder_l_Body 57 |
| bug (long) | 8 | 0.05 | 0.09 | 0.18 | 0.02-0.13 | 0.05 | beetle 1, butterfly 1, dragonfly 1, firefly 1, jewel_beetle 1, ladybug 1 |
| bush (h) | 587 | 0.56 | 1.54 | 2.47 | 0.3-2.2 | 0.8 | bush_round_Bush 186, bush_small_Bush 130, bush_flowering_Bush 127, bush_hydrangea_Bush 127, bush_flowering 11, bush_hydrangea 5 |
| cart (h) | 2 | 1.3 | 1.45 | 1.45 | 0.8-2.2 | 0.75 | cart 2 |
| chair (h) | 9 | 1.09 | 1.1 | 1.1 | 0.75-1.25 | 0.57 | FurnArmchair12 1, FurnArmchair13 1, FurnArmchair67 1, FurnChair59 1, FurnChair60 1, FurnChair61 1 |
| crate (h) | 9 | 0.72 | 1.45 | 1.45 | 0.3-1.6 | 0.75 | crate_stack 5, crate 2, crate_produce 2 |
| fence (h) | 7 | 1.02 | 1.02 | 1.06 | 0.5-1.6 | 0.53 | fence_picket 6, fence 1 |
| fishing_pool (r) | 8 | 1.95 | 1.95 | 3.25 | 1.0-2.8 | 1.02 | pool_1 1, pool_2 1, pool_3 1, pool_4 1, pool_5 1, pool_6 1 |
| forage_node (h) | 156 | 0.41 | 0.7 | 1.32 | 0.12-1.1 | 0.37 | flower 36, berry_bush 30, mushroom 30, fiber 28, herb 26, moonpetal 6 |
| lamp (h) | 19 | 4.28 | 4.28 | 4.28 | 0.3-4.6 | 2.23 | lamp_post 19 |
| npc_adult (h) | 10 | 1.89 | 1.92 | 2.06 | 1.45-2.05 | 1.0 | barnaby 1, brann 1, fennick 1, juniper 1, maple 1, marigold 1 |
| npc_child (h) | 1 | 1.38 | 1.38 | 1.38 | 0.95-1.45 | 0.72 | pip 1 |
| pet (h) | 1 | 0.69 | 0.69 | 0.69 | 0.3-0.7 | 0.36 | Pet_pip 1 |
| planter (h) | 1 | 1.0 | 1.0 | 1.0 | 0.25-1.6 | 0.52 | planter 1 |
| rock (h) | 7 | 0.61 | 0.81 | 1.11 | 0.2-2.5 | 0.42 | rock_cluster 4, rock_small 3 |
| rock_node (h) | 92 | 0.6 | 0.79 | 1.07 | 0.45-0.95 | 0.41 | rock_stone 30, rock_copper 25, rock_iron 17, rock_gold 9, rock_crystal 7, rock_starstone 4 |
| sign (h) | 4 | 1.16 | 2.85 | 2.85 | 0.5-3.0 | 1.49 | signpost 3, EaselSign2 1 |
| stool (h) | 8 | 0.56 | 0.79 | 0.79 | 0.4-0.85 | 0.41 | Stool37 1, Stool38 1, Stool39 1, Stool4 1, Stool40 1, Stool5 1 |
| table (h) | 11 | 0.93 | 1.05 | 1.23 | 0.65-1.1 | 0.55 | picnic_table 2, DiceTable36 1, DiningTable56 1, DiningTable57 1, DiningTable58 1, PrepTable75 1 |
| tree_node (h) | 120 | 12.23 | 15.87 | 30.71 | 6.0-24.0 | 8.26 | tree_birch 45, tree_oak 35, tree_maple 22, tree_elder 12, tree_starwood 6 |
| well (h) | 1 | 3.92 | 3.92 | 3.92 | 1.2-4.0 | 2.04 | well 1 |

