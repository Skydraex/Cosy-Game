# QA sweep v3 (24 Dec): full map, village gate, climbing rules, Home Gate, seat markers, the AD's walk

**Run:** fresh private copy of **origin/main `1d057c1d`**. GL compatibility under xvfb with `HV_HEAVY=1` and `-- --no-world-perf`. It covers the five sweeps in `tests/qa_sweep_all.tscn`: floating, overlap, reachability, scale and the new **rules** sweep. Grid cells use the new `N14` style (26 × 26). Raw data is in `team/qa/raw_v3/`; compare with `python3 tools/qa/qa_compare.py team/qa/raw_v2 team/qa/raw_v3`.

**Correction to v1 and v2:** both ran with WorldPerf on. WorldPerf range-hides village props it copies into its merged MultiMeshes, and the sweeps skipped those hidden originals. So v1 and v2 **under-counted village props** (urns, lamp posts, sacks, raised beds and the like). v3 measures the real props: the base now counts WorldPerf's range-hidden originals, and the run uses `--no-world-perf`. That is why village overlaps went *up* from v2 even though fixes landed.

## Counts per owner (v2 → v3)
| owner | v2 S1 | v2 S2 | v2 S3 | v3 S1 | v3 S2 | v3 S3 |
|---|---|---|---|---|---|---|
| world | 0 | 2 | 134 | 0 | 137 | 689 |
| lookdev | 0 | 0 | 1844 | 0 | 0 | 1893 |
| props | 4 | 0 | 23 | 2 | 6 | 110 |
| interiors | 0 | 1 | 0 | 1 | 4 | 4 |
| systems | 1 | 12 | 3 | 3 | 3 | 1 |
| content | 1 | 1 | 52 | 0 | 0 | 51 |
| housing | 0 | 0 | 0 | 0 | 0 | 0 |
| wardrobe | 0 | 0 | 0 | 0 | 0 | 0 |
| **all** | 6 | 16 | 2056 | 6 | 150 | 2748 |

**Village centre (within 60 m of the fountain), v35 gate = S1 + S2 must be 0**

| sweep | v2 S1 | v2 S2 | v3 S1 | v3 S2 | v3 S3 |
|---|---|---|---|---|---|
| floating | 1 | 0 | 0 | 0 | 28 |
| overlap | 1 | 2 | 6 | 1 | 15 |
| reachability | 0 | 11 | 0 | 5 | 1 |
| rules | 0 | 0 | 0 | 2 | 0 |

**v35 village gate: FAIL (14 S1/S2 left)**


**Severity call after the shot:** 135 MultiMesh scenery trees and bushes on the new cliff rims "float" 0.2–4 m above the terrain collider ([shot](../review/qa/qa3_01_tree_float_east_rim.jpg)). Visually they sit on the cliff-kit tops, but the kit is visual only, so the walkable terrain is below them. I filed these as S2 for World (placement on cliffs vs kit collision), not S1. This explains World's jump in S2.

## Village gate (v0.3): what's left at S1 / S2 within 60 m
| # | sev | what | x / z (cell) | owner |
|---|---|---|---|---|
| 1 | S1 | **NPC work stations clip props.** The carpenter-yard bench station goes 0.42 m into a sack pile (-41.1 / -0.7, L13). The herb-garden bench station goes 0.41 m into raised_bed_warm (-5.7 / 20.7, M14). The smithy forge station goes 0.35 m into the interior Forge1 (5.5 / 33.4, N15). | as listed | Systems (station placement) |
| 2 | S1 | **Urn planters go 0.47–0.60 m into lamp posts** at 41.2 / 15.5 (O14) and 33.6 / -32.1 (O12). These were hidden from v1/v2 by WorldPerf. | as listed | Props |
| 3 | S1 | **General store interior: SackPile9 goes 0.37 m into DecorPlant20.** | -16.3 / -6.9 (M13) | Interiors |
| 4 | S2 | **West road: the raised bed goes 0.24 m into the topiary cone.** | -46.7 / 2.0 (L14) | Props |
| 5 | S2 | **Brann's tavern-stool legs drop 0.79 m in one step**: tavern_stool_1/2 → hearth_warm / home_brann, 3 legs. | -19.5 / 41.8 (M15) | Systems / Interiors |
| 6 | S2 | **Observatory deck still has no walkable access**: observatory, observatory_deck and work_orrin at y 8.5 (you flagged this). There's no floor within 14 m at that height. Fine if it's NPC-only; otherwise it needs a stair. | -4.5 / -20.6 (M12) | Interiors / World |
| 7 | S2 | **Dining seat markers (dining_seat_1, dining_seat_2) are inside their chair's footprint**, and the hips point misses the seat. They're on the old convention; they need the r96 rule of seat centre + 0.40 m along the facing. | -8.8 / 31.2, -7.8 / 25.8 | Interiors |

