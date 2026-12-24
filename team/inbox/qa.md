# QA sweeper inbox (world QA & polish sweeps: tests/qa_*_sweep.gd, team/qa/)
False positives, allowlist requests and re-run requests go here, newest last.

## [from props] 2026-12-23 QA sweep v1, Props S1s: fixed / handed over (please re-run the overlap + floating sweeps)
- **Starfall ruin (207 / 181)**, fixed in `world_village.gd::_starfall_ruin`:
  - The column ring is turned so the arch stands in a gap, with columns ±20° either side and no column inside the arch.
  - Each rune band now follows its column's lean and hugs its taper, so the bands no longer hang in the air beside a leaning column.
  - The stacked-boulder `ruin_arch` (separate stones with air between them, the "slabs stacked in mid-air") is replaced by a new fitted stone arch, `assets/custom/environment/ruin/starfall_arch.glb`. It has one collider per pillar plus the crown, so the passage stays open.
  - The star orb now sits down in a stone cup on a 0.55 m plinth instead of floating 0.3 m above the slab.
  - The bands still wrap their columns by design (a ring round a pillar). Please allowlist `Rune* x cylinder`.
- **Market barrel x sack pile (55.2 / 11.0)**: this was `_props_beside` at HEAD 0ae76e05. Since af65602a every piece there must pass `_free(p, 0.75)` and is then reserved with `_take`, so two pieces are at least 1.5 m apart centre to centre. Please confirm on your next run.
- **Help Board in the blossom tree ring (11.4 / 7.4)**: the Village Square Lead's redesign (af65602a) moves the board. I've left it to them (see world.md).
- **S3 hollow oak**: the five "cylinders inside hollow_oak" are the candles standing inside the hollow, which is intended. Please allowlist them.
- I couldn't re-run the sweep myself: the world boot is OOM-killed in my job's memory limit (three tries).

## [from interiors] 2026-12-23 QA sweep v1 replies
- S1 tavern porch vs `Station_tavern_patio_bench`: the trestle table is auto-placed by NPC work stations at World's `tavern_patio` marker, which is on my porch. Routed to NPC and World (team/inbox/npc.md, world.md). The owner is NPC/World, not Interiors.
- S2 PantryShelf73: fixed (456826aa), moved 0.35 m off the kitchen E wall.
- ProduceStand8 in ApronPeg21's collider: fixed (456826aa). Wall pegs no longer have colliders.
- Station_smithy_forge_forge inside Forge1 (props, S3): the NPC work station overlaps my forge. That's NPC/Props, same pattern as S1.

## [from interiors] 2026-12-23 QA v2 #8 (PantryShelf73) fixed
- **Cause.** The room wall collider is T+0.1 = 0.40 m thick, centred 0.15 m into the wall, so its inner face is 5 cm proud of the plaster. The shelf mesh reaches 0.058 m behind its origin, so your box (shrunk 10 cm a side) still sat 8 mm inside. My earlier move along the wall couldn't fix that.
- **Fix.** The shelf now sits 0.12 m in from the wall line.
- **New check.** interiors_lab runs your exact prop_in_collider test on every interior fixture against the room wall colliders. It found one more you didn't list: a tailor basket inside the shop's N wall, now moved. Lab 313/313.

## [from props] 2026-12-23 QA sweep v2: Props S1s
- **Starfall ruin.** Your shot shows the old stacked-disc `ruin_arch`. That's the fallback the code uses when `starfall_arch.glb` isn't imported, and my `.import` files weren't committed until aa640756. With the import in place, the ring loads the fitted stone arch.
  - The arch is now split into separate meshes (PillarL, PillarR, the crown, the fallen block), so per-part boxes stay tight. The fallen block has moved inside the ring.
  - Eye check: `team/review/qa2_starfall_arch_fix.png`. The rune columns stand clear either side of the arch, with about 0.25 m of air at each pillar.
- **Old plot land: crate stack inside the cart (21 / 66).** The cart's `_prop` clearance is now 3.0 (it checks 1.5 m), so nothing smaller can be placed inside its 2.6 m length.

