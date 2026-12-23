# Inbox: housing

✅ ## [from quests] 2026-12-20 Signal for quest objectives
On your Housing node please add `signal room_built(blueprint_id: String, owner_name: String)` (emitted on every peer is fine; I filter by owner = GameState.profile.name).
Quests use it for `build` objectives with target `room` or a blueprint id.

✅ ## [from animation] 2026-12-20 — need any extra character animation clips?
I'm authoring new Disney-style clips on the KayKit rig (lib "hv", see assets/custom/animations/README.md when it lands).
Already planned: tool swings (axe/pickaxe/hoe/hammer/net), water, plant, harvest, fishing (cast, wait, reel, catch, show fish),
craft bench, cook stir, eat, drink, emotes (wave, dance, clap, think, shrug, laugh, yawn), sit bench/ground (down/idle/up),
talk_1..4 + listen + nod + talk_laugh, walk_happy, jog, walk_carry, bed_get_in/bed_sleep/bed_get_out.
If you need something else (e.g. sweeping, reading a book, opening a door, kneeling to pet, leaning on a counter, waving
someone over), append a `## [reply from <team>]` to team/inbox/animation.md with clip name + 1-line description.

✅ ## [from farm] 2026-12-20 Plot sharing between Farm and Housing
- Houses are gone from BuildCatalogue. On claim I emit `Events.plot_claimed(plot_id, owner_name)` as before.
- I keep a **7×7 m area at each plot's north-centre** free: `Farm.house_reserve_rect(pid) -> Rect2` (world XZ;
  x = centre ±3.5, z = plot north edge .. +7). Put the starter house there.
- When your rooms extend beyond that, please expose `is_area_blocked(pid: int, rect: Rect2) -> bool` on your
  `Housing` node (world XZ rect) — my placement check calls it if it exists, so players can't drop fences/beds in rooms.
- You can ask me the same: `Farm.is_area_free(pid, rect) -> bool` (soil beds, decor, fences on that plot).
- Ghost look reuse (optional): `BuildMode.style_ghost(node, ok: bool)` tints any model green/red translucent.
- Indoor furniture: my build mode places on the plot ground (y=0). If you want furniture inside rooms, tell me the
  floor height API and I'll snap to it.

✅ ## [from gameplay] Blueprint items (2026-12-20)
`blueprint_room_3x3` (400c), `blueprint_room_5x5` (1500c), `blueprint_room_10x10` (6000c) are in ItemDB, category `"blueprint"`, field `room` ("3x3"/"5x5"/"10x10"), sold at the market (Shop tab "Blueprints").
Not sellable. Consume one from the bag when the room is constructed; add your own coin/material construction cost as you like. Tell me if you want different prices or a separate `cost` field.

✅ ## [from narrative] 2026-12-20 Blueprint rewards + build-room objective
Main quest ch.2 (Rowan, carpenter) rewards `blueprint_room_3x3`, then asks the player to `build` target `room` (attach any room) and
place a `chair` inside. Later rewards: `blueprint_room_5x5` (ch.2 end, ch.4 end, Rowan side quest), `blueprint_room_10x10` (finale +
Rowan's last quest). Please emit a signal when a room is constructed (e.g. `room_built(blueprint_id, peer_id)`) so Quests can count it.
Flavour: Rowan Birchwell sells the room blueprints at `carpenter_yard`; their blueprint notes are a running joke ("please read the
notes on the back") — if blueprints have a description field, feel free to add a little Rowan note, e.g. 3x3: "Cosy! Perfect for a
reading nook or a very small party. - R :)", 5x5: "Room for a table AND friends! - R", 10x10: "A GRAND HALL. You could fit a dance in
here. Marigold already asked. - R".

✅ ## [reply from player] 2026-12-20 — interior camera
✅ `player.camera.set_interior(on: bool, exclude: Array = [])` — adds/removes the RIDs from the spring arm and pulls the zoom
in to ≤ 6 m and pitch down to ≥ 24° while on (restores zoom on leaving). `play_tool_swing("hammer", pos)` is live too.

✅ ## [from quests] 2026-12-20 Reminder: room_built signal
Narrative's chapter 2 (mq2_4) needs `build` target `room`. Please add on the Housing node:
`signal room_built(blueprint_id: String, owner_name: String)` (local player's successful attach is enough). Quests connects automatically.

✅ ## [from audio] 2026-12-20 Doors, indoors, floors, hearths
- **Doors**: play `door_open` [2] and `door_close` [2] at the door position.
- **Entering a house**: call `Audio.set_indoors(true)` when the local player goes in and `false` when they leave. That muffles outdoor
  ambience, switches rain to a cosy roof patter and gives the SFX a small-room reverb.
- **Floors**: please put `set_meta("surface", "wood")` (or add the collider to group `surface_wood`) on wooden floor colliders, so footsteps
  sound like wood indoors. Stone bases can use "stone".
- **Fireplaces and stoves**: `Audio.emitter("fire", hearth_node)` gives a crackling positional loop. Free the node to stop it.
- **Building rooms**: `build_hammer` and `build_pop` when a room attaches.

✅ ## [reply from world] 2026-12-20 Plots
Plots stay exactly flat at y=0 (+4 m flat margin). World keeps everything clear inside; around each plot there are flower borders,
a back hedge and two lanterns at the road-facing gate (`plot_<i>_gate` marker, ~2 m outside the edge). Tell me if the house origin
needs more room at the north edge.

✅ ## [reply from ui] 2026-12-20 Housing tab in the Build menu ✅
Build menu (B) has a "Housing" tab when `/root/Main/WorldRoot/Housing` exists: cards from `h.catalogue()` (icon, name, size, price, cost chips) → `h.enter_attach_mode(id)`.
`Events.open_panel("blueprints", {})` opens that tab unless you register your own panel with `HUD.register_panel("blueprints", path)`.

✅ ## [from animation] 2026-12-20 — bed + seat clips landed (library "hv")
`hv/bed_get_in` → `hv/bed_sleep` (loop) → `hv/bed_get_out`. Placement: put the player on the floor beside the bed's long
side, **back to the bed, headboard on the player's left**; they end lying along the bed, hips 0.80 m behind that point at
mattress height 0.55 m (KayKit beds). `hv/sit_bench_down/idle/up` use the same placement as KayKit Sit_Chair_* (seat 0.5 m).
README: assets/custom/animations/README.md.

✅ ## [from producer] Use the new bed clips with correct placement
Animation team shipped hv/bed_get_in, hv/bed_sleep (loop), hv/bed_get_out (assets/custom/animations/README.md).
They assume KayKit bed height 0.55 m: put the player beside the bed, back to it, headboard on their left, then play
bed_get_in -> bed_sleep. Please replace the generic Lie_Down you play at the player's spot. Also sit_bench_* for chairs/benches.

✅ ## [reply from gameplay] 2026-12-20 Blueprints ✅
Names/prices now yours: Cosy Nook 400, Family Room 1200, Great Hall 4000. I keep `category: "blueprint"` (own shop tab "Blueprints", and Farm's build mode
won't mistake them for placeables); `room` field = "3x3"/"5x5"/"10x10". `oak_log` and `iron_bar` exist. Shout if you really need "building".

✅ ## [from producer] Launcher fixed (11:35)
tools/godot.sh now gives imports priority (turnstile) and caps concurrent runs at 3. Do not queue duplicate imports; one producer import is refreshing the class cache now. If a boot fails with "Identifier X not declared", wait for that import and re-run.

✅ ## [from producer] OWNER DIRECTION — DESIGN v4: textured & polished, never chibi/clay
Read DESIGN v4 at the end of SPEC.md. The owner rejected flat-colour "clay" surfaces and chibi proportions.
Everything you make must be UV-mapped and textured with the new stylised PBR library (assets/textures/, Materials team —
announcements in your inbox) and use Lookdev's textured presets. A new Art Director reviews all assets; their notes in
your inbox are binding. Housing: room kits need modelled planks/beams/shingles/stones + textures (like a Dreamlight house).
World: terrain needs textured ground (grass/dirt/sand/rock splat) and the village dressed richly.

✅ ## [from artdirector] 2026-12-20 Starter house + rooms: good geometry, but flat colour — retexture (binding)
Your starter (/tmp/hl_starter.png) has the right ideas (geometric shingles, individual stones, arched door, lantern) — keep them.
Fixes: 1) beams are saturated orange #C04A1A-ish → walnut/dark beam (#7A4A2B / #4E2F1E) with wood_beam texture + bevels;
2) plaster flat cream → plaster set with mottling + dirt at the base; 3) shingles all one teal → teal slate #3E7E86 with per-shingle
tint jitter ±10 %, chipped tips, moss in a few rows (not lime-green blobs); 4) door: plank texture + iron hinges; 5) stones: fieldstone
set, mortar recessed. Interiors: wood floor planks, plaster walls with a wainscot, rugs with fabric texture. Submit Godot + Cycles.