## The checks you asked for
- **AD village walk: 0 findings on 6 legs.** The stops were south arrival (-7.9 / 58.3) → fountain → Great Hearth → notice board → well → tree bench → east road (32.5 / 7.6). Every leg has a navmesh route, the player capsule fits every 0.5 m, there's no step over 0.42 m, no drop over 0.6 m and no water. **Gap:** the "bakery" stop wasn't found (the sweep looks it up through Interiors' building list by `site_id`), so the walk went notice board → well. The notice board stands beside the bakery, but I'll add the bakery door properly next run.
- **Home Gate (v34): pass.**
  - Standing at the gate's arrive point, the prompt is "[E] Go home". The calibration check works: the notice board gives its own prompt.
  - Walking the west road through the arch (±16 m, both directions), the gate prompt shows at 0 sample points.
  - No walk-through trigger near the gate or the arch.
  - The gate stands 6.1 m off the road centre line. Shot: [qa3_04_home_gate](../review/qa/qa3_04_home_gate.jpg).
- **Seat markers (0.42 m rule):** all village benches pass: plaza_bench_1–6 and tree_bench (7 of 12 seat markers checked; the other 5 are listed here). Left:
  - the two dining seats above;
  - `pier_bench` has no bench model within 3 m (S2, World);
  - `poi_bluff_bench` / `perch_bluff_bench` sit on the bench origin, not 0.42 m in front (S3, World).
- **Climbing (v36.1, landscape only):**
  - 4,974 climbable cells checked (every 2 m). **0 are on water or waterfalls.**
  - 78 climbable 8 m cells have a non-landscape collider standing on them: 50 World scatter tree/rock cylinders and 25 Features pieces. Those are S3, and the climb probe must ignore those colliders.
  - **No building, wall, fence, bridge, pier or village prop stands on climbable terrain.**
  - 25 steep dry cells (> 52°) aren't climbable (S3).
  - The cliff kit's `climbable: false` pieces (cap, ledge, scree, foot) are visual only on terrain collision, so v36.1 holds.
  - Two items are climb-only (S3): `flower_25` on a rock tier (-145.9 / 298.6) and `perch_folly`.
- **Reachability:** 414 of 422 targets reach on foot. Walking and swimming are now told apart: the player can climb out of the water up to 2.6 m (`swim_climb_height`), and pier spots must be reachable on foot.

## Findings by owner (generated)


Columns: severity, kind, position x / z (map grid cell), object path, detail. Folded rows show `xN` for near-duplicates within 3 m.

### World: terrain, scatter, cliffs, piers (760)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S2 | float | 0.2 / -300.6 (N4) | `World/Scenery/Batches/@MultiMeshInstance3D@6808#7` | tree base 4.00 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -332.2 / 116.8 (C17) | `World/Scenery/Batches/@MultiMeshInstance3D@6845#0` | tree base 3.70 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -338.5 / 47.1 (C15) | `World/Scenery/Batches/@MultiMeshInstance3D@6852#1` | tree base 3.61 m above the surface (h 8.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 14.8 / -304.0 (N4) | `World/Scenery/Batches/@MultiMeshInstance3D@6819#3` | tree base 3.56 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 267.7 / -126.3 (V9) | `World/Scenery/Batches/@MultiMeshInstance3D@9212#4` | tree base 3.49 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -327.9 / 11.8 (C14) | `World/Scenery/Batches/@MultiMeshInstance3D@6854#1` | tree base 3.31 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 107.6 / -312.6 (Q3) | `World/Scenery/Batches/@MultiMeshInstance3D@6826#10` | tree base 3.30 m above the surface (h 8.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 332.4 / 149.1 (X18) | `World/Scenery/Batches/@MultiMeshInstance3D@6903#8` | tree base 3.05 m above the surface (h 6.28 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 29.2 / -308.5 (N4) | `World/Scenery/Batches/@MultiMeshInstance3D@6820#5` | tree base 3.04 m above the surface (h 6.28 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -197.5 / -231.5 (G6) | `World/Scenery/Features/@MeshInstance3D@5367 {sphere}` | prop base 3.04 m above the surface (h 0.32 m) |  |
| S2 | float | 336.2 / 82.6 (X16) | `World/Scenery/Batches/@MultiMeshInstance3D@6905#3` | tree base 3.00 m above the surface (h 6.28 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 344.9 / 74.3 (Y16) | `World/Scenery/Batches/@MultiMeshInstance3D@6910#16` | tree base 2.98 m above the surface (h 8.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 343.9 / 79.3 (Y16) | `World/Scenery/Batches/@MultiMeshInstance3D@6909#12` | tree base 2.89 m above the surface (h 8.00 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 339.4 / 40.6 (X15) | `World/Scenery/Batches/@MultiMeshInstance3D@6917#2` | tree base 2.86 m above the surface (h 6.28 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -337.2 / 30.6 (C14) | `World/Scenery/Batches/@MultiMeshInstance3D@6852#6` | tree base 2.72 m above the surface (h 8.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float x2 | 67.8 / -317.3 (P3) | `World/Scenery/Batches/@MultiMeshInstance3D@6826#1` | tree base 2.54 m above the surface (h 8.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 332.4 / 97.2 (X17) | `World/Scenery/Batches/@MultiMeshInstance3D@6911#3` | tree base 2.47 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float x2 | 336.3 / -19.8 (X13) | `World/Scenery/Batches/@MultiMeshInstance3D@6921#7` | tree base 2.43 m above the surface (h 8.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -10.8 / -302.8 (M4) | `World/Scenery/Batches/@MultiMeshInstance3D@6814#6` | tree base 2.38 m above the surface (h 8.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float x2 | 42.6 / -316.3 (O3) | `World/Scenery/Batches/@MultiMeshInstance3D@6819#6` | tree base 2.38 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 327.7 / 178.7 (X19) | `World/Scenery/Batches/@MultiMeshInstance3D@6898#1` | tree base 2.37 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 19.5 / -305.9 (N4) | `World/Scenery/Batches/@MultiMeshInstance3D@6820#1` | tree base 2.37 m above the surface (h 6.28 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 345.1 / 69.3 (Y16) | `World/Scenery/Batches/@MultiMeshInstance3D@6909#14` | tree base 2.34 m above the surface (h 8.00 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | 330.7 / 101.9 (X17) | `World/Scenery/Batches/@MultiMeshInstance3D@6911#2` | tree base 2.33 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float x2 | 338.4 / -4.9 (X13) | `World/Scenery/Batches/@MultiMeshInstance3D@6921#2` | tree base 2.32 m above the surface (h 8.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |

... 427 more folded rows in the JSON (team/qa/raw/).

### Lookdev: trees, waterfall (1959)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S2 | float | -295.9 / 210.9 (D20) | `World/Scenery/Batches/@MultiMeshInstance3D@6930#1` | tree base 3.49 m above the surface (h 8.00 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -297.3 / 235.3 (D21) | `World/Scenery/Batches/@MultiMeshInstance3D@6930#5` | tree base 3.11 m above the surface (h 8.00 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -302.1 / 245.2 (D21) | `World/Scenery/Batches/@MultiMeshInstance3D@6931#3` | tree base 2.83 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float x2 | -296.5 / 225.5 (D21) | `World/Scenery/Batches/@MultiMeshInstance3D@6931#1` | tree base 2.04 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -295.3 / 215.9 (D20) | `World/Scenery/Batches/@MultiMeshInstance3D@6934#5` | tree base 2.02 m above the surface (h 8.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -299.5 / 240.3 (D21) | `World/Scenery/Batches/@MultiMeshInstance3D@6934#8` | tree base 1.17 m above the surface (h 8.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -299.4 / 201.1 (D20) | `World/Scenery/Batches/@MultiMeshInstance3D@6935#0` | tree base 0.75 m above the surface (h 6.28 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -297.4 / 206.1 (D20) | `World/Scenery/Batches/@MultiMeshInstance3D@6934#2` | tree base 0.65 m above the surface (h 8.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -295.9 / 230.5 (D21) | `World/Scenery/Batches/@MultiMeshInstance3D@6930#4` | tree base 0.41 m above the surface (h 8.00 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S2 | float | -302.1 / 196.2 (D20) | `World/Scenery/Batches/@MultiMeshInstance3D@6931#0` | tree base 0.20 m above the surface (h 4.35 m) [shot qa3_01: visually seated on a cliff-kit top, but the kit has no collision, so the walkable terrain is this far below the tree] |  |
| S3 | sunk | -325.0 / 220.8 (C21) | `World/Scenery/Features/@MeshInstance3D@5576` | prop base 0.80 m under the surface (41% of its 1.96 m height) |  |
| S3 | sunk | -325.1 / 216.6 (C20) | `World/Scenery/Features/@MeshInstance3D@5579` | prop base 0.80 m under the surface (52% of its 1.53 m height) |  |
| S3 | sunk | -84.4 / -300.0 (K4) | `World/Scenery/Batches/@MultiMeshInstance3D@6806#3` | tree base 0.79 m under the surface (10% of its 8.35 m height) |  |
| S3 | sunk | -339.9 / 62.0 (C15) | `World/Scenery/Batches/@MultiMeshInstance3D@6851#0` | tree base 0.78 m under the surface (10% of its 8.00 m height) |  |
| S3 | sunk x2 | -317.9 / 224.9 (C21) | `World/Scenery/Features/@MeshInstance3D@5570` | prop base 0.78 m under the surface (40% of its 1.96 m height) |  |
| S3 | sunk | 87.8 / -313.6 (P3) | `World/Scenery/Batches/@MultiMeshInstance3D@6826#5` | tree base 0.75 m under the surface (9% of its 8.35 m height) |  |
| S3 | sunk | -336.6 / 82.1 (C16) | `World/Scenery/Batches/@MultiMeshInstance3D@6844#2` | tree base 0.75 m under the surface (9% of its 8.35 m height) |  |
| S3 | sunk | 77.7 / -315.4 (P3) | `World/Scenery/Batches/@MultiMeshInstance3D@6826#3` | tree base 0.75 m under the surface (9% of its 8.35 m height) |  |
| S3 | sunk | -74.7 / -297.0 (K4) | `World/Scenery/Batches/@MultiMeshInstance3D@6806#5` | tree base 0.75 m under the surface (9% of its 8.35 m height) |  |
| S3 | sunk | -93.7 / -304.0 (K4) | `World/Scenery/Batches/@MultiMeshInstance3D@6806#2` | tree base 0.74 m under the surface (9% of its 8.35 m height) |  |
| S3 | sunk x4 | -314.3 / 214.7 (C20) | `World/Scenery/Features/@MeshInstance3D@5588` | prop base 0.73 m under the surface (38% of its 1.96 m height) |  |
| S3 | sunk | 235.1 / -280.1 (U5) | `World/Scenery/Batches/@MultiMeshInstance3D@6873#6` | tree base 0.73 m under the surface (9% of its 8.35 m height) |  |
| S3 | sunk | 329.2 / 158.9 (X19) | `World/Scenery/Batches/@MultiMeshInstance3D@6902#2` | tree base 0.73 m under the surface (9% of its 8.35 m height) |  |
| S3 | sunk | -65.2 / -294.1 (K4) | `World/Scenery/Batches/@MultiMeshInstance3D@6806#6` | tree base 0.73 m under the surface (9% of its 8.35 m height) |  |
| S3 | sunk x3 | -295.0 / 199.1 (D20) | `World/Scenery/Batches/@MultiMeshInstance3D@6933#3` | scatter base 0.73 m under the surface (52% of its 1.40 m height) |  |

... 1917 more folded rows in the JSON (team/qa/raw/).

### Props (118)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S1 | prop_overlap | 41.1 / 15.5 (O14) | `World/Scenery/Village/@Node3D@1598 {urn_planter}  x  World/Scenery/Village/@Node3D@1600 {lamp_post}` | @Node3D@1598 {urn_planter} pokes 0.60 m into @Node3D@1600 {lamp_post} (246 sample vertices deeper than 10 cm) |  |
| S1 | prop_overlap | 33.6 / -32.1 (O12) | `World/Scenery/Village/@Node3D@1650 {urn_planter}  x  World/Scenery/Village/@Node3D@1652 {lamp_post}` | @Node3D@1650 {urn_planter} pokes 0.47 m into @Node3D@1652 {lamp_post} (212 sample vertices deeper than 10 cm) |  |
| S2 | scale_outlier | -8.6 / 6.3 (M14) | `World/Scenery/Village/Square/@Node3D@1517 {basket_apples_Body}` | basket '@Node3D@1517' h 1.20 m (0.62x the player); expected 0.15-0.70 m; 1 of this type outside |  |
| S2 | scale_outlier | 10.4 / -0.3 (N13) | `World/Scenery/Village/Square/@Node3D@1519 {basket_apples_Body}` | basket '@Node3D@1519' h 1.20 m (0.62x the player); expected 0.15-0.70 m; 1 of this type outside |  |
| S2 | sunk | 230.0 / -284.9 (U4) | `World/Scenery/Village/@Node3D@5747 {bench}` | bench base 0.57 m under the surface (52% of its 1.08 m height) |  |
| S2 | prop_overlap | -46.7 / 2.0 (L14) | `World/Scenery/Village/@Node3D@1698 {topiary_cone}  x  World/Scenery/Village/@Node3D@1700 {raised_bed}` | @Node3D@1700 {raised_bed} pokes 0.24 m into @Node3D@1698 {topiary_cone} (3 sample vertices deeper than 10 cm) |  |
| S2 | prop_overlap | 207.8 / 181.6 (T19) | `World/Scenery/Village/RuneStone  x  World/Scenery/Village/ruin_arch` | ruin_arch pokes 0.24 m into RuneStone (11 sample vertices deeper than 10 cm) |  |
| S2 | prop_overlap | -195.9 / 179.8 (G19) | `World/Scenery/Village/log_pile  x  World/Scenery/Village/@Node3D@1763 {rock_small}` | @Node3D@1763 {rock_small} pokes 0.22 m into log_pile (8 sample vertices deeper than 10 cm) |  |
| S3 | sunk | 39.4 / 11.0 (O14) | `World/Scenery/Village/@MeshInstance3D@1577 {box}` | prop base 0.78 m under the surface (74% of its 1.05 m height) |  |
| S3 | sunk | 41.3 / 6.8 (O14) | `World/Scenery/Village/retaining_wall` | prop base 0.67 m under the surface (47% of its 1.43 m height) |  |
| S3 | sunk | 34.3 / 22.5 (O14) | `World/Scenery/Village/@Node3D@1596 {retaining_wall}` | prop base 0.64 m under the surface (45% of its 1.43 m height) |  |
| S3 | sunk | 42.9 / 3.1 (O14) | `World/Scenery/Village/@Node3D@1586 {retaining_wall}` | prop base 0.63 m under the surface (44% of its 1.43 m height) |  |
| S3 | sunk | 35.9 / 18.9 (O14) | `World/Scenery/Village/@Node3D@1594 {retaining_wall}` | prop base 0.62 m under the surface (44% of its 1.43 m height) |  |
| S3 | sunk | 44.5 / -0.5 (O13) | `World/Scenery/Village/@Node3D@1588 {retaining_wall}` | prop base 0.62 m under the surface (43% of its 1.43 m height) |  |
| S3 | sunk | 37.5 / 15.2 (O14) | `World/Scenery/Village/@Node3D@1592 {retaining_wall}` | prop base 0.61 m under the surface (43% of its 1.43 m height) |  |
| S3 | sunk | 38.7 / 10.7 (O14) | `World/Scenery/Village/@MeshInstance3D@1575 {box}` | prop base 0.60 m under the surface (68% of its 0.87 m height) |  |
| S3 | sunk | 25.4 / -29.0 (N13) | `World/Scenery/Village/@MeshInstance3D@1618 {box}` | prop base 0.59 m under the surface (58% of its 1.03 m height) |  |
| S3 | sunk | 20.8 / -36.6 (N12) | `World/Scenery/Village/@Node3D@1638 {retaining_wall}` | prop base 0.53 m under the surface (37% of its 1.43 m height) |  |
| S3 | sunk | 24.8 / -28.4 (N13) | `World/Scenery/Village/@MeshInstance3D@1616 {box}` | prop base 0.50 m under the surface (58% of its 0.86 m height) |  |
| S3 | sunk | -210.1 / 176.9 (G19) | `World/Scenery/Village/@Node3D@1784 {reeds}` | prop base 0.48 m under the surface (22% of its 2.16 m height) |  |
| S3 | sunk | 23.6 / -33.8 (N12) | `World/Scenery/Village/@Node3D@1636 {retaining_wall}` | prop base 0.47 m under the surface (33% of its 1.43 m height) |  |
| S3 | sunk | 17.9 / -39.4 (N12) | `World/Scenery/Village/@Node3D@1640 {retaining_wall}` | prop base 0.45 m under the surface (32% of its 1.43 m height) |  |
| S3 | sunk | 3.4 / 51.1 (N15) | `World/Scenery/Village/@Node3D@1485 {low_wall}` | prop base 0.43 m under the surface (85% of its 0.51 m height) |  |
| S3 | sunk | 38.0 / 10.4 (O14) | `World/Scenery/Village/@MeshInstance3D@1573 {box}` | prop base 0.43 m under the surface (61% of its 0.70 m height) |  |
| S3 | sunk | -205.3 / 177.6 (G19) | `World/Scenery/Village/@Node3D@1778 {reeds}` | prop base 0.42 m under the surface (23% of its 1.81 m height) |  |

... 93 more folded rows in the JSON (team/qa/raw/).

### Interiors (9)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S1 | prop_overlap | -16.2 / -6.9 (M13) | `World/Scenery/Village/Interior_store/Fixtures/SackPile9  x  World/Scenery/Village/Interior_store/Fixtures/DecorPlant20` | SackPile9 pokes 0.37 m into DecorPlant20 (40 sample vertices deeper than 10 cm) |  |
| S2 | unreachable | -4.5 / -20.6 (M13) | `marker:observatory_deck` | marker can't be reached on foot from the plaza (closest reachable floor inf m away, ; 2348 cells searched) |  |
| S2 | unreachable | -4.5 / -20.6 (M13) | `marker:observatory` | marker can't be reached on foot from the plaza (closest reachable floor inf m away, ; 2348 cells searched) |  |
| S2 | seat_marker | -8.8 / 31.2 (M15) | `marker:dining_seat_1` | dining_seat_1 (seat FurnChair59): the marker is inside the seat's footprint (the sit starts standing in the seat); marker - facing x 0.40 (where the hips land) misses the seat |  |
| S2 | seat_marker | -7.8 / 25.8 (M14) | `marker:dining_seat_2` | dining_seat_2 (seat FurnChair62): the marker is inside the seat's footprint (the sit starts standing in the seat); marker - facing x 0.40 (where the hips land) misses the seat |  |
| S3 | prop_overlap | 3.2 / 30.4 (N14) | `World/Scenery/Village/Interior_smithy/Fixtures/CounterSmith8  x  World/Scenery/Village/Interior_smithy/Fixtures/CaskStack16` | CounterSmith8 pokes 0.14 m into CaskStack16 (9 sample vertices deeper than 10 cm) |  |
| S3 | prop_in_collider | -16.2 / -7.6 (M13) | `World/Scenery/Village/Interior_store/Fixtures/SackPile9  x  World/Scenery/Village/Interior_store/Fixtures/DecorPlant20/@StaticBody3D@380/@CollisionShape3D@379` | SackPile9 (prop) sits more than 10 cm inside collider World/Scenery/Village/Interior_store/Fixtures/DecorPlant20/@StaticBody3D@380/@CollisionShape3D@379 |  |
| S3 | prop_in_collider | -16.3 / -7.0 (M13) | `World/Scenery/Village/Interior_store/Fixtures/DecorPlant20  x  World/Scenery/Village/Interior_store/Fixtures/SackPile9/@StaticBody3D@360/@CollisionShape3D@359` | DecorPlant20 (prop) sits more than 10 cm inside collider World/Scenery/Village/Interior_store/Fixtures/SackPile9/@StaticBody3D@360/@CollisionShape3D@359 |  |
| S3 | prop_in_collider | 6.0 / 33.6 (N15) | `World/Scenery/Village/Interior_smithy/Fixtures/Forge1  x  World/Scenery/Village/Interior_smithy/Fixtures/Bellows2/@StaticBody3D@1136/@CollisionShape3D@1135` | Forge1 (prop) sits more than 10 cm inside collider World/Scenery/Village/Interior_smithy/Fixtures/Bellows2/@StaticBody3D@1136/@CollisionShape3D@1135 |  |

### Systems: NPCs, events (7)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S1 | prop_overlap | -41.1 / -0.7 (L13) | `World/Scenery/Village/@Node3D@1174 {sack_pile}  x  World/Station_carpenter_yard_bench` | @Node3D@1174 {sack_pile} pokes 0.42 m into Station_carpenter_yard_bench (158 sample vertices deeper than 10 cm) |  |
| S1 | prop_overlap | -5.7 / 20.7 (M14) | `World/Scenery/Village/raised_bed_warm  x  World/Station_herb_garden_bench` | raised_bed_warm pokes 0.41 m into Station_herb_garden_bench (56 sample vertices deeper than 10 cm) |  |
| S1 | prop_overlap | 5.5 / 33.4 (N15) | `World/Scenery/Village/Interior_smithy/Fixtures/Forge1  x  World/Station_smithy_forge_forge` | Station_smithy_forge_forge pokes 0.35 m into Forge1 (95 sample vertices deeper than 10 cm) |  |
| S2 | npc_route_ledge | -19.4 / 41.8 (M15) | `NPCs/brann schedule: tavern_stool_1 -> hearth_warm` | brann's route tavern_stool_1 -> hearth_warm drops 0.79 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -17.5 / 42.2 (M15) | `NPCs/brann rain_schedule: tavern_stool_2 -> home_brann` | brann's route tavern_stool_2 -> home_brann drops 0.79 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S2 | npc_route_ledge | -19.4 / 41.8 (M15) | `NPCs/brann restday_schedule: tavern_stool_1 -> home_brann` | brann's route tavern_stool_1 -> home_brann drops 0.79 m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge) |  |
| S3 | prop_in_collider | 5.2 / 33.5 (N15) | `World/Station_smithy_forge_forge  x  World/Scenery/Village/Interior_smithy/Fixtures/Forge1/@StaticBody3D@1126/@CollisionShape3D@1125` | Station_smithy_forge_forge (prop) sits more than 10 cm inside collider World/Scenery/Village/Interior_smithy/Fixtures/Forge1/@StaticBody3D@1126/@CollisionShape3D@1125 |  |

### Content: nodes, bugs (51)

| sev | kind | x / z (cell) | object | detail | shot |
|---|---|---|---|---|---|
| S3 | scale_outlier | 310.2 / -239.2 (W6) | `Resources/Nodes/tree_elder_9` | tree_node 'tree_elder' h 30.71 m (15.99x the player); expected 6.00-24.00 m; 8 of this type outside |  |
| S3 | climb_only | -145.9 / 298.6 (I23) | `Resources/Nodes/flower_25` | node_forage sits on or beside climbable rock and can't be walked to (closest walkable floor 13.0 m away): fine once climbing ships; give it a walk-up if it's meant for everyone |  |
| S3 | scale_outlier | -261.7 / 216.3 (E20) | `Fishing/pool_8` | fishing_pool 'pool_8' r 3.25 m (1.69x the player); expected 1.00-2.80 m; 1 of this type outside |  |
| S3 | scale_outlier | 359.9 / 363.1 (Y25) | `Resources/Nodes/fiber_1` | forage_node 'fiber' h 1.32 m (0.69x the player); expected 0.12-1.10 m; 5 of this type outside |  |
| S3 | sunk | -205.4 / 132.3 (G18) | `Resources/Nodes/tree_elder_2` | node_tree base 0.58 m under the surface (2% of its 30.53 m height) |  |
| S3 | sunk | -206.1 / -361.9 (G2) | `Resources/Nodes/tree_elder_1` | node_tree base 0.56 m under the surface (2% of its 26.51 m height) |  |
| S3 | sunk | 234.6 / -199.8 (U7) | `Resources/Nodes/tree_elder_0` | node_tree base 0.56 m under the surface (2% of its 29.45 m height) |  |
| S3 | sunk | 285.0 / 223.9 (W21) | `Resources/Nodes/tree_elder_5` | node_tree base 0.52 m under the surface (2% of its 26.77 m height) |  |
| S3 | sunk | -119.9 / 349.9 (J25) | `Resources/Nodes/tree_elder_10` | node_tree base 0.51 m under the surface (2% of its 26.82 m height) |  |
| S3 | sunk | -350.0 / 100.7 (B17) | `Resources/Nodes/tree_oak_4` | node_tree base 0.50 m under the surface (3% of its 15.87 m height) |  |
| S3 | sunk | 310.2 / -239.2 (W6) | `Resources/Nodes/tree_elder_9` | node_tree base 0.50 m under the surface (2% of its 30.71 m height) |  |
| S3 | sunk | 326.9 / 314.1 (X24) | `Resources/Nodes/tree_oak_24` | node_tree base 0.50 m under the surface (3% of its 18.96 m height) |  |
| S3 | sunk | -22.5 / 146.7 (M18) | `Resources/Nodes/tree_oak_29` | node_tree base 0.49 m under the surface (3% of its 18.81 m height) |  |
| S3 | sunk | 311.7 / 265.2 (W22) | `Resources/Nodes/tree_oak_23` | node_tree base 0.48 m under the surface (3% of its 18.65 m height) |  |
| S3 | sunk | -273.9 / -215.6 (E7) | `Resources/Nodes/tree_oak_16` | node_tree base 0.48 m under the surface (3% of its 18.82 m height) |  |
| S3 | sunk | -78.5 / 350.8 (K25) | `Resources/Nodes/rare_woodcutting_1` | prop base 0.47 m under the surface (3% of its 17.81 m height) |  |
| S3 | sunk | 42.7 / -139.4 (O9) | `Resources/Nodes/tree_oak_9` | node_tree base 0.47 m under the surface (2% of its 19.01 m height) |  |
| S3 | sunk | -171.7 / 25.3 (H14) | `Resources/Nodes/tree_oak_18` | node_tree base 0.46 m under the surface (2% of its 18.68 m height) |  |
| S3 | sunk | -277.3 / 84.8 (E16) | `Resources/Nodes/tree_elder_4` | node_tree base 0.46 m under the surface (2% of its 30.28 m height) |  |
| S3 | sunk | -116.7 / 70.0 (J16) | `Resources/Nodes/tree_oak_21` | node_tree base 0.44 m under the surface (3% of its 17.55 m height) |  |
| S3 | sunk | 14.7 / -148.8 (N9) | `Resources/Nodes/tree_oak_15` | node_tree base 0.44 m under the surface (2% of its 18.95 m height) |  |
| S3 | sunk | -194.0 / 280.1 (G22) | `Resources/Nodes/tree_oak_8` | node_tree base 0.44 m under the surface (3% of its 17.14 m height) |  |
| S3 | sunk | -268.1 / -312.5 (E3) | `Resources/Nodes/tree_oak_19` | node_tree base 0.44 m under the surface (3% of its 17.15 m height) |  |
| S3 | sunk | -318.4 / 62.0 (C15) | `Resources/Nodes/tree_oak_11` | node_tree base 0.44 m under the surface (3% of its 16.96 m height) |  |
| S3 | sunk | -92.1 / 326.5 (K24) | `Resources/Nodes/tree_oak_13` | node_tree base 0.43 m under the surface (2% of its 18.77 m height) |  |

... 26 more folded rows in the JSON (team/qa/raw/).

### Housing (0)

No findings from these sweeps.

### Wardrobe (0)

No findings from these sweeps.

