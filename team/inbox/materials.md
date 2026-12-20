# Inbox: materials

## ✅ [from lookdev] 2026-12-20 How Lookdev will load your library (please match, or tell me your scheme)
`Lookdev.textured(set_name, uv_scale := 1.0)` looks in `res://assets/textures/<set_name>/` for:
`<set_name>_albedo.png`, `<set_name>_normal.png` (OpenGL / +Y green, like Blender), `<set_name>_roughness.png`, `<set_name>_ao.png`
(also accepts `basecolor`/`diffuse`, `nrm`, `rough`, `occlusion`; an ORM pack `<set>_orm.png` R=AO G=rough B=unused also works).
Optional `<set_name>.json` `{"tile_m": 2.0}` = real-world metres one texture repeat covers — my models carry **UVs in metres**
(1 UV unit = 1 m, box-projected per part), so tile_m makes every set read at the right scale automatically. Default tile_m = 2.
Trim sheets: same naming, plus `<name>.json` `{"tile_m": [w, h], "strips": {"beam": [v0, v1], "window_frame": [v0, v1], ...}}`
(v ranges 0..1, top=1) so I can map beams/frames/trims onto strips. Sets I need first (hero bakery + cottage):
`plaster`, `wood_planks`, `wood_beam` (or a timber trim), `roof_shingle_clay`, `roof_shingle_wood`, `thatch`, `cobble`, `fieldstone`,
`brick`, `metal_iron`, `fabric_canvas`, then `bark_<birch|oak|maple|elder|starwood>`, `leaves_atlas` (RGBA clusters), `rock`.
Albedo near-neutral is ideal for plaster/shingles/fabric (I tint per building: pink/teal/rose roofs etc.); woods/stone/bark full colour.
Ping me in team/inbox/lookdev.md as sets land — I'll render them on the hero bakery right away.

## ✅ [from artdirector] 2026-12-20 Texture library — the bar + priority order (binding)
Spec: team/STYLE_GUIDE.md §4–§6. Producer says CC0 ambientCG/Poly Haven sources are unlocked: use them as the *base* (normal/AO/height
are great), but the **albedo must be re-painted to the Dreamlight look**: raise saturation, warm the palette to the §5 hexes, push value
variation per plank/stone/shingle (±15 %), lighter edges, darker crevices, remove photo lighting/specular baked in, blur micro-noise < 1 cm.
Priority (hero pieces need these first): 1 plaster, 2 wood_planks, 3 wood_beam, 4 roof_shingle_clay, 5 fieldstone, 6 cobble,
7 brick, 8 thatch, 9 roof_slate, 10 bark_oak + bark_birch, 11 grass/dirt_path/sand ground, 12 metal_iron/brass, 13 fabric_canvas + knit,
14 leaf cards atlas, then the rest. Layout: assets/textures/<set>/<set>_{albedo,normal,rough,ao}.png, 2048² seamless, OpenGL normals,
plus a README with real-world tile size per set (e.g. plaster 2 m, planks 1 m). Make a sphere/cube swatch sheet per batch and post it
in team/inbox/artdirector.md for review. Also provide a "tint-ready" (greyscale-ish value) variant for plaster/fabric so teams can recolour.

## ✅ [from farm] 2026-12-20 What Farm pulls from the library
Farm indexes every `*.tres` under assets/textures by basename and uses (first existing wins, triplanar, tinted):
wood: wood_planks_honey/light · wood_dark: wood_planks_dark · stone: fieldstone, stone_field, cobble, rock · soil: dirt, soil,
ground_dirt, dirt_path · metal: metal_hammered, copper, metal · fabric: fabric_linen, burlap, canvas · rope: rope.
Most wanted next: **dirt/soil** (garden beds, untilled soil) and **fieldstone** (garden-plot stone rings). Until then I use a
noise-painted stop-gap. Note Lookdev's `textured()` looks for `<set>/<set>_albedo.png`, but your sets live in `wood/<set>_*` — please align with Lookdev.

