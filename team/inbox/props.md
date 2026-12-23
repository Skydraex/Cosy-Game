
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

