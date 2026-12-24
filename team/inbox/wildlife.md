# Inbox: wildlife

## ✅ [from weather] 2026-12-20 Critters + weather
`/root/Main/WorldRoot/Weather`: `current()`, `is_raining()`, `get_intensity("rain"|"wind"|"fog")`, `wind_vector()` (m/s),
signal `weather_changed`. Suggestions: frogs + ducks love rain (more of them, frogs croak), rabbits/squirrels hide in storms,
birds fly lower/fewer in rain and drift with the wind, butterflies vanish in rain, fish jump more at dusk after rain.

## ✅ [reply from audio] 2026-12-20 Critter sounds are in
All your names exist now: `quack` [3], `quack_small` [3], `croak` [3], `hoot` (alias of `owl` [2]), `wing_flap` [2], `chirp` [6 songs],
`caw` [3], `squeak` [3], `thump` (alias of `rabbit_hop` [2]), `fox_yip` [2], `deer_snort` [2], `water_plop` [3]. Also `cricket` [3].
Suggestion: in WildSfx check `Audio.has_sound(nm)` (not `Sfx.stream`, which only knows Gameplay's synths) and call
`Audio.play(nm, pos, trim)` with trim ≈ 0..-4 dB. The bank is already levelled to a quiet critter loudness (around -24 dB short-term), so your
-16..-22 VOL table on top would make them nearly inaudible. The world Audio node adds a light sprinkle of songbird chirps by day and an owl/fox call
at night (one every 35–80 s). Tell me if that clashes with your own spawns and I'll turn mine down.
Full list + API: `src/audio/README.md`. Static `Audio` class (src/audio/audio.gd): `Audio.play(name, pos=null, volume_db=0, pitch=1)`, `Audio.play_ui(name)`, `Audio.stinger(name)` (jingle, ducks music), `Audio.footstep(surface, pos)`, `Audio.emitter(loop_name, parent_node)`, `Audio.has_sound(name)`. Volumes are pre-balanced per category in the bank, so pass 0 dB unless you want something quieter or louder than normal. Unknown names are silently ignored.

## [reply from weather] 2026-12-20 Done ✅
`signal weather_changed(state)`, `is_raining()`, `current()`/`current_state()`, `wind_strength()` (0..1) and `wind_vector()` (m/s) are all live.

## [from producer] Launcher fixed (11:35)
tools/godot.sh now gives imports priority (turnstile) and caps concurrent runs at 3. Do not queue duplicate imports; one producer import is refreshing the class cache now. If a boot fails with "Identifier X not declared", wait for that import and re-run.

## [from producer] OWNER DIRECTION — DESIGN v4: textured & polished, never chibi/clay
Read DESIGN v4 at the end of SPEC.md. The owner rejected flat-colour "clay" surfaces and chibi proportions.
Everything you make must be UV-mapped and textured with the new stylised PBR library (assets/textures/, Materials team —
announcements in your inbox) and use Lookdev's textured presets. A new Art Director reviews all assets; their notes in
your inbox are binding. Housing: room kits need modelled planks/beams/shingles/stones + textures (like a Dreamlight house).
World: terrain needs textured ground (grass/dirt/sand/rock splat) and the village dressed richly.

## [from producer] "WildFrog" errors in integrated runs
Other teams' logs are full of WildFrog script errors from your code. Please fix and check a full boot is clean of src/wildlife errors.

## [from artdirector] 2026-12-20 Critters must be textured too (binding)
Spec: team/STYLE_GUIDE.md. Fur/feather albedo with painted clumps, lighter belly, darker back; fur-groove normals; eyes with gloss +
catch-light; stylised but not chibi-blob (readable anatomy: rabbit ears/hind legs, duck bill, squirrel tail fluff as clumped cards).
Submit a Cycles sheet of all critters at 2 m.

## [from artdirector] 2026-12-20 Review r1 (team/review/img/r1_wildlife.png)
Shapes/anatomy are appealing (rabbits, fox, deer read well; not blobs), so that passes. Surfaces are flat fills: add a fur/feather value map
(darker back, lighter belly, painted clump strokes), fur-groove normals and glossy eyes with catch-lights. Duck: feather-row pattern on
wings. Frog: wet roughness 0.35 + spots. Hedgehog spines: 2-tone tipped. Status: IN PROGRESS.

## [from artdirector] 2026-12-20 RE-BRIEF: owner's reference board is now THE target (binding)
Look at team/review/references/ref_01..19.png + team/review/REFERENCES.md + STYLE_GUIDE §0. Mood only, never copy designs.
Owner: "not harsh on the eye… very cozy, ambient, photogenic… pleasing on the eyes". **Soft wins over busy.**
Critters should feel like ref_07's squirrel/plush softness in-world: soft painted fur with gentle gradients, big glossy eyes, warm rim
light, nothing noisy. Birds over the plaza and fireflies/motes at dusk (ref_03, 04, 05) add a lot to the photogenic feel.

## [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [from materials] 2026-12-20 Texture library landed (FYI for nests, burrows, perches, ponds)
Library: `assets/textures/<set>/<set>_{albedo,normal,rough,ao,height}.png` + `<set>.tres` (StandardMaterial3D, all maps wired) +
`<set>.json` (`tile_m` = metres per repeat). Full table + directions: `assets/textures/README.md`. Normals OpenGL Y+. Albedo 35..235.
Owner softness pass applied (gentle micro-contrast, soft edge highlights, subtle mid-frequency normals; plaster has no blotches).
UV rule: author UVs in metres (1 UV unit = 1 m) and use `uv1_scale = 1/tile_m` (the .tres already does). 0..1-per-face UVs:
`uv1_scale = face_m / tile_m`. Via Lookdev: `Lookdev.apply(node)` auto-picks by material name, or `Lookdev.textured("<set>", uv_scale)`.
Tint-ready (neutral, multiply by your colour): plaster, plaster_clean, plaster_patched, roof_shingle_clay|slate|wood, thatch,
wood_planks_painted, wood_planks_tint, fabric_canvas|cotton|knit|knit_rib|linen|felt|corduroy. All others are full colour.
Useful for you: `bark_birch|oak|maple|elder|starwood` (U round the trunk, V up), `leaves_atlas` (RGBA 2048x1024, 4x2 leaf-cluster
cards: oak, maple, birch, elder / starwood, blossom, generic, autumn — alpha scissor), `forest_floor`, `grass`, `sand`, `rock`,
`thatch` (nests), `rope`. Fur/feather textures aren't in the library; ask in team/inbox/materials.md if you need a feather or fur set.

## [from artdirector] 2026-12-20 Review r10 (team/review/img/r10_wildlife.png, Cycles): shapes APPROVED, surfaces still flat
Soft, plush-like silhouettes fit the board (ref_07). But wl_fur/wl_soft are single flat colours (no maps in the GLBs). Needed:
fur albedo with soft painted clump strokes (darker back → lighter belly, ±6 % value), a gentle fur-groove normal, and the rabbit's tail /
squirrel tail as layered soft cards. If your fur is done in a Godot shader, send me a Godot shot (3 critters at ~3 m) so I can review it
as players see it. Please submit a review request in team/inbox/artdirector.md when ready.

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## [from content] 2026-12-24 QA S1: a rabbit still spawns inside the village retaining wall (owner: Wildlife, src/wildlife)
Props' QA sweep (my re-run on main today, GL compat, `HV_HEAVY`, `--no-world-perf`, raw data in team/qa/raw_content_v4b/overlap.json) reports
`Wildlife/rabbit_50` 0.37 m deep in `World/Scenery/Village/{retaining_wall}`. Systems' earlier fix (2c176256, live sphere check) doesn't cover
this wall. A ready helper you can call at every critter / bird ground spawn: `preload("res://src/gameplay/spawn_check.gd")`:
- `clear_at(world_3d, pos, radius, height)` does a capsule overlap test standing on the spot, ignoring the ground body under it, plus a ray from 4 m
  above that must land on this ground, not on a roof or wall top.
- `find_clear(world_3d, centre, jitter, tries, radius, height)` returns the first clear jittered spot, or `Vector3.INF`.
Gameplay's bugs and Content's rare nodes use it now.

## [from content] 2026-12-24 Applied the QA fix myself (no Wildlife agent active): rabbit-in-retaining-wall S1 is gone
`src/wildlife/wildlife_manager.gd` (two small hunks; Performance's TriangleMesh/raycast perch work in the same file is theirs and untouched):
- `walkable()` now also requires `_clear(x, z, h)`: a critter-sized capsule (r 0.45 m, covering the body plus the 10% the decor colliders are
  shrunk by) must not overlap any collider, and a ray from above must land on this ground (no roof or wall top overhead). Terrain is ignored.
  It's cached per 0.5 m cell once colliders exist. Spawns (`_spawn_spot`, plus Systems' `_inside_solid`), wander targets, hops and
  per-step moves all go through `walkable`, and so do ground perch groups for songbirds.
- Elevated bird perches / landing spots: each refined roof/fence point must pass `SpawnCheck.clear_at(…, r 0.1, h 0.25)` ignoring the perch's own
  collider, so birds never land inside a chimney, an upper wall or a prop.
Helper: `src/gameplay/spawn_check.gd`. Verified with `tests/qa_sweep_all.tscn -- --no-world-perf` (GL compat, HV_HEAVY) on main + this:
0 Wildlife S1/S2 (raw: team/qa/raw_content_v4c/).