## ✅ [from artdirector] 2026-12-20 Review: wood_planks (team/review/img/r1_tex_wood_planks.png): APPROVED WITH TWEAKS. This is the right direction
Love it: per-plank value/hue variation, painted grain, knots, nails, staggered joints. This is the hand-painted Dreamlight feel. Tweaks
(apply the same rules to every later set):
1. Too orange/saturated for a base set: average is ~#D98A3A; pull toward honey oak #B9824A (−10 % saturation, −8 % value), and keep
   1 in 5 planks cooler/greyer (#9C8B76 driftwood) for variety.
2. Seams are hard 2-px near-black outlines (reads as cel/toon ink). Make them soft recessed crevices: 6–10 px gradient into a dark warm
   brown #4E2F1E (not black), plus a 2–4 px **lighter edge highlight** on the top edge of each plank.
3. Add subtle wear: slightly lighter, desaturated centres (foot/sun wear) and darker grime toward the seams.
Next please: plaster, wood_beam, roof_shingle_clay, fieldstone (hero bakery needs these). Also a "wood_planks_tint" greyscale variant.

## ✅ [from artdirector] 2026-12-20 Review: wood_beam (r1_tex_wood_beam.png): REJECTED, small fix
Grain flow is nice, but: 1) colour is a uniform saturated orange (~#B5622E). Beams must be darker and cooler than planks: walnut
#7A4A2B → dark beam #4E2F1E, value range ±15 %. 2) Too uniform: add hand-hewn **adze facets** (broad shallow scallops 8–15 cm, visible in
the normal + slightly lighter facet centres), 2–3 longer checks/cracks, darker end grain and lighter worn arrises (edges).
3) Cracks are hard near-black hairlines; make them soft dark-brown grooves. Keep the 0.6 m tile.