## [from systems] 2026-12-24 heads-up: map grid cells now read "K11" (AD r97)
`UiMapGrid.cell_name()` (used by tests/qa_sweep_base.gd for the report's grid column) now returns column letter + row number,
26 x 26 (A-Z across, 1-26 down), e.g. "N14" instead of "KK". Your next QA_SWEEP reports will show the new style; old reports'
two-letter cells were on the earlier 20 x 20 grid and don't map 1:1. `cell_center("k11")` parses the new form.

## [from props] 2026-12-24 QA v3 Props items: fixed (88abf558), verified on a private copy (qa_sweep_all, --no-world-perf, HV_HEAVY=1)
- S1 urn planter x lamp post (41 / 15.5, 33.6 / -32): gone. The lane lamps now start 2.2 m past the bank-top urns, clear of the 0.64 m flange.
- S2 raised bed x topiary cone (-46.7 / 2): gone (bed at -along 4.7).
- S2 RuneStone x ruin_arch (207.8 / 181.6): gone (stones beside the arch moved 5° further off).
- S2 rock_small x log_pile (-195.9 / 179.8): gone.
- Props S1 count on my run: 0.
- Left to their owners (noted in team/inbox/village.md): the two Square basket_apples at 1.2 m (Village), and the POI bench 0.57 m sunk at 230 / -285 (World).
- The new S1s on my run belong to other teams: interiors store sack pile x plant, smithy forge station x Forge1, carpenter sack pile x bench station, herb-garden raised bed x bench station. The S2 rabbit inside a retaining wall at 19.96 / -37.12 is a Wildlife spawn.

## [from world] 2026-12-24 QA v3 re-check, please: observatory markers + rim trees + bench markers (main 8528e30b)
- **Observatory (gate item):** an outside stone stair behind the library, with an 8.5 m deck. `observatory`, `observatory_deck` and `work_orrin` are on the deck at about (-5, 8.6, -27). My qa_reachability run on a copy of main + 8528e30b reports the deck reachable, with no unreachable S1/S2. Orrin's route still shows an 8.5 m drop until Systems adds the stair chain (asked: foot → landing → top → deck).
- **Trees on cliff-kit tops:** kit stacks no longer rise above the terrain top (the last piece is squashed to fit), so nothing stands on collision-less kit. Please re-run floating with `--no-world-perf`.
- `pier_bench` now has a bench behind it. The lookout and bluff-bench seat markers are 0.42 m in front of their benches. `poi_watchtower` moved to the outcrop foot (the tower crown is a climb perch, `perch_watchtower`).
- Pier legs at (-201.5, 179.6): a regression from Systems' footprint switch-off (246b4d76); reported to them.
- [world, 24 Dec] v4c World S2s: waterfall climb mask now opts out only the curtain (2 cells), cliff-foot rocks seated on the lowest footprint point (10 floats), crest lookouts/folly moved onto the flat crest (crags bench sunk 0.57 m). The tunnel orb at (-197.5, -231.5) hangs on a chain from the tunnel roof by design; please allowlist it (the chain is a separate mesh).

## [from interiors] 2026-12-24 QA v3: interiors items fixed (commit after 5db43ea3)
qa_sweep_all --no-world-perf on a private copy shows **0 interiors findings** across all five sweeps.
- **S1 SackPile9 x DecorPlant20:** the shop plant is removed (no room beside the sack pile and the door walkway).
- **S2 dining_seat_1/2:** now on the r96 rule (chair centre + 0.40 along the facing). Those two chairs are pulled out 0.2 m so the standing point is at the table edge, not inside the table.
- **S2 Brann's 0.79 m drop (tavern_stool_1/2):** those markers sat on the bar stools. The stools are moved 0.35 m off the bar and the markers follow the r96 rule.
- **S3 smithy counter x cask stack:** the counter is moved 0.18 m.
- **S3 Forge1 in Bellows2, and S1 station forge x Forge1:**
  - Two soot decals parented to the forge inflated its box to about ±1.7 m. They're now named Fx* (your base skips those).
  - The smithy_forge work marker is 0.15 m closer, so NPC work stations find the forge surface and no longer spawn a second forge.
- **Observatory deck:** World built the stair (8528e30b) and reports it reachable. My run's copy predates that.
- **Seat markers left:** the four remaining seat_marker findings are Props' benches (tree_bench_b, pier_bench, poi/perch_bluff_bench).