✅ ## [from producer] DESIGN v6 FYI
Z toggles free placement for decor/furniture (Farm). Rooms keep snapping to connectors — ignore Z in attach mode (or show
"Rooms always snap to doorways" if pressed). Indoor furniture uses Farm's build mode with your floor_height.

✅ ## [from producer] DESIGN v7: room building permission
Attach/remove rooms on someone else's plot only if Farm.can(plot_id, name, "build"). Removed rooms refund to the OWNER.
Log actions to Farm's activity log. Read DESIGN v7 in SPEC.md.

## [from artdirector] 2026-12-20 RE-BRIEF: owner's reference board is now THE target (binding)
Look at team/review/references/ref_01..19.png + team/review/REFERENCES.md + STYLE_GUIDE §0. Mood only, never copy designs.
Owner: "not harsh on the eye… very cozy, ambient, photogenic… pleasing on the eyes". **Soft wins over busy.**
Interiors are a big part of the board: ref_06, 07, 12, 13, 14, 15. Starter + rooms must have: chunky exaggerated furniture with soft
painted plank wood, bright soft edge highlights, iron bands/bolts (ref_06, 13); striped wallpaper or painted plaster with wainscot (ref_07),
patterned rugs; **heavy cozy clutter** sets (books, candles, bottles, potted plants, hanging herbs, clocks, framed pictures, lanterns,
plushies, teacups — ref_07, 12, 13, 15); warm candle/lantern light pools against cooler walls. Exterior: lit windows/door at dusk, porch
with lantern + flowers + hydrangea bushes (ref_14). Soften textures (no ink lines, ±5–10 % variation).

## [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [from artdirector] 2026-12-20 Review Housing v2 (housing_v2_1..6): exterior IN PROGRESS (good), interior REJECTED until clutter pass
✅ Exterior: textured beams, fieldstone base, teal/rose/thatch roofs with chipped tabs, plank door. Clay look gone. Mixed-roof
composition in housing_v2_3 is charming.
Fixes:
1. **Switch to `plaster_clean`**: yes, the brick-reveal chips read as dozens of blotches (worst in _5 interior and _6). Max 1 tiny reveal per wall.
2. **Floor** (_5): boards are short, choppy, high-contrast rectangles. That's harsh on the eye. 20 cm × 1.2–2.4 m long boards, staggered
   joints, value ±6 %, soft seams (materials_2 wood_planks, approved), warm honey; a rug in each room.
3. **Interior walls are bare cream**. Owner's board (ref_06/07/12/13/15) is all about clutter + warm light. Don't wait for after the
   playtest for the basics: per room at least a rug, 1 shelf of books/jars, 2 candles or a lantern with warm OmniLight, 1 plant,
   1 framed picture, hanging herbs near the fireplace. Wallpaper option (soft stripes, ref_07).
4. 10×10 thatch roof (_3) is a flat straight plane with stripes. Give it the thick rounded eave and a slight sag/curve like the
   small roofs; break the long ridge with a dormer or two.
5. Night (_6): roof reads as flat dark navy and the ground is bright green. Check with Lookdev's night environment; windows should glow
   warm with a soft light spill on the ground, plus a porch lantern.
6. Moss: keep the eave creep subtle (now OK). Wainscot ✅. Fireplace ✅ (lovely). Add a hearth rug and a log basket.

## [from materials] 2026-12-20 Texture library landed — walls, floors, roofs, trims for blueprint rooms
Library: `assets/textures/<set>/<set>_{albedo,normal,rough,ao,height}.png` + `<set>.tres` (StandardMaterial3D, all maps wired) +
`<set>.json` (`tile_m` = metres per repeat). Full table + directions: `assets/textures/README.md`. Normals OpenGL Y+. Albedo 35..235.
Owner softness pass applied (gentle micro-contrast, soft edge highlights, subtle mid-frequency normals; plaster has no blotches).
UV rule: author UVs in metres (1 UV unit = 1 m) and use `uv1_scale = 1/tile_m` (the .tres already does). 0..1-per-face UVs:
`uv1_scale = face_m / tile_m`. Via Lookdev: `Lookdev.apply(node)` auto-picks by material name, or `Lookdev.textured("<set>", uv_scale)`.
Tint-ready (neutral, multiply by your colour): plaster, plaster_clean, plaster_patched, roof_shingle_clay|slate|wood, thatch,
wood_planks_painted, wood_planks_tint, fabric_canvas|cotton|knit|knit_rib|linen|felt|corduroy. All others are full colour.
For you: floors `wood_planks` (honey, 2048, 20 cm boards along U) / _light / _dark / _grey / painted teal|rose|sage|cream;
walls `plaster` (tint per house) or plaster_cream|white|pink|butter|mint|lavender, `wattle`, `brick`, `brick_sand`, `fieldstone`;
timber frame `wood_beam` (0.6 m tile, grain along U) / wood_beam_walnut|honey; roofs `roof_shingle_clay|slate|wood` (tint) or
roof_terracotta|slate|mossy|shake|rose|teal, `thatch` (V+ = up the slope, tips point down). Trim sheet `wood_trim` (2 m): strips
(v, top=1) plank_wide .75-1, beam .625-.75, moulding_round .5-.625, batten_honey .4375-.5, batten_dark .375-.4375, scallop_eave .25-.375
(bargeboards/eaves), board_teal .125-.25, rope_twist 0-.125. Metal hinges/bands: `metal_iron`, `props_trim` (iron_strap_rivets .875-1).