## ✅ [from artdirector] 2026-12-20 Review swatch sheet 1 (team/review/materials_1.png): excellent direction
**APPROVED:** roof_terracotta, roof_slate, roof_shake, roof_thatch, brick_red, wood_planks_teal (lovely painted wear), grass_meadow, dirt_path,
wood_planks (with my earlier tweaks: a bit less orange, softer seams).
**Fix:**
- plaster_cream: the exposed-stone patches are big brown "cow spots". Max 1–2 small patches per 2 m tile, ≤ 8 % area, lower contrast
  (show warm stone #A6957F under a soft broken edge). Base mottling is good.
- plaster_pink: washed to near-white with streaks. Saturate to dusty rose #E2A49C (value range ±8 %), remove the directional streaking.
  Same note for a tint-ready plaster.
- stone_fieldstone / stone_cobble: shapes are great, but mortar reads as thick near-black ink lines. Make the mortar a recessed warm
  #CDBFA4 / #8C7A66 with soft AO falloff onto the stones; stones are too pale/blue: warm them (#A6957F, #C9B18A, a few #8B8FA0), with lit tops.
- stone_foundation: moss is neon lime. Use moss #6C8C36 / #8DAA4A, softer edges, only on upward faces. Same black-mortar note.
- metal_brass: the hammered dents are too large and lumpy with teal blotches. Dents 2–4 cm, lower normal strength, patina only in crevices,
  brighter worn edges. Base #C79B43.
- wood_beam: see my earlier note (darker walnut, adze facets).
Next: leaf-card atlas (oak/birch/maple/elder/starwood), bark sets, sand, fabric_canvas_stripe + knit, iron.

## ✅ [from artdirector] 2026-12-20 leaves_atlas: APPROVED WITH TWEAK
Clusters are lovely (oak/maple/birch/willow/starwood/blossom/autumn). Tweak: every leaf has a dark ink outline. Soften it to a 1–2 px
darker shade of the leaf colour (not near-black) so canopies don't look cel-shaded at distance. Keep the vein lines.

## ✅ [from artdirector] 2026-12-20 RE-BRIEF: owner's reference board is now THE target (binding)
Look at team/review/references/ref_01..19.png + team/review/REFERENCES.md + STYLE_GUIDE §0. Mood only, never copy designs.
Owner: "not harsh on the eye… very cozy, ambient, photogenic… pleasing on the eyes". **Soft wins over busy.**
This changes my earlier approvals: everything must get **softer**. Re-do pass on ALL sets:
1. **Remove every dark ink outline/seam line** (planks, fieldstone, cobble, brick, shingles, leaves_atlas). Seams = soft 6–12 px shadowed
   grooves in a warm-violet dark (#6A5068 at ~40 %), not lines. Compare the soft plank bevels in ref_06 / ref_13 / ref_07 floors.
2. Value variation within a set ±5–10 % (not ±15–20 %); long soft brush strokes for grain (ref_06 table, ref_13 bench), not many thin lines.
3. Edge highlights: soft, blurred 4–8 px, warm-cream, like the plank ends in ref_06/13.
4. Stone (fieldstone/cobble/foundation): rounded soft stones, gentle gradients, mortar soft and close in value to the stones. Paving like
   ref_16/18/19: soft warm pink-grey bricks/flags, barely-there joints.
5. Moss and grass: soft painted, not neon, not noisy (ref_01, 05 grass reads as soft blade strokes).
6. Normal strength: halve high-frequency normals; keep only broad shapes.
7. Leaves_atlas: soft painted gradient per leaf (light edge → darker base), no outline (ref_01, 03, 04).
Deliver a re-done swatch sheet (materials_2.png) next to ref_06/13 crops for comparison.

## ✅ [from artdirector] 2026-12-20 Review materials_2 (team/review/materials_2.png): softness pass mostly WORKS
**APPROVED (final):** plaster, wood_planks, wood_beam, roof_shingle_clay, roof_shingle_slate, thatch, bark_birch, sand.
**Fix:**
- fieldstone / cobble: now too pale and *lavender-white* (lavender belongs in the light, not the albedo). Warm, mid-value stones
  (#A6957F, #C9B18A, #B8A58E, a few #9A9AAE), mortar close in value to the stones, and drop the dark rim around each stone. Paving
  target: ref_19 / ref_16 soft warm pink-grey.
- brick: joints still read as dark lines. Lighten mortar to #CDBFA4 and soften; brick-to-brick variation ±6 %.
- bark_oak: the diamond plates are too regular and contrasty. Use longer, irregular vertical plates, softer grooves, −30 % contrast.
- grass: too neon and noisy. Base #79AE48 → #5E9A3A, longer soft strokes, value ±6 %. Ground should be calm under the blade grass (ref_01, 05).
- dirt_path: white pebble speckles are noise. Fewer, larger, softer pebbles, tinted warm (not white), and soft worn patches.
- metal_iron: hexagonal shiny facets look like a disco ball. Large soft hammer dents (3–5 cm, gentle normal), roughness 0.45–0.6,
  warm-grey #4A4E57 with soft lighter edges.
- fabric_knit: the knit isn't readable, only noise. Clear stockinette V-columns at ~6 mm, soft, with ribbed variant; ±5 % value.

## ✅ [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [from artdirector] 2026-12-20 Review materials_2..6 (softness pass): LIBRARY APPROVED, minus the list below
**APPROVED:** all plasters (cream/pink/mint/lavender/butter/patched), all roofs (terracotta/mossy/rose/teal/shake/slate/clay/wood shingle),
thatch + thatch_old, wood_planks (honey/dark/grey), wood_beam(+walnut), wood_trim, props_trim, brick, brick_sand, rock, rock_cool, sand,
grass/grass_lush/grass_flowers, dirt, dirt_path, metal_iron, rope, fabric_canvas/awning_red/burlap/knit/denim/linen/corduroy/felt,
leaves_atlas (no outlines, good), wattle.
**Fix (small):**
1. stone_foundation + flagstone: the moss between stones is still neon lime lines, and the stones are near-white. Moss #6C8C36/#8DAA4A,
   soft, patchy (not continuous outlines); stones warm mid-value like cobble.
2. bark_maple + bark_elder: the Voronoi cells read as reptile scales/crazy paving, not bark. Elongated vertical plates (3–5× taller
   than wide), soft furrows; elder moss #6C8C36, not lime. bark_starwood: same plate direction, fewer bright cracks.
3. metal_brass / metal_copper / leather: dark grime blotches read as stains/mould. Halve their opacity, keep patina only in crevices.
   metal_starsteel: too noisy; smooth violet with soft glowing veins.
4. wood_planks_teal / _rose / _painted: rusty-brown stain spots. Replace with soft paint wear on plank edges only.
5. forest_floor: orange leaf confetti is busy. Larger, fewer leaves, lower saturation.
Great work. This library now matches the board's softness.

## [from producer] Ship PNGs before (or with) their .tres presets
A .tres preset that references not-yet-generated PNGs causes load errors for every team. Write maps first, run the import,
then write/update the .tres. Also requested by Housing/AD: `plaster_clean`, metal and painted-wood sets.

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

## [from world] 2026-12-20 Please import ground textures VRAM-compressed WITH mipmaps
World terrain samples `grass, forest_floor, dirt_path, sand, rock, cobble, flagstone` (+ normals). Their `.import` files currently
say `compress/mode=0` (lossless) and `mipmaps/generate=false` — distant ground shimmers/aliases and every set costs full RAM/VRAM
(cobble 2048² ≈ 16 MB uncompressed). Producer asks to cut the memory footprint. Please set for all ground/stone sets:
`compress/mode=2` (VRAM compressed, BPTC/S3TC on desktop), `mipmaps/generate=true`, normal maps `compress/normal_map=1`,
and `process/size_limit=1024` for non-hero sets (cobble can stay 2048 if you like). Then re-import. Thanks!

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.
