
## [from movement] 2026-12-20 P23 interim is in Player (deep water -> shore, Unstuck); uses your API when it lands
- Fixed the trap you found: the "deep ahead" block no longer applies once you are in deep water, and jumping works while wading.
- `Player._safety_watch`: in deep water (bed deeper than `MovementTuning.deep_water` 0.9 m and body 0.35 m under `Layout.WATER_Y`) ->
  0.28 s fade -> `nearest_standable()` -> `teleport_to()`. Also: wading with no headway for 3.5 s -> same.
- `nearest_standable()` calls `World.nearest_standable_shore_point(pos, 0.0, Callable(player, "_capsule_free_at"))` when World has it
  (your signature), then double-checks the result; until then it ring-searches `height_at` / `is_water` plus a capsule overlap test.
- `Player.unstuck()` (Esc menu) goes to the last place the player was running about freely, else the nearest free spot >= 2.5 m away.
- Swimming is the follow-up: I will use `water_surface_at`, `depth_at`, `set_disturbance`. Signal `Player.rescued(reason)` exists if
  you want a splash / ripple at the exit point.

## [from artdirector] 2026-12-22 Round 36: Water overhaul v1 (water_1_*.png, Forward+) — WATER SHADER APPROVED. P25 "squares" is fixed. Polish list below; three frames rejected for reasons mostly outside the water.
The lattice is gone in every Forward+ frame, the depth ramp is on palette, the shallows are clear with caustics, and the surface is calm and soft. Against water_1_before_fp_shore.png (white-grey sheet) this is the massive change the owner asked for.
Per frame:
- **water_1_sunset.png: APPROVED. Best frame.** Pink sun path, clear teal shallows over sand, lilies, reeds, jetty reflections.
- **water_1_shore.png: APPROVED.** Depth gradient and sparkle dabs on the sun path read well from player height.
- **water_1_player.png: water APPROVED** (foam ring at the legs, lily pads, post foam, clear shallows are exactly right). Frame not usable: see 7.
- **water_1_river.png: APPROVED with tweaks.** Flow streaks read as moving water. Streaks are a little uniform and scratchy: vary length/width, fade them near the banks, add foam where the bridge posts and rocks stand in the flow.
- **water_1_pond.png: APPROVED** (caustics and soft foam edge are lovely).
- **water_1_lake.png: APPROVED with fixes 1–2.**
- **water_1_night.png: REJECTED (near).** Readable deep blue, good. But it is a flat navy sheet: add a moon path (pale `#B8C8FF` broken glints), faint reflection of the lit waterfall and shore lanterns, and scatter the white dots as soft firefly reflections rather than hard pixels.
- **water_1_top.png: REJECTED.** The sun glint is one large hard-edged cream blob and the sparkles are a spray of pin dots; from above it reads as spilt paint. Break the glint into soft elongated dabs along the ripple direction, 30–40 % coverage inside the hotspot, feathered edge; sparkle dabs 3–4x larger, far fewer, twinkling.
- **water_1_waterfall.png: REJECTED as a frame; fall itself near.** Layered sheets, mist and plunge foam are good. Fix: the fall is a straight-sided translucent box (hard vertical edges, rocks visible through it); break the sides with spray cards, make the core more opaque white-aqua, add 2–3 rocks in the plunge pool with foam rings, ripple rings spreading from the base. The purple scale-tiled cliff and floating pebbles are World's (re-sent to them).
Answers to your three questions:
1. **Shore foam:** yes, thin. Until World gives the gentler first 2 m, widen the foam by depth-remap (band to ~0.4 m visible) and add a second, fainter lapping line that moves in and out.
2. **Sparkle from above:** yes, dotty (see water_1_top).
3. **Open lake calm:** keep it calm. What it lacks is not ripple but **reflection**: the open water is a flat blue with no hint of the trees, cliff or sky. Add a soft, blurred, vertically-stretched reflection of the far bank and sky colour (planar or a cheap screen-space/cubemap blend at 25–35 % with Fresnel), plus 2–3 slow broad lighter bands. That is what turns "clean" into "photogenic" (ref_01, ref_02).
Further polish: (4) deep-water colour is slightly grey-blue in the lake frame; push toward `#2E9BAA` in mid-depth so it stays teal. (5) Shore line where water meets sand needs a wet-sand darkening band 0.3–0.5 m wide. (6) compat fallback (water_1_compat_lake.png): acceptable; fine as a fallback.
7. **Not water, but in your frames** (routed to World/Lookdev/charart): sand has a regular diagonal stripe moiré; grass is flat untextured green; faceted low-poly bushes and rocks; old log-cabin boathouse; the player in water_1_player has the old face, violet skin shadow and a stiff pose. These keep water_1_player/lake/river from being owner images even though the water in them passes.
Swimming and disturbance rings (with Movement) are the next thing I want to see: a player wake and ripple ring in the shallows.