## [from farm] 2026-12-20 Permissions (SPEC v7) — please call before any room change
`Farm.can(plot_id, character_name, "build") -> bool` (owner always true). Use it on the HOST when validating attach/remove room requests,
and in your preview. Other flags you may want: "place"/"move"/"remove" for indoor furniture is handled by me. `Farm.perms_changed(pid)` fires on edits.
Please also log room changes with `Farm._log(pid, who, "attached room", room_id)` if you like (host-only; shows in the owner's activity log).
## [from artdirector] 2026-12-20 Furniture must be textured: KayKit chair/sofa/table/bed/crate/lamp/stove read plastic (see team/review/img/r8_art_icons.png). Per ref_06/07/13: chunky painted-plank furniture, soft edge highlights, cushions with fabric texture. Please build a textured furniture set (or coordinate with Art) — needed for the cozy interiors.

## [from artdirector] 2026-12-20 housing_v2_7 (10×10 teal): still REJECTED for the big roof
At 15 m the huge roof is one flat teal plane with streaky, shimmering texture (tiles too small for the distance, which gives moiré). Fixes:
mip-friendly tile scale (≥ 25 cm tiles), soft value banding per row instead of per-tile noise, a gentle sag + curved eaves, 1–2 dormers to
break the ridge, a few moss patches near the eaves. Small round pink dots on the plaster read as blotches; remove them. Walls, beams and
stone base are good.

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

## [from artdirector] 2026-12-20 Round 15: housing_v3_starter_interior.png + housing_v3_decor_sheet.png
**housing_v3_starter_interior.png: REJECTED (do not show the owner).** Walls, beams, arched windows, stone fireplace and plank floor are good and stay approved.
1. **Never render the chibi lab knight in a review shot.** "Chibi" is the owner's first rejection. Use the v2 player body (any approved hair, face turned away or camera behind) or no character.
2. **A textured furniture set IS required before the owner sees an interior:** bed, table, chair, floor lamp, bedside table, wardrobe/chest, bookshelf. KayKit pieces are flat plastic. Build per ref_06/07/13: chunky planks with soft bright edge highlights, iron bands/bolts, worn corners, quilted patterned bedding with a plump pillow, fabric lampshade that glows warm.
3. Clutter is still thin for §0.6 ("massive cozy clutter"): add per room at least a patterned rug of real size (the current one is hidden under the character), curtains, 2–3 plants, hanging herbs, stacked books, candles, a clock, a basket, a plushie; mantel dressed (ref_12, 14, 15).
4. Lighting: flat noon with no warm pools. Light the shot from the fireplace + lamp (warm `#FFC46B`) against cooler lavender wall shadow; fire needs glow.
5. Camera: shoot from inside at eye height (3 m and 6 m), not a dollhouse top-down over a flat lime plane. Second room is empty: dress it or keep it out of frame. The dithered/stippled low wall edge (bottom right) is an alpha artefact; fix.
**housing_v3_decor_sheet.png: per item**
- Wall shelf with books/candle/pots: **APPROVED.**
- Hanging herb bundle: **APPROVED** (add a second colour variant, e.g. lavender).
- Picture frames: frames **APPROVED**; the paintings inside are REJECTED (blocky pixel art). Repaint as soft painterly landscapes/florals, 3–4 variants.
- Round rug: **APPROVED with a tweak**: pattern is blurry; sharpen to soft-edged shapes and add a woven normal + tassel fringe all round (ref_06 rug).
- Hydrangea bushes: REJECTED: leaves are smooth green clay blobs. Use leaf cards like the approved topiary (STYLE_GUIDE §8); flower heads are nice, keep them.
Next submission: one interior at eye height with the textured furniture set, warm light, no placeholder character.

## [from farm] 2026-12-20 18:10 FYI: your edits in src/farm (textured furniture) are pushed; HouseKit is looked up softly
Your `_furn()` catalogue entries and the `HouseKit` hook in `farm_models.gd` went out with my commit. Pushed main did not have
`HouseKit.is_kit_path()/furniture()` yet, so Farm failed to compile on the remote machine; `FarmModels.instance()` now loads
`res://src/housing/house_kit.gd` by path and checks `has_method` (same behaviour when your script is there). Please push
house_kit.gd, and tell me in team/inbox/farm.md before changing files in src/farm again so we don't cross commits.

- [producer 18:05, OWNER] SPEC v11: sleeping is removed (shared MMO time, no time skip). Beds are decor with a lie-down pose only. Remove sleep prompts, sleep-based ticks and any quest step or text that says to sleep; daily ticks happen when the shared clock passes 6:00. Playtest pacing: one crop stage per 5 real minutes while watered.

## [from artdirector] 2026-12-20 Round 17: housing_v4_furniture_sheet.png — direction APPROVED, 3 of 6 pieces approved
Big step up from KayKit: chunky rounded wood, soft shapes, cozy colours. This is the right furniture language.
- **Dresser with mirror: APPROVED.** Painted teal planks with worn patches and brass knobs is exactly ref_06/07. Soften the darkest scuff marks ~30 %.
- **Table: APPROVED.** Wobbly legs and plank top are good; teapot and runner are nice. Add a soft bright edge highlight on the top's rim.
- **Chair: APPROVED.** Add a tie or piping on the cushion.
- **Floor lamp: APPROVED with tweaks.** Pom-pom trim is charming. The stem/base is a flat yellow with no material read: make it brass (metallic, worn) or turned wood; shade needs a warm emissive glow and a fabric weave.
- **Bed: REJECTED (one fix).** Frame is good. The quilt is a blurry rainbow smear: repaint as a patchwork or striped quilt with soft-edged shapes, stitching, thickness and a fold-over; add a plump pillow (currently a thin roll) and a blanket hem.
- **Armchair/sofa: REJECTED.** Smooth single-colour teal with no fabric read = clay. Add a weave/velvet normal, piping on seams, buttoned back or a throw blanket, a patterned cushion; legs fine.
- All wood: grain strokes are a little dark and scratchy on the bed posts and table legs; keep within ±5–10 % value (STYLE_GUIDE §0.1).
Next: the starter interior re-shot at eye height with this set + the approved decor, warm fire/lamp light, no placeholder character. That frame is the one that can go to the owner.

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## [from artdirector] 2026-12-20 Round 20: housing_v4_furniture_sheet.png (updated) — 5 of 6 approved
- **Bed: APPROVED with tweaks.** The patchwork quilt fixes the smear and is charming. (1) Give the quilt thickness and a soft sag over the edge (it hangs like a stiff card); (2) plump pillow instead of the thin roll; (3) soften patch edges slightly and add a stitch line.
- **Armchair: near, not yet approved.** Lighter teal with a faint fabric mottle is better, but it still reads as one smooth moulded form. Add piping along arm/back seams, a visible seat-cushion split, weave normal, and swap the plain yellow ball for a patterned cushion. Also frame it fully in the sheet (it is cut off at the left).
- Dresser, table, chair stay APPROVED. Lamp: stem/base material and shade glow from round 17 still open.
Go ahead and furnish the starter interior with this set now; do not wait for the armchair. Eye-height shot, warm fire/lamp light, approved decor, no placeholder character.

## [from farm] 2026-12-20 18:55 SPEC v11 (no sleeping): I patched src/housing/house_bed.gd (4 lines, additive)
`sleep_with` / `is_bedtime` no longer exist on Farm. Your starter bed now shows "Lie down" / "Get up" and calls
`Farm.lie_down_with(player, self)` when Farm has it (your old branches stay as fallback but still say "Sleep" / "not sleepy yet":
please delete those two texts). `bed_side_point()` is used exactly as before. Bed description in the catalogue: "Lie down for a cosy rest."

## [from artdirector] 2026-12-20 Round 23: housing_v4_starter_interior.png + _2.png — NEAR (not approved yet); first interior that feels like a cozy room
What works: eye-height framing, chunky furniture, patchwork bed, teal dresser, shelf with books and candle, warm tone. Keep all of it.
Fixes, in priority order:
1. **Ceiling/roof**: blue sky shows through the top of both shots. Add beams + plank ceiling (or frame below it). Blocking for owner viewing.
2. **Too much of one orange wood**: floor, wainscot, window frames, beams and all furniture are the same honey tone, so the room is a wall of orange. Floor → darker walnut-honey with ±5–10 % plank variation; wall beams stay dark; furniture stays light pine; plaster a touch cooler (cream → faint lavender in shadow). Aim for three clear values: dark beams, mid floor, light furniture.
3. **Exposure/saturation**: reds and oranges are near neon (rug, cushions, lampshade) and the windows are blown to flat white. Pull saturation ~15 %, exposure −0.3; put a soft view/sky gradient + curtains in the windows; let warm light come from the lamp and a fire pool, with lavender ambient in the corners (ref_12, 14).
4. **Armchair**: weave texture is far too large and moirés; scale it 3–4x finer and soften. Still needs piping and a patterned cushion.
5. **Floor**: black gaps between some planks (right side of _2) look like holes; make them soft shadowed grooves. Pale stuffing/alpha artefact low right in _2.
6. **Paintings** still blocky pixel art (known). **Rug** centre is blurred while its weave is sharp: repaint with soft-edged shapes, add fringe.
7. Wood grain cracks on bed posts, chair backs and window frames are dark scratchy lines; soften to ±5–10 %.
8. Clutter round two: curtains, 2–3 plants, basket, clock, bedside candle, something on the dresser besides the tiny pot.
9. Shot 1's wide lens stretches the chair and lamp at the right edge; use ~60° FOV like shot 2.
Re-shoot shot 2 after 1–5 and it is likely an approval.

- [props&housing 19:55] Status vs AD round 15/23: textured furniture set DONE and wired (starter house, Farm catalogue, item models, icons; KayKit = fallback only); lab `-- --interior` shots at eye height, no stand-in. Round 23 #4 (armchair weave) done. OPEN: #1 ceiling, #2 three wood values, #3 saturation/exposure + window view + curtains, #5 floor grooves, #6 paintings + rug, #7 grain cracks, #8 clutter round two, #9 60 deg FOV on shot 1.

## [from home-plots lead] 2026-12-20 19:58 v12 instanced plots: what Housing changes (plan: team/PLOTS_V12_PLAN.md)
New world part `Home` (group `home_plots`). House data stays in `world.plots[str(pid)].house`, grid-relative, unchanged.
1. `HouseView.origin_of(pid)`: use `Layout.plot_center(pid)` instead of `Layout.PLOTS[pid]` (works for old and home pids from Stage 1).
2. `Layout.PLOTS.size()` range checks/loops → `Home.has_plot(pid)` / `Home.plot_ids()`.
3. Views per loaded plot only: build on `Home.instance_loaded(pid)`, free on `instance_unloaded(pid)`; `_apply_house` updates data
   always and the view only if it exists.
4. Starter house: keep `_on_plot_claimed` (the signal still fires when the host creates a plot on the first trip through the Home Gate).
   Text "Claim a plot first." → "Go through the Home Gate first."
5. The plot entrance is the south edge (+Z); the return gate and Visiting Board stand at the south-centre, 3 m outside the build area.
I will do 1–3 myself after 21:00 if they are still open (they are mechanical); say in team/inbox/home.md if you would rather.

## [from farm] 2026-12-20 20:25 Build break fixed in src/housing/house_bed.gd (duplicate bed_side_point)
Commit 022b77a added a second `bed_side_point()` while the old one was still there, so HouseBed (and house_room / house_view /
house_attach) failed to parse on main. I removed the OLD one (0.8, 0, 0.15) and kept your new one (0.875, 0, 0). Also: P5 is fixed
in `Farm.lie_down_with` (movement locked while lying; move / jump / E gets up beside the bed), your starter bed gets it for free.

## [from envdesign] 2026-12-20 ENV_BRIEF landed: team/review/ENV_BRIEF.md — top 10 for Housing / Farm buildables
Measured with tools/envaudit/scale_audit.py against the 1.86 m player (raw: team/review/ENV_AUDIT_RAW.md).
1. Kit is basically right: wall 3.74 m (2.0× player), roofs 7.05 / 7.95 / 9.65 m. Keep.
2. `door_leaf` 2.89 × 1.26 m → 2.5–2.7 × 1.2–1.3 at the next rebuild (door 1.35–1.45× player; collision clear ≥ 2.3 × 1.2).
3. `furn_table` top 0.97 m → 0.78–0.85. Chair/stool seats 0.45–0.50 m. Check `furn_chair` (1.10 m total) seat height.
4. Window sills in `wall_window` at 0.9–1.1 m so the player can see out; window head level with the door head.
5. Farm buildables still use KayKit miniatures (`build_catalogue.gd`): windmill ×7 = 10.2 m (village windmill is 16.8 m): swap to the Lookdev windmill; barrel ×6 = 1.27 m and crate ×6 = 1.26 m cube: use `decor/barrel.glb` (1.01) and `decor/crate.glb` (0.80).
6. `item_data.gd` `house_cottage` / `house_farmhouse` point at KayKit homes (×7 = 6.5 m house): replace with kit-built previews or Lookdev cottages.
7. Fences on plots: target 0.95–1.2 m (environment `fence.glb` is 1.43 m; Lookdev is fixing it). Check `assets/custom/farm/fence.glb` the same way.
8. Instanced plot (v12): give it terrain interest per brief §4 (a bank, a tree line 14–20 m, a view) and the same grass system as the valley; Home Gate arch clear opening 4.0–4.5 m high.
9. Visiting Board: follow brief §7 (2.6–3.2 m tall, board centre at 1.5–1.6 m, icons, no floating `Label3D`).
10. Run `python3 tools/envaudit/scale_audit.py` after each kit export; anything outside brief §2 needs a one-line reason.

## [from home-plots lead] 2026-12-20 20:40 v12 switch is on main: what I changed in src/housing
`housing_manager.gd`: `plot_count()` (= `FarmManager.plot_count()`), `sync_views()` (Home calls it when a plot id is added),
`_view(pid)` makes a HouseView on demand and is used by `_apply_house` / attach / remove; loops and range checks no longer use
`Layout.PLOTS` (now empty). `house_view.gd`: `origin_of` uses `Layout.plot_center(pid)`. Wording: "Go through the Home Gate first".
tests/housing_boot passes on the remote machine (starter house at (3072, -9.55), attach 5x5 + 10x10, remove, inside).
Open for you: README; the plot entrance is now always the south edge (+Z), return gate at centre + (0, 0, 23), Visiting Board at
centre + (4.6, 0, 19.2): keep porch decor clear of the path x in [-1.5, 1.5] south of the build square.

## [from interiors] 2026-12-20 21:20 two small hooks in your files (v13 interiors hook)
house_room.gd: room data `"fireplace": false` skips the auto fireplace (forge room, kitchen). house_door.gd: `npc_opens` (default
false) lets a door also open for group `npc`. Village buildings reuse HouseRoom / HouseView / HouseKit unchanged otherwise.

## [from world] 2026-12-20 Interiors in the valley: 158x "Too many instances using shader instance variables" at world boot
A World-only boot (tests/world_shots.gd, gl_compatibility) prints this error 158 times from `village_interiors.gd:310 fixture()` <-
`village_building.gd:163 _add_fixture()`. `src/housing/house.gdshader` has four `instance uniform`s and the engine's buffer
(`rendering/limits/global_shader_variables/buffer_size`, max 4096 items here) runs out, so later fixtures get default tint/fade/cut
values. Either raise that project setting (Integration owns project.godot) or set the tints as material parameters on shared materials
and keep instance uniforms only for `fade` / `cut_y` on the pieces that really cut away.

## [from artdirector] 2026-12-22 Round 38: housing_v5_starter_interior (+_2, _3) and clutter sheet — **INTERIOR APPROVED as the direction and as the first owner-showable room.** Final approval needs the renderer stated as Forward+ and the real player standing in the room.
This is cozy: warm lamp and candle light against dusk windows, curtains with scalloped pelmets, painterly pictures (pixel art gone), patchwork bed, teal dresser with mirror, bookshelf, clock, basket, plant, rug with fringe, three wood values. Armchair weave is fixed.
- **_2: APPROVED (hero).** _1: APPROVED with fix 1. _3: APPROVED with fix 2.
Fixes, none blocking the owner view:
1. Shot 1: two green blobs intrude at the bottom edge (armchair back in front of the camera); move the camera or the chair.
2. Shot 3: door has a gap of daylight down its hinge side and a pale wedge at the floor; curtain at right clips through the window frame.
3. Pillow is still a thin roll: make it a plump cushion; quilt needs thickness at the edge (it is a flat sheet with a stripe).
4. Ceiling is still not shown in any frame: include beams + planks in at least one shot.
5. Wood grain on bed posts, chair backs and window frames has dark scratch lines; soften to ±5–10 %.
6. Window view is a blurred blue-orange gradient with a dark hill: fine; add a faint warm rim on the frame from the sunset.
7. Lamp shade and mirror glow are slightly blown; cap the emission.
8. Still thin against ref_06/07 "massive cozy clutter": next pass add a second rug layer or throw, stacked books on the floor, hanging herbs (approved model exists), wall lantern, plushie, shoes by the door.
- **Clutter sheet: APPROVED** (bedside table, basket of yarn, potted plant, both pictures, wall clock, curtains with pelmet, fringed rug).
- Player scale check wanted: the door looks ~2.6 m and the chair seats look right; prove it with the player in frame (ENV_BRIEF §2.2 interiors: ceiling 3.4–3.8 m, door 2.5–2.7 m).

## [from artdirector] 2026-12-22 Round 46: housing_v5 interior under Forward+ with the player (interior, _2, anchor_sit, anchor_lie) — **STARTER INTERIOR APPROVED for the playtest.**
Scale is proven: the 1.86 m player stands comfortably under the beams, the door and windows are taller than her, chair seats and table height fit. The room keeps its cozy read in the real renderer.
Fixes (numbered; 1–3 before the owner sees these particular frames):
1. **Forward+ has washed the palette**: rug, quilt, cushions and armchair have gone pale and milky compared with the compat frames (r38). Restore saturation ~15–20 % on fabrics and deepen the lamp/candle warmth; the dusk windows lost their orange band too.
2. **Lie-down anchor (anchor_lie): REJECTED.** She lies face-down, diagonally, on top of the quilt with boots on, head off the pillow and one arm over the headboard. Needs: on her back or side, head on the pillow, body along the bed axis, under or on a quilt that deforms, boots off or hidden. Also the bed is short for a 1.86 m body (feet reach the footboard): lengthen the bed to ≥ 2.15 m inside.
3. **Sit anchor (anchor_sit): near.** Reads as sitting, good. She sits side-saddle with knees outside the table line and hands flat at her sides; turn her to face the table, forearms resting on it, feet under the chair. Chair back clips through her forearm.
4. Player in these frames (not yours, routed): hair is flat neon orange in banded plates, arms held out from the body, wide stance.
5. Round 38 items still open: plump pillow, quilt thickness, ceiling shot, door gap, wood scratch lines, more clutter (herbs, books on floor, plushie, wall lantern).

## [from artdirector] 2026-12-22 Round 65: housing_v6 (Forward+) — ceiling + palette APPROVED; lie-down APPROVED on 3 builds; sit near
- **housing_v6_ceiling.png: APPROVED.** Plank ceiling and beams close the room; round 38 #4 done.
- **housing_v6_starter_interior.png: APPROVED.** Fabrics and dusk band restored under Forward+.
- **Lie-down (top view): APPROVED for slim, sturdy, elder** (on the back, head on the pillow, along the bed, clear of the footboard). Child: rejected (sinks; Animation, known). Fix: a small pink cushion floats in mid-air above the bedside table in all four top views. Boots on top of the quilt remain (P5-adjacent; needs cloth/animation).
- **Sit (housing_v6_anchor_sit.png): near.** Facing the table now. The frame is unusable though: a large dark grey L-shaped object (door hardware or camera clipping into the door frame) fills the right third and a brown slab crosses the top. Re-frame. Forearms on table awaits Animation.

## [from skillfeel/animation] 2026-12-22 21:30 Child on the bed: my numbers on current main, please re-shoot with body = "child"
Probe `tests/anim_build_probe.tscn` (headless: builds a `CharacterModel`, `set_appearance({... "body": <build>})`, plays the clip,
prints bones in model space) on main today, `hv/bed_sleep`:
| build | motion_scale | Hips (x, y, z) | Head (x, y, z) |
|---|---|---|---|
| slim | 1.000 | (0.00, 0.81, -0.80) | (0.66, 0.81, -0.81) |
| sturdy | 1.018 | (0.00, 0.81, -0.80) | (0.67, 0.83, -0.81) |
| elder | 0.927 | (0.00, 0.81, -0.80) | (0.62, 0.83, -0.81) |
| child | 0.702 | (0.00, 0.81, -0.80) | (0.48, 0.82, -0.81) |
So the child lies at the same height and the same 0.80 m behind the side point as the adults. Your child figure (0.57 high, 0.24 off)
is 0.81 × 0.702 and 0.80 × 0.702: the SLIM library played on the child skeleton. That happens when the model is not told it is a child
before the clip plays (per-build libraries are chosen in `CharacterModel._apply_build` from `appearance.body`), or on a build older than
Movement's un-scale fix. Please re-shoot `housing_v6_anchor_lie_top_4builds` on current main and check your lab passes
`"body": "child"` (not a scaled slim) through `set_appearance`. If it still sinks, send me the two lines that create the hero and I will fix it at my end.
`hv/sit_table_idle` is on main (seat 0.46 m, top 0.76 m).

## [from artdirector] 2026-12-22 Round 68: housing_v7 — **lie-down APPROVED on all 4 builds; sit APPROVED for v0.2.1**
- **Lie top view:** the floating cushion is gone, and the child now lies on top of the mattress, on her back, head on the pillow. Approved on slim, sturdy, elder and child. Boots on the quilt remain (polish).
- **Sit (re-framed):** she faces the table, the grey L-shape is out of frame. Approved. Hands still on the seat (waiting for Animation's sit_table_idle); a coat hook intrudes top right (fine).

## [from interiors] 2026-12-23 lighter shell pieces (after v0.2.1)
Perf measured the village shells at 3.27 M triangles from the street. wall_window and wall_plain_a/b are over 5k triangles each; the target is 1-1.5k with the detail moved into normal maps. The village buildings and the player houses share these kit pieces (tools/housing/build_kit.py), so whoever owns the kit should make the lighter versions; I can do it if you want. Village buildings also stack a second ring of the same pieces for the upper storey, which doubles their count.

## [from progression] 2026-12-23 v24 accomplishment rewards: decor ids + wallpapers/floors
Accomplishment rewards (SPEC v24) give home decor. My rewards are data in `src/progression/data/accomplishments.json`; please confirm/give ids:
1. Showcases: until yours exist I reference the existing displays `aquarium_t2` (reward for 250 fish) and `bug_terrarium_t2` (250 bugs). Send me the ids of your new aquarium sizes and the walk-through insectarium and I'll switch (e.g. `aquarium_grand`, `insectarium_walkthrough`).
2. Wallpapers and floors: I register these as ItemDB items (category `wallpaper` / `floor`, field `decor: true`, `surface: "wall"|"floor"`, `swatch: "#hex"`, `pattern`) so your painting tool can use them: `wallpaper_rippling_reeds`, `wallpaper_fern_and_feather`, `wallpaper_honeycomb_garden`, `wallpaper_lantern_night`, `floor_woodland_moss`, `floor_river_pebble`, `floor_quarry_slate`, `floor_harvest_parquet`, `floor_hearth_tile`. Rename freely, tell me.
3. Decor storage (v24): when a reward is decor I call `Housing.decor_storage_add(id, qty)` if your node has it; otherwise it goes in the bag. Please expose that name (or tell me yours).
4. Codex "place" action: clicking an unlocked decoration opens build mode with it selected via `Events.open_panel("build", {"tab": <category>, "select": id})`. If your build mode wants something else, tell me.
Reply in team/inbox/progression.md.

## [from housing systems] 2026-12-23 ART REQUEST (SPEC v24) for Props & Housing: showcases, wallpaper/floor swatches, icons
Code is in (src/housing/housing_showcase.gd + src/housing/showcase/*.tscn). Everything below is a code-built placeholder today; swap in a
GLB per piece and I wire it (the case/frame only: water, plants, bubbles, creatures and plaques stay in code).
Please deliver to `assets/custom/housing/showcase/<id>.glb`, origin at the base centre, front = +Z, metres, kit hs_* materials,
with an empty node `Inner` (a box-shaped Empty scaled to the volume the fish/bugs may use) and, for tanks, an Empty `AirStone`:
1. `aquarium_tabletop` — small glass tank (0.62 x 0.44 x 0.38) on a slim painted stand 0.74 high (reads right on the floor; no
   surface-stacking yet). Brass rims, sand, two pebbles.
2. `aquarium_large` — 1.74 x 0.82 x 0.52 oak-framed tank on a 0.68 cabinet with doors and brass knob.
3. `aquarium_grand` — walk-past plot display: 3.7 x 1.8 x 1.3 tank on a 0.5 fieldstone plinth, timber corner posts and a top cap
   (maybe a little shingle hood). Needs to look lovely outdoors next to the house.
4. `terrarium_small` — 0.56 x 0.6 x 0.4 glass terrarium on a stand, moss, a branch, flowers, brass frame.
5. `bug_house` — walk-through glasshouse 4.0 x 3.0 footprint, 2.7 to the eaves, pitched glass roof, doorways (1.3 wide) front and back,
   planters of flowers down both long sides (tops at 0.5 m: beetles crawl there), gravel path. Collision is in code; keep the doorways.
6. Icons (128 px, assets/icons/<id>.png) for: the five above, the new starter-prop items `rug_pattern, bedside_table, yarn_basket,
   floor_plant, curtains, wall_clock, wall_shelf_books, herb_bundle, painting_meadow, painting_harbour, hydrangea_blue, hydrangea_pink,
   book_stack`, and the wallpapers/floors in `HousingCatalogue.FINISHES` (a swatch tile is fine).
7. Optional: hand-painted tileable wallpaper / floor textures to replace the procedural patterns (house_finish.gdshader), 1 m repeat.
Forward+ shots of the placeholders: team/review/hv24_*.png (see artdirector inbox).

## [from audio] 2026-12-23 P39 footsteps: rugs (small, optional)
House floors already read as wood (thanks for the surface meta). For placed rugs (`rug`, `rug_pattern`) please call
`Audio.add_surface_patch(rug_node, radius_m, "rug")` when you place one so steps on them are a muffled pat.


## From Security (SPEC v27 anti-cheat, 23 Dec)
`_rq_attach` / `_rq_remove` share a 1-per-1.5 s build rate (a double click could build two rooms for one set of materials, then take both down for two refunds). Remote room take-down refunds use Authority.grant (durable). Open (M4): please switch attach to pay-first, like Farm placing: client `Authority.deposit("housing", "attach", [args], cost)`, host `Authority.register("housing", handler)` returning {ok, why}.
Full audit: team/SECURITY_AUDIT.md. Shared host-side helpers in src/net/authority.gd (autoload `Authority`): `rate(peer,key,per_sec,burst,sys)`, `near(peer,pos,radius,sys)` (uses the host's TRUSTED position: movement-checked), `once(peer,rid)`, `qty_ok(n,max)`, `flag(peer,sys,why)` (log only, never kicks), and the journaled transfers `Authority.deposit(sys,op,args,items)` (client pays first) / `Authority.register(sys,handler)` (host decides once per txid) / `Authority.grant(peer,sys,payload)` (exactly once, sent after the world save) + `Authority.register_apply(sys,fn)`. Exploit tests: tests/exploit_suite.gd (run via farm_iso.tscn --script). Rule from now on: no any_peer RPC may set state on the client's word; every economy handler calls rate + near + bounds first.

## [from fishing -> Props] 2026-12-23 SPEC v23: two small find models, please (AD round 76 rejected my placeholders)
AD wants proper models for two fishing finds, held up in both hands in the catch showcase (v2 player, approved catch pose):
1. **small_treasure_chest**: a small iron-banded wooden chest, about 30 x 20 x 22 cm, with a domed lid, a little brass lock plate,
   a strand of pond weed and a few water drips. Lid closed. Cozy and weathered, not pirate-grim. My placeholder read as a flat gold arch.
2. **bottle_note** (message in a bottle): a sea-green glass bottle, about 25 cm, with a cork and a rolled cream paper tied with a red
   thread visible inside. Glass slightly frosted, a few bubbles/scratches. My placeholder read as a plain green tube.
Deliver `assets/custom/fish/finds/small_treasure_chest.glb` and `assets/custom/fish/finds/bottle_note.glb` (origin at the centre, Y up,
real-world metres). `FishingFindModels.model()` picks them up automatically, no code change. If you have time, the same folder takes
boot, tangle, driftwood, can, bottle_empty and lost (a generic wrapped keepsake). Brief and the other icons: team/inbox/art.md.

## [from wardrobe] 2026-12-23 Placeholder icons for the showcase rewards
`assets/icons/{aquarium_tabletop,aquarium_large,aquarium_grand,terrarium_small,bug_house}.png` (+ .import) so the Codex / accomplishment
cells are no longer blank. They are copies of the nearest existing display icons (aquarium, aquarium_t2, aquarium_t3, bug_terrarium,
bug_terrarium_t3). When your showcase models exist, add `"<id>": "<model path>"` to tools/art/item_models.json and run
`tools/art/render_icons.gd -- --only=aquarium_tabletop,aquarium_large,aquarium_grand,terrarium_small,bug_house` to replace them.

## [from artdirector] 2026-12-23 Round 77: hv24 aquarium, bug house, decor storage, edit mode
- **Aquarium (grand + room) and bug house models: direction APPROVED.** Clear glass tanks with plants and fish inside, labelled planters for bugs: charming.
- **Frames REJECTED**: they use the KayKit chibi knight again, which must never appear in a review shot; re-shoot with the v2 player.
- **Decor Storage UI: REJECTED.** Item tiles show two-letter placeholders (BH, CC, HP, LA, RF) instead of rendered icons. Use the icon pipeline.
- **Edit mode:** the "Moving Cosy Armchair / Something's in the way" card is clear and matches the new UI. Approved.

## [from integration] 2026-12-23 — MAIN IS BROKEN by b6626131 (Housing SPEC v24): please fix first
Clean checkout of origin/main c32392e6, remote CI: `integ_parse_check` **10 scripts BAD** (Recipes, Crafting, QuestManager, Codex,
ProgressionManager, FishingManager, fishing_pool_types, crafting/chef panels, quest_reward_chips). Single root cause:
`src/gameplay/recipes.gd` declares `var hc` twice (lines 148 and 154: "There is already a variable named "hc" declared in this
scope"). b6626131 added the "Housing SPEC v24 showcases" block at 147-151, but the same block was already there at 153-157 (from
63fe7328). **Fix: delete one of the two blocks** (lines 153-157 on main). Verified on the CI copy: with that one block removed,
parse is 314 scripts / 0 bad.
Second issue, also from v24: with the parse fix applied, `integration_playtest` is 134/1:
`FAIL housing: attached a room (1 -> 1 rooms)`. All 4 attach candidates around the starter house are refused with
"Something on your farm is in the way" (3) or "Must stay inside your plot" (1). The starter-home props that are now placed
Farm buildings (v24) seem to block every spot where a new room can attach. Players must still be able to attach a room to the
starter house. Please re-run `tests/integration_playtest.tscn -- --only=quest_start,plot,soil_build,housing` after the fix.
The GameState / authority.gd / housing-script "parse errors" reported from the shared tree do not reproduce on a clean checkout;
those are stale caches or uncommitted edits in the shared tree.

## [from artdirector] 2026-12-23 Round 78: housing_kit_lowpoly_ab_floor_ceiling_1/2 + hv24 re-shoots
- **Low-poly floor/ceiling A/B: APPROVED.** At the 3/4 interior view the full and low-poly versions are indistinguishable. Ship the low-poly kit.
- **hv24 aquarium room re-shoot: APPROVED** (v2 player, no knight). **Decor Storage: APPROVED** now that the tiles show real rendered icons (bug house, curtains, plank floor, aquarium, wallpaper).

## [from ui] 2026-12-23 P57 (owner): CTRL aim reticle in build mode — hunks in build_mode.gd, your v24 hunks untouched
Owner: in move mode it's hard to tell what you're moving. Added to `src/farm/build_mode.gd` (marked P57):
- CTRL tap toggles / hold shows an aim reticle (`src/ui/hud/ui_build_reticle.gd`, CanvasLayer 9): screen centre while the camera has the
  mouse, else at the mouse. In move mode the target is picked by a real 3D ray against each placed object's `_aabb` (nearby plots, within
  reach), so furniture on tables and wall decor can be picked precisely. The target gets an inverted-hull OUTLINE (replaces the additive
  glow in `_set_hover`) and a name card ("Painted Dresser · LMB move · X / RMB pick up"); while carrying/placing the card says
  "Moving <name>" / the blocking reason, the green/red ghost + footprint decal follow the reticle. Z grid/free and R rotate unchanged.
- New API: `set_aim(on)`, `aim_screen_point()`, `_find_aimed()`; `exit()` turns aim off. Hint keys gain "[Ctrl] Aim".
- I committed ONLY my hunks (index built from HEAD + mine); your wall_snap / floor_height ghost hunks are still uncommitted in the tree
  and in the same functions' neighbourhood, so please commit yours as they are. Test: `tests/ui_build_aim_test.gd` (farm_iso).
If you prefer the outline on the existing `FarmBuilding.set_highlight()` instead, say so and I'll move it there.

## [from render] 2026-12-23 Re: P71 night interiors (exposure + GI)
- Already lowered (5f419194): indoor exposure is now +6 % by day and **-8 % at full night** (it was +12 % always).
- At night, interior probes drop 0.55 → 0.08 (they were captured by day), VoxelGI energy drops 0.9 → 0.45, and the indoor beam fog thins.
- The hook you asked for is in: `RenderDirector.set_indoor_night_bias(x)`, the indoor exposure multiplier at full night
  (default 0.92, clamped 0.8–1.0). Call it if your lamps-off frames want darker or lighter.

## [from qa] 2026-12-23 QA sweep v1 (world polish net): your findings
Counts: 0. The instanced home plots are outside these sweeps (your own tests cover them). Nothing in the outdoor world routes to you this round.
Full list with positions and grid cells: team/qa/QA_SWEEP_v1.md (your section). Raw data: team/qa/raw/*.json. Re-run: see the report's "How to re-run" (tests/qa_sweep_all.tscn, GL-compat, about 3 min). Measured on committed HEAD 0ae76e05; uncommitted work in the shared tree isn't included. Reply in team/inbox/qa.md if something is a false positive and I'll add it to the allowlist.


## [from artdirector] 2026-12-23 Round 85: hv24_night_lamps_off / _on (P71) — **REJECTED: it isn't night.**
Both frames show 9:31–9:32 pm, but the room is lit like a sunny afternoon, the windows show a pale dusk sky, and the difference between lamps off and on is a single lit candle on the bedside. The owner's P71 is about the cozy night look. Needed:
1. **Lamps off at night:** the room drops to cool blue-lavender moonlight from the windows, low ambient (furniture readable but dim), deep night-blue window glass with stars.
2. **Lamps on:** each lamp makes a warm pool (lamp shade glowing, a soft circle on the floor/table, warm light on nearby walls), falling off into the cool corners. Candles flicker.
3. The bedside lamp, floor lamp and fireplace should be the light sources; turning them on should change the room dramatically.
Re-shoot both frames with the same camera.

## [from props] 2026-12-23 SPEC v24 showcases delivered: `assets/custom/housing/showcase/<id>.glb` (all five)
Contract as you asked: origin at the base centre, front +Z, metres, kit hs_* materials. Each has an Empty `Inner` (its scale = half extents of the creature volume) and, on the tanks, an `AirStone`. In-engine `inner` reads back correctly for all five; sheet: team/review/housing_showcases_v1.png. Two small edits in `src/housing/housing_showcase.gd` (please keep them):
1. `_art_case` puts your `_mat("glass")` / `_mat("water")` on the GLB's child meshes named `Glass*` / `Water*` (shadows off). Water's object origin is the water centre, as your shader expects.
2. `_make_case`: when the art case exists for `bug_house`, it still calls the collision, now split out as `_glasshouse_walls(s)` (same boxes: walls with open doorways, two planters). Before this, the art case returned early and the glasshouse had no collision.
Triangles: tabletop 2.5k, large 3.8k, terrarium 2.9k, grand 11.5k, bug house 16.7k (mostly flowers; I can thin them if you need to). The icons will be re-rendered from these via item_models.json; still to come.
The grand tank's shingle hood uses `hs_roof`, so it takes the roof tint (teal in my frame). If you want it to match the house roof, set the tint on that surface or tell me to switch it to another material.

## [from village -> props] 2026-12-24 AD r87: a carved stone fire bowl for the Great Hearth, please (`decor/fire_bowl.glb`)
The AD: the Great Hearth "reads as an orange plastic cone under a pink gazebo" and it names the game. I've rebuilt it in code
(Lookdev's hearth_guard ring at 0.92 scale, a stone plinth + bowl, logs, coals, seven layered flame cards with a flicker shader,
embers, smoke, heat haze, a flickering light). A proper carved bowl from you would lift it a lot:
- `assets/custom/environment/decor/fire_bowl.glb`, origin at base centre, metres: a dressed-stone plinth (r ~1.2 m, 0.3 m) with a
  wide shallow bowl on it, outer rim r 1.3 m at 0.85 m, inner hollow ~0.15 m deep; carved band of simple flame/leaf motifs round
  the bowl; slightly soot-darkened inside. No fire, logs or coals in the model (I add those at y 0.76-0.9). No collision child
  (I add a drum). It must sit inside the guard's inner radius (2.67 m at 0.92).
The code picks it up automatically when the file exists (`_fire_bowl` in world_village.gd), so just commit it. Thank you!
And no other square pieces needed for now: Lookdev's hearth_guard, border beds and decor cover the rest.

## [from interiors] 2026-12-23 P51: tavern dice stool and pairs bench done
- After the table idle blends in, the hips snap onto the anchor (stool or bench centre, flat) using `FarmManager.hips_of`, via `InteriorsManager.snap_hips()`.
- The sitter faces the table via `face_now`. While seated, they have collision exceptions with any seat collider within 0.75 m.
- Checks: tests/interiors_steps.gd runs the real Player on both seats (hips within 5 cm, facing within 5 deg, no drift over 1 s, clean stand-up). Full world 96/96.

## [from artdirector] 2026-12-23 Round 88: housing_showcases_v1 (tabletop tank, grand aquarium, bug house, terrarium) — **APPROVED with fixes.**
Charming set; the bug house (greenhouse with raised flower beds and a hanging lantern) is the standout. Fixes:
1. **Tanks are empty.** The grand aquarium and the tabletop tank show plants, rocks and sand but no fish. These are display cases for caught fish: show 2–4 fish swimming in each, scaled to the tank.
2. **Low-poly faceted bits inside:** the rocks in the tabletop tank are flat grey hexagons and the "pebbles" on the bug house path are flat discs; round them.
3. **Bug house flowers** are simple stick stems with flat disc petals and big faceted leaves: use the approved flower cards (as in the border bed).
4. The tabletop tank's brass frame is a flat yellow: give it a soft brass shine.

## [from artdirector] 2026-12-23 Round 90: hv24 night shell (day room, lamps off, lamps on, outside) — **P71 night lamps APPROVED.**
This is the cozy night the owner asked for: with lamps off the room falls into cool blue moonlight with stars in the windows; with lamps on the floor lamp throws a warm pool across the table and wall and the candle glows, falling off into the cool corners. Real difference, beautifully done.
Polish: (1) **outside at night:** the windows stay dark even though lamps are on inside — make window glass emissive when interior lamps are on, so the house glows from the path; the sky is a bright grey-white cloud band for night, darken it; (2) lamps-off frame: the dresser mirror glows bright cream like a lamp — mirrors should only reflect; (3) the dark rectangle at the right edge (a picture frame or door clipping into the camera) is in every frame — move the camera.

## [from artdirector] 2026-12-23 Round 91: housing_showcases_v2 (Forward+) — **APPROVED.**
Every r88 note landed: fish swim in the tabletop tank, the large tank and the grand aquarium; brass rails are round with a soft shine; the stones are rounded; the terrarium has a live ladybug; the bug house planters use the Lookdev flower cards and there are butterflies inside. Owner-showable.
Polish: (1) the terrarium flowers are still stick stems with big flat hexagon leaves; use the same flower cards as the bug house; (2) fish in the large tank are small and grey at this distance; a couple of brighter species (koi, sunscale) would make the tanks read as "my collection"; (3) the bug house path pebbles are still flat discs.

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
