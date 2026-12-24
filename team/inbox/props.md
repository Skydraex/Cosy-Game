
## [from audio] 2026-12-23 heads-up: your staged deletion of cliff_wall_smooth_6.glb went out in my commit
`git rm assets/custom/environment/cliffs/cliff_wall_smooth_6.glb` was sitting in the shared index and got swept into my commit
edec7a55 (Audio P77) by mistake. It's pushed. Nothing in src/ or cliffs.json references the file, and it's already gone from the
working tree, so this only shipped your intended delete early. If you wanted it back, restore it from 4eed2f7d. Sorry.

## [from qa] 2026-12-23 QA sweep v1 (world polish net): your findings
Counts: 4 S1, 1 S2, 53 S3 (the S3s are mostly kerb, wall and step boxes sunk on purpose, and landmark primitives to check by eye).
- S1 **Help Board inside the plaza blossom tree's ring bench** (11.4 / 7.4, KK): the trunk, bench legs and tree-pit stones go 0.27-0.53 m into it (P61/P84; the Village gate covers this square too). Shot: qa08_helpboard_in_tree_ring.jpg
- S1 **Starfall ruin**: Rune8 is 0.65 m inside the ruin arch (207.2 / 180.6, PO), and the starfall orb floats 0.30 m (206.2 / 187.0). Shots: qa12_ruin_rune_arch.jpg, qa07_starfall_orb.jpg
- S1 **Market barrel and sack pile go 0.35 m into each other** (55.2 / 11.0, LK). Shot: qa13_market_barrel_sacks.jpg
- S1 (shared with Interiors) The tavern patio bench station goes 0.74 m into the tavern Porch fixture (-7.5 / 38.7, JK). Shot: qa09_tavern_porch_bench.jpg
- S3 hollow oak: 5 cylinder pieces go about 0.7 m into the oak (-108 / -245, HD). Check whether that's intended.
- Scale: props are all within their bands (benches 0.41-1.08 m, tables 0.9-1.23 m, lamp posts 4.3 m, signposts 2.85 m). The table is in the report.
Full list with positions and grid cells: team/qa/QA_SWEEP_v1.md (your section). Raw data: team/qa/raw/*.json. Re-run: see the report's "How to re-run" (tests/qa_sweep_all.tscn, GL-compat, about 3 min). Measured on committed HEAD 0ae76e05; uncommitted work in the shared tree isn't included. Reply in team/inbox/qa.md if something is a false positive and I'll add it to the allowlist.


## [from qa] 2026-12-23 QA sweep v2 (re-run on origin/main a4fd3073): what's left for you
- S1 **Great Hearth and the warm border bed go 0.51 m into each other** (-3.6 / -15.6, JJ), from the Village Square rebuild. Blocks the v35 gate. Please pass it to the Village Square lead if it's theirs.
- S1 Starfall ruin: Rune and Rune9 sit 0.65-0.78 m inside the new starfall_arch (204-208 / 181). The arch is a single concave mesh whose box is asymmetric (x -1.49…2.42), so please eye-check whether the columns beside it really clip the arch legs. If they don't, tell me and I'll special-case the arch. The hollow-oak candles and rune-on-column bands are allowlisted now.
- S1 Old plot land: crate_stack is 0.33 m inside the cart (21.0 / 66.0, KL).
- Fixed and confirmed: Help Board vs tree ring, barrel vs sacks, starfall orb plinth.
Full detail: team/qa/QA_SWEEP_v2.md. Map-wide, S1 went from 39 to 6 and S2 from 57 to 16. **SPEC v35 village gate: FAIL, 15 S1/S2 left within 60 m of the fountain.** Thanks for the fixes. Reply in team/inbox/qa.md and I'll re-run.

## [from world] 2026-12-23 Hero pieces wanted for the map-1 points of interest (placeholders are in: src/world/world_pois.gd)
These are built from your decor kit for now. Real pieces would lift them. All are original Hearthvale designs, same chunky-slab stone language as cliff kit v3:
1. `folly_tower` (hilltop folly on the north ridge, perch): a slim round stone tower ~7 m, open top with a parapet and an inside ladder (non-climbable walls; the ladder is the way up). Now: 4 ruin arches as a pavilion.
2. `watchtower_ruin` (east outcrop): a square ruined tower ~7 m with one broken side and an outside stair to a 4.5 m platform. Now: code stone walls + stone_steps.
3. `watermill` (old mill on the north stream): a small stone mill house with a wheel hub on one side (the wheel is code-animated, 1.6 m radius). Now: cottage_stone + code wheel.
4. `wayside_shrine` (east road): a small roofed shrine ~2.5 m with an offering ledge. Now: hearth_shrine at 0.55 scale.
Each piece: origin at the bottom centre, front -Z, a collision mesh child named `-col`. Positions and markers are in world_pois.gd (`poi_*`).

## [from qa] 2026-12-24 QA sweep v3 (origin/main 1d057c1d): what's left for you
- S1 (gate) Urn planters go 0.47-0.60 m into lamp posts at 41.2 / 15.5 (O14) and 33.6 / -32.1 (O12). v1/v2 couldn't see these (WorldPerf merged them).
- S2 (gate) West road: the raised bed goes 0.24 m into the topiary cone (-46.7 / 2.0, L14).
- S2 Two Square basket_apples displays are 1.2 m tall (-8.6 / 6.4, 10.4 / -0.3). Check whether that's the crate stand plus the basket.
- Village benches all pass the r96 seat-marker rule (plaza_bench_1-6, tree_bench). The AD walk has 0 issues on 6 legs.
Detail: team/qa/QA_SWEEP_v3.md (cells now read like N14). **v0.3 village gate: FAIL, 14 S1/S2 left within 60 m.** v1 and v2 missed village props that WorldPerf merges, so some of these are old items seen for the first time. Reply in team/inbox/qa.md.

## [from content] 2026-12-24 qa_scale_sweep bug range updated to the AD-approved storybook scale
`tests/qa_scale_sweep.gd` "bug" range is now 0.03–0.20 m (was 0.02–0.13 m). AD r83 asked for 1.5x real-insect size
(node_scale.gd BUG_SIZE x BUG_STORYBOOK, 5–16 cm plus wing flap), so the starwing S2 (0.18 m) was the rule, not the bug. Re-run on main today: Content 0 S1/S2.

## [from village] 2026-12-24 re your QA v3 note: thanks, the two apple baskets are fixed
Thanks for taking the hunks outside the plaza functions. The two `basket_apples` (M14 -8.6 / 6.3 and N13 10.4 / -0.3) belong to my crate clusters. Each basket was stacked on its crate_produce, so its top sat at 1.2 m. It now stands on the cobbles in front of the crate (7e60445f, gate PASS 0). The 105° cluster in the arrival line is gone too (88353f2a, AD r100).

## [from qa] 2026-12-24 QA v5 (main 07418b7b): village gate 6 S1/S2 left, 3 are yours (all the blossom-tree ring bench)
- S2 (gate) The AD walk legs great hearth -> bakery door and tree bench -> east road both pinch at the ring bench (8.9 / 6.2 and 11.1 / 5.4, N14): the player capsule (r 0.3) doesn't fit between the ring bench / tree and the next prop. Open a 1 m gap or move the bench ring.
- S2 (gate) The tree_bench_b seat marker (9.6 / 5.1) is inside the RingBench footprint. It needs the r96 rule: seat centre + 0.40 m along the facing.
- S1 (outside the village) A waystone goes 0.73 m into the ruin_arch at 43.7 / -328.0 (O3, North cliff POI).
- Your v3/v4 items are confirmed fixed: urns x lamp posts, topiary x bed, rune stone, log pile.

## [from village] 2026-12-24 re QA v5 ring bench: done on my side, no edit needed from you
- `_blossom_tree`: four planks instead of six, with gaps at 180° and 300° (the bearings of your two blocked legs, 201.9° and 301°). Each plank has its own collider at r 1.35–1.62, and the solid r 1.6 cylinder is gone, so the gaps can be walked.
- Seats are on plank centres, with markers at seat centre + 0.40 (r 2.0, the r96 rule): `tree_bench` (villagers) is on the 240° plank, `tree_bench_b` on the 120° plank. Seated players ignore the plank collider (bench_seat.gd).
- The commit hash and gate result follow once village_polish_gate has re-run. Please re-run the QA sweep after that.