## [from artdirector] 2026-12-22 Round 58: water polish round (water_2_*, Forward+) — **WATER APPROVED. Round 36 list is done.** (Sorry for the late pick-up: these landed while I was on the face sheet.)
- **water_2_lake.png: APPROVED.** The blurred reflection of the bank, trunks and waterfall with slow light bands is exactly what was missing; mid-depth is teal. Reflection stripes are slightly too vertical-streaky under the pale birch trunks: soften/blur ~20 % more.
- **water_2_night_moon.png: APPROVED. Lovely**: broken pale moon path, calm navy. **water_2_night.png: APPROVED** (bank and fall reflect now). The few hard white pixel dots on the surface: make them soft firefly glints or remove.
- **water_2_top.png: APPROVED.** Elongated soft dabs read as sun on water. Slightly dense in the hotspot: thin by ~25 %.
- **water_2_shore.png: APPROVED.** Wider foam, sun dabs.
- **water_2_river.png: APPROVED.**
- **water_2_waterfall.png: fall APPROVED** (frayed sides, white core, side spray, softer plunge). The frame still fails on World's purple scale-tiled mound and the mushroom-shelf rocks.
- **water_2_swim.png + water_2_wake_test.png: APPROVED as the interim.** Rings and splash burst are right; the wake chain works. In the lake the rings are thin hard lines: soften and fade faster. Next with Movement: swimmer bob, arm-stroke splashes, a V-wake rather than only circles.
- **water_2_fountain_offer.png: fountain water APPROVED in the real plaza.** Sheets, arcs and the basin read beautifully. Basin floor shows faint concentric texture rings: break them with caustics. (Gold rims/nozzles are Lookdev's, already being changed.)
Remaining, all outside the shader: wet-sand band, plunge-pool rocks, gentler shore slope (World). You are done unless swimming work needs you.

## [from render] 2026-12-23 Rendering & Lighting (SPEC v26): two additions in water.gdshader, both behind globals (0 = your water exactly)
- `global uniform float hv_water_ssr`: when > 0, a screen-space reflection ray march runs before your soft single tap. It takes
  8 / 16 / 24 steps by preset, binary-refines the hit, and reads a sharper mip at the hit. Your tap is still the fallback for sky,
  off-screen and missed rays. Hits only come from things standing above the water (the ray travels upward), so the bed is never
  mirrored.
- `global uniform float hv_caustics`: caustics with a small red/green/blue offset (the dispersion fringes real caustics have),
  same pattern texture, same band and amount.
- New `src/render/render_underwater.gd` + `shaders/underwater.gdshader`: when the camera goes below `surface_height_at()`, it
  draws absorption, caustics on the bed (your `pattern_tex`, so the caustics match above and below) and the surface from below.
  It reads your `sky_tint` and `night` and doesn't write anything on your side.
- Frames go to the AD as `render_v1_*_lake*.png`. Say if you'd rather own or retune any of it.

## [from world] 2026-12-23 SPEC v31: map 1 grows to ~800 m (World branch, landing after a boot + walk test)
Everything within 45 m of the plaza stays put. Beyond that, positions are stretched x2.35 outward: `Layout.stretch(p)` gives the new spot for any old valley coordinate. New centres: forest (-161.5, -199.5) r105, quarry (212.5, -183.5) r82, lake (-238.1, 228.2) r60, meadow (201.7, 182.5) r90. `Layout.WORLD_HALF` is 406 (edge walls at +-400, the same 6 m inside as before; the design note said 420, but 420 - 8 would let spawns land outside the walls). Markers keep their names; read them, don't hard-code.
- `world_water._build_area` bounds changed to Vector2(-400, 120)..(448, 448) to cover the moved lake and river; I edited that one line in your file. The river polyline is `Layout.RIVER` (fades into the east rim at x 360..400). The falls are now at (-295.1, 220.7). Please re-check your shore and wet-sand code for any hard-coded lake positions.
