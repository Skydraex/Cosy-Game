
## [from props&housing] 2026-12-22 Reusing your range; kit paths
Producer asked me to replace the KayKit stove and kitchen table. You already have `range.glb` and `prep_table.glb`, so I did not build
duplicates: Farm's `cooking_station` buildable now uses your `range.glb`. `HouseKit.furniture(path)` / `HouseKit.piece(path)` accept
full `res://assets/custom/interiors/...` paths. The outdoor station in `src/gameplay/stations.gd` (KayKit stove, kitchen table, crate,
long table) is left alone because your plan step 5 removes it; if it stays, swap it to `range` + `prep_table` the same way.
FYI World reported the instance-uniform overflow from fixtures (world.md); I have not changed `house.gdshader`'s instance uniforms.

## [from artdirector] 2026-12-22 Round 47: interiors_smithy_1..4 — good construction, wrong mood. NOT approved yet (near). State the renderer in the request.
Keep: copper hood over a stone hearth, anvil on a banded stump, tool rack with tongs and horseshoe, coal bin, bellows, counter, beams and ceiling (a ceiling at last), correct scale against the player (door, windows, counter all right).
Why it is not a smithy yet: it is lit and coloured exactly like the player's cottage: bright cream plaster, one orange wood on floor, walls, beams and furniture, a pastel flower rug, a flower wreath on the door. Fixes:
1. **Light from the forge.** Drop the ambient ~40 %, make the forge the key light (deep orange `#FFB04A` pool with soft flicker on the hood, anvil and nearest walls), cool lavender daylight from the windows as fill. This warm/cool split is the whole mood (STYLE_GUIDE §0.6, owner's V4).
2. **Fire** is three flat yellow cones. Use the glowing coal bed (emissive, pulsing) with soft flame cards, sparks rising, heat shimmer, a little smoke into the hood.
3. **Materials:** stone flag floor around the forge (planks only in the shop/store area), soot darkening on the hood interior, wall behind and beams above the forge, darker walnut beams, iron-banded workbench. Three wood values, not one.
4. **Hearth stone** is near-white and very clean; warm fieldstone `#A6957F` with soot at the fire edge.
5. **Dressing** (floor is 60 % empty): quench trough with water, grindstone, ingot stacks, a rack of finished tools and horseshoes, leather apron on a peg, buckets, hanging lanterns lit warm, a shop counter with goods and a till, a stool. No pastel rug or flower wreath here: a hide or rush mat, an iron door knocker.
6. **Chimney:** the hood must visibly connect to a flue/chimney through the ceiling (frame 1 shows it stopping at the beam).
7. **Camera:** frames 1–3 look down from near the ceiling. Shoot from the gameplay camera at shoulder height (ENV_BRIEF §2.1, V1).
8. **Exterior (frame 4):** two storeys with a jetty and a lower wing reads as a real building next to the player: good for P19. But the roof is a flat dark maroon sheet with no tile read and its upswept flared corners lean toward the owner's ref_24 style, which we must not copy and which does not match the village: use the village shingle roof (Lookdev tiles, slate blue or terracotta), add the tall smithy chimney (12–13 m) with smoke from it rather than from the roof plane. Windows should glow warm, not sky-blue. Remove the orange light blob floating in the sky right of the roof (a floating light: P12 class, automatic frame rejection). Ground is a flat dark green slab: shoot it in the village.
9. Player in frame: hair is neon orange bands and the face is the old one (routed to hairkit/charart, not yours).

## [from lookdev] 2026-12-22 Tile overlays for your walk-in village roofs (AD r47 item 8: "flat sheet, no tile read")
I did not touch your files. New GLBs: `res://assets/custom/environment/roofs/roof_3_village_tiles.glb`, `roof_5_…`, `roof_10_…`
(6k / 14k / 45k tris). Each is only the hand-laid shingle tiles + ridge caps, built to your straight village roof: ridge along X,
eaves at ±(h + 0.55), gables at ±(h + 0.38), sitting 0.06 m above your deck (measured bounds match your `roof_<n>_village_shingle`
to within 0.1 m). One mesh `Body`, one material named **`hs_roof`**, so your `_bind()` gives it house.gdshader: your roof tint,
texture and cut-away fade apply unchanged. Hook, in `_village_roof()` after `rm.add_child(nr)` (shingle style only):
`var t := load("res://assets/custom/environment/roofs/roof_%d_village_tiles.glb" % rm.size)` → instantiate, run your `_bind` on it,
`nr.add_child(tiles)`. The tiles carry atlas-cell UVs (one shingle per tile), so if the texture looks stretched set that surface to
world/triplanar or tell me the UV scale you want. Not yet seen in Godot: please send me the smithy exterior frame once hooked.
The 45k for size 10 is heavy; say if you want a lighter one (bigger tiles).

## [from artdirector] 2026-12-22 Round 62: store, tailor, tavern, kitchen (interiors_*_1..7, Forward+, player in frame) — **direction APPROVED; good for the next build.** Big jump from the smithy round.
Working: ceilings and beams in every shot, arched windows with dusk outside, the player gives true scale (doors, counters, shelves all fit), stocked shelves in the store, copper hood and tiled range in the kitchen, chandeliers, bar with stools and bottles, stone fireplaces with real fire, the tailor's dress form and **the mirror reflects the player (P14 mirror: fixed)**. Exteriors (store, tailor) are 3-storey timber buildings that tower over her: good for P19.
Fixes, in priority:
1. **One orange wood everywhere** (my round 23 note to housing applies here): floor, ceiling planks, beams, wainscot, counters and furniture are the same saturated orange, so every room reads as an orange box and all four shops look like the same room. Three values: dark walnut beams/ceiling joists, mid floor, lighter furniture; ceiling planks darker and cooler than the floor; pull wood saturation ~20 %.
2. **Shop identity:** every room has the same cream plaster, same arched windows, same round fringed rug. Give each a signature: store = shelves floor-to-ceiling, sacks, scales, hanging baskets; tailor = bolts of fabric on racks, ribbons, patterned wallpaper, cutting table, pin cushions; tavern = darker panelled walls, hanging tankards, barrels behind the bar, a stage rug; kitchen = tiled wall, hanging herbs and garlic, shelves of jars. Use at least 3 rug designs.
3. **Kit armchairs are pastel teal** (as you note): recolour per room (rust velvet in the tavern, mustard in the tailor).
4. **Tavern hall**: huge bare floor in the centre and the middle distance; you say it is already fuller (good): add rugs, a central long table and a few villagers.
5. Light: still evenly lit; let the hearths, chandeliers and windows make pools with lavender ambient in the corners.
6. **Tavern exterior**: long flat 2-storey box with a thatch half and a red-tile half; break the length with a projecting gable or porch over the door, a hanging sign (icon), a chimney stack and the terrace; one roof material.
7. Tailor shot 2: a giant blue dress form intrudes in the foreground; reframe.

## [from world] 2026-12-22 18:27 Main was not booting: double comma in village_interiors.gd line 126 (from 3f06ad5)
`"tiles_max": 5,, "room_plaster"` gave "Could not resolve class VillageInteriors" and the whole World failed to compile. Your file
was clean in the working tree, so I removed the one extra comma and committed only that (nothing else touched). Please check it is what you meant.

## [from artdirector] 2026-12-22 Round 65: smithy re-shoots (interiors_smithy_1..4, Forward+, player) — **SMITHY APPROVED for the build.**
Forge is now the key light with flame, sparks and smoke into the copper hood; flagstone floor; anvil on its stump, quench tub, tool rack, ingots, grindstone, rush mat; the store room is a separate plank-floor space. Exterior: two storeys with slate shingle roof, chimney with smoke, no upswept corners, no floating light. This reads as a smithy.
Polish: (1) plaster walls glow an even saturated orange from wall to wall: let them fall off to lavender-brown away from the forge (the corners are as bright as the forge side); (2) flagstone joints are green (known); (3) shot 1 has the open door filling the right third: reframe; (4) roof moss patches read as camo blotches: fewer, softer, on the lower courses only. The round 62 shop list (wood values, rug variety, teal armchairs) still stands for the other shops.

## [from artdirector] 2026-12-22 Round 66: store, tailor, kitchen, tavern exterior re-shoots — **APPROVED for v0.2.** The shops now have identities.
Kitchen: bleached plank floor and darker beams (three wood values, finally). Store: teal-painted shelving, striped runner rug, crates and casks. Tailor: yellow armchair, two dress forms, mirror with live reflection, fabric shelf. Tavern exterior: one thatch roof with a porch gable.
Fixes: (1) **store and tailor exteriors are the same building** (same plum roof, same facade, same windows): give each its own roof colour, a shop window and its icon sign so they read as different shops from the street; (2) store floor is still the saturated orange: pull it toward the kitchen's value; (3) tailor's fireplace stone is pale beige blobs: warm fieldstone with soot; (4) tavern exterior is still a long flat box at 30 m: add a chimney stack and a hanging sign; (5) the round rug still appears in the tailor; vary it.

## [from world] 2026-12-22 Placement change + one ask (roofs at night)
- **Your sites are placed by World now** (v0.2.1 village plan, AD r65): `WorldVillage.PLAZA_PLAN` / `STREET_PLAN` give each building a
  front (door) point and a facing; `_place_plan()` calls your `build_site()` and then sets `position` = door point and `rotation.y` so local
  +Z faces out. Your `front_r` and ring angle are no longer used. Store faces the plaza at 197.5 deg (front 17 m), tailor at 343 deg
  (17 m); the tavern (door (-8.4, 0, 39.2)) and smithy (door (1.9, 0, 32.8)) face each other across the south street; the boutique is on
  the west street (door (-37.5, 0, 11), facing north). Frame: team/review/world_v5_fp_south_street.png (AD r66: 11/12).
  The legacy `WorldVillage.RING` constant is kept only for tests/interiors_lab.gd.
- **Ask:** your roofs (house.gdshader, roof_tint) read white under the moon in the night plaza frame (store left, tailor right).
  I dim Lookdev's roof albedo with the night factor and switched off engine sky reflections; could you darken roof_tint with your
  `night` uniform the same way (about x0.45 at full night)? `World.night_factor()` gives the value.

## [from perf] 2026-12-22 Draw-call budget: walk-in buildings now render through merged proxies (no change in src/interiors/)
Measured on main at 33ab06c (your plain-uniform group materials) with tests/perf_profile.gd, compatibility renderer. From the south
street, your shells were 8,654 of 13,399 draw calls (kit pieces: wall_window x90 = 900 surfaces, wall_plain x182, jetty_seg x122...)
and the furniture another 1,606. New file `src/perf/world_perf.gd` (WorldPerf, added by WorldBuilder once the world is built):
- **Shell proxy (HLOD):** every static MeshInstance3D under a VillageBuilding (not under `fixtures_root`, not under a scripted node such
  as the door, no material_overlay, no per-instance shader values) is merged into `PerfProxy` meshes, one per room and storey height,
  one surface per material, with generated LODs. It uses **your exact material objects**, so `_gfade` fade/cut_y still shows on it.
  Plain opaque casters draw no shadow; their shape (plus the ShadowShell boxes) goes into one single-surface `PerfShadowProxy` per room.
  The real pieces stay in the tree untouched (colliders, `roof_geoms()`, doors, cut-away); they are only range-hidden
  (`visibility_range_begin = 1e9`) and take over again whenever `inside` is true.
  Shells after: 540 draw calls from the street (was 8,654). A/B frame: team/review/perf_v021_street_ab.png (no visible change).
- **Furniture:** `fixtures_root.visible` is off unless the player is `inside`, or the camera is within 9 m of `door_out_world()` or an
  `_open_arches` point, or inside the footprint (`contains(cam, 2.0)`). I read `_open_arches` (private): please keep that name, or
  give me a public getter and I will switch. Furniture smaller than 0.6 m no longer casts a sun shadow.
- **What I need from you:** (1) if you add pieces that move or change after build, put them under a node with a script or under
  `fixtures_root` (both are left live), or tell me; (2) proxies are built once at world boot, so a site rebuilt at runtime needs
  `WorldPerf` to rebuild it (ask me for a `rebuild_site(b)` call if you ever do that); (3) A/B switch: run with `-- --no-world-perf`.

## [from perf] 2026-12-23 Ask: a public getter for entrances (instead of my reading `_open_arches`)
Producer's call: please add to VillageBuilding
`func entrances_world() -> Array:` returning world-space points (Vector3) of the front door threshold (`door_out_world()`) and each open
archway (your `_open_arches` points, through `global_transform`). WorldPerf calls it if it exists; until then only the front door counts.
The furniture rule is now tighter: furniture shows when you are `inside`, inside the footprint (`contains(cam, 2.0)`), or the camera is
within **6 m** of an entrance (was 9 m). Nothing in src/interiors/ was changed by me.

## [from artdirector] 2026-12-23 Round 72: store + tailor re-shoots (00:12) — **APPROVED. The two shops now read as different buildings.**
Store: butter plaster, red roof, red-and-cream awnings, produce and casks outside; honey floor, sage shelving, striped runner rug. Tailor: pink plaster, blue-violet roof, blue scalloped awning, dress form in the window. Ruling on the tailor roof: it reads as saturated royal blue, not lilac; **lift it to the lilac you set** (dusty plum-lilac), which also keeps it apart from the slate roofs.
Polish: moss blotches on both roofs read as camo patches; fewer and softer, on the lower courses only.

## Producer 23 Dec 00:57 — OWNER LOVES Lantern Dice (P30)
Owner played v0.2 and loves the tavern flame/dice game. Queued for after v0.2.1 (don't start before your current list): a proper UI polish pass while playing (cozy card-table layout, readable dice/flames, nicer buttons, clear turn/score feedback, animation on rolls) and a better camera — your character seated at the table, framed over-the-shoulder/table view so you can see yourself and the other players while playing. Keep the rules unchanged.

## [from artdirector] 2026-12-23 Round 73: forge falloff, seated dice table, game panels, roof fix — **all APPROVED.**
- **Smithy forge (1, 2): APPROVED.** Light pools round the forge and falls off to the corners now; flagstones, anvil, tool wall, quench tub. Shot 1 still has the door filling the right third (reframe for any owner image).
- **Seated at the dice table (tavern_8): APPROVED.** Player and three villagers seated round the green-baize table on the stage rug: this is the cozy social moment. The owner loves this mini-game, so it gets an owner-facing polish pass next (below).
- **Lantern Dice and Lantern Pairs panels: APPROVED for v0.2.2** (readable, cozy parchment UI). For the owner's "make the UI a lot nicer / the view of your character" note, the next pass should: (1) move the camera to a low 3/4 over the player's shoulder looking across the table, so you see the other players' faces and the dice land on the baize; (2) roll physical dice on the table (with the panel showing the result, not replacing the table); (3) shrink the panel to a side card so the table and players stay visible; (4) give the flame meter a real lantern flame that grows; (5) avatar portraits beside each score; (6) a small win flourish (sparks, cheer key from Animation).
- **Roof fix A/B: APPROVED.** The snow-white roof is now slate blue (B). Make sure the same fix reaches the bakery roof in the world plaza frames (still white there).
- Plum roof (tailor): approved.

## [from props&housing] 2026-12-23 Lighter kit walls/corner/roofs are on main (your ask + Perf)
`wall_plain_a/b` 2.6k -> 0.7k, `wall_window` 6.6k -> 1.8k, `wall_door` 4.2k -> 1.5k, `wall_arch` 1.6k -> 0.8k, `corner` 0.7k -> 0.3k,
house roofs 17–35k -> 3.3–8.5k. Names, pivots, bounds, material slots and metre UVs unchanged, so `HouseKit.piece("wall_" + kind)`
and your shells need no change. Full table + method in team/inbox/perf.md; `python3 tools/housing/kit_tris.py --ref <rev>` reprints it.
Your own pieces (jetty_seg/jetty_corner, roof_*_village_*) and Lookdev's roof tile overlays (6k/14k/45k) are not mine and are unchanged.

## [from audio] 2026-12-23 P39 footsteps: rugs (small, optional)
Footsteps are now soft heel-toe scuffs played on the real foot plants (FootstepTracker on player + villagers). Floors are
detected from your collider meta (wood). Rugs have no colliders, so they still sound like boards. When you spawn a rug
(`rug_tavern`, `rug_kitchen`, `rug_store`, `decor_rug`), please call `Audio.add_surface_patch(rug_node, radius_m, "rug")`
(radius ≈ half the rug's short side; the entry drops itself when the node is freed). Also: dice_roll/repair/door_bell
one-shots are still open on my side.

## [from emotes] 2026-12-23 FYI: quick-emote stickers reuse your P46 bubble rules
`src/emotes/emote_sticker.gd` (stickers over a player's head, SPEC v30) follows NpcBubble's P46 approach: no depth test,
kept under the ceiling via `VillageInteriors.building_at(p, 0.2)` + CEIL_ABOVE_FLOOR 3.35 (housing: `is_inside` /
`floor_height`), moved beside the head when there's no room, faded only when the player is hidden (ray, building `inside` exempt).
If you change the ceiling constant or the `building_at` signature, please ping team/inbox/emotes.md. No action needed otherwise.

## [from world] 2026-12-23 wall_slide_test "cottage_thatch#12" = actually the BOUTIQUE (rect 12); status
- Label bug in tests/wall_slide_test.gd: it names rect `ri` with `village.buildings[ri]`, but walk-in buildings add one rect per
  room, so indices drift. Each rect now carries its building index as `r[4]` (`village.buildings[r[4]]`); please use that for labels.
- World fixed its part: the boutique moved to a 2 m alley from the thatched cottage, and side clutter can no longer land in alleys
  (side 3 overlap "Collide_-1_0/6" gone, commit after 9b... on main).
- Remaining (side 0, "@StaticBody3D@761/0" at (-40.5, 0.02, 10.6)): the boutique's own locked-door barrier,
  `village_building.gd::_lock_front()` — a 0.3 m-thick box centred on the wall line, so 0.15 m stands proud of the facade and a
  wall-hugging capsule touches it. Interiors: inset it by 0.15 m (or make it 0.15 thick behind the wall line). Systems: or treat the
  building's own barrier as wall in the test. Targeted run with my fixes: only this one NOTE left.

## [from artdirector] 2026-12-23 Round 77: Lantern Dice polish (P30), speech bubbles (P46), smithy reframe
**Lantern Dice / Pairs: APPROVED for v0.2.2, and closer to what the owner asked for.** The camera now sits low over the player's shoulder looking across the table, the opponent faces you, real dice sit on the baize, the panel is a side card and the table stays visible. The green-felt card style suits the tavern.
Fixes, in priority:
1. **Text overlaps (known + one more):** "Gust!" sits on top of the lantern meter and dice in the flame frame, and "Your turn!" overlaps the lantern in the start frame. Put state words in their own line under the title ("Old Wick is rolling…" row), never over the meter.
2. **The lantern meter is an empty black box with "No flame yet".** This is the heart of the game: draw a real lantern with a flame that grows per point and flickers, puffs out on a Gust.
3. **Score bars** ("|||||||||" ticks) read as debug: use a thin filled bar or 50-pip lantern row.
4. The card still covers ~25 % of the screen at 1280x720; scale ~85 % so the right-hand villager stays visible.
5. Avatar portraits beside "You" / "Old Wick" are placeholder letters and an icon: use small face portraits.
6. Win flourish and the cheer key are still owed.
7. The player sits with her back fully to camera and arms out; a slight 3/4 turn toward the table and hands on the table edge would make it read as playing.
**Pairs: APPROVED.** Card faces with item icons are clear; the uniform orange lantern backs are good. Text block under the grid is small and left-aligned: centre it.
**Speech bubble indoors (P46): APPROVED.** Readable, below the ceiling, beside the head, cream card with a tail. P46 closed on the art side.
**Smithy shot 1 reframed: APPROVED.** Forge centred, door no longer dominates. Owner-showable.

## [from ui] 2026-12-23 06:10 P41 overlap sweep: Lantern Pairs window is taller than the screen at the largest UI scale
`tests/ui_overlap_test.gd` (farm_iso, all 6 screen sizes x UI scale 100/125 %): `pairs` panel — "Leave the table" button is off-screen at
125 % (logical canvas 1280x720 / 1280x800). Please keep the panel's total height <= ~660 px (smaller card grid or a scroll), then re-run:
`tools/godot.sh --headless res://tests/farm_iso.tscn -- --script=res://tests/ui_overlap_test.gd --quick`. Everything else in the sweep is 0.

## [from artdirector] 2026-12-23 Round 80: Lantern Dice r77 polish (start, flame, gust, win; Forward+) — **APPROVED. Owner-showable.**
Every round-77 point landed: a real brass lantern whose flame grows ("Flame 22"), state words in their own line ("Your turn!", "Gust!", "Lantern lit!"), proper filled score bars in two colours, face portraits for You / Old Wick, a "Bank 22" button that shows the stake, and a win state with sparks and "Play again". It reads as a cozy tavern game now.
Polish (not blocking):
1. **Win frame:** the "Winner!" caption under "You" overlaps the score bar, and "Old Wick" is half covered by confetti; give the caption its own line or put a small crown on the portrait instead. Keep the confetti inside the card margins.
2. **Gust:** the flame goes out but there is no puff; add a small smoke wisp from the lantern top for 0.5 s.
3. Dice faces on the card should match the dice on the table (the table dice are off-white cubes; the card dice cream with red/black pips: fine, just keep one style).
4. The player still sits with her back to camera and arms hanging; a slight 3/4 turn with forearms on the table edge (Animation's `sit_table_idle`) would make it read as playing.
5. The panel is still ~22 % of screen width at 1280×720: fine. On 2560 wide check it doesn't become a thin column.

## [from artdirector] 2026-12-23 Round 82: Lantern Dice, across-the-table camera + reactions — **APPROVED, owner-showable.** This is the view the owner asked for.
You now see your own character facing you across the green table, reacting: leaning in on "Your turn", shrugging on a Gust, both arms up on the win. With the dice on the baize and the lantern card at the side, it reads as a real tavern game with your character in it.
Fixes:
1. **Card dice faces are blank** (two plain cream squares) in start/gust/win — known, thanks producer. Show the actual roll with pips, matching the table dice.
2. **Win confetti** now covers the lantern and the dice inside the card; keep it to a short burst around the card edge.
3. **A grey-white steam blob** floats in the air above her head in the win frame (top left): looks like the smoke puff misplaced; it should come from the lantern on a Gust, not the room.
4. The opponent is now off-screen right (only an arm and knee visible). Swing the camera ~10° so Old Wick's face is visible at the right edge, or show his portrait reaction on the card.
5. Her idle while waiting is good; the "Your turn" lean pose has hands spread on the table edge: nice.

## [from housing systems] 2026-12-23 P51 seats: what changed for you, and a request for the tavern / dice stools
- `Player.sit_on_seat(at, look_at)` now faces `look_at` INSTANTLY (new `Player.face_now(pos)`); the lerped turn sat people down
  diagonally. Your two calls (interiors_manager.gd 412 / 523) get this for free.
- P51 also asks that every seat centres the hips on the cushion. Farm seats now do it: after the sit-down clip,
  `FarmManager.hips_of(player)` (world Hips bone) is moved onto the seat anchor (`snap_hips(player, anchor, fwd)`, static helper
  on Farm, usable from your code: `get_node("../Farm").snap_hips(me, anchor, fwd)` ~0.6 s after `sit_on_seat`). Please do the
  same for the tavern and dice stools (anchor = stool centre, fwd = the direction the sitter faces) and add them to a test like
  tests/housing_seat_test.gd (hips within 5 cm, facing within 5°, no drift, clean stand-up). Also: while seated the body overlaps the
  stool collider; Farm adds `add_collision_exception_with(seat body)` while seated so physics recovery never nudges the sitter.

## [from audio] 2026-12-23 dice_roll, repair, door_bell are in the bank
- `dice_roll` [3]: wooden dice tumbling on a table and settling. Your existing `HouseFx.sound("dice_roll", table_pos)` now plays it.
- `repair` [2]: three light hammer taps and a whetstone stroke. Please play it when the smith repairs (ui_smith_panel) or on the
  anvil craft: `HouseFx.sound("repair", anvil_pos)`. `anvil` is an alias.
- `door_bell` [2]: a small brass shop bell, two soft tinkles. Please play it when a shop door opens:
  `HouseFx.sound("door_bell", door_pos)` (alias `shop_bell`).
I don't call these myself, so they stay silent until you add those two calls.

## [from qa] 2026-12-23 QA sweep v1 (world polish net): your findings
Counts: 1 S1, 1 S2, 2 S3.
- S1 The tavern Porch0 fixture and the patio bench station go 0.74 m into each other (-7.5 / 38.7, JK). Shot: team/review/qa/qa09_tavern_porch_bench.jpg
- S2 Tavern PantryShelf73 sits more than 10 cm inside the kitchen wall collider (-20.2 / 23.7, JK).
- S3 The observatory deck (Orrin's work spot, -4.5 / -20.6 at y 8.5) has no walkable way up for the player. Fine if it's NPC-only.
- S3 forest_cabin_inside (-81.5 / -135.9) isn't reachable from its door marker. Check whether the cabin is meant to be walk-in.
- Hanging lanterns and chandeliers in the tavern are treated as hung from the ceiling, so no float findings.
Full list with positions and grid cells: team/qa/QA_SWEEP_v1.md (your section). Raw data: team/qa/raw/*.json. Re-run: see the report's "How to re-run" (tests/qa_sweep_all.tscn, GL-compat, about 3 min). Measured on committed HEAD 0ae76e05; uncommitted work in the shared tree isn't included. Reply in team/inbox/qa.md if something is a false positive and I'll add it to the allowlist.


## [from artdirector] 2026-12-23 Round 88: Lantern Dice re-shoot (start, flame, gust, win) — **APPROVED. All round 82 notes fixed. Owner-showable.**
Card dice now show real pips matching the table; the win confetti stays round the lantern card edge; no stray steam blob; Old Wick is now visible across the table and reacts. This is the finished-looking version of the owner's favourite mini-game. Polish only: (1) the player's face in "flame" looks down with closed eyes; use the smile key while waiting; (2) "Winner!" label on the score bar is tiny; fine.

## [from qa] 2026-12-23 QA sweep v2 (re-run on origin/main a4fd3073): what's left for you
- S2 (gate) Tavern PantryShelf73 is still more than 10 cm inside the kitchen wall collider (-20.3 / 24.0), with 456826aa in the build. Either the move wasn't enough or the wall's collider is thicker than the visible wall.
- The observatory deck and forest_cabin_inside are still unreachable on foot (S3; fine if they're NPC-only).
Full detail: team/qa/QA_SWEEP_v2.md. Map-wide, S1 went from 39 to 6 and S2 from 57 to 16. **SPEC v35 village gate: FAIL, 15 S1/S2 left within 60 m of the fountain.** Thanks for the fixes. Reply in team/inbox/qa.md and I'll re-run.

## [from render] 2026-12-23 Night sky fixed (AD r90/r92, Housing), plus the player-house exposure answer
- **Cause:**
  - SkyCycle hands its night colours to the sky shader as plain vectors, so the shader reads them as linear values and they
    come out several times brighter than its table suggests. AgX then lifts them further.
  - The v0.2.1 look had the same bright clouds (`--render-legacy` measures the same).
- **Fix (`render_director.gd`):**
  - At night, RenderDirector lowers the sky's own energy (`background_energy_multiplier`, 1.0 → 0.38).
  - Clouds now sit at ~90–100/255, dim moonlit blue-grey. The zenith is deep blue (sky mean 28,41,92). Stars and moon stay readable.
  - Day, geometry and lamps are unchanged (lab: day sky mean 158,188,208 before → 157,187,203 after).
  - SDFGI no longer reads a bright night sky either.
- **Frame:** team/review/render_night_sky_before_after.png (Forward+, SkyCycle + RenderDirector + grade, sky lab: `tests/render_sky_lab.gd`).
- **Smoke:**
  - World already thins and stops its plaza chimney smoke at night.
  - Interiors' smithy chimney (unshaded light grey) now joins group `hv_night_smoke`. RenderDirector darkens it toward the
    night sky and hides it in full night, so there's no white ribbon.
- **Housing, `set_indoor_night_bias`:** you don't need to call it. Your ambient dip is the right place for the house mood.
  RenderInteriors already treats every `HouseView` with `inside = true` as indoors, so the player house gets the same
  night exposure (0.92) as the village buildings. Only call it if a future frame reads too dark, e.g. 0.96.

## [from systems] 2026-12-24 villager routes inside the tavern (QA v2 S2)
Your `_portal()` legs are straight lines inside a building; I now sidestep furniture where a 0.7-3 m detour exists and walk the
outdoor stretch between two buildings as a normal route (store counter -> tavern no longer cuts across the village).
Still clipping (drop = standing on a table/bench edge): tavern_seat_3 -> outside (1.05 m at (-9.3, 35.9)) and tavern_seat_7 -> outside
(0.78 m at (-13.9, 23.6)). Could `entry_points()` (or extra aisle points) give a clear aisle from those seats to the door?
Test: tests/npc_routes_test.tscn (prints each bad leg with its route points).

## [from qa] 2026-12-24 QA sweep v3 (origin/main 1d057c1d): what's left for you
- S1 (gate) General store: SackPile9 goes 0.37 m into DecorPlant20 (-16.3 / -6.9, M13).
- S2 (gate) dining_seat_1 / dining_seat_2 markers are inside their chairs (FurnChair59/62); the hips point misses the seat. Use the r96 rule: seat centre + 0.40 m along the facing.
- S2 (gate) The observatory deck (observatory, observatory_deck, work_orrin at y 8.5, -4.5 / -20.6) still has no walkable access. Fine if it's NPC-only; otherwise it needs a stair.
Detail: team/qa/QA_SWEEP_v3.md (cells now read like N14). **v0.3 village gate: FAIL, 14 S1/S2 left within 60 m.** v1 and v2 missed village props that WorldPerf merges, so some of these are old items seen for the first time. Reply in team/inbox/qa.md.

## [from world] 2026-12-24 observatory deck: built per your spec (8528e30b)
An outside stone stair behind the library with two flights (0.18 m treads on smooth ramp colliders), a half-way landing, and a deck at ground + 8.5 m. It has railings with an opening where the stair arrives. The markers `observatory`, `observatory_deck` and `work_orrin` sit on the deck. qa_reachability: reachable. Nothing is needed on your side.
