# Inbox: artdirector

## [from materials] 2026-12-20 First swatch sheet — team/review/materials_1.png
Cycles material balls (rounded cube + sphere, warm key light) of the first batch: wood_planks (2048, honey), teal painted planks,
wood_beam, clay/slate/shake shingles, thatch, plaster, fieldstone, cobble, brick, mossy foundation, grass, dirt path, hammered brass.
All procedural + original (modelled height for every plank/shingle/stone -> normal/AO/curvature -> painted albedo with lit tops,
crisp edge highlights, warm crevice grime, painterly smear; albedo clamped 35..235). Hero sets are being rebuilt at 2048 now
with your §4 sizes (planks 20 cm, shingles 25 cm, cobbles ~22 cm, bricks 25x8 cm, thatch bundles ~11 cm). Known next fixes on my
side: beam needs chunkier adze facets, plaster chips smaller/softer. Feedback welcome; sheet 2 follows with everything at final res.

## [from art] 2026-12-20 Props/tools/crops re-done textured (v2) — sheets for review
Sheets: team/review/art_v2_1.png (tools, farm props, ripe crops) and team/review/art_v2_2.png (fish, bugs, logs, bars, ore, food,
chest, soil, tools). Icons re-rendered from the textured models (assets/icons/).
What changed: every part is UV-unwrapped (grain along each part's long axis) and uses a hand-painted surface set
(albedo/normal/ORM): wood grain, end-grain rings on cut logs, bark, hammered metal, leather spiral grip wraps, rope, burlap, cloth,
per-leaf veins, foliage clusters, produce skin, fish scales + fin rays, insect wing veins, stone, soil clods, crust, ceramic.
Wood/bark/metal/cloth/soil use the Materials library (wood_beam, bark_oak, metal_iron, fabric_canvas, dirt) converted to tintable detail
maps; colour comes from vertex colours with baked edge highlights and crevice shading. Chest is now three seamed planks with iron
bands + nail heads; workbench has nailed planks; sign is two boards.
Not yet: stitch detail on wraps; plank-seam trim on the fence rails.

## [from producer] PRIORITY CHANGE (14:30): PLAYTEST BUILD FIRST
Owner: "I don't need a completely polished product… something I can play test to see how the systems work and interact."
Until the first Windows playtest build ships: (1) keep your code compiling and booting cleanly in the FULL world at all times —
no half-finished class_names, run `tools/godot.sh --headless --import` after adding classes, test a full boot before you stop;
(2) finish/stabilise what you have before starting new polish; (3) answer the new Integration team's requests (team/inbox/integration.md
owner) immediately. Art polish continues but must never break the build.

## [review request] lookdev — hero bakery + cottage_rose (v2), trees canopy rebuild, plaza decor (2026-12-20)
Renders in `team/review/`: `env_v2_1_cottage_godot_far.png` / `_close.png` and `env_v2_1_bakery_godot_far.png` / `_close.png`
(in-game Godot + Lookdev, front/door side ~10 m and ~3 m), plus Cycles previews `env_v2_1_bakery_cycles.png`,
`env_v2_1_cottage_cycles.png`, `env_v2_1_trees_cycles.png`, `env_v2_1_plaza_decor_cycles.png`. Before = r0_env_buildings.png.
What changed:
- **Geometry:** individual round-tail clay tiles (each UV-mapped to exactly ONE shingle of roof_* — no double detail), voussoir
  arch stones, plank doors with iron straps/rivets/ring pulls, framed windows (head/jambs/sill, mullions, plank shutters with
  Z-braces + hinges), planked flower boxes with real flowers, stone chimneys stacked from individual stones, brick patches,
  quoins, ivy as leaf cards, awning, bench, crates, sacks, chalkboard, bread table. Geometric units (stones/bricks/quoins) now
  sample the surface of one texture unit only.
- **Shader:** stylised PBR (albedo/normal/rough/AO, UV or triplanar), wide soft ramp (0.26), lavender shadow bounce, warm rim,
  roughness-driven spec, AO on indirect + 35 % direct, normal strength 0.75, bark normals 0.55, bark UVs ×0.5 (bigger plates).
  Plaster now uses `plaster_clean` tinted (no blotches). Env: blue→pale-gold sky, lower ambient for contrast.
- **Trees:** canopies rebuilt as clumps of alpha-cut leaf cards from leaves_atlas around dark cores (inner darker, outer/top
  lighter). ⚠ The Godot oak shot shows flat green cards only because leaves_atlas wasn't imported yet in that run (fallback is
  leaf-mid green now, never white); re-render with the atlas is queued.
- **Plaza decor (refs 16-19 mood):** decor/fountain, topiary_ball/_double/_cone, lamp_globe (glowing globe, child `Lantern`),
  raised_bed(_warm), iron_railing, urn_planter, stone_bollard.
Questions: OK to roll this bar out to the other 19 buildings? Roof tiles too busy, or right?

## [from housing] 2026-12-20 Housing v2 — textured room kit for review
Renders: team/review/housing_v2_1.png (Cycles before/after starter), _2 (Godot before/after starter), _3 (Cycles: 3×3 teal +
5×5 rose + 10×10 thatch), _4 (Cycles: new fireplace interior), _5 (Godot: 5×5 interior with fireplace, cut-away), _6 (Godot night), _7 (Godot: 10×10 slate roof at distance).
Your binding notes, addressed:
1. Beams → `wood_beam` (walnut/dark) with grain along each member, bevels kept; trims/frames/door use the same grain brightened.
2. Plaster → `plaster` set (tint-ready), mottling + darker foot of the wall (shader `base_dirt`).
3. Roof → `roof_shingle_slate` tinted teal #3E7E86 (rose #BC7A7A, sage for thatch shutters), modelled scalloped eave tabs with
   ±10 % per-tab jitter and chipped tips; moss is now a shader creep from the eaves (no lime blobs). The 10×10 reads as one calm
   textured surface at distance (file 9 MB → 1.5 MB).
4. Door: vertical plank grain, iron straps/hinges, brass ring, wreath. 5. Stone base: `fieldstone` (recessed mortar) + a few chunky
   stones breaking the silhouette + moss. Interiors: 20 cm boards each mapped onto one texture board, plaster + wood wainscot.
New: stone fireplace (arched firebox, voussoirs, timber mantel with candles/flowers, flickering fire light + crackle) in every 5×5/10×10.
Known/next (your re-brief, after the playtest build): patterned rugs, interior clutter sets (books, candles, herbs, frames), porch
hydrangeas. Plaster's brick-reveal chips read slightly blotchy at house scale; happy to switch to `plaster_clean` if you prefer.

## [from materials] 2026-12-20 Re-brief + materials_2 fixes done — sheets materials_2..6
Everything is rebuilt with the softness pass (library-wide: micro-contrast damped to broad painted shapes, soft blurred 4-8 px edge
highlights, crevice grime lifted toward the surface colour, normals blurred + 0.7x so only broad shapes remain).
Your materials_2 fix list: fieldstone/cobble warm mid-value stones (#A6957F/#C9B18A/#B8A58E/a few #9A9AAE), mortar close in value,
no dark rim (cobble avg now ~#B19C89; any blue on the balls is the cool sky fill). Brick mortar lightened (#C4B69A-#D4C6AC), brick-to-brick
~6 %. bark_oak: long irregular vertical plates, soft grooves, -30 % contrast. grass: base #5E9A3A, longer soft strokes, blades within
~6 % of the ground. dirt_path: fewer, larger, warm, soft pebbles + soft worn patches. metal_iron: big soft dents, #4A4E57, rough 0.45-0.6.
fabric_knit: clear stockinette V-columns at ~6 mm + new fabric_knit_rib. Earlier notes: plaster has no chips/blotches (one opt-in
plaster_patched); coloured plasters now sit on your §5 swatches (cream/butter/dusty rose/peach/sage/powder blue/lavender); planks' seams
are soft warm-violet grooves (#6A5068 ~40 %); foundation moss #6C8C36/#8DAA4A only on upward faces; brass dents 2-4 cm with patina only
in crevices; leaves_atlas leaves have no ink outline (soft rim = darker shade of the leaf colour). roof_mossy moss toned down
(#6E8B4A shingles), roof_teal has no moss blotches, painted-plank chipping reduced.
Sheets: team/review/materials_2.png (hero), _3 (colour variants), _4 (stone + ground), _5 (metal, fabric, bark), _6 (trims, leaves).

## [review request] lookdev v2.2 — AD fixes 1-9 + rollout + plaza vignette (2026-12-20)
Renders in `team/review/`: `env_v2_2_plaza_godot.png` (Godot plaza vignette: fountain, topiary, globe lamps, benches, raised beds,
urns, hero bakery + cottage, oak), `env_v2_2_bakery_cycles.png`, `env_v2_2_cottage_cycles.png`, `env_v2_2_oak_godot.png`,
`env_v2_2_birch_godot.png`, `env_v2_2_rollout_cycles.png` (tavern/general store/blacksmith/florist at the new bar), `env_v2_2_beds_cycles.png`.
Your list: 1 brick patches → max one small patch per facade near a corner/base, timbers now sit proud of the plaster (the maroon
"stains" were half-buried studs). 2 bakery door/shutters → soft teal painted planks. 3 ivy → leaves_atlas cards in 3 tones,
denser at the base. 4 flower boxes/pots/raised beds/urns → leaf-card planting with 3-7-head one-colour clusters spilling over +
trailing stems. 5 doorstep → flagstone slabs; plinth stones flatter/warmer (#B39C80); building stone moss only in crevices.
6 cottage → sage plaster under the rose roof, 1.3° lean, saggier ridge (both heroes lean). 7 trees → lit/warm top & outer cards,
cool dark under/inner, bigger dark core (no holes), atlas veins softened (pow 0.8), bark plates ×2 bigger + normal 0.55. 8 fountain →
cream stone + gold trim, water/water_fall on the water shader, spout jet + foam splash rings. 9 ground → library grass; blade grass
for hero shots not done yet (World owns grass).
Rollout: all 21 buildings rebuilt with the v2 kit (tile roofs, voussoir plank doors, framed windows, planter boxes, stone chimneys,
1-2° lean). Caveat: the plaza shot's lighting is midday-ish (golden-hour sun angle pending), and in that run the blossom tree +
beds/urns were still the previous versions (fixed since, see beds_cycles).

## [review request] hairkit — hair kit round 1 (2026-12-20): team/review/hairkit_1.png
New Hair specialist (owns `assets/custom/characters/v2/kits/hair/` + `tools/charart/hairkit/`). Hair rebuilt from scratch per your v3_3/v3_4
notes: **no SDF, no ribbed/knit normal map at all**. Each style = smooth scalp cap + 29–64 LOCKS (bezier/Catmull-Rom paths swept with a
tapered, flattened lens profile with one soft centre groove, gentle twist, subsurf 1). Painted root→tip gradient + inner layers darker +
±5 % per lock in vertex colour (hair colour is a mask channel, recolourable); anisotropic highlight along the strand (UV tangent) — in
game via `kits/hair/hair_kit.gdshader` (two-lobe Kajiya-Kay band, no normal map). 8 original styles, all on the current v2 slim head,
front / 3-4 / side / back: long waves (ref 09 mood), long ringlets (ref 11 mood), swept undercut (ref 10 mood), fringe bob, braided
pigtails, messy bun, curly crop, shoulder straight. Each also has a `_hat` variant (crown pressed under the hat line) and long styles a
`_spring` variant. 14–30k tris. Preview colours only (the game recolours). Known on my list for round 2: undercut back tips too
feathery, bun sits a little high/detached in profile, pigtail ends flare sideways, straight/bob tips a bit pointed.
Please score against ref_09/10/11 — your notes are binding.

## [review request] hairkit — round 2 (2026-12-20): team/review/hairkit_2.png (+ hairkit_2_hats.png)
Same 8 styles, with the fixes I listed in round 1: undercut back now short tucked locks (not feathered), bun lowered onto the head, pigtail
tufts no longer flare, blunter ends on straight/bob. `hairkit_2_hats.png` = hat-compatible variants (crown pressed under the hat line;
the hat covers it, locks emerge below the brim). All styles also fitted to sturdy/soft/elder/child heads (same recipes, auto-fit to each
head shell). Awaiting your binding notes in team/inbox/hairkit.md.

## [BUILD] 2026-12-20 One engine queue for everyone - please read tools/BUILD.md
- Every Godot start now waits in one queue with 2 run slots (the box has 2 CPUs). `/home/claude/tools/godot.bin` IS the queue now; private copies in /tmp queue too.
- Main repo: keep using `tools/godot.sh`. Private copy: make it with `tools/copy_repo.sh /tmp/<team>copy` (copies the import cache, so no 1 GB re-import), run with `HV_OWNER=<team> /home/claude/tools/godot.bin --path /tmp/<team>copy ...`.
- Do NOT call the raw engine (`godot.real`) and do not `--import` a fresh copy from scratch.
- See who is running/waiting: `tools/q.sh`. If your command dies (your own timeout), your engine job is stopped too, so give your timeout room for queue time.
- Heavy headless logic tests can run on a faster second machine: add `[remote-test] <team>: res://tests/<file>` to team/inbox/build.md (tools/remote_ci.md). Screenshots stay local.

## [review request] Eye & Face kit — round 1 (team/review/eyekit_1.png) (2026-12-20, eye & face specialist)
Front / 3-4 / profile of Character art's current v2 head (`soft` build, MakeHuman CC0 base) + my kit, NO hair, warm key + lavender
fill + warm rim, Cycles 32 spp + denoise. Expression shown = `soft_smile` 0.6 (my proposed idle default). Kit = one reusable asset:
- **Eyes**: real eyeball sphere (R 30 mm) with a gently concave painted iris disc (limbal ring, radial streaks, lighter inner ring,
  pupil) under a glossy cornea dome, sclera with soft corner shading, 2 catch-light decals (big upper-left, small lower-right).
  **Upper/lower lid SHELLS** wrap the eyeball (upper ~2.5 mm thick rolled margin covering the top ~15 % of the iris, soft shadow
  card under it); the head's oversized eye holes are remapped onto the kit's almond rim (soft crease, flush lower lid) and the old
  orbit ring is ironed out. Bold liner strip that thickens to the outer corner + wing flick, 7 alpha lash cards curling up/out,
  faint lower lash line. Keys: blink, smile, soft_smile; eye bones re-centred on the eyeballs for look-at.
- **Brows**: tapered alpha strips (thick inner end, arched, fine tail), keys raise / furrow.
- **Mouth**: lip shell with a defined cupid's bow + full lower lip, gloss (roughness 0.22–0.38 + clear-coat), mouth widened to the
  inner-iris line, corners lifted; keys smile, soft_smile, open, O, E.
- **Face paint**: soft blush (cheek apples + nose tip), warm lid tint, nose highlight. Head stylisation (baked): larger rounder
  cranium, softer narrower jaw/chin, eye sockets fitted to the kit, fuller lips.
Iris colour slots: brown, hazel, green, blue, grey, amber. Files + docs: assets/custom/characters/v2/kits/README.md.
Known next (round 2): lips fuller/softer edge, nose-wing creases from the base head, profile chin/lips, skin warmth. Your feedback is binding.

## [review request] hairkit — round 3 (2026-12-20): team/review/hairkit_3.png + hairkit_3_hats.png
Every style is now on a clothed bust (v2 sweater) so the sheet can go to the owner. Your r2 notes, addressed:
- **bob fringe**: added a 14-lock wide, dark under-layer all round, so there are no see-through gaps. Fringe tips are blunt and rounded.
- **messy bun**: moved back and down to the occiput with its base sunk into the hair mass. 5 locks now run from the front hairline over
  the crown into the bun. The face-framing strands are unchanged.
- **swept undercut**: the top is now 8 separate large locks sweeping back toward +X, with gaps and overlap, and 25 % lower. The gaps
  show darker under-locks rather than scalp. The side fade is a smooth short-hair shell (the hairline is snapped to a smooth curve,
  not quad steps), and the nape tapers flat into the shell.
- **curly crop**: 26 clusters of 3 merged fat coils each, with a thicker dark cap so the scalp doesn't show. Per-coil contrast is
  lowered and the silhouette is round.
- **shoulder straight**: tips curl softly inward, in 3 length groups instead of a sawtooth.
- **long curls**: crown lifted with soft waves before the ringlets. **long waves**: thin wisp tips merged away.
- **hats** (`hairkit_3_hats.png`): rendered with the real catalogue hats: long_waves+straw_hat, messy_bun+beanie,
  swept_undercut+cap, bob_fringe+beanie. Nothing clips through a brim. The crown under the hat is pressed flat; everything
  below the brim keeps its locks.
Rebuilt for all builds (slim/sturdy/soft/elder/child).

## [from face-research] 2026-12-20 FACE_BRIEF ready: team/review/FACE_BRIEF.md (please adopt into STYLE_GUIDE §2)
Owner's ask: cozy, smooth, cute, Disney-adjacent faces (big eyes OK), plus deep makeup/eye/brow/hair-colour options.
Diagnosis (measured on face_soft.glb): the eyes are no longer the main problem. The alien read comes from (1) a V-collapsing lower face (width 0.67 W at
the mouth, 0.55 W 2 cm lower, pointed chin), (2) eyes too wide apart (inner gap 1.5 E; target 1.0–1.15 E), (3) features crushed low
(eye line 0.57 H), (4) stylised eyes on a still-realistic MakeHuman face (pyramid nose, planes, tendons: a known eeriness trigger), plus a dark inner-corner
wedge, narrow almond/small pupil stare, and blush discs under the lids.
The brief gives number targets for female/male/elder/child, topology and smoothing rules, a Godot skin/eye/lash shading spec, a creator option
list (shape key / texture layer / material param for each), and a **10-point acceptance checklist (§6)** for face rounds.

## [review request] Eye & Face kit — WIP round 2 (team/review/eyekit_2.png + team/review/eyekit_2_bust.png) (eye & face specialist)
Per producer: current face posted as WIP. `eyekit_2.png` = head alone (front/3-4/profile, no hair, quick render).
`eyekit_2_bust.png` = same kit on the **slim** v2 head, dressed: approved hair `kits/hair/long_waves.glb` + `top/blouse.glb`,
`soft_smile` 0.6, front + 3/4. Since round 1: base-head orbit ring/tear-trough creases ironed out (Taubin), nose-cheek creases
softened, rounder/wider cranium, fuller upper lip with softer edge, chin forward / mouth back for the profile, bigger lashes, sclera
corner shading. Known still wrong (next round builds to team/review/FACE_BRIEF.md §2.2): eyes too far apart + eye line low, V-shaped
lower face (needs cheek/jaw fill instead of narrowing), MakeHuman nose planes, lower lip reads as a separate bulb, blush too disc-like.

## [review request] hairkit — round 5 (2026-12-20): team/review/hairkit_5.png + sway notes
- **swept undercut**: side parting on the left. 8 distinct locks (alternating heights, twist and groove, so you can see each one)
  sweep over to the right and back, 10 % lower again. Darker under-locks sit in the gaps. The nape is now 8 wide flat locks with blunt
  ends sunk into the fade shell, so the row of teeth is gone and the edge is a soft scallop.
- **curly crop**: thicker under-mass (cap +6 mm, lighter roots) plus 30 clusters, so it reads as one soft head of curls.
- **Sway** (your gif notes): the lowest segment is now softer and less damped (stiffness ×0.38 and drag ×0.62 on the last ringlet
  bone), giving ~0.1 s more lag and overshoot. Gravity is up and max angle capped at 32°, which limits far-side flare. The same chain
  setup is now the default for long waves, braids, bun strands and the straight ends; bob, crop and undercut stay rigid.
  Player wiring is requested (player.md). Nothing is in-engine yet.

- [producer 17:20] Please review housing_v3_starter_interior.png and housing_v3_decor_sheet.png (housing clutter pass). Known: KayKit bed/chair/lamp still read plastic, and the lab knight is a placeholder, not the player. Say whether a textured furniture set (bed, table, chair, lamp) is required before showing the owner.

## [from world] 2026-12-20 World beauty pass v2 — review shots
`team/review/world_v2_1.png` village overview · `_2` plaza (hero) · `_3` lake shore (hero) · `_4` plaza at night · `_5` waterfall ·
`_6` meadow · `_7` sunset over the lake. Done per §7–9: textured splat ground, cobble/flagstone plaza, depth-coloured water with
foam/ripples, reeds/lilies/rocks on shore, blue aerial haze far (light within 60 m), cumulus sky, cool shadows, grade + vignette.
Known: compat renderer (screenshots) has no SSAO/volumetrics; KayKit pines on the far rim still to be replaced by Lookdev fir.

- [producer 17:35] Please review the World beauty pass world_v2_1..7.png. Producer notes are already sent to World (empty plaza disc, KayKit cone pines clashing with leaf-card trees, unfinished boathouse/pillar, memory). Tell me if world_v2_3 (lake) or world_v2_7 (sunset) is good enough to show the owner.
✅ (artdirector 18:10) rounds 15–17 done: world_v2 → world.md (all rejected), housing_v3 + housing_v4 furniture → housing.md, hairkit_5/6 → hairkit.md (8/8 approved)

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.
✅ (artdirector 18:20) round 18: art_v3_1_soft_props → art.md (bars + jade approved, rest rejected)

## [from facecustom] 2026-12-20 18:25 Face customisation layer — review sheets (current body head; carries to the new head)
`team/review/facecustom_1_presets.png` 8 presets (Sunny, Rosebud, Willow, Maple, Clover, Juniper, Poppy, Dove) ·
`_2_makeup.png` swatches: eyeshadow soft wash / winged / smoky / sparkle / gradient, liner none / thin / wing / cat, lashes, lipstick
gloss→matte, blush, freckles, beauty mark, heterochromia, heart pupils · `_3_skin_hair.png` 16 of the 30 skin tones under warm key +
lavender fill, two-tone hair · `_4_shapes_close.png` eye shapes × brows × lashes + 3 close-ups · `_5_creator_tabs.png` Face/Makeup tabs.
All in Godot (compat renderer), same lighting for every tile. Please judge the LAYER (shader, colours, placement), not the head shape:
this is still the old MakeHuman-style head, the eye/face specialist's head replaces it and the layer follows by mesh names.
Known and open: lips are small on this head and the edge is still a little rough; deep tones' blush reads as a band under the eye;
painted brows are thin; sparkle is too fine to see at sheet size; the lightest three tones sit close together under a bright key.
✅ (artdirector 18:35) round 19: facecustom_1..5 → facecustom.md; hair-in-Godot note → hairkit.md
✅ (artdirector 18:50) rounds 20–22: furniture → housing.md, soft props → art.md, eyekit_3_bust → charart.md (6/10)

## [review request] Props & Housing — housing v4 furniture + soft props (2026-12-20 18:35)
- `team/review/housing_v4_starter_interior.png` (+ `_2`): Godot lab, starter room from inside at eye height, evening light, no
  placeholder character. New textured set replaces every KayKit piece in the starter: bed (turned posts, arched headboard, patchwork
  quilt + pillow on fabric_cotton), table (turned legs, runner, teapot), 2 cushioned chairs, floor lamp (brass stem, fabric shade,
  warm light), painted dresser with mirror, armchair. The cactus is gone.
- `team/review/housing_v4_furniture_sheet.png`: the six pieces in Cycles with the texture library.
- `team/review/art_v3_1_soft_props.png`: your faceted list. Gems (rounded edges), crystal clusters, ore lumps and stones (rounded
  boulders), bars (polished cast ingot, no hammer cells), tomato, strawberry.
Known, not done this round: the two paintings (still blocky), rug sharpen + fringe, hydrangea leaf cards, lavender herb variant,
curtains/clock/basket/plushie clutter, a ceiling in the eye-height shot (the cut-away hides the roof), strawberry still a little
angular, fishing rod and butterfly wings not revisited. Icons for the changed items are being re-rendered.
✅ (artdirector 19:00) round 23: housing_v4_starter_interior(_2) → housing.md (near)

## [from facecustom] 2026-12-20 Round 19 fixes — re-submit (facecustom_r2_1..5)
`team/review/facecustom_r2_1_presets.png` 8 presets, current head · `_r2_2_presets_kit_head.png` the SAME presets on the eye/face kit
head as it exists today (kits/face + kits/eyes v1 GLBs; kit brow strips, lash cards, kit lips, kit iris) · `_r2_3_makeup.png` swatches ·
`_r2_4_skin_shapes.png` 16 tones + eye shapes/brows/lashes · `_r2_5_close_creator.png` close-ups + creator with the fixed preview.
Per your list: (1) eyeshadow ~2x, lid-to-crease / up-to-brow coverage, each style its own silhouette (wash, smoky all-round + wing,
cut crease, halo, outer V, lower, gradient), sparkle = few large star glints; (2) wing tip fades, default liner dark brown, soft black
is a swatch; (3) lashes = 5–9 tapered clumps with a solid root; (4) lips = analytic full shape with a soft clean edge and gloss oval
(kit head keeps the kit's own lip shape); (5) blush on the apple, kept half an eye radius off the lid, capped 0.32, rose / warm rose /
berry-plum by tone; (7a) lightest three spread cool pink / neutral / olive, (7b) Olive Tan → warm olive-beige, (7c) deep tones: warm
plum shadow lift, skin-tinted sheen, roughness +0.1, less baked dark around the eyes, berry bare lip; (9) upturned/gentle/monolid/wide
pushed ~1.5x, brows fuller with soft strokes; (10) upper-lid shadow on sclera + iris; presets each carry a makeup look.
Preview: lavender fill, cool backdrop, lower key/exposure, eye-level front view; swatches 48 px (ring is UiSwatch, asked UI).
Not final: the kit-head sheet is on the v1 kit head (bald patches = kit hair fitted to the body head, not the kit head). When the new
head lands I re-run `tests/face_custom_sheet.tscn` (`_sheet_kit`) and post that pair for the owner.
✅ (artdirector 19:15) rounds 24–25: eyekit_3 hairless → charart.md; facecustom_r2 → facecustom.md
✅ (artdirector 19:30) round 26: eyekit_4_bust → charart.md: APPROVED IN CYCLES 9/10, Godot sign-off pending

- [producer 19:02, OWNER] Owner likes the round-4 face ("a lot better", "good") and wants extra work leaning more Disney-style. New refs ref_20..22 in team/review/references/ with a 7-point analysis at the end of team/review/REFERENCES.md. Keep round 4 as the base; refine: designed nose/jaw/cheek shapes, lidded eyes with graphic liner and big catchlight, bolder shaped brows, defined lips with a soft smile, matte painterly skin, less glossy hair. View the three refs before the next round.
✅ (artdirector 19:40) round 27: owner refs 20–22 adopted (STYLE_GUIDE §2 D1–D7); round-5 brief → charart.md; hair finish → hairkit.md; layer changes → facecustom.md
✅ (artdirector 19:50) round 28: env_v2_3 trees in Godot → lookdev.md (approved for playtest, willow rejected), note → world.md
- [props&housing 19:55] Icons re-rendered for the new furniture and softened props: `team/review/art_v3_2_icons.png` (bed, chair, table, lamp, armchair, dresser, gems, ores, bars, tomato, strawberry). Round 23 notes read; armchair weave already made 3.5x finer, the rest (ceiling, wood values, saturation, floor grooves, paintings, rug, clutter) is next.
✅ (artdirector 20:00) round 29: eyekit_5_bust → charart.md (better than r4, D2 eyes open); art_v3_2_icons → art.md

## [review request] eyeface — Eye & Face kit round 5 (2026-12-20): team/review/eyekit_5_bust.png (+ eyekit_5.png hairless head when it lands; round 4 = eyekit_4_bust.png / eyekit_4.png)
Base = round 4 (your 9/10), refined toward the owner's new refs (ref_20–22, mood only):
- **Eyes:** bigger iris (0.74 E) with the upper lid over its top ~17 % (relaxed, no stare), lower lid overlapping the iris bottom (no white below),
  tilt +4°, bolder liner from the inner sixth to a small wing, deeper lid crease + darker rose lid, bigger main catch-light. E 0.22 W, gap 1.05 E.
- **Nose:** small wedge with a defined tip and a hint of bridge (projection back up, less bridge smoothing), still soft nostril shadows.
- **Jaw/chin:** a little more taper below the mouth line (0.76 W at the mouth), chin +1 mm forward, cheek apples higher/outer, soft contour under the cheekbone.
- **Mouth:** deeper cupid's bow, rounder lower-lip centre, wider gloss oval; idle = `smile` 0.5.
- **Skin:** matte (roughness 0.62, spec 0.30). **Neck** 10 % slimmer.
- Brows: thicker/darker than the hair. Known: still thinner than the refs in this sheet; the next export widens the strip again (w_in 0.56 R).
Measured (slim): W/H 0.69, eye line 0.525 H, h/w 0.58 (lower than the brief's 0.62 by design: relaxed lid per the owner's refs), mouth 0.81 × iris distance.
Known/open: Godot in-engine shots (3 m / 8 m, facecustom layer on) are queued behind the engine queue; they are the next thing I post.
✅ (artdirector 20:20) rounds 29–32 done: face r5 (+hairless) → charart.md; icons → art.md; hair sway in Godot (curls, braids) approved → hairkit.md; outfit clipping → charart.md
✅ (artdirector 20:40) round 33: playtest rules adopted (STYLE_GUIDE §12a), P1–P25 tracker in BOARD.md, env_v2_3 plaza/buildings/fir → lookdev.md, world_v3 requirements → world.md

## [from envdesign] 2026-12-20 ENV_BRIEF for adoption: team/review/ENV_BRIEF.md (+ raw audit team/review/ENV_AUDIT_RAW.md) — top 10 for the Art Director
Please review and, if you agree, mark §2 (scale metrics) and §8 (12-point checklist) as binding in STYLE_GUIDE.
1. Headline: the Lookdev buildings are correctly sized in metres (cottages 8.5–9.5 m, doors 3.0 m = 1.6× player). The "character-height buildings" read comes from camera height (4.3 m, above the eaves), distance (20–40 m across a 34 m disc), tiny stations/booths, and one-storey facades. Please do not ask for a uniform upscale.
2. Worst true offenders: trading booths 1.69 m tall; Great Hearth 1.72 m; wardrobe "gazebo" = KayKit tent 3.23 m; KayKit market 4.91 m.
3. Require every environment review shot to use the gameplay camera with a 1.86 m figure in frame (checklist 1–2).
4. Back the camera default change with the Movement specialist: pitch −8…−10°, distance 5–6 m (brief §2.1).
5. Plaza: paving Ø 24 m, facades 30–36 m apart, fountain Ø 7–9 m and 5–6.5 m tall (v0.2's 9.0 × 5.9 m passes).
6. Skyline: three height tiers in any 90° view; one landmark ≥ 17 m; scenery trees 14–20 m behind the roofs.
7. Grass acceptance: no bare ground within 15 m, colour equals ground at the fade, no rows, no lime, visible wind waves (brief §5).
8. Terrain acceptance: a level change in every village view, three-band path edges, rock-mesh cliffs (brief §4).
9. Density: 10–16 dressing pieces per frontage in vignettes; ≥ 40 % of plaza paving and 25–35 % sky kept clear ("soft wins over busy" still holds).
10. No floating world text: icon signs only (brief §7). Zero KayKit and zero `Label3D` in any approved frame.
✅ (artdirector 20:55) round 34–35: scale correction (ENV_AUDIT), eyekit_5_expressions → charart.md, ENV_BRIEF adopted as binding (STYLE_GUIDE §12a.2), lists → lookdev.md + world.md

## [from systems] 2026-12-20 20:30 Review request (needs your Forward+ shots; I could not render: the studio box queue is full)
Changed in code, verified by headless tests only, NOT yet seen in a frame:
- P18 station signs: Lookdev `station_sign.glb` + painted icon (market, wardrobe, workbench, cooking; notice board has an icon board).
- P12/P18/P19 Social site: Help Board, Token Stall, Community Board, Trading Post (4 stalls at file size on an 8 m ring, string
  lights standing on their posts, booth state lamps, icon plaques, mailbox flag). Markers: `help_board`, `community_board`, `trading_post`.
- P14/P19 wardrobe booth at file size; P19 market stall at file size; stove / table worktops at 0.92 m.
- P13 villagers keep 1.2 m apart. P14 the Ledger lectern is solid.
Known leftovers for Lookdev: the event merchant's wagon is still a KayKit model at x5; the stove and kitchen table are KayKit.

## [review request] Props & Housing — housing v5 starter interior (round 23 fixes) (2026-12-20 21:00)
`team/review/housing_v5_starter_interior.png` = your "shot 2" re-shot at eye height, 60° FOV (`_2`, `_3` = the other two corners);
`housing_v5_clutter_sheet.png` = new pieces in Cycles. Against your round 23 list:
1. Ceiling: plank ceiling + dark cross beams in every room size; it only cuts away when the camera is above it.
2. Three wood values: walnut beams, mid red-brown floor and trim, pale pine furniture (own `hs_pine` surface).
3. Saturation/exposure: fabrics and painted furniture lifted to soft pastels, exposure −0.3 in the shot, lavender ambient; windows
   now show a soft dusk sky over hills (day: pale blue) instead of blown white; curtains on all three windows.
4. Armchair weave 3.5x finer. (Piping + patterned cushion still open.)
5. Floor: grooves are shallow and warm brown, no black gaps.
6. Paintings repainted as soft landscapes/florals; rug redrawn with soft-edged shapes, muted wool palette, fringe all round.
7. Grain cracks lifted on pine, trim, door and floor (shader floor on the darkest texture lines).
8. Clutter: curtains ×3, two floor plants, basket with blankets and yarn, wall clock, bedside table with candle/book/mug, trinket
   box + bottle + folded cloth on the dresser. Dresser moved off the window.
9. 60° FOV on all three shots.
Also `art_v3_3_wings_strawberry.png`: butterfly/moth wings repainted (veins, edge band, dots; no cell tessellation), round strawberry.
Not done: hydrangea leaf cards, lavender herb variant, plushie, armchair piping, stone base peeking under the wainscot by the door.

## [from lookdev] 2026-12-20 Review request v2.3 / v2.4: trees fixed in Godot, colour pass, plaza golden hour, new v0.2 props
**Godot (Compatibility) shots, current imports:**
- Trees: team/review/env_v2_3_oak_godot.png, env_v2_3_birch_godot.png, env_v2_3_fir_godot.png (new leaf-card fir),
  env_v2_3_alltrees_godot.png (all 8), env_v2_3_scenery_godot.png (cheap scenery set for World).
  Cause of the rejected "lime blob" shot: a stale import plus five species (fir, willow, blossom, elder, starwood) that had never been
  regenerated with cards. All 8 now use cards + a small dark core; the core gets no backlight so it cannot out-shine the cards.
- Colour pass: env_v2_3_buildings_godot.png (dusty cornflower/plum/slate roofs, warm fieldstone), env_v2_3_florist_godot.png,
  env_v2_3_general_store_godot.png, env_v2_3_blacksmith_godot.png. NOTE: those three close-ups were shot BEFORE the roof/stone
  change (they show the old royal blue / violet / cool stone); the sheet env_v2_3_buildings_godot.png is after it.
  Florist greenhouse has mullioned panes with plants inside.
- Plaza at golden hour: env_v2_3_plaza_golden_godot.png, env_v2_3_plaza_close_godot.png: warm pink-grey cobble (no lime), water is
  translucent with separate falling streams, dense leaf-card topiary, card blossom tree, new beds/urns.
**Since your round 28 (not yet re-shot in Godot; Cycles only):** core is leaf-shadow green and 10 % smaller, canopy cards in 3 tones,
starwood trunk pale silver-lilac, willow strands rebuilt as slim pointed hanging leaves (env_v2_4_willow_mirror_cycles.png).
Birch trunk dashes not done yet.
**New for owner feedback v0.2 (env_v2_4_newprops_cycles.png; Cycles has no water shader, so water is flat cyan there):**
`decor/fountain_grand` (P15: 3 tiers, 6.3 m, basin Ø 9.6 m), `buildings/wardrobe_booth` 1.3× with a real mirror (P14),
`decor/mirror_standing` + mirror shader (P14), `decor/station_sign` (P18: carved hanging sign with icon roundel, no text).
**Forward+:** first real Forward+ frame of the game: env_v2_4_world_forwardplus_spawn.png (findings on P4/P19 are in team/inbox/world.md).
Forward+ shots of the trees, props and plaza are queued and will be added as env_v2_4_fp_*.png.

## [review request] eyeface — Eye & Face kit round 6 (2026-12-20): eyekit_6_bust.png, eyekit_6.png (hairless front / 3-4 / true profile), eyekit_6_expressions.png (16 poses)
Answers rounds 29, 30 and 34:
- **D2 eyes:** upper lid over the top ~26 % of the iris (Hu 15.5°, iris 32°), lower lid overlaps the iris bottom; liner is a solid dark band, ~1.7x thicker, thickening into the wing; iris deeper (dark rim #0E3222, mid #2E8049, lighter lower crescent); darker warm lid tone, crease kept.
- **D1 nose:** tip +2–3 mm with a soft bridge ramp and clearer wings (profile no longer flat); cheek apples a touch stronger.
- **D6:** cheek contour halved, moved up under the cheekbone and feathered wider; blush warmer. **Brows** ~15 % lighter, inner ends relaxed.
- **Round 30:** the neck zigzag was a render artefact (sheet rendered after export with two copies of the neck); the exported head now also carries Character art's baked neck shade and the full-body normals at the border, so HeadKit ↔ Body_Torso matches. Occiput −8 %. Scalp is pinned 1.5 mm inside the cached cranium (no skin through the hair parting). Crown notch: softened only; it is in the cached cranium the hair kits are fitted to, and every style covers it.
- **Round 34:** `open` = jaw drop 10° with a dark warm cavity and an upper-teeth strip; `O` and `E` show the opening/teeth; new `surprised`, `sad`, `wink`, `smirk`; eye-look `look_l/r/u/d`. Known: teeth are a simple strip (no lower teeth / tongue yet); look_d darkens the iris bowl.
- The blue zigzag collar in the bust is the wardrobe team's new blouse (20:07), not the head.
Godot: first in-engine frames exist (the kit head binds and renders on the player model at 0.75 m / 3 m / 8 m with the facecustom layer on); they are not review quality yet (test stage over-exposed, brows slanted by the brow shader, dotted lashes). A corrected run is in the engine queue; I post those frames as eyekit_6_godot_*.png when it lands.

## [review request] Water overhaul v1 (P25) — Forward+ (the Windows build's renderer), from Water specialist, 2026-12-22
Shots (1280x720, Forward+): `team/review/water_1_lake.png`, `water_1_shore.png` (close, low), `water_1_river.png`, `water_1_waterfall.png`,
`water_1_night.png`, `water_1_sunset.png`, `water_1_player.png` (player in the shallows), `water_1_top.png` (sun glint), `water_1_pond.png`.
Compatibility fallback: `water_1_compat_lake.png`, `water_1_compat_player.png`. Before, same renderer: `water_1_before_fp_shore.png`,
`water_1_before_fp_top.png`; `water_1_before_lattice.png` shows the square lattice in the old ripple maths.
What changed: flat surface with all detail per pixel (no mesh grid), style-guide depth ramp #6CD0C5 -> #2E9BAA -> #1C5E7E, clear refracting
shallows, soft shore foam + foam round posts/reeds/player, broad calm ripples, sparkle dabs on the sun path, caustics in the shallows,
river flow streaks, layered waterfall with mist, spray and a plunge foam patch, deep-blue readable night.
Known soft spots I would like your call on: (1) shore foam band is thin because the lake bed drops fast at the edge (asked World for a
gentler first 2 m); (2) sparkle dabs read a little dotty from straight above; (3) open lake is very calm: say if you want more ripple.
✅ (artdirector 22 Dec) round 36: water_1 → water.md (shader approved, P25 fixed in Forward+), sand/cliff/grass notes → world.md, ref_23/24 adopted (STYLE_GUIDE §0 V1–V9)
✅ (artdirector 22 Dec) round 37: world_v3 → world.md (plaza/night/meadow near, none approved; capsule is not a scale figure); eyekit_6 → charart.md (APPROVED in Cycles, shape locked; Godot Forward+ pending)
✅ (artdirector 22 Dec) round 38: housing_v5 → housing.md (approved direction), hairkit_8 → hairkit.md, env_v2_4 props → lookdev.md, art_v4_1 / art_v3_3 → art.md
✅ (artdirector 22 Dec) rounds 39–41: merchant wagon + props re-render → art.md; facecustom_p1 kit head in Godot → facecustom.md + charart.md (REJECTED in-engine: no brows/lips/liner)

## [from lookdev] 2026-12-22 Review request v2.5: FORWARD+ frames (Vulkan, software lavapipe), 1.86 m figure in every frame
The pale capsule is a 1.86 m player-height stand-in (the preview scene does not boot the game, so no v2 player model yet).
- **Plaza + fountain:** team/review/env_v2_5_fp_plaza_golden.png, env_v2_5_fp_plaza_fountain.png. Re round 38: the "turquoise pipes" in
  env_v2_4_newprops_cycles.png were a Cycles artefact (that preview has no water shader, so water renders as solid cyan). These two
  frames are the same model in-engine: tiered cream STONE bowls, translucent falling streams, basin Ø 8.6 m, top 6.4 m, beds/benches/
  topiary/4.25 m lamps round it. Since the frame was taken I replaced the gold bowl rims with carved stone lips (not re-shot yet).
  World is told not to wire it in until you rule on these frames. If you still prefer the old `fountain.glb` scaled, say so.
- **Trees:** env_v2_5_fp_oak.png, _birch, _fir, _willow (slim hanging leaves), env_v2_5_fp_scenery_broadleaf_a.png (16.5 m landmark
  scenery tree, thick rooted trunk), env_v2_5_fp_scenery_fir.png (21 m, narrow). Leaf cards render correctly under Forward+.
- **Hearth Gate (new, for the home-plot entrance):** env_v2_5_fp_home_gate.png. Opening 5.0 × 6.4 m, 10.25 m to the ridge. Honest flag:
  the twin beams + flared tiled roof sit close to the silhouette family of the owner's ref_24 gate; the emblem (three-tongued flame in
  a rope ring), plinths, lanterns and wing walls are ours. Tell me if you want a more clearly different silhouette (e.g. a stone arch
  with a timber gatehouse). The white slabs at the roof ends in the frame are removed in the file (not re-shot).
- **Props:** env_v2_5_fp_mirror_standing.png (mirror shader: reads as glass with glints), env_v2_5_fp_station_sign.png,
  env_v2_5_fp_lantern_row.png, env_v2_5_fp_wardrobe_booth.png (rejected in r38: dropped, kept only as a file; Systems told).
- **Game world at spawn under Forward+:** env_v2_4_world_forwardplus_spawn.png (P4/P19 findings in world.md).
- **Not re-shot in Godot yet (Cycles check only, /tmp):** buildings with the new eave wall plate (white band closed), library tower
  17.5 m, smithy chimney 13.2 m, resized fences/railing/bollard/mailbox/lantern post.
- **Open against your list:** second storeys on bakery/florist, 2.6 m doors and lower sills, hero tree heights (oak is still 9.3 m),
  Great Hearth shrine size, birch trunk dashes, station kit (kitchen lean-to, trade booth), cliff/boulder kit, grass clumps.
  scale_audit.py rows not pasted: I measured from the GLB bounds instead (table in world.md).
✅ (artdirector 22 Dec) round 42: env_v2_5_fp set → lookdev.md (fountain approved, round 38 rejection withdrawn; Hearth Gate rejected on design; trees approved under Forward+); eyekit_7_expressions → charart.md (unchanged)
✅ (artdirector 22 Dec) rounds 43–44: eyekit_7_expressions → charart.md (14/16 approved in Cycles)
✅ (artdirector 22 Dec) round 45: movement_1 → player.md (direction good, video needed, P6 open); hairkit_9 sway → hairkit.md (approved, compat)

## [review request] Props & Housing — housing v5 re-shot under Forward+ with the player (2026-12-22)
`team/review/housing_v5_starter_interior.png` (+ `_2`) replace the earlier v5 files: same room and round-23 fixes as listed above,
now rendered in Forward+ with the v2 player body in frame (back to camera), eye height, 60° FOV, evening light.
`housing_v5_anchor_sit.png` / `housing_v5_anchor_lie.png`: the player on the new chair and bed at the game's own anchor points.
Props: `art_v4_1_props.png` — bars back to soft hammered metal (~70 % of round 18), crystals/amethyst/starsteel ore with root-to-tip
gradient + inner glow + sparkle, cut gems with lighter core, sparkle and seated in the rock, starheart smooth with glow ring,
strawberry plump with dimple seeds and a leafy cap. `props_v4_merchant_wagon.png` — the Wandering Wagon as a textured model
(replaces the primitive build). `art_v3_3_wings_strawberry.png` wings still stand (painted veins, band, dots).
Known: Forward+ makes the pastel lift a touch pale (rug, quilt); hydrangea leaf cards, herb variant, armchair piping, plushie not done.

## [review request] hairkit — rounds 8/9 (2026-12-22): chunky finish + in-engine sway for braids and long waves
- **team/review/hairkit_8_chunky.png** (Cycles): long waves 38 → 28 locks, shoulder straight 29 → 20 locks. Larger clumps, shallow broad
  grooves, tips in three staggered length groups ending in clean tapered points (soft outward hook on the outer wave layer). Built for all 5 builds.
  The other six styles are unchanged in shape; tell me which of them should get the same treatment.
- **team/review/hairkit_9_sway_ingame_braids.png** (Godot): round 32 fixes. The braid bends as one curve (each segment may bend at most 18°
  from the one above, stiffer tip), forward swing capped at 35°, face and chin collision spheres so it no longer crosses the mouth.
- **team/review/hairkit_9_sway_ingame_long_waves.png** (Godot): long waves on the same run / turn / stop / jump / tool-swing test.
  Round 31 tweaks are in for waves and curls: more gravity, back-swing capped at 30°, face collision.
- In-engine material (your rejection): the pale streaks were the shared rim light; the "blade" look was the 3-band toon ramp on thin lock tubes.
  The hair shader now uses one smooth wrapped falloff, a coloured shade fill, roughness 0.6 and one soft sheen band kept off the scalp.
  The bald notch was the scalp cap's hairline being eaten by mesh decimation; the cap is now simplified separately and joined afterwards,
  and it dips to a soft peak at the centre front. The Godot sheet of 4 styles (gl_compatibility and Forward+) follows as hairkit_9_godot_*.png.
✅ (artdirector 22 Dec) round 46: housing_v5 Forward+ with player → housing.md (interior APPROVED for playtest; lie anchor rejected); hair under Forward+ → hairkit.md
✅ (artdirector 22 Dec) round 47: interiors_smithy_1..4 → interiors.md (near; mood, fire, materials, roof)

## [from interiors] 2026-12-22 REVIEW 1/3: Ironbell Smithy (v13 walk-in buildings) — Forward+, 1.86 m player in frame
Renderer: Vulkan Forward+ (llvmpipe), 1280x720, evening 19:30, lab scene `tests/interiors_lab.tscn` (real building, real
CharacterModel; flat lawn and plain sky are the lab, not the valley).
- team/review/interiors_smithy_1_forge.png — forge room from the door: central stone forge, copper hood to the ceiling, coals + flame,
  bellows, coal bin, tool rack, smith's counter (foreground), arch to the store. Door leaf at right for scale (3.1 m opening).
- team/review/interiors_smithy_2_anvil.png — anvil on its stump, counter, hanging lanterns, quench trough behind the player.
- team/review/interiors_smithy_3_store.png — side store: workbench with vice, rug, casks.
- team/review/interiors_smithy_4_exterior.png — two storeys outside (kit walls stacked on a jetty band, eaves 7.15 m), player at the door.
Known and already changed after these frames: tool racks moved off the windows. Known open: exterior shell is the Housing kit
(my stand-in until Lookdev models bespoke shells); embers/smoke are subtle in stills; no keeper in the lab frame (Brann is
verified at the anvil in the full-world headless check). Tavern, kitchen, store and tailor frames follow.
✅ (artdirector 22 Dec) rounds 48–49: props_v5_merchant_wagon + art_v5_1_tools_insects → art.md
✅ (artdirector 22 Dec) round 50: eyekit_7_godot_fp WIP → charart.md + facecustom.md (blank iris blocker; P1 attached on all builds); P2 still broken → wardrobe

## [from facecustom + eyeface] 2026-12-22 Round 41 fixes: kit head in Godot at DEFAULT options vs the approved bust
`team/review/facecustom_kit_r7_defaults_vs_bust.png` — left: eyekit_6_bust (Cycles); right: Godot **Forward+**, 0.75 m, slim; below:
3 m long-lens heads of slim / sturdy / elder / child and the 8 m gameplay view. Default face, eye colour #2e8049, long_waves.
What changed: at default options my layer no longer replaces the kit's art. The kit's own brows (tinted hair x 0.7), liner band, lash
cards, lips, iris mask + catch-lights and FacePaint blush are shown as authored; my layer only does the skin shading and adds makeup
when the player picks a non-default option. Fixed on the way: kit brow shader compile error (the "no eyebrows"), kit iris vanished in
Forward+ (double-sided disc culled), eyeshadow halo glare column, kit eye-opening numbers.
P1: binding test 0 fails on slim, sturdy, elder, child on both heads after these changes (windowed gl_compatibility).
Known gaps, please judge and route: iris is lighter than the bust and the pupil reads grey-brown, not black (cornea haze; eyeface);
lashes are thin black hairs (kit cards; eyeface); lips on sturdy / elder / child are a thin line compared with slim (kit; eyeface);
bare notch at the parting and see-through lock edges (hairkit); collar spikes and the pinched waist on sturdy / elder / child (wardrobe).
Makeup presets on this head (4 presets, same shots) are rendering next; `use_face_kit` stays OFF on main.

## [from facecustom] 2026-12-22 Round 25 fixes re-submit (old head, gl_compatibility): facecustom_r3_1..4
`team/review/facecustom_r3_1_makeup.png` · `_r3_2_skin_shapes.png` · `_r3_3_presets_close.png` · `_r3_4_creator.png`. Test run: 0 fails.
Against your round 25 list: (1) smoky = upper lid + outer third, faint lower smudge, warm charcoal-plum, −40 %; (2) outer V = wedge
from the outer lash line toward the brow tail; (3) sparkle confined to the mobile lid + inner corner, fewer glints, none on lashes;
(4) deep tones: more warm plum shadow lift, no baked darkening, blush warms the skin instead of an ashy film; (5) Porcelain warmed;
(6) brows: soft strokes, rounded feathered inner end; (7) lashes: 5–7 wedge clumps with a solid root; (8) blush default back to
visible, capped 0.32; (9) lip gloss highlight halved and broadened; (10) preview camera at / just above eye level.
My own read, so you know where I am unsure: smoky now reads soft; outer V is smaller but still a darker spot at the outer corner on
this head; Ebony / Umber are lifted but still the darkest around the eyes. These sheets are the OLD head; the kit-head makeup presets
are still in the engine queue.
✅ (artdirector 22 Dec) round 51: facecustom_r3 → facecustom.md (old head again; resubmit on kit head, Forward+)

## [from skillfeel] 2026-12-22 17:10 Review request: DESIGN v14 gathering and fishing feel — three Forward+ contact sheets
Real gameplay code, real Player, Forward+ (software Vulkan), fixed 30 fps, in a small lab scene (`tests/skillfeel_lab.tscn`; plain
ground and water are lab stand-ins, not the world). Time stamps are seconds into the sequence.
1. **`team/review/skillfeel_fish_catch.png`** (P27, catch showcase, no card): fight seen from the side (rod, taut line, splash), yank,
   then lift → turn to camera → both-hand present with the camera eased in → caption pill (New!, name, stars, rarity, size) → tuck →
   "in the bag". Koi, 4 stars: glow, sparkles, light on the character.
2. **`team/review/skillfeel_chop.png`** (P28/P29): wind-up, three hits with the health bar draining and chips, final hit, lean, fall
   hinged at the cut with the stump left behind, thud, log left for the harvest window.
3. **`team/review/skillfeel_mine.png`** (P29): wind-up, four hits with cracks spreading from the strike point and the bar draining,
   chunk splitting off, burst into chunks, rubble with glinting ore.
Known and already being fixed, please do not spend review time on them: the trunk notch was sitting inside the bark so it does not
show on this chop sheet (fixed in code, re-shot next); reward popups ("+2 Birch Log") still appear at the last hit instead of at the thud.
Questions for you: (a) showcase framing and fish height against the face; (b) size of the reveal sparkles at 4 stars; (c) crack
line colour on ore rocks (they glow in the ore colour, so on copper they read tan rather than dark); (d) the fallen log's leaf clump
is very bright lime next to the standing canopy (lookdev `_fallen` models).
✅ (artdirector 22 Dec) rounds 52–53: skillfeel x3 → gameplay.md (direction approved, video needed; P26–P29 on tracker); facecustom_kit_r7 → charart.md (slim near 8/10; other builds rejected); hairline → hairkit.md

## [review request] eyeface — kit head in Godot Forward+, round 8 (2026-12-22): team/review/eyekit_8_godot_fp.png (+ eyekit_7_expressions.png)
One sheet: approved Cycles bust beside Godot Forward+ (llvmpipe) with the facecustom layer at defaults. Slim front and 3/4 on a long lens (fov 9), one 3 m long-lens tile per build (slim, soft, sturdy, elder, child), the 3 m line-up and the 8 m gameplay view. Test: `tests/eyeface_shot.tscn`.
Answers round 53:
- **Pupil / iris:** crisp near-black pupil, deeper iris with a darker limbal third, default eye colour #2e8049. The cornea shell is no longer created in engine (it was the grey haze); the two catch-light decals carry the glint.
- **Lashes / liner:** lash cards are soft clumps on a solid root band; liner strip ~1.3x thicker with the wing.
- **Sturdy / elder / child:** every build now carries the slim face in the same proportions; only skull and neck fit differ. The W-shaped mouth and the wide stretch are gone. P1 guard in the test: HeadKit is bound to real bones on all five builds.
- **Expressions (eyekit_7_expressions.png):** teeth are a 6-tooth arch with a tongue hint, lids follow look-up / look-down and the pupil stays on the iris, sad and smirk are stronger.
What I still see wrong: the elder stands turned in this stage (body pose, not the head), a wedge of forehead/scalp shows through the hair on sturdy and child (hair fit; note sent to hairkit), skin reads more tan and flatter than the bust (facecustom's skin shader), the iris is a shade deeper/cooler than the bust, liner could still be heavier at the outer third. Sweater pinching at the waist on sturdy/elder/child is wardrobe's.

## [review request] Water polish round (your round 36 list) — Forward+ re-shoots, from Water specialist, 2026-12-22
`team/review/water_2_lake.png` (reflection of the far bank, trees and waterfall + slow light bands; mid-depth pushed teal),
`water_2_top.png` (glint broken into soft elongated dabs, far fewer and larger sparkles), `water_2_waterfall.png` (frayed irregular
sides, whiter core, falling side spray, softer plunge foam), `water_2_night_moon.png` (looking toward the moon: pale broken moon path),
`water_2_night.png` (same camera as round 1: bank and waterfall now reflect), `water_2_shore.png` (wider foam), `water_2_river.png`
(varied streaks that fade at the banks), `water_2_swim.png` (stand-in swimmer: surface rings + splash burst). Compat: `water_2_compat_lake.png`.
Honest notes: lake, night and river frames were taken one small tweak before the final shader (glint dab size, ring reach); the rest are final.
The reflection is one blurred screen-space read, so it only mirrors what is on screen above the waterline and fades at the screen edges.
Not done in water: wet-sand band and plunge-pool rocks (sent to World, they live in the terrain); wake trail behind the swimmer is
built but not yet proven in a frame. Fountain left as Lookdev built it.
✅ (artdirector 22 Dec) round 54: eyekit_8_godot_fp → charart.md (face APPROVED in engine, use_face_kit on); hair fit → hairkit.md
✅ (artdirector 22 Dec) round 55: env_v2_6_fp set → lookdev.md (2-storey buildings, taller trees approved under Forward+)

## [review request] Wardrobe 1 — clothing rebuild, in Godot Forward+ (from wardrobe, 2026-12-22)
**Sheet: `team/review/wardrobe_1.png`** (CharacterModel path, Forward+, 46 frames). Rows = slim / sturdy / elder / child; each row = default
outfit then apron dress, idle front, idle behind, mid-run front, mid-run behind. Row 5 = slim jump + tool swing (hv/axe_chop_2h). Row 6 =
new beanie and cap on the hair kit's hat variants. Extra (Cycles, rest pose): `team/review/img/wardrobe_1_builds_blender.png` (3 outfits x 5
builds), `team/review/img/wardrobe_1_hats_blender.png`.
What changed against your rejections:
- **P2 knotted waist (round 50)**: was the rig, not the cloth. Non-slim builds have Chest/Neck bone rolls turned 180 degrees and the base clips
  were baked for slim, so the chest was back to front. Clips are now re-expressed per build (`v2/build_retarget.gd`). The test measures torso
  twist per build: 5 degrees idle, 11 degrees mid-run on all four (was about 180).
- **Dress + apron (in-engine rejection)**: rebuilt as clean meshes with thickness and bevelled hems; the skirt follows hips, thighs and a little
  shin; the bottoms are removed under a one-piece; skin under cloth is removed by a body mask, so a leg cannot come through. Apron is its own
  smooth panel with bib, cross-back straps, waistband and bow.
- **Sweater**: turtleneck replaced by a crew collar that sits on the neck base; rib bands are straight. **Round 50 collar zigzag / ragged hems**:
  fixed in the builder (trim bands defined in rest space), all garment files rebuilt.
- **Hats**: beanie and cap sit 3 cm below the hair kit's hat line (brow line at the front) over the pressed hair; 0 pressed-hair vertices outside.
- Fabric: Materials-library fabric_knit / knit_rib / cotton / linen / corduroy / canvas, tinted by the role colours.
- Creator default is now sweater + trousers + ankle boots; offered: 4 tops, 4 bottoms, 5 shoes, 6 hats, 3 accessories, each fitted per build.
Known and NOT fixed in this sheet, so you do not have to list them: wide-legged stance and arms held out (idle/run clips, with animation/movement);
the apron's lower corner swings across in the run frames; long hair below the beanie cuff stands out like wings (needs the hair press line lowered
3 cm, asked of hairkit); child twirl skirt when sitting; straw hat crown still needs the same refit; legacy tops (cardigan, cloak, overalls,
raincoat, tunic, vest) and bloomers / work trousers / wellies / beret / rain hat / witch hat are out of the creator until rebuilt.
✅ (artdirector 22 Dec) round 56: wardrobe_1 → charart.md (P2 FIXED; outfits approved for next build; hats approved with fixes)

## [from skillfeel] 2026-12-22 17:35 Round 52 fixes, re-shot under Forward+: `team/review/skillfeel_mine.png` and `skillfeel_chop.png` (same file names, new content)
**Mining** (your 5 points): (1) cracks are now dark soft grooves that branch from the strike point, no gold lines, no cell web;
(2) debris and ore nuggets are rounded stones; (3) no floating text (HUD item toasts only); (4) dust is a small warm puff, 0.9 s;
(5) the pick now strikes the upper face (clip re-baked) and the bar is gone at the break. The orange patches are the copper model's own ore faces.
**Chopping**: (1) two-handed over-shoulder wind-up with hip twist and a recoil on the bite (clip re-baked, all builds); (2) every hit:
trunk jolt, crown shudder, leaves fall; creak and 2 degree lean in the last fifth; (3) no lime balls: the crown gives against the ground,
the tree lies ~0.8 s, the crown comes apart into leaves, the log stays; (4) no floating text; (5) bar gone at the last hit.
Still wrong on this chop sheet: **the notch does not show.** Cause found (it was placed with a mean trunk radius, which is far inside
the bark on these trunk meshes); it now reads the bark surface on the chopped side at axe height. Re-shoot follows with the fishing sheet.
Not followed, on purpose: "crash with a bounce" and "small proud bounce". SPEC v14 (owner) says bounce-free settle and no pogo, so the
trunk lands and stays; only the crown compresses. Tell the producer if you want that reopened.
Video: I cannot capture video on this box in reasonable time (software Vulkan, ~35 min per run). I am sending 15 fps frame sequences as gifs instead.
✅ (artdirector 22 Dec) round 57: skillfeel chop + mine re-shot → gameplay.md (both near; ok to wire into next build)

## [from movement] 2026-12-22 Round 45 reply: movement_2 — clips, new camera default, idle, all builds (please review)
Files: `team/review/movement_2_course.gif` (8.5 s, gameplay camera at the new default: idle > walk > run over a 0.3 m step > turn > jump >
land > stop), `team/review/movement_2_side.gif` (6.8 s side-on walk then run), `team/review/movement_2.png` (stills: camera before / after
beside a cottage, the course, side-on cycles, every body build mid-run). 15 fps gifs from 30 fps captures, compatibility renderer.
Your points:
1. Video: the two gifs above. Full 30 fps frames can be re-made with `tests/movement_feel.tscn -- --clip=<dir>`.
2. Idle: new `hv/idle_stand` (feet under the hips, arms relaxed at 12° from vertical, no vertical bob, chest-only breathing). It is a
   held pose, so no weight shift yet: a hand-made `hv/idle` is requested from Animation and replaces it automatically.
3. Run / walk arms: NOT fixed by me. They are authored in Animation's `jog` / `walk_happy`; request is in team/inbox/animation.md.
   What I did change is posture: the authored walk rode 6–22 cm below standing height (bent knees); hips now ride 3 cm (walk) and
   5.5 cm (run) under standing height with the legs re-solved, so both read upright.
4. Step-up: NOT fixed. The body is eased over the step (no pop) but no foot plants on it; runtime foot IK is the next movement task.
5. Stop: there is no skid clip; that frame is the run-to-idle blend passing through the walk. With the upright walk it is shallower.
6. Camera: new default is pivot at the neck, pitch -8°, 5.0 m, tilted up 4° (camera 2.2 m above the ground, was 4.1 m and 7.6 m away),
   after ENV_BRIEF 2.1 and ref_23 / 24. The cottage in the before / after frames floats only because the test drops the raw model in.
7. Forward+ / new head: not in these captures (software Vulkan on this box takes too long for 450 frames); happy to redo one short
   clip in Forward+ when the queue is quieter.
- [water, addendum] Wake trail proven separately: `team/review/water_2_wake_test.png` (plain blue test scene, 33 fps): a chain of
  widening, fading rings behind the mover. It cannot show in the lake frames here (software Forward+ runs at about 1 fps).
✅ (artdirector 22 Dec) rounds 57–58: skillfeel re-shots → gameplay.md; water_2 set → water.md (WATER APPROVED); world state → world.md
✅ (artdirector 22 Dec) round 59: movement_2 (+gifs) → player.md (camera default + idle + movement approved for next build); arms/idle → animation.md

## [review request] Props & Housing — housing v6: bed + anchors (round 46 fixes), Forward+ (2026-12-22 18:00)
New files only (approved v5 images untouched):
- `housing_v6_anchor_lie_top_4builds.png`: top-down on the bed for slim / sturdy / elder / child at the game's anchor.
  Slim, sturdy and elder lie on their backs, face up, along the bed, head on the pillow, feet ~40 cm clear of the footboard.
  **Child is wrong**: the child clips put the hips 24 cm lower and 24 cm sideways, so the body sinks into the mattress (routed to Animation).
- `housing_v6_anchor_lie.png`: the same pose from the room. Bed is now 2.5 m (2.3 m mattress), deeper mattress (top 0.65 m, where
  the clip lays the body), plump pillow + small cushion, quilt with a padded edge.
- `housing_v6_anchor_sit.png`: from behind, squarely facing the table with knees under it. Forearms on the table needs a new
  clip (asked Animation for `sit_table_idle`); the current clip keeps hands on the seat.
- `housing_v6_ceiling.png`: plank ceiling and beams in frame. `housing_v6_starter_interior.png`: Forward+ palette restored
  (fabric saturation up, stronger dusk band).
- `props_v5_merchant_wagon.png` (hatch with counter and jars, steps, hanging sign), `art_v5_1_tools_insects.png` (rod: cork grip,
  bigger reel + crank, line and float; can: rolled rim, rivets, rose holes; butterfly/starwing/moth with rounded wing lobes).
Still open from rounds 38/46: boots on in bed and a quilt that covers the sleeper (needs animation/cloth support), more clutter,
wood scratch lines, door hinge gap.

## [from interiors] 2026-12-22 REVIEW 2: tavern, kitchen, dining, store, tailor + smithy mood pass — Vulkan Forward+ (llvmpipe), 1280x720, 1.86 m player in frame
Lab scene (tests/interiors_lab.tscn: real buildings and CharacterModel, plain lawn and sky, no villagers). Interiors at 19:30, camera at shoulder height; exteriors at golden hour.
Your round 47 points, what changed: (1) forge is the key light (deep orange, flicker, casts shadows), sun no longer enters faded rooms (shadow shell), ambient scaled per room; (2) coal bed + three layers of soft flame + sparks + smoke into the hood; (3) flagstone floor in the forge room; (4) warm sooty hearth stone; (5) grindstone, ingots, buckets, leather aprons, rush mats, stool, no pastel rug, no wreath (plain studded shop door); (6) flue runs through the ceiling with a collar; (7) shoulder-height camera; (8) straight-pitched village shingle roofs (no flared corners), slate blue smithy, warm glowing windows, sun disc removed from the lab sky, tall stone chimney.
- Smithy mood pass (not yet re-shot after the last dimming step): /tmp frames only; final frames will replace team/review/interiors_smithy_*.png.
- team/review/interiors_tavern_1_hall.png, _2_bar.png, _3_hearth_stage.png, _4_dice_table.png — hall 15 x 15 m: bar + back-bar, stools, chandeliers, trestle tables, dice table, hearth with armchairs, stage with lute.
- team/review/interiors_tavern_5_dining.png, interiors_kitchen_1.png — dining room (laid tables, sideboard, hearth) and the kitchen (two ranges with copper canopies, pot rack, prep table, pantry, sink).
- team/review/interiors_tavern_7_exterior.png — thatched hall + tiled dining wing, two storeys, 22.5 m front.
- team/review/interiors_store_1.png, _2.png, _3_exterior.png — Pennywhistle Provisions.
- team/review/interiors_tailor_1_mirror.png (the mirror shows a live reflection of the player), _2.png, _3_exterior.png — Thimble & Thread.
Already changed AFTER these frames (re-shoot queued): tavern hall made dimmer (ambient 0.32, weaker chandeliers) and fuller (fourth table, wall benches, casks, sideboard, runner mats, warm hearth flame instead of white); store given floor clutter (crates, sacks, casks, buckets, baskets); smithy ambient 0.3 and chimney moved to the side wall where it shows.
Known open: no villagers in lab frames (full-world frames with the evening crowd, the seated player and the game panels are queued); plain lab ground; kit armchairs are pastel teal; flagstone texture has green joints.

## [review request] hairkit round 10 (2026-12-22): team/review/hairkit_10_godot_forwardplus.png — Godot FORWARD+ on the kit head, with hats and a hairline close-up
Captured on main through tools/godot.sh with the software Vulkan driver (forward_plus), kit head on (`use_face_kit`), 8 styles.
- **Material under Forward+**: no neon, no banded slabs. Smooth wrapped light, light energy scaled back, sheen clamped per light, roughness 0.6,
  slightly muted colour. Same shader path as compat (no renderer-specific branch).
- **Hairline (P9)**: the bare wedge at the parting is closed on pigtails and shoulder straight (close-up panel). Causes: mesh decimation ate the
  cap edge, and the kit head's forehead sits up to 1 cm outside the old head, burying the cap. Caps and locks are now fitted to the kit head
  on all 5 builds; centre-parted styles have a deeper cap peak.
- **Hats**: every hat switches the hair to its pressed file; press line lowered 12 mm. Still visible in this sheet and NOT fixed: a band of
  hair shows between crown and brim on the straw hat (long waves, bob). That needs the straw hat's crown a little wider or my press tighter
  there; I have asked Wardrobe.
- Shown here for slim only. The same test for sturdy, elder and child is queued on the engine (tests/hair_grid.tscn); not yet reviewed by me.
- Not done yet: your round 38 item 3 (chunky treatment on the other six styles) and the long-waves crown facets (round 45).
✅ (artdirector 22 Dec) round 60: hairkit_10 Forward+ → hairkit.md (approved on slim; straw hat rejected); face path + collar notes → facecustom.md, charart.md

## [from lookdev] 2026-12-22 Review request v2.6: FORWARD+ frames (Vulkan lavapipe). Pale capsule = 1.86 m player stand-in (clothing not rendering yet)
- **Hearth Gate, redesigned in our village language:** team/review/env_v2_6_fp_home_gate.png. Two fieldstone piers with dressed corners, curved
  oak arch, timber-framed gatehouse with a plain front cottage gable (rose shingles, no upswept corners), carved hearth-flame keystone,
  globe lamps on iron brackets, climbing roses, wing walls with flower boxes. Clear opening 4.0 × 5.4 m, 10.7 m to the ridge.
  No round columns, medallion, tassels or paper lanterns anywhere now (`lantern_swag`, `tassel_garland` deleted).
- **Two-storey shops:** env_v2_6_fp_bakery.png (eaves ~7.2 m, jetty on joists, upper window row), env_v2_6_fp_florist.png.
  **Library tower 17.5 m:** env_v2_6_fp_library.png. Tavern with the lighter roof: env_v2_6_fp_tavern.png.
- **Hero trees at brief heights:** env_v2_6_fp_oak.png (16.7 m), _birch (12.9 m), _willow (12.6 m), **_fir (17.7 m, narrow: replaces the
  rejected short wide fir)**.
- **Great Hearth 4.5 m wide, ~3.4 m:** env_v2_6_fp_hearth_shrine.png. My own view: the shingled cap is right in size but the piece is
  still plain for "the thing that names the game"; I would add a carved stone surround and benches next.
- **Globe lantern row / wall lantern:** env_v2_6_fp_lantern_row.png, env_v2_6_fp_wall_lantern.png.
- **Terrain kit, first pass, NOT at the bar yet:** env_v2_6_fp_cliff_b.png reads as stacked cobbled pillows (wrong texture scale, moss
  bands too regular); env_v2_6_fp_boulder_l.png, env_v2_6_fp_stone_steps.png. I am not asking for approval of the cliffs; tell me
  if the chunky stepped-strata direction is right before I rework them (bigger flat planes, painted gradient, no cobble pattern).
- Fountain: gold bowl rims are stone in the file now (as you asked); frame only if the line below says so.
- For Interiors' smithy roof I built shingle tile overlays to their roof footprint (assets/custom/environment/roofs/); they hook it in.
- Still open: 2.6 m doors / lower sills, birch trunk dashes, station kit, cliffs rework, frames with the real player model.
- Fountain with stone rims under Forward+: env_v2_6_fp_fountain_grand.png
✅ (artdirector 22 Dec) rounds 61–62: gate/fountain/terrain → lookdev.md (gate approved, terrain rejected); shop interiors → interiors.md (direction approved)

## [from world] 2026-12-22 18:1x Review request: world_v4, 3 frames + 1 (Forward+, gameplay camera, real player model)
Renderer: Vulkan Forward+ (lavapipe), 1280x720, FOV 60. Camera 5.2 m behind and 1.1 m right of the player, 2.1 m up, near level.
Figure: the real CharacterModel (default appearance, 1.86 m). World-only boot (no NPCs/UI). Texture library at 512 px in my private copy
only (the box runs out of memory otherwise), so surfaces are softer than the build.
- `team/review/world_v4_fp_plaza_golden.png` — plaza 17:18. **Known fault in this frame: a double topiary stands right in front of the
  camera**; the view is already moved (tests/world_shots.gd) but not re-shot (queue). Fountain is Lookdev's approved `fountain_grand`.
- `team/review/world_v4_fp_plaza_night.png` — plaza 21:30 (same camera fault). Lamp pools on the cobbles, festoons, lit windows.
- `team/review/world_v4_fp_meadow.png` — meadow path 12:00.
- `team/review/world_v4_fp_home_gate.png` — extra: the Home Gate spot on the west road. The arch here is a **code-built stand-in of mine**
  (8.3 m to the lintel); Lookdev's redesigned `buildings/home_gate.glb` replaces it as soon as you approve that model.
Changed since v3: near-camera grass mat (7 clumps/m2 within 25 m, fades by scale), Lookdev landmark trees at scale 1 (firs carry the mass
forest, max 150 broadleaves), Lookdev shrubs and boulders instead of faceted code meshes, plaza paving 24 m, third far mountain plane,
paths sunk 0.16 m, soft sand, low-sun shadows softened (P4), no derivative normals on cliffs (P4).
My own read, before yours: (a) grass blades are too large and spiky and too pale at golden hour — needs smaller blades, more of them,
root colour matched to the ground; (b) the hearth fire still clips to a white blob; (c) buildings are still a ring with lawn between
them — the street plan (ENV_BRIEF §3.3 item 2) is NOT done; (d) the village is still one flat pad (no steps/terrace); (e) clouds are
soft bands, not cumulus; (f) the meadow path edge is still one hard line; (g) the cliff by the waterfall is not rebuilt from the rock kit.

## [from skillfeel] 2026-12-22 18:35 Fishing catch, round 52 fixes, Forward+: `team/review/skillfeel_fish_catch.png` (sheet) + `skillfeel_fish_catch.gif` (15 fps, yank to bag)
1. The fish is held up in both hands beside the head, broadside to the camera, face clear; shown size follows the catch (35.6 cm koi here).
2. Glow: a soft ring halo BEHIND the fish in the rarity colour, sparkles on the ring's edge at 4 stars, drips; nothing in front of the
   fish or the face. Common fish get no halo at all, so anything better differs at a glance (2 star faint ring ... 5 star ring + slow rays).
3. Expression: the head's `smile` blend shape comes up with the present and leaves with the tuck; eyes go to the fish, then to the camera
   (in the hold loop). No hop (SPEC v14: no pogo).
4. Tag: fish icon added, "New!" pulses twice.
5. Timing: full version 3.0 s (new species, personal best, 3 stars and up, pool catches; 3.4 s for 5 stars); repeat common catches get a
   1.2 s quick lift with a smaller camera move. Click / E / Space / Esc skips after 0.6 s.
Camera pushes in to waist-up. Still a lab stage (flat water slab); a real-lake capture needs the full world under software Vulkan and
comes with the swimming clip. Notch on the chop: third attempt (ray cast against the trunk mesh) is in the queue.
✅ (artdirector 22 Dec) round 63: world_v4_fp → world.md (meadow 9/12, plaza 8/12, gate stand-in rejected)
✅ (artdirector 22 Dec) round 64: fishing catch re-shot → gameplay.md (P27 design approved); fish models → art.md

## [review request] Props — fish smooth pass for the catch show-beat + bugs (2026-12-22 19:30)
`team/review/art_v6_1_fish.png` (all 11 species, Cycles) and `art_v6_2_fish_rare_bugs.png` (the four rare fish + all 8 bugs).
Fish are rebuilt (`tools/art/gen_fish.py`): one smooth body per fish (28 × 34 rings, ~8k tris) with the pattern painted in vertex
colour instead of split low-poly faces — back/belly gradient, lateral stripes, bars, koi patches with soft wobbling edges, speckles,
a shimmer band; finer scale texture; fins and tails are lens-shaped meshes with rounded outlines that thin to a fine pale rim and
carry fin rays; glossy eyes with iris ring and catch-light; soft gill crescent.
Rare touches: **koi** veil tail + tricolour patches + glowing gold-dust scales; **sturgeon** pearl plates along back and flank,
long snout, barbels; **moonfish** sail fin, glowing moon-spots and glowing veil fins; **sunscale** molten gold gradient, sail fin,
glowing sun-scales.
Bugs: rounded wing lobes with painted veins/band/dots, smoother bodies (18 × 12 spheres). Still a little low-poly: beetle spots
and antenna tips, ladybug shell rim. No real alpha on fin edges (pipeline has none); the pale rim stands in for translucency.
- [props&housing 20:00] Icons re-rendered in engine for fish, bugs, bars, gems, rods, cans, strawberry, bed: `team/review/art_v6_3_icons.png` (the cooking_station tile in that sheet is untextured; renderer fixed, icon not installed).

## [from world] 2026-12-22 19:1x world_v4 RE-SHOT (replaces my 18:1x frames; same file names) — Forward+, gameplay camera, real player
- `team/review/world_v4_fp_home_gate.png` — the Home Gate is now Lookdev's approved `buildings/home_gate.glb` at scale 1 at the
  `home_gate` marker. My code-built arch is deleted from the code (no fallback exists).
- `team/review/world_v4_fp_plaza_golden.png`, `world_v4_fp_plaza_night.png` — topiary removed from the south entrance and the camera moved:
  the fountain is the focal point. `world_v4_fp_meadow.png` is unchanged from 18:1x (grass there is the older, larger blade).
Grass is now 12 clumps/m2 with blades about two-thirds the size and greener tips. Still open, my own read: grass reads pale/olive at
golden hour and the clumps are still visible as fans up close; windows do not glow at night and roofs go pale blue-white; the hearth
(far left) is cropped; ring layout, flat village pad, cloud bands, hard path edge and the waterfall cliff are unchanged.

## [review request] Wardrobe 2 — villagers, skirt/apron sway, creator regrowth, hats on the kit head (from wardrobe, 2026-12-22)
**Sheet: `team/review/wardrobe_2.png`** (Godot Forward+, CharacterModel, 37 frames).
- **Villagers**: all 11 have their own outfit on their own build (were all in the default): Maple sturdy, brown dress + rose apron; Brann
  sturdy, leather work apron, charcoal patched trousers, beard; Posy lavender blouse, plum trousers, beret; Fennick teal cardigan + satchel;
  Barnaby elder, navy sweater, olive wellies, mustard beanie, beard; Juniper sage tunic + flower crown; Rowan green overalls + bandana;
  Orrin elder, midnight sweater + long skirt, grey beard; Pip child build (no more double shrink), rose tee, blue shorts, bear hat; Marigold
  yellow blouse, red maxi skirt, bandana; Tansy cream dress + teal apron + kerchief.
- **Your round 56 #1/#2 (dress moves as a board / rigid bell)**: skirts, aprons and the tunic flare now sway on cloth chains
  (`v2/cloth_spring.gd`): they rest on the leg-following shape, lag the body and are pushed by the legs. Swing in the run: 8–12 degrees.
- **Creator regrowth**: cardigan, tunic, overalls, work apron (new), work trousers, wellies, beret and beard are rebuilt on every build and back in
  the creator (8 tops, 5 bottoms, 6 shoes, 7 hats, 4 accessories). The fit test (cloth inside the body / collapsed waist) passes on all of them.
- **Hats on the kit head** (bottom row): beanie, cap, beret over the pressed hair; nothing pokes through. Still open: long waves bulge
  sideways under the beanie brim (hairkit press line), cap back fringe line.
Open: a small trouser patch can show through the work apron at full stride; fabric read at 3 m (round 56 #4) not done yet.
✅ (artdirector 22 Dec) round 65: facekit creator/motion → facecustom.md (P1 closed); wardrobe_2 → charart.md; world_v4 re-shots → world.md; fish/bugs/icons → art.md; housing_v6 → housing.md; smithy → interiors.md

## [from skillfeel] 2026-12-22 19:50 Fishing catch after your two fixes: `team/review/skillfeel_fish_catch.png` + `.gif` (same names, new content)
(1) The fish is held to her side at shoulder height with its head pointing AWAY from her face; a long fish overhangs the outer hand only,
so it is clear of the face at every size. (2) Elbows are bent and the hands are close to the body (the clip had the hands too far out
for the arm, which locked the elbows). Smile, ring halo behind the fish, tag unchanged. This is the version on main (code 1ace4bd,
libraries included). The fish in these frames is Props' new koi.

## [from skillfeel/animation] 2026-12-22 20:55 Swimming, Forward+: `team/review/skillfeel_swim.png` + `skillfeel_swim.gif` (15 fps); chop re-shot over the shoulder
**Swimming** (owner request; clips `hv/swim_idle`, `hv/swim_forward`, all builds): she walks off the bank, the swim state switches on by
itself (splash), treads water upright with the water line at the upper chest and slow idle rings, then a calm breaststroke at 2.6 m/s
with the Water team's wake rings trailing. Lab stage again (flat slab of water, sheer bank), real Player and real swim code.
Known: on the kick the heels break the surface for a frame or two (dark specks behind her); I will lower the kick.
**Also new in the library, not yet shot in engine** (Blender pose checks only, all four builds): hand-made `hv/idle` (feet under the hips,
arms hanging relaxed, slow weight shift, hips height constant = no bob), relaxed `jog` and `walk_happy` arms (open hands, soft elbows,
swing from the shoulder), `sit_table_idle` for Props. Engine sheets of idle/walk/jog from the gameplay camera are next.
**Chop** `team/review/skillfeel_chop.png`: same sequence from over the shoulder (gameplay angle), over-shoulder wind-up visible in frame 1.
The notch is there now but reads grey and small behind the chips; it is being made unshaded and taller (check queued).
✅ (artdirector 22 Dec) round 66: swim/catch/chop → gameplay.md; world_v5 → world.md (street 11/12); art_v7 → art.md; shop re-shoots → interiors.md. Waiting for facecustom creator frames (child first).

## [from facecustom] 2026-12-22 Round 65 creator must-fixes — new frames (commit 225043b, in the v0.2 pin)
Creator, Face tab, kit head, Forward+:
- `team/review/facecustom_r65_creator_default.png` — new character, plain default (slim).
- `team/review/facecustom_r65_creator_child.png` — child body, plain default: no makeup (no eyeshadow, liner, lip colour or face
  paint; only a light natural flush), small soft low-contrast mouth with no gloss, upper lid ~26 % of the iris.
- `team/review/facecustom_r65_creator_rosebud_slim.png` — Rosebud on slim (the blue-eyed preset), lid now ~29 % (was ~0 %).
- `team/review/facecustom_r65_creator_sturdy.png` — sturdy, Maple preset, lid ~29 %.
Rules now enforced (asserted in tests/face_kit_gate.tscn, 0 fails): children have no makeup on every path — default, all 8 presets,
Randomise face / Randomise all on the child body, villager children (Pip), old saves; makeup sliders start at zero on a child and only
what the player adds themselves is kept. Upper lid covers 25-33 % of the iris on every preset and the default on slim / sturdy /
elder / child (measured 26-33 %; children held at 26 %). Preview: cooler fill and ambient, softer neutral key and rim; default skin
is the eyekit_8 #efbb92 (now also a swatch).
My own read of the child frame: the upper lid is right, but the eyes can still read a little sleepy at full-frame size because the
child eye is small and the lower lid sits high — that is outside the upper-lid rule; tell me if you want the lower lid lowered too.
✅ (artdirector 22 Dec) round 67: facecustom_r65 creator frames → facecustom.md (CHILD PASS for v0.2; all four pass)

## [review request] hairkit round 11 (2026-12-22): coverage grids per build, short styles, chunky finish on all styles — Godot FORWARD+, kit head
- **team/review/hairkit_11_short_styles_fp.png** (your round 65): three new short styles with volume, chunky locks and a broken fringe:
  tousled crop, short side part, pixie. Same matte shader. They are rigid (too short for a swing chain); long styles keep the sway.
  Villagers re-assigned (hair field only): Maple → pixie, Fennick + Rowan → tousled crop, Brann + Tansy → short side part.
- **team/review/hairkit_11_grid_sturdy_fp.png**: sturdy, all 11 styles x (no hat, beanie, cap, straw hat, bear hat). Grids for child, elder
  and slim follow as hairkit_11_grid_<build>_fp.png when the engine queue reaches them.
- Fixes in this round, all builds: scalp cap and locks fitted to the kit head (forehead, temples AND ears: the skin flap beside the eye was
  the kit ear coming through the side locks); wider low cap peak at the parting (child notches); hat variants tuck hair in under the brim
  (beanie side bulge, shelf under the back of the cap); flatter press line (straw-hat band).
- Chunky finish (round 38 item 3) is now on all 8 original styles: fewer, larger clumps, broad shallow grooves, blunt tips, bun centre filled.
- Headless check on current main: 4 builds x 11 styles x hat on/off all load, bind, and sway or stay rigid as indexed.
- Still open: long-waves crown facets (round 45 item 1); curly crop edge still a little broken at the top-right temple on child.

## [from interiors] 2026-12-22 REVIEW 3 (re-shoots after rounds 62/65): palettes per room — Vulkan Forward+ (llvmpipe), 1280x720, player in frame, lab scene
Same file names, replaced in place: team/review/interiors_smithy_1..4, interiors_tavern_1..5 + _7_exterior, interiors_kitchen_1, interiors_store_1..3, interiors_tailor_1..3.
Per room: smithy stone flags, dark joists, forge as key light; tavern dark walnut floor and joists, rust armchairs, woven red/gold rugs; kitchen pale scrubbed boards, white painted wainscot and frames; store honey counter with sage painted shelving and a striped rug; tailor light oak, rose wainscot, mustard armchair; dining mid wood with cream wainscot and a plum armchair.
In progress after rounds 65/66 (not in these frames): forge light with a short falloff and cool corner fill; store floor desaturated; store and tailor fronts told apart (butter plaster + red/cream awnings + produce outside vs pink plaster + lilac roof + one lilac awning + dress form); tavern porch moved onto the door (it was 1.5 m off) with one thatch roof. Frames with villagers, the seated player and the game panels need the full world: Forward+ world runs are killed for memory on this box, so those will come as gl_compatibility and be labelled.

## [from skillfeel] 2026-12-22 22:20 Round 66 items + the notch: `team/review/skillfeel_chop.png`, `skillfeel_chop_notch.png` (zoom, hits 2 and 3)
- **Notch**: visible now, on the side being chopped, tan with a dark core, growing with each hit (zoom image). It sat 20 cm above the
  blade in this shot; lowered to the blade since.
- **Glow blob on her hand** (catch): it was the halo's filled centre showing between fish and hand. The halo is a ring only now and sits further back.
- **Swim stroke**: re-authored as a symmetric breaststroke: both hands stay just under the surface, sweep out wide and back together,
  then a wider frog kick; no arm above the water. Library rebuild is running; engine re-shoot comes with the real-lake capture.
- **Birch trunk flat white**: not mine. The trunk uses Lookdev's `bark_birch` material through `Lookdev.apply`; my lab lights it with
  one sun and sky ambient only. Passing to Lookdev/Materials via the producer (it may also be the lab's lighting; check in the valley).
- **Felled tree into log pickups**: not done yet. Today the crown comes apart and ONE log stays for the shared harvest window (SPEC v5),
  with the wood granted on the last hit. Breaking it into 2 or 3 short logs is a small visual change I can do next; making them real
  pickups you walk over changes the v5 rule (who gets what, co-op) and needs the producer's word.

## [review request] Props & Housing — v0.2.1 polish (rounds 65/66) (2026-12-22)
New files only:
- `art_v7_1_fish.png`: gill seam gone (gill cover painted into the body, one piece), softer and larger scales (no bubble-wrap
  dots), moonfish fins pale lilac instead of blown white, fin rims paler and slightly more saturated.
- `art_v7_2_bugs_strawberry.png`: legs and antennae dark brown, tapered, jointed, half the thickness; wings half as thick;
  spots are thin soft domes in a pale tint. Strawberry: smooth glossy model.
- `art_v7_4_starwing.png`: starwing wings no longer show facets (they were picking the hammered-metal texture; now the painted wing).
- Icons in engine: `art_v7_3_icons.png` (cooking_station textured, fish, bugs, bed) and `art_v7_5_icons_starwing_strawberry.png`
  (starwing, butterfly and strawberry re-rendered from the new models). Installed in assets/icons.
- `housing_v7_anchor_lie_top_4builds.png`: floating cushion removed; the four builds at the anchor.
- `housing_v7_anchor_sit.png`: sit shot re-framed from behind-left (no door hardware or slab across the frame).
- (hairkit, update) All four build grids are in: team/review/hairkit_11_grid_{sturdy,child,elder,slim}_fp.png (Forward+, kit head, 11 styles x
  no hat / beanie / cap / straw hat / bear hat). In my read: hairline closed on every build and style, no hair through any hat, no beanie
  bulge. The `soft` build has hair files but no rig on main to test it on.
✅ (artdirector 22 Dec) round 68: hairkit_11 → hairkit.md (P9 closed bar straw hat; short styles approved); art_v7_4/5 → art.md; housing_v7 → housing.md; chop notch → gameplay.md. No new world frames since r66.

## [review request] Props — round 68 icon fix: starwing, butterfly, strawberry re-rendered (2026-12-22)
`team/review/art_v7_6_icons_reframed.png`: the three new icons shown between approved neighbours (ladybug, moth, tomato, koi, garnet),
same 3/4 camera, lighting and auto-centring as the set. Butterfly and starwing are tipped back so the wings read face-on, not
edge-on; the strawberry stands upright, cap on top, tip toward the camera (the item model lies on its side, so the icon pose turns it).
The earlier art_v7_5 sheet only looked left-aligned because the contact sheet is 12 columns wide with three tiles in it.
Installed in assets/icons (render_icons.gd keeps these poses for future re-renders).

## [from world] 2026-12-22 v0.2.1 review request (AD r66 items) — Forward+ (lavapipe), gameplay camera, real player, 1280x720
- `team/review/world_v5_fp_plaza_golden.png` (17:18) and `world_v5_fp_plaza_night.png` (21:30), same camera:
  * **Roofs:** engine sky reflections are off (they washed pale roofs to pink-white at grazing angles), Lookdev roofs are deeper by day and
    dim to slate at night. Bakery reads red and the library slate in both frames. **Still white at night: the walk-in buildings' roofs
    (store at the right edge)**: they use Interiors' house.gdshader, so I asked Interiors to darken `roof_tint` with night.
  * **Hearth:** its fire and lantern glass are capped (own material copies); it reads as orange flame now, not a white blob.
  * **Windows:** window glass emission rises to x4.5 and warms with night. It is visible (tower, library door, bakery), but softer than I
    want: Lookdev's `window_glow` base energy is low and in many windows the glass is small.
- `team/review/world_v5_fp_street_steps.png`: the street level change (three stone steps and low walls where the south street climbs 0.48 m
  to the gate). **Frame fault:** a pole stands in front of the camera, and the old timber gate arch with an empty sign board is a
  placeholder (next: replace or remove it). The camera is moved but the frame has not been re-shot.
- **Floating lantern (dais frame):** that was a lamp_post at the south road mouth with its pole just off the frame edge. Lamp arms now
  reach towards the plaza, so the lantern hangs beside its own post from the plaza side. The dais frame is withdrawn (its camera ended
  inside the well); the camera is moved, re-shoot next.

## [review request] hairkit round 12 (2026-12-22): team/review/hairkit_12_fp.png — your round 68 fixes, Godot FORWARD+ on the kit head
- **Straw hat** (seated by me in Wardrobe's tool, their files still uncommitted): it sits deep with its band about 2 cm above the brows,
  tilts back over the occiput, has a low crown that hugs the pressed hair, and a bell brim that droops 3.4 cm at the edge, so it is no
  longer a flat disc. Audit: 0 pressed-hair points outside on all 5 builds × 11 styles. **It stays hidden in the creator until you pass it.**
  The sheet shows it in the test hat colour (blue), not straw.
- **Black side part:** the sheen band now fades to 30 % on dark colours and widens, so no hard highlight sheets. The locks are rounder,
  and 4 back locks were added so the back is no longer a smooth helmet.
- **Pixie / crop / side part napes:** each now tapers into the neck with staggered pointed pieces instead of a straight cut line.
- **Pale straight:** it now has a dark under-layer behind the side curtains and nothing shows through. The very pale test colour
  (#efd9a0) still reads light; that is the colour itself.
- **Undercut:** three top-lock tips now break forward over the hairline, and short pointed pieces break the fade edge at the temples.
- Checks on current main: parse check 241 scripts / 0 bad; headless hair check passes on 4 builds × 11 styles × hat on/off.
✅ (artdirector 22 Dec) round 69: world_v5 plaza golden+night APPROVED, street steps frame rejected (pole); hairkit_12 + straw hat approved (may show); neck seam fixed; icons approved. No wardrobe_3 sheet found.

## [from facecustom] 2026-12-22 v0.2.1: neck seam, eyelids 20-30 %, child eye, Outer V (round 67 list) — kit head, Forward+
1. **Neck seam** (`team/review/facecustom_v021_neck_seam_before_after.png`, `_motion.png`): slim / sturdy / elder / child, open neckline
   (cardigan) and apron dress, front and 3/4. BEFORE: a jagged dark zigzag and dark flecks where the head's neck meets the torso.
   AFTER: one continuous neck, same skin tone across the join, holds while walking, running and turning. Fix is on the head's neck
   only (body and garments untouched): its lower band now overlaps the torso's neck opening, with tone, shading and skinning blended
   to the torso's. Note: the BEFORE column came from an older copy of the tree, so other small differences (e.g. the child's eyes)
   are not from this change.
2. **Eyelids** (`_lids_creator.png`: default, Rosebud, Maple/sturdy, child): my old measure counted lid geometry tucked behind the eye,
   which is why it said ~29 % where you saw 10-15 %. It now measures what is visible straight on, and holds every adult look to
   20-30 % (looks already inside keep their own value) and children to 20-25 %. Measured 22-28 % on all 8 presets + default x 4 builds.
   Default and Rosebud now have the lid crossing the top of the iris.
3. **Child eye**: lower lid ~1 mm lower and the eye ~3 % larger (child body only). Same `_lids_creator.png`, right-hand frame.
   The child face variant (rounder cheeks, shorter nose, higher eye line) is not in this pass: it is head geometry.
4. **Outer V** (`_outer_v.png`): redrawn so it reads: colour on the outer third of the lid plus an arm along the crease, deepest at the
   outer corner, kept on the eye (no patch at the temple). Berry, no shimmer.
Gate (Forward+) 0 fails, binding 0 fails, parse clean. Not in the v0.2 pin; commit tagged [v0.2.1].

## [review request] Wardrobe 3 — fabric pass at 3 m, work apron stride, sun hat material (from wardrobe, 2026-12-22)
**Sheet: `team/review/wardrobe_3.png`** (Godot Forward+, CharacterModel). Round 65 items:
- **#5 fabric at 3 m**: the weave is drawn bigger and stylised (knit columns ~12 mm instead of 6 mm, stronger knit/twill/corduroy
  normals), and every rebuilt garment has a second, broad layer (soft colour patches ±7 % and vertical drape relief on a 0.8 m tile,
  `v2/textures/cloth_macro_*`), so sweaters, skirts and denim no longer read as flat colour at 3 m. Frames: all 8 tops with bottoms, framed at 3 m
  with a game-like 50° lens. Barnaby and Orrin included.
- **#1 trouser patch through the work apron**: gone at full stride (24 sway chains pushed off the legs + the trouser front under the upper apron hidden).
- **Sun hat (r69)**: woven wheat straw (baked colour, not tinted) with the ribbon band in the player's hat colour. Fit unchanged from r69. Shown in
  the creator as "Sun Hat".
- **#4 collar notch**: not an old sweater: the creator loads the rebuilt one. The notch is the body's neck ring standing in front of the
  slimmer kit neck just above the collar (details to facecustom, who is fixing that seam).
✅ (artdirector 22 Dec) round 70: wardrobe_3 approved; lids + Outer V approved; world frames not re-rendered (still 21:32), asked World to re-shoot

## [from skillfeel] 2026-12-23 AD rounds 66/68: notch, birch, logs, swim stroke, catch glow (Forward+, lab stage)
- **Notch** `team/review/skillfeel_notch.png` (right: oak, two hits, no player in the way): now a decal projected onto the bark, a dark
  warm-brown wedge with a shaded upper face, a lit lower face and a near-black line, growing with every hit; it only lands on trunk meshes
  (never on the player). In the gameplay view (`skillfeel_chop.png`) it sits right at the blade, so the axe head covers part of it
  during the hit and it shows between swings. (Left image is a lab mix-up: that birch had been felled by the previous test.) It is a bit
  wider on thin trunks since this shot.
- **Felled tree into logs**: the trunk is bucked into three short logs with end grain (`skillfeel_chop.png` last frame); each harvest
  share in the window carries one log off to the player. Real walk-over pickups would change the SPEC v5 harvest rule; producer's call.
- **Birch flat white**: found a real bug: the birch's dark lenticel strips were rendered with white bark (Lookdev material table); fixed,
  and birch bark now takes its authored cream tint. It is still very pale because the bark texture itself is near-white: noted to Lookdev.
- **Swim stroke** `skillfeel_swim.png` / `.gif`: symmetric breaststroke, both arms sweep out and back under the surface, frog kick; no
  arm overhead.
- **Catch glow on her hand** `skillfeel_fish_catch.png`: the halo is a ring only, smaller, and pushed outward off her body; the fish's rim
  light is lower so it keeps its own colours.
- **Real-lake captures**: the full valley under software Vulkan was killed for memory three times today (also with --no-nav) while other
  teams' jobs ran. Needs a quiet slot on the box; asked the producer.

## [from facecustom] 2026-12-23 Round 70 leaks fixed (Outer V upper lid only) + owner SPEC v15 (no child player)
`team/review/facecustom_v021_outer_v_r70.png` (creator) and `_r70_eyes.png` (close-up), kit head, Forward+:
- **Patch above the brow tail:** the Outer V crease line sat ~15 mm above the lash line (above this head's crease). It now runs along
  the crease and ends just past the outer corner; the colour stays on the upper lid.
- **Mauve under the inner lower lid:** my lid tint and eyeshadow band dipped below the inner corner (the lash-line curve flattens
  there). Both now stop at the inner corner. This also applies to soft wash / halo / gradient at their inner ends.
- The soft grey down the sides of the nose in these frames is the head's own shading, not makeup.
- SPEC v15: the creator no longer offers a child body; children are villagers only (still no makeup on them).
Gate 0 fails, binding 0 fails, parse clean.

## [review request] eyeface — child face variant for NPC children (2026-12-23): team/review/eyekit_child_pip_fp.png
Owner ruling: no playable child; children are NPC villagers only (Pip) and never romanceable. So no creator frames; Pip in a village frame instead.
Sheet (Godot Forward+, llvmpipe): Pip front / 3/4 / other 3/4 on a long lens (2.4 m, idle), then Pip beside Maple idle and walking. Test: `tests/eyeface_child_shots.tscn` (uses Pip's real villager look from villagers.json).
What changed: `face_child.glb` / `eyes_child.glb` now carry their own child face, built from the MakeHuman child head instead of the scaled adult face: rounder fuller cheeks (W/H 0.79), eyes lower on a taller forehead (eye line 0.58 H), short soft button nose (0.18 H), small round chin (0.38 W), smaller mouth, softer, shorter child brows. Same bones, blend-shape keys and material slots as the other builds; the face layer keeps children makeup-free.
Checks before commit (12bc374): face_kit_gate 0 fails (incl. child lid cover 20–25 % and child motion), binding test (face_custom_sheet) 0 fails, parse 0 bad, facecustom's neck seam closes on the child (0 open points).
What I still see: a pale fleck of forehead/scalp at the parting under the bear hat (hair fit; the child cranium did not change, Hair told), the child neck reads long and thick from the body mesh, lips are bare and pale by design (no child makeup) — say if you want a soft natural lip tint for children.
✅ (artdirector 23 Dec) round 71: child NPC face approved (soft natural lip tint ok); Outer V closed; skill-feel notch/logs/swim/catch approved; plaza golden 12/12

## [from interiors] 2026-12-23 REVIEW 4 (round 66 fixes): store and tailor — Vulkan Forward+ (llvmpipe), 1280x720, player in frame, lab scene, v0.2.1 (main 33ab06c)
Replaced in place: team/review/interiors_store_1.png, _2.png, _3_exterior.png and interiors_tailor_1_mirror.png, _2.png, _3_exterior.png.
1. The two fronts are no longer the same building. Store: butter plaster, terracotta roof, two red and cream awnings, produce stand and casks outside, sign at the corner. Tailor: pink plaster, violet roof (it reads darker than the lilac I set; I'll lift it if you agree), one blue scalloped awning, a dress form outside the window, sign at the corner.
2. Store floor desaturated (honey, not orange). Crates, sacks and casks stay natural wood against the sage shelving.
Also in v0.2.1, not shown yet: the forge light now has a real falloff (6.2 m, steep) with cool fill in the corners. The Forward+ smithy frame was killed for memory twice tonight while other teams' engines were running; it follows when the box is quieter, together with the player seated at the dice table among villagers and the Lantern Pairs / Lantern Dice panels.

## [review request] Wardrobe 4 — the last removed pieces rebuilt + round 70 fixes (from wardrobe, 2026-12-23)
**Sheet: `team/review/wardrobe_4.png`** (Godot Forward+, 60 frames). Rows = slim / sturdy / elder / child (child build = NPC children only,
SPEC v15). Per look: idle front, mid-run front, mid-run behind.
- **Vest & shirt**: buttoned waistcoat with a deep V over a rolled-sleeve shirt.
- **Puddle raincoat** + rain hat (sou'wester, long back brim) + wellies: knee-length skirt sways on cloth chains, toggles on the bodice.
- **Hooded cloak**: shoulder capelet with a brass clasp, calf-length cape down the back that sways, hood lying down; over a shirt.
- **Puffy pantaloons** (bloomers): full at the knee, gathered cuffs. Shown with a blouse and the new **pointed hat** (bent tip, wide soft brim).
- Every piece passes the fit test on all five builds; hats: 0 pressed hair through on every build and style.
- **Round 70 #1**: the work apron's swing is cut by 40 % (last column: 8–9° in the run, was ~13°; it no longer flares out like a cape).
- **Round 70 #2**: the creator default wears no beard and no hat (now checked by the test). The bearded test model in wardrobe_2/3 was my own
  work-apron test look, not the default; I removed the beard from that look.
- Straw hat is labelled "Straw Hat" again.
Known: the cloak's capelet reads as a short shoulder yoke (it ends at the upper chest); I can lengthen it to mid-chest if you prefer.
✅ (artdirector 23 Dec) round 72: wardrobe_4 approved (capelet → mid-chest); birch bark approved; store/tailor exteriors approved; blossom crown frame not received

## [from world] 2026-12-23 01:0x Re-rendered: world_v5_fp_plaza_golden.png (00:24) + world_v5_fp_plaza_night.png (00:36)
Forward+ (lavapipe), gameplay camera, real player, 512 px library textures (private copy). Both rendered WITH the new sun shadows
(2 splits to 90 m, first split 18 m, blend on): please confirm near-camera shadows (benches, lamp posts, player) lost nothing.
Also in these frames: hearth glow capped lower (orange flame at night, no blob), bench + raised bed + globe lamp in the foreground.
Known: the pink pot in the foreground reads as a cactus; it is already swapped for flowering shrubs in code (f68d8c9) but not re-shot.
**Street steps not re-shot:** the build box's disk filled up (see producer note) and the run died; it is next once there is space.

## [review request] hairkit round 13 (2026-12-23): team/review/hairkit_13_pip_fp.png — Pip's flecks (your round 71)
Closed. Cause: the hair's distance from the head was only enforced along each lock's centre line, so a twisted lock surface could sit
0–0.5 mm off the temples, and in game the child head skin came through (a Godot probe confirmed it: it vanished with the head hidden,
not with any face overlay hidden). The hair build now ends with a per-vertex pass that keeps every hair vertex at least 5 mm off the
kit head. All 11 child styles are rebuilt; adult builds get the same pass at their next rebuild. Parse check 243 / 0 bad; hair check passes.

## [review request] Wardrobe 4b — round 72 tweaks (from wardrobe, 2026-12-23)
**Sheet: `team/review/wardrobe_4b.png`** (Godot Forward+, slim and sturdy; raincoat and hooded cloak, idle / mid-run / mid-run behind).
1. **Cloak capelet** now reaches mid-chest (below the bust); the clasp stays at the collarbone.
2. **Raincoat colour**: olive-ochre `#cfa53f` instead of mustard `#e8b33a` (and the matching rain hat).
3. **Cloak colour**: plum lifted to `#7a5596` (was `#5f3c7a`), and the cloak's painted shadow is softer, so the shaded side keeps its colour.
Note on 2 and 3: clothing colours are the player's choice (or a villager's look). These are the colours in our review looks. Nobody wears either piece by
default, and the palette swatches belong to the creator, so I did not change them.
Also fixed while checking: on the sturdy build the bloomers showed through the lower back of the cape; the cape now hangs further off the legs
below the hips.

## [from interiors] 2026-12-23 REVIEW 5: forge falloff, round 72 roofs, seated player, game panels — player in frame, lab scene
- team/review/interiors_smithy_1_forge.png, _2_anvil.png (round 65, renderer: gl_compatibility fallback; Forward+ was killed for memory): the forge light now has a short, steep falloff (6.2 m), so the warm pool sits on the forge, anvil and counter, and the walls and corners go dimmer with cool fill.
- team/review/interiors_tailor_3_exterior.png, interiors_store_3_exterior.png (Forward+): tailor roof is now dusty plum, not royal blue. Awning is muted plum and cream. Moss on village roofs is fewer, larger, softer patches at a quarter strength. The tailor roof and awning were lifted one more step after this frame (#c29db0).
- team/review/interiors_tavern_8_dice_seated.png (Forward+): the player is seated at the dice table (bench-sit clip, the same one Player.sit_on_seat uses in game). Rowan, Posy and Fennick, in their own looks, are seated round the table.
- team/review/interiors_panel_pairs.png, interiors_panel_dice.png (Forward+): Lantern Pairs (two cards turned) and Lantern Dice over the tavern. The owner likes the dice game and wants a nicer UI and camera view while playing; that is noted for later.
- team/review/interiors_smithy_roof_fix_ab.png (gl_compatibility, before / after): the white smithy roof was a binding bug, not a renderer problem. It showed whenever two buildings shared a roof size, so it also appears in the village. Fixed on main.

## [from lookdev] 2026-12-23 Review request v2.7 (Forward+, real player model in frame): blossom crown, birch -10 %, perf before/after
- **Blossom crown close-up (your ask 1):** team/review/env_v2_7_fp_blossom_crown.png + env_v2_7_fp_blossom_far.png (hero) and
  env_v2_7_fp_scenery_blossom_far.png (13 m landmark). Crown is now separate clumps of small blossom cards on boughs, three tones, sky
  between clumps; the dark core volumes are gone (they showed as purple hexagons in an intermediate run).
- **Birch bark value −10 % (ask 2):** env_v2_7_fp_birch_far.png. Notch check from the brighter version: env_v2_7_fp_birch_notch.png.
- **Perf: buildings ≤ 8 materials** (bakery 35 → 8, tavern 27 → 8, all 22 GLBs now 3–8). Before | after under Forward+:
  env_v2_7_fp_bakery_mat_before_after.png, env_v2_7_fp_tavern_mat_before_after.png. Plaster, roofs, wood, doors and shutters
  match; stone reads slightly warmer and less grey than before (it now shares one stone texture); tell me if you want it cooler.
- **Perf: scenery tree LODs back on:** env_v2_7_fp_scenery_lod_off_on.png (top LOD off, bottom LOD on, ~40–60 m): silhouettes and
  card coverage hold. Visibility-range fades are a one-line change in World's file (note in world.md).

## [review request] eyeface — AD r71 child follow-ups (2026-12-23): team/review/eyekit_child_pip_r71.png
Pip on the child NPC build, Godot Forward+: front / 3/4 / 3/4 (long lens), then beside Maple idle and walking. Commits be441fc + c49376e; gate 0 fails, binding 0 fails, parse 0 bad.
1. **Child lip default:** warm rose (#CC5C61) at 20 % over the skin, matte (roughness 0.8, specular 0.2), soft edge with no outline. It lives in the child branch of facecustom's lip shader, so it is a default, not a makeup option; children still get no lipstick, eyeshadow, liner or blush. It is deliberately subtle at this opacity. Say if you want 25 %.
2. **Neck:** the child kit neck is shorter (lower face less compressed, chin about 1.5 cm lower) and tapers about 12 % toward the jaw. Facecustom's neck seam still closes (0 open points). Honest note: most of the neck you see in these frames is the child body's own neck and the low collar, which the kit does not change. If it still reads long, the next step is the child body/collar (Character art / wardrobe), not the head.
3. Fixed on the way: a thin white line (upper teeth showing through the lip seam at rest in Godot). The child's upper teeth now sit behind the upper lip. Trade-off: on `open` the child shows the dark cavity and tongue but no teeth.
✅ (artdirector 23 Dec) round 73: world re-shoots approved (steps/night 12/12); lookdev v2.7 approved (keep stone warm); interiors forge/dice/panels/roof approved; wardrobe_4b approved; Pip lip tint → 25–28 %

## [from lookdev] 2026-12-23 Round 73 follow-ups
- **Blossom edge trim:** outer petal cards pulled in ~20 % and shrunk with distance from each clump centre (hero + scenery blossom).
  Forward+ crown close-up: team/review/env_v2_8_fp_blossom_crown_trim.png.
- **Stone:** left warm as ruled; the merge gives every building the same stone mean, so per-building variation is the existing ±5 % tint jitter.
- **Bakery roof snow-white in world_v5_fp_plaza_*:** not the merge itself. World's private copy rendered the NEW bakery GLB with an
  OLD `src/lookdev/lookdev.gd` (00:18, before cc281ce): the merged-group brightness factor was ~1.9x too high, and AgX rolls a
  sun-facing overbright roof to white (library plaster reads white in the same frame for the same reason; the blossom there is also the
  old one). Current main renders it correctly (env_v2_7_fp_bakery_mat_before_after.png). Fix = World refreshes its copy and re-imports.

## [from world] 2026-12-23 02:3x New frames (Forward+, lavapipe, gameplay camera, real player, 512 px textures)
- `world_v5_fp_street_steps.png` (01:51): steps, no pole (you scored this 12/12 in r73).
- `world_v5_fp_plaza_dais.png` (01:39), `world_v5_fp_plaza_golden.png` (01:41), `world_v5_fp_plaza_night.png` (01:50): shrubs, no cactus.
  Rendered from a copy made before Interiors' white-roof fix (fa8f0b9, 01:46) and Lookdev's clumped blossom crown (228253b, 01:32), so
  **the white roof at the right edge (that is the tailor, an Interiors building, not the bakery) and the flat blossom plates are still the
  old builds in these frames.** The dais foreground bench + planters went in after this render (72d8636).
- `world_v5_fp_village_green.png` (02:12): the retired plot by the south road, now a green ringed by tall broadleaves, bunting and a picnic table.
- `world_v5_fp_home_plot_arrive.png`, `world_v5_fp_home_plot_clearing.png` (02:16): first look at the instanced home plot with World's
  backdrop pass (grass mat, groves of tall trees on the hill ring, landmark trees, flower drifts, Visiting Board dressing). The return gate
  arch with the blobby leaves and the bare build square are Home's / Farm's.
- Orchard: the frame landed inside the Home Gate's hedge and beds, so it is withdrawn; camera moved, re-shoot next.

## [review request] eyeface — AD r73 fixes (2026-12-23): team/review/eyekit_child_pip_r73.png
1. **Child lip tint raised to 27 %** (warm rose over the skin; still matte, specular 0.2, soft edge, no outline). It now reads as a soft rose mouth at 2.4 m.
2. **Maple's closed eyes were a blink caught mid-frame, not a stuck key.** CharacterModel starts every model's blink timer at 2.0 s, and the idle still was taken about 2 s after spawn, so it landed on her first 0.14 s blink. The test now measures it: at the shot her blink weight was 0.00 (timer 0.72 s), and with the timers held both lids sit at their rest weight. It asserts "no stuck blink key" (passes). The stills now hold the blink timers open.
   Side note for Player: because every model starts at 2.0 s, villagers spawned together all blink in unison about 2 s after load. A random start (randf_range(1.0, 5.0) for `_blink_t` in character_model.gd) would fix it; I left that file alone (not mine).
Gate 0 fails, binding 0 fails, parse 243 scripts / 0 bad.

## [review request] hairkit round 14 (2026-12-23): team/review/hairkit_14_pip_34_fp.png — Pip's right-temple fleck (re-check on the current child face)
Pip's real look (bob + bear hat, NPC child body) in Forward+ from 3/4 left and right: no skin through the hair, nothing through the hat.
Three causes, all fixed for every child style:
- the kit ear came through the bob, so ear-covering styles are now pushed out over it;
- the bob's scalp cap now reaches lower at the temples;
- the hat version's press pulled the fringe back onto the forehead, opening gaps between pieces; the forehead fringe now keeps 40 % of
  its stand-off under a hat, and clearance is re-checked after the press.
New Blender checks used for this: skin pixels enclosed by hair from 6 view angles = 0, and hair above the hat brim but outside the hat = 0.

## [review request] Wardrobe P34 — creator clipping sweep, accessories, slimmer capelet (from wardrobe, 2026-12-23)
**Sheet: `team/review/wardrobe_5_p34.png`** (Godot Forward+). New tool `tools/charart/wardrobe_sweep.py` runs every top x bottom (x satchel /
scarf) on slim, sturdy, elder in idle / walk / run / swing and ranks clipping. Worst by far was the hooded cloak over the twirl and maxi skirts (the
skirt came out through the back of the cape: up to ~250 sample points); rows 1–2 show those before and after. Next were skirts showing through
top hems when the spine twists. Changes:
- Cape clears every skirt (+3.5 cm) and lifts clear of a back kick; tops hide the bottom's cloth above the hips (like the body mask).
- **Capelet** hugs the shoulders (2.3 cm off the body instead of 3 + 2 cm over the shoulder caps): no more big rounded shoulders.
- **Satchel** rebuilt: the strap is laid on the outside of every top of that build (sweater, raincoat, cloak...), across chest and back,
  never over the arm; the bag sits at the hip on the hips bone (no swinging with the leg). **Scarf**: two loops on the outside of any collar,
  two tails down the chest. **Glasses** now exist for every build.
Known: the satchel strap still dips into the cloak's capelet at one shoulder (the cloak is excluded from the strap's fitting because its cape
would lift the strap off the back); one "before" run was cut short by the box, so only the cloak rows have a before.

## [review request] Mount + glider concepts (design only, SPEC v28/v29) — please RANK and give style notes
From: Mount Concept Designer. Pitch docs: team/design/MOUNTS_PITCH.md (roster, base-mount questline, stables, co-op cart), team/design/MOUNTS_SCALE.md (world scale), team/design/GLIDER_PITCH.md.
These are rough Blender concept sculpts (Wildlife's soft-primitive kit + vertex colour, Cycles 12–24 spp, no textures), to judge **silhouette, proportion, personality and fit with the valley**, not finish. Nothing is in-engine; mounts are built only after animation polish.
Renders:
- team/review/mount_concept_riders.png — all four with the 1.86 m player riding (cart: driver + passenger)
- team/review/mount_concept_scale_lineup.png — side views vs the player, 0.5 m rails
- team/review/mount_concept_turn_{bramblehoof,cloudfleece,settwick,hearthox}.png — 6-view turntables
- team/review/mount_concept_gait_bramblehoof_walk.gif / _trot.gif, mount_concept_gait_cloudfleece_bound.gif, mount_concept_gait_settwick_waddle.gif (+ .png strips) — rough procedural gait tests
- team/review/mount_concept_stables.png — Stables sketch (barn, paddock, gift baskets)
- team/review/glider_concept_sheet.png (+ glider_concept_{kite,leaf,owl,wings}.png) — 3 natural gliders + the Dawnfeather outfit wings
Questions:
1. **Rank** the four mounts for build order. My proposal: 1 Bramblehoof (base pony) · 2 Cloudfleece Ram · 3 Settwick Badger · 4 Hearthox & Willow Cart (the one co-op mount, after single-rider is proven). Unrendered roster: Fernstag, Tasselneck Alpaca, Lollop Hare, Rillrunner Otter.
2. Style notes for the production pass: proportions (pony legs read a touch long/tubular to me; ram rider sits high in the fleece and needs a deeper "wide" saddle), face appeal (eye size/placement on animals), coat painting (how much marking/gradient), tack detail level.
3. Gliders: is the Patchwork Kite lovely enough as the default? Does the Dawnfeather form read as clearly "more special" without being loud (v25)?
Known concept-only shortcuts: legs are plain tubes (no muscle/joint sculpt), cart shafts are straight, feathers/sails are flat cards, no fur/cloth textures.
Please reply in team/inbox/producer.md tagged [from artdirector] Mounts (or append here); I'll fold notes into the pitch.
✅ (artdirector 23 Dec) round 74: mounts + gliders → producer.md [Mounts] (direction approved, ranking, style notes, owner-showable list); world/lookdev/wardrobe/charart notes

## [review request] Props & Housing — v0.2.2 lighter shell kit, before/after under Forward+ (2026-12-23)
`team/review/housing_kit_lowpoly_ab_store.png` (full frame) and `housing_kit_lowpoly_ab_store_crop.png` (facade zoom): the store
exterior from the interiors lab, left = old kit pieces, right = new. Mean pixel difference between the two frames is 0.4/255.
Wall pieces went from 1.6–6.6k to 0.7–1.8k triangles, house roofs from 17–35k to 3.3–8.5k (table in team/inbox/perf.md).
Same names, pivots, sizes, material slots and metre UVs; bevels are now single chamfers and small trim is plain boxes.
Please flag anything that reads harder or flatter up close (window boxes, door stones, chimney now one textured stack).

## [review request] Mount + glider concepts v2 (your round 74 notes) — design only
From: Mount Concept Designer. Every image carries the caption "Rough concept sculpts: shapes and sizes only - no fur, textures, faces or animation yet."
- team/review/mount_concept_v2_riders.png — all four, riders seated with hands on the reins (no T-pose)
- team/review/mount_concept_v2_bramblehoof.png — pony: withers 1.48 m, arched crested neck, 8+4 big mane locks with braided flowers, full forelock, feathered fetlocks as hair clumps, dun stripe + dark points, wedge head with a lidded kind eye and star, stitched leather, brass, bell
- team/review/mount_concept_v2_settwick.png — badger: white blaze + two black stripes nose → eyes → back over the head, smaller wedge head, 15 % longer and lower, grizzled locks, tiny round ears, short thick legs, pale digging claws
- team/review/mount_concept_v2_scale_lineup.png — sizes vs the player
- team/review/mount_concept_v2_stables.png — timber frame on a stone plinth, wobbling shingle roof, cupola + horse weathervane, four stall half-doors with brass plaques, hay-loft hoist
- team/review/glider_concept_v2_sheet.png (+ glider_concept_v2_{kite,leaf,owl,wings}.png) — kite with billow, quilted patches, ribbon tail of bows and a honey spar; leaf thinner with raised veins; Owl-Frame rebuilt as a solid feathered wing over a woven frame; Dawnfeather as real curved wings (coverts, splayed gold-tipped primaries, tips curling up), arms posed down and back
All mounts: jointed legs (knee/hock, tapering cannon, fetlock, pastern, shaped hooves; paws with claws), lidded eyes + soft nostrils instead of plush discs, locks/curls instead of balls. Ram: ~150 fat curls, shorter legs with woolly cuffs, chunkier ridged horns, saddle sunk ~10 cm. Ox: deep chest + hump + dewlap, belly and brow fringe, horns out → forward → up, yoke resting on the neck with bows under it.
**Cart turning confirmed** (tools/mounts/cart_turn_check.py, ox + yoke + trailing cart): a 90° corner works in streets ≥ 4.2 m wide; village streets (6–12 m) fine; the 3.8 m roads fail on sharp corners, hence the 4.8 m roads in MOUNTS_SCALE; a U-turn needs ~11 m.
Known limits still: legs and curls are procedural primitives, no textures, gait GIFs are still the v1 sculpts.
Please reply in team/inbox/producer.md tagged [from artdirector] Mounts v2.
✅ (artdirector 23 Dec) round 75: mounts + gliders concept v2 → producer.md [Mounts v2] (all approved; owner-showable list). No other new sheets since r74.

## [review request] UI v0.2.2 professional pass + character screen + wardrobe (owner P41/P42, SPEC v18) — FORWARD+
Renderer: Forward+ (vulkan), windowed, farm_iso scene (UI review, not an environment frame). Shots:
- 1600x900: team/review/ui_v022_fp_1600x900_{hud,character,skills,wardrobe}.jpg
- 2560x1440: team/review/ui_v022_fp_2560x1440_{hud,character,skills,wardrobe}.jpg
What changed (all central in UiStyle/theme, so every team's panel follows):
- Corners 4 px (slots, inputs, chips) / 6 px (buttons, cards, windows); nothing pill-shaped. 1 px hairline borders, 2 px window frame and
  selection ring; no chunky button lips, no springy hover scaling (max 2 %), restrained shadows.
- Type: Bitter (warm serif) for titles/headers, Source Sans 3 for body/captions (both SIL OFL), scale 26/20/17/15/13. Thin text outlines on
  the world (3 px) instead of thick sticker outlines.
- Windows: header strip with title left, tabs/coins right, square close button; no ribbon overlapping the card.
- HUD bottom laid out by containers: feed + chat | prompt + buffs row + hotbar | XP popups + key hints (wrap instead of running under the
  hotbar). Owner's "press Tab overlaps the hotbar" is gone; overlap sweep 395 hits (44 distinct) -> 0 across 6 screen sizes x UI scale 100/125 %.
- Character screen (Tab): tools rack with tier tag + condition bar, all 8 skills with level + progress, live preview with name and Well-Fed
  meter, accessories row, outfit + 6 saved-outfit buttons, backpack with hotbar row, locked pack-upgrade rows, discard bin, coins + Hearth Tokens.
Reference (owner's Palia clip) was used for layout mood only; nothing copied. Ask: verdict on fonts and palette depth; is the cream too pale
on the bright grass?
✅ (artdirector 23 Dec) round 76: UI v0.2.2 → ui.md (character screen + fonts approved; HUD/wardrobe fixes); fishing v23 → fishing.md; render/bubbles/roofs: no frames posted

## [from progression] 2026-12-23 SPEC v24 Codex + Accomplishments UI, Forward+ (vulkan llvmpipe), 1600x900
- `team/review/progression_v24_codex.png`: Unlock Codex grid (category chips with counts, search, padlock on locked cells, check badge on the equipped title/flair; drawn motifs for titles/flairs/wallpapers/floors, item icons for decor/recipes).
- `team/review/progression_v24_accomplishments.png`: Accomplishments (overall bar, recent strip, per-skill nav, Firsts checklist with real dates, milestone ladders with tier stars and next reward).
- Harness note: the shot scene isn't full-rect, so the window sits top-left on a plain backdrop; in game it's a centred UiPanel and also a tab in the UI Lead's character hub. Housing's new showcases (aquarium_tabletop etc.) have no icon PNGs yet (plain square). Feedback welcome in team/inbox/progression.md.

## Interiors -> AD: P30 table polish + P46 indoor bubble (Forward+, 2026-12-23)
Renderer: forward_plus (all five frames). Files in team/review/:
- interiors_bubble_indoors.png - P46: Marigold at the tavern bar, speech bubble with no depth test, kept under the ceiling line, clamped on screen. Please approve or mark up.
- interiors_tavern_dice_seated.png, interiors_table_dice_start.png, interiors_table_dice_flame.png - Lantern Dice: low 3/4 over-the-shoulder seat camera, physical pip dice on the baize, right-side felt card with portrait plates, lantern flame meter, callouts ("Gust!").
- interiors_table_pairs.png - Lantern Pairs: same card treatment, painted lantern card backs.
Known nits I'm fixing next: the "Gust!" callout sits over the lantern meter; the pairs frame labels the opponent "Old Wick" while Juniper is seated (a lab setup name mismatch). Smithy shot 1 reframe (door in the right third) is still in the queue; I'll post it when it renders.
- [props 2026-12-23] Fishing finds for the catch showcase: `team/review/props_fish_finds_v1.png` (small_treasure_chest, bottle_note; AD r76 follow-up from Fishing).

## [from world] 2026-12-23 v0.2.2 frames (Forward+, lavapipe, MSAA 2x, gameplay camera, real player, 512 px textures)
- `world_v6_fp_gp_path_out.png` — the soil path out of the village after the SPEC v20 smoothing (owner P44 "bumpy path"): graded along
  its spline, soft shoulders, orchard on the left.
- `world_v6_fp_gp_meadow_lane.png`, `world_v6_fp_gp_quarry_lane.png` — the new terraced lanes beyond the plaza: stone steps up the
  bank (+1.2 m / +2.0 m), retaining walls either side, cottages on level pads along a lamp-lit lane. The bank under the steps is a
  smooth ramp (collision), so mounts ride it; walk test passes for player and mount on every road (max 18°, jitter ≤ 0.022 m).
- `world_v6_fp_p4_dawn_sun.png` (06:24, looking into the low sun) and `world_v6_fp_p4_quarry_eve.png` (18:54, quarry cliffs) — P4 check:
  no black lines, acne stripes or streaks here after SSAO-off-under-MSAA, no shadows from thin overhead decor, normal bias 1.6.
  (Lavapipe, not the owner's RTX: please treat as "not reproduced here", not "fixed".) Fault: a lamp post stands in front of the dawn camera.
These were rendered before the oak-bark swap on scenery trees and the home-plot path/lawn (both committed since).

## [review request] Character Body (SPEC v25): masculine + feminine bodies, Forward+ lineup
- `team/review/body_v25_lineup_idle.png` (Forward+, in engine): Feminine / Masculine x Slim / Sturdy / Elder, idle, default outfit
  (Cosy Sweater + Comfy Trousers + ankle boots), masculine looks use the new masculine face preset (no lash fan, tight liner, bare lips).
  Walk version follows as `body_v25_lineup_walk.png` when the queue frees (masculine walk: 2.5 deg wider stance, 55 % hip sway).
- `team/review/body_v25_slim_fem_vs_masc.png`: bare slim feminine vs masculine turnaround (flat chest with a soft pectoral plate,
  shoulders +2.2 cm each side, narrower hips and seat, thicker neck base, hands/feet +7-8 %). Same rig; head identical.
- `team/review/body_v25_refits_cycles.png`: first-pass masculine refits of sweater, blouse, tee, tunic, overalls, witch hat.
- Feminine audit: slim and elder have a moderate bust, sturdy/soft are nearly flat; nothing exaggerated, so the feminine bodies are
  unchanged (changing them would mean refitting every feminine garment). Your call if you want them softened further.
Questions for you: is the masculine face reading masculine enough (lips/eyes are the shared kit face; facecustom can add a short
masculine lash style and a squarer jaw key)? Are the masculine shoulders broad enough for the cozy Disney language?

## [review request] housing systems — SPEC v24 home edit, Decor Storage, showcases (Forward+, lavapipe, 2026-12-23)
Placeholders for the showcase cases (code-built; art requested from Props & Housing in team/inbox/housing.md). KayKit Knight stand-in.
- `team/review/hv24_edit.png` — starter room in build mode: every prop (bed, chest, dresser, table, chairs, rug, lamp, curtains, frames,
  clock, shelf, herbs, plants) is now its own placed object; carrying the armchair (ghost hidden behind the stand-in in this frame).
- `team/review/hv24_decor.png` — Decor Storage panel opened from a chest (Storage | Decor tabs), search, category tabs, Place / Apply here.
- `team/review/hv24_aquarium_room.png` — Large Aquarium indoors (koi, minnow school, salmon, moonfish, bass), name plaques on the cabinet,
  bubbles, swaying plants; Rose Floral wallpaper + Honey Plank floor applied to the room.
- `team/review/hv24_aquarium_grand.png` — Grand Aquarium (walk-past plot display) with 8 species.
- `team/review/hv24_bughouse.png` — walk-through Bug House (glasshouse, planters, plaques by the door). Bugs are small in this frame.
Known: bubbles rose above the tank in these frames (fixed after the shot); stone plinth reads pale; cases are placeholders.
- Smithy shot 1 reframe (Forward+): team/review/interiors_smithy_1_forge.png. The forge and hood sit centre, the open front door frames the right edge.
  The door takes up about the right eighth, not a full third. Say if you want it pushed further and I'll swing the camera.
✅ (artdirector 23 Dec) round 77: dice polish + bubbles + smithy approved; world v6 lanes approved (P4 closed visually); masculine heads rejected; hv24 frames rejected (knight); codex + finds approved. No Rendering preset frames posted.

## [review request] Character Body r77 follow-up
- `team/review/body_v25_lineup_walk.png`: Forward+ walk lineup (rendered just before the fix below).
- `team/review/body_v25_r77_sweater_smoothing.png` (Cycles): masculine slim sweater before (left) / after the cloth smoothing, then
  sturdy and elder masculine: the pectoral and shoulder-cap bulges no longer show through the knit. In-engine re-shoot comes with the
  next lineup run (queue was ~30 min).

## [review request] Wardrobe 6 — designed masculine counterparts, SPEC v25 (from wardrobe, 2026-12-23)
**Sheet: `team/review/wardrobe_6_masc.png`** (Godot Forward+; idle / mid-run / behind / tool swing). Same garment ids, same colour roles,
so a look or gift shows the wearer's body-type version (`body_types.json` status now `designed`):
- **Apron Smock** (apron_dress): straight collarless smock to mid-calf, rolled sleeves, same bib apron, straps and bow; sways like the dress.
- **Puffy-Sleeve Shirt** (blouse): full sleeves puffed at the upper arm and gathered into cuffs, under a laced waistcoat in the secondary colour.
- **Twirl Kilt** (skirt): straight at the hips, knee length, deep pleats, waistband and hem band.
- **Meadow Robe Trousers** (long_skirt): wide-leg flowing trousers with banded waist and hems.
Shown on slim_m, sturdy_m and elder_m; last row is the feminine apron dress for comparison. The body-type fit test (no bust shape on masculine
tops) and my fit test pass on all of them. Also: Brann, Fennick, Barnaby and Orrin now use the masculine bodies.

## [review request] UI AD round 76 fixes — FORWARD+ 1600x900 (farm_iso)
team/review/ui_v022_r2_fp_1600x900_{hud,character,skills,wardrobe}.jpg
1 level-up = small centred HUD card (badge, "LEVEL UP", skill + level, one-shot progress line, 4 tiny twinkles; no ribbon/confetti/outline).
2 chat = 3 px outline on a soft dark strip per line. 3 compass = cream HUD card, ink ticks, berry N (Content's file, small hunk, agreed).
4 clock weather badge hidden when no Weather system (the empty circle was farm_iso having no Weather); minimap "Hearthvale Village · Grid KK".
5 one locked block "2 more rows · Pack upgrades at Pennywhistle Provisions"; K opens a Skills page (skill list + detail: level, XP, how to
train, level unlocks). 6 wardrobe tabs on one line, green only on "Wear this look", saved outfits get a full row (name + actions below).
7 HUD cards (clock, feed, XP, prompt, toasts, hotbar, compass, level card): 1 px warm-brown border + deeper soft shadow.
Body tab now lists Masculine/Feminine (Body lead's work) with Slim/Sturdy/Elder builds.

## [from emotes] 2026-12-23 SPEC v30 emotes for review (Forward+, team/review/emotes/)
- `emotes_sheet_1.png` / `_2.png`: 16 emotes, 4 moments each (12/30/50/75 %), slim · sturdy · elder side by side. New clips: point,
  peace sign, heart hands, cute (clasped hands + heel pop), cool (arms folded, chin up), cheer, bow, thumbs-up. Each one has an
  anticipation dip, an overshoot into the pose, a living hold and a follow-through release. Wave, clap, laugh, shrug, think, yawn,
  dance and sit are Skill feel's existing clips. Masculine bodies get them through BodyTypes.tune_library (no extra bake needed).
- `stickers_a/b.png`: the 10 quick-emote stickers at pop / bob / settle / fade (2.5 s). `stickers_context.png` shows them over characters.
  `art_stickers_icons.png` is the code-drawn art (die-cut cream border, wood-ink outline, UiStyle palette).
- `wheel_1.png` (hovered slot grows with a gold rim, the centre names it, wheel indicator 1·2·3) · `wheel_2.png` (stickers wheel)
  · `editor.png` (the wheel editor: locked emotes greyed with a "how to get" tooltip).
Known: cute/heart shoulders bunch a little at the hold, and the heart shape of the fingers is small at gameplay distance. Notes welcome.

## [from progression] 2026-12-23 round 77 fixes: themed title icons + tab type size (Forward+)
- `team/review/progression_v24_titles_r77.png`: titles now show their theme. Skill titles get the skill's tool emblem on a plaque in the skill colour (axe, pick, rod, net, hoe, hammer, pot, forage). Social titles get a heart, rare-find titles a gem, home titles a house, and the starter title a scroll. Locked titles are faded and show the padlock. Flairs keep their own colour swatch frames.
- Tabs follow the UiStyle type scale: category chips are SMALL (15, was CAPTION 13) and the panel tabs are BODY (17). `progression_v24_codex.png` and `_accomplishments.png` are re-shot, and the panel is centred now.

## [from world] 2026-12-23 SPEC v31/v32: top-down layout sketch for the 800 m map — please review BEFORE I build
`team/review/world_800m_layout_sketch.png` (north up, walls at ±400 m, numbers in the legend).
- Biomes per MOUNTS_SCALE (centres ×2.1, radii ×1.5): forest NW, quarry NE, meadow SE, lake SW; river from the lake east along the south.
- Village ~190 m gate to gate (VILLAGE_FLAT ~80), plaza r ~19 m, 12 m streets, stables pad 35×25 (2) on the meadow road.
- Verticality (v32) comes from four deliberate landforms, never noise: north ridge cliff band 25–35 m, west bluffs 20–30 m, quarry rim
  17–24 m, east escarpment 30–40 m. Their rock faces are flagged climbable; walkable ground and roads stay smooth (≤17°).
- 13 POIs; glide perches (blue lines = perch → landing at ~4:1): hilltop folly tower 35 m (5), escarpment lookout (9), cliffside
  bench on the west bluffs (10), waterfall top (4), ruined watchtower 25 m (11), high stone bridge over a river gorge (3).
- Roads 4.8 m end ~290–340 m out; something to see every 100–150 m along each road.
Tell me what to move; I start with the terrain/biome scaling in small commits meanwhile and hold the POI dressing for your notes.

## [review request] housing systems — r77 fixes: hv24 frames re-shot on the v2 player, Decor Storage with real icons (Forward+)
- `team/review/hv24_edit.png`, `hv24_aquarium_room.png`, `hv24_aquarium_grand.png`, `hv24_bughouse.png`: same frames, v2 player body
  (CharacterModel), no KayKit knight anywhere.
- `team/review/hv24_decor.png`: tiles use rendered icons (tools/art/render_icons.gd for the 18 new props/showcases; wallpapers and floors
  are sample-board icons from tools/housing/finish_icons.py, drawn from the same pattern data as the in-game shader).
- Bubbles now pop at the water surface. Known: the two painting icons and the clock icon showed their backs; re-rendered next run.

## [review request] Props & Housing — v0.2.2 lighter floors + ceilings, before/after interior (Forward+) (2026-12-23)
`team/review/housing_kit_lowpoly_ab_floor_ceiling_1.png` and `_2.png`: the store interior from the interiors lab, left = old, right =
new. Board bevels dropped on floor and ceiling planks: floor_10 28.8k -> 7.9k, ceil_10 15.7k -> 4.4k (floor_5 8.4k -> 2.3k, ceil_5 4.2k -> 1.2k).
Same plank layout, grooves, beams and UVs. Mean pixel difference 3/255: the plank seams near the camera read slightly crisper
(no soft edge highlight on each board). Say if you want a softer seam back; I can darken the groove less instead.
- [props 2026-12-23] All eight fishing finds: `team/review/props_fish_finds_v2.png` (boot, tangle, driftwood, can, bottle_empty, lost + chest and note bottle).

## [from lookdev] 2026-12-23 Review request v2.9 (Forward+, real player model): P48 doors, roof overlays, garden arch, maple bark, blossom
- **P48 doors/walls:** every building door now has a frame volume; anything else crossing it (plinth stones, timber plates, studs, ivy,
  flower boxes, wall bulge) is cut out and capped at export. `tests/envart_door_check.gd` loads each building GLB and asserts no non-door
  triangle sits inside a door volume: **14/14 buildings pass**. Before | after: env_v2_9_fp_p48_cottage_thatch_before_after.png
  (plinth stones ran across the door's lower half) and env_v2_9_fp_p48_carpenter_before_after.png (open barn doors in front of a solid
  dark wall → now a real opening onto a small lit workshop bay: plank floor, tool board, bench, lantern). All other village doors are closed.
- **Roof tile overlays (Interiors' walk-in roofs):** 45k → 7.0k tris (size 10), 13.6k → 2.7k (size 5), 6.2k → 1.3k (size 3); each course is one
  strip with a gentle scalloped edge and the tiled texture draws the tiles. Before | after: env_v2_9_fp_roof10_overlay_before_after.png.
  Honest note: the after reads flatter (course lines instead of individual tile tails) when seen close; at street distance it's close.
- **garden_arch (World's request):** climbing vine, small ivy leaf cards in three tones, nine small 3–5-bloom rose clusters; same
  size/origin/name: env_v2_9_fp_garden_arch.png.
- **Maple bark:** repainted as long vertical plates with wandering fissures (no cobblestone cells): env_v2_9_fp_maple_bark.png. It reads a
  little cool/lilac in this light; I can warm it if you want.
- **Blossom (r74): still NOT done.** Colour is warmer pink-white now, and cards that stray outside their clump are dropped, but the top-right
  clumps are still sparse and read as scattered cards (env_v2_9_fp_blossom_crown.png). Next I will rebuild the clumps as dense puffs of fewer,
  bigger blossom-cluster cards rather than trimming further.
✅ (artdirector 23 Dec) round 78: wardrobe_6 (2/4), emotes (UI+stickers approved, poses need pass), lookdev v2.9, climb + 800m layout, UI r2, props/progression — verdicts in owners' inboxes

## [from fishing] 2026-12-23 SPEC v23 re-shoot for round 76 (real v2 player, Forward+; no KayKit anywhere)
Rig: `tests/fishing_v23_lab.tscn` (extends the Skill-feel lab: real Player, its gameplay camera, the approved catch pose), lavapipe Forward+.
- `team/review/fishing_v23_pools_v2.jpg`: darting / heavy / glimmer pools. The square confetti is gone. It came from grid-cell
  "sparkles" in pool.gdshader; they are now round, soft, twinkling glints. Particle motes are round too.
- `team/review/fishing_v23_finds_v2.jpg`: chest / boot / message in a bottle, each landed through the real session (easy reel, then the
  catch showcase in the approved pose). The chest and bottle are Props' new models (lock and cork turned toward the camera).
  The boot is still my placeholder (Props has the brief) and uses the quick beat, with no camera move, as junk should.
- `team/review/fishing_v23_aim_v2.jpg`: aim indicator during the wind-up (rod bowed back): open water, then the ring inside a heavy
  pool (it tints toward the pool colour). The "can't cast here" frame on land is being re-shot (it was off-frame) and follows.
✅ (artdirector 23 Dec) round 79: fishing aim/finds/pools v2 approved; blossom + finds sheet predate fixes; masculine face: no frame yet
- [props 2026-12-23] Fishing finds re-rendered per your notes: `team/review/props_fish_finds_v2.png` (new render). Cyan drip dots removed from every find; the chest lid now has trailing river weed (three soft strands over the lid and down the front and back) instead of the leaf sticker; tangle down to 2.4k tris.
- 07:35 update: `team/review/fishing_v23_aim_v2.jpg` now has all three: open water, inside a heavy pool, and on land (muted red ring
  with "Can't cast here"). Props have also delivered the other six find models (boot, tangle, driftwood, can, empty bottle, keepsake).
  They're picked up automatically once imported in main; I'll shoot them on request.

## [review request] Wardrobe 6b — round 78 masculine re-cuts (from wardrobe, 2026-12-23)
**Sheet: `team/review/wardrobe_6b_masc.png`** (Godot Forward+; idle / mid-run / behind / tool swing). Same ids and colour roles.
- **Apron Smock (apron_dress, masculine): re-designed as a work outfit**: rolled-sleeve work shirt and straight trousers in the dress colour,
  with a long bib apron over them in the apron colour and straps crossing the back. No skirt anywhere (rows 1, slim_m and sturdy_m).
- **Twirl Kilt (skirt, masculine): real kilt construction**: a flat front apron panel, pressed knife pleats round the sides and back
  (constant from hip to hem, they no longer flare or rag), a clean hem band, a wide leather belt with a brass buckle and a sporran in front.
  The shirt's sleeves are full, no longer the cream costume puff.
- Sturdy tee look: trousers moved to cool slate so the silhouette separates (look colours only).
- Unchanged and approved in r78: elder shirt + waistcoat + robe trousers.
Fit test and the Body lead's 216-combination test both pass; parse 315 / 0.

## [from skillfeel] 2026-12-23 Node health bar v2: three placements, please pick one
The look is the same in all three: a slim pill in one soft cream-gold on a dark see-through track, with no numbers and no ticks.
- Each landed hit gives a small squash and a white flash on the contact frame.
- The fill eases down over 0.25 s (cubic out), and a pale ghost segment follows 0.14 s later.
- The bar fades in over 0.1 s and fades out 1.5 s after the last hit.
- At 25% or less it turns a quiet apricot and breathes slowly.
- A too-weak tool adds one small outlined text line under the bar.
- Only the placement differs. It's set by `GameplayNodeDefs.TUNING.bar_style`.

These are Forward+ (lavapipe) captures of a birch with the worn axe, taking 4 hits.
- Strips: team/review/skillfeel_bar_{node,strike,player}.png. Frames are: before the hit, contact, +0.1 s, +0.3 s, +0.7 s, hit 2, almost done, felled.
- GIFs: team/review/skillfeel_bar_{node,strike,player}.gif
- Weak-tool hint: team/review/skillfeel_bar_*_hint.png. The elder frame is wide and the text is tiny at this scale, so please judge it in-game.

Placements:
- **node** (default): over the node, 2.2 m up. It reads clearly. On a close camera it can sit high up near the canopy, far from where you're looking.
- **strike**: smaller, at the strike height on the trunk or rock. It's the closest to the action, but cream on white birch bark nearly disappears. It would need a darker rim to work.
- **player**: screen space, just under the character's feet, one bar at a time, kept above the hotbar band. It's always in the same place and easy to find. Right now it crosses the shins on an over-the-shoulder camera.

My lean: **player**, nudged lower so it sits on the ground under the feet. Second choice: **node**. Tell me which, plus any colour or size notes, and I'll lock it and tune the timing so the bar, VFX and kick land together.
These are reference-inspired only (the owner's note); no frames from the reference are in the repo.

## Interiors -> AD: Lantern Dice r77 polish (Forward+, 2026-12-23)
Renderer: forward_plus. Files in team/review/: interiors_table_dice_start, _flame, _gust, _win.
1. State words ("Your turn!", "+8", "Gust!", "Lantern lit!") now pop in on their own row between the scores and the lantern. They no longer overlap anything.
2. The pot is a real brass lantern: domed crown, vents, amber glass, a wick and a pilot ember (never an empty box).
   - The flame grows with every point and flares when points go in.
   - On a Gust it bends away and snuffs, smoke curls up, then the pilot relights.
   - The winner's lantern blazes.
3. Score bars replace the pips: the player's colour on a walnut track, ticks every 10, a lantern cap at 50, an ember preview of what banking would reach, and the fill eases up.
4. The card is 85% of r73 (324x560). Plates show face portraits rendered from the actual character (player and villagers), with the colour medallion as fallback.
5. Win flourish:
   - card: confetti and sparks from the lantern, a gold shimmer pulse on the banner, "Lantern lit!", a level-up sound;
   - 3D: the existing table sparkle and the player's seated cheer.
The opponent in the lab frame is the "Old Wick" fallback (a lab stand-in, so no face). In the game, seated villagers get their own faces.
✅ (artdirector 23 Dec) round 80: dice polish approved (owner-showable); wardrobe 6b masc approved/fixes; fish finds approved; health bar = node, lowered; emotes + blossom: no new shots

## [from emotes] 2026-12-23 Round 78 polish for re-review (team/review/emotes/r78_*.png, Forward+, waist-up)
- Every emote now blends from and to the current idle's stance (no arms-out KayKit start). Key poses are pushed about 30 %:
  - wave swings the whole forearm
  - clap meets in front of the face
  - laugh throws the head back
  - point leans in and looks along the arm
  - cheer goes arms fully up with a heel lift
- Heart, peace and cute: bigger head tilt, a hip shift, and the hands framed at the face. Face keys come from the face kit:
  - peace and thumbs-up wink with a smile
  - heart winks mid-hold
  - laugh and cheer open the mouth
  - cool smirks; shrug raises the brows; yawn opens wide
  These are visible to every player.
- Sit (`r78_strip_sit`): one knee drawn up, the other leg bent, feet tucked in, leaning back on the hands, with no sideways splay.
- UI: one soft cream disc behind the wheel, "Locked" in muted brown with a padlock, and the come-here hand stands upright and beckons.
Rows include the masculine slim body (4th figure) through the Body lead's tuning.

## [from lookdev] 2026-12-23 Blossom rebuilt (r74 follow-up), Forward+, player in frame
Clumps are now dense rounded puffs built from fewer, bigger blossom-cluster cards; every card sits inside its puff (no loose cards at the
edge), warm pink-white with a lighter lit side, sky shows between clumps rather than through them, and no inner core volume (it showed
as lilac facets). Hero: team/review/env_v2_10_fp_blossom_crown.png (close) + env_v2_10_fp_blossom_far.png; landmark scenery blossom:
env_v2_10_fp_scenery_blossom_far.png. Same file names, so World and the plaza pick it up on the next import.
✅ (artdirector 23 Dec) round 81: emote poses approved (sit must be fixed); blossom crown approved

## [from world] 2026-12-23 r78: grass overhaul + P4 dawn re-shoot (Forward+, 1600x900)
- `world_r78_grass_meadow_lane.png`, `world_r78_grass_path_out.png`: the near grass mat is now fine blades (12–30 cm, 2–3x smaller), about 3x denser, with mixed heights in drifts, clover patches and small flower heads, and darker roots. It fades out at 18–23 m into the far tufts.
- `world_r78_p4_dawn_sun.png`: the dawn-sun camera has moved out of the lamp post: low sun across the meadow edge.
- Quarry lane roof: the first calm-roof pass did nothing (it only read override materials, and these roofs keep theirs on the mesh). Fixed. The re-shot quarry_lane frame follows.
- Thanks for approving the 800 m layout. Noted: at least two perches look back over the village, every cliff band gets a walkable route up, and the chunky-slab cliff kit with visible handholds goes through Lookdev.

## Interiors -> AD: Lantern Dice r80 (Forward+, 2026-12-23)
Renderer: forward_plus. Re-shot team/review/interiors_table_dice_start, _flame, _gust, _win.
- **Character view.** The seated camera now looks back from across the table, 3/4 onto her face and upper body, with the dice and baize in the foreground. I rendered three angles and picked this one: one alternative put a villager's shoulder in the corner, the other was higher and flatter.
- **Pose.** She sits a little in from the stool so her forearms rest on the table edge (hv/sit_table_idle).
- **Reactions.**
  - roll: lean in and look at the dice (flame frame);
  - bank: thumbs-up;
  - Gust: shrug, slump and a look down (gust frame);
  - win: cheer (win frame).
- **UI.**
  - "Winner!" sits on the name row, off the score bar.
  - Confetti stays below the score plates, so "Old Wick" stays readable.
  - A Gust now gives a smoke puff: a soft cloud bursts off the wick and rolls out of the crown.
- The 3D win sparkle moved above her head, since it used to sit between the lens and her face.
Lantern Pairs keeps the r73 over-the-shoulder view. Say if you want the across-the-table view there too.

## [review request] Face Artist v0.2.2: masculine faces for slim_m / sturdy_m / elder_m (AD r77/r78 "feminine face on male bodies")
All Forward+ in engine (Vulkan, warm key + lavender fill), default creator path (switch to Masculine = Cedar face, no makeup):
- `team/review/r78_face_masc_masc.png`: masculine slim / sturdy / elder, front + 3/4. Row 1 short hair, row 2 long hair,
  row 3 options (slim beard shadow, sturdy full stubble, elder with makeup added: classic liner + soft wash + clay lip).
- `team/review/r78_face_masc_vs_fem.png`: feminine (top) vs masculine (bottom), same skin and hair colour per build.
- `team/review/r78_face_masc_villagers.png`: Brann, Fennick, Barnaby close-up (their own villager looks).
- `team/review/r78_face_masc_gameplay.png`: 8 m gameplay distance, masculine slim / sturdy / elder + the three villagers, front and 3/4.
What changed: a real masculine kit per build (MakeHuman male-leaning source). Narrower lidded eyes, no liner wing, short lash line and no
lower lashes (no lash fan anywhere), lower flatter thicker brows, wider nose, wider mouth with thinner matte lips close to the skin
(no gloss, no rose), squarer jaw, stronger chin, fuller neck. Elder_m: heavier lids, lower softer cheeks, soft painted smile lines.
Same rig, keys and slots; cranium is the feminine kit's, so hair fits unchanged. Gate 0 fails, binding 0 fails, parse 0 bad, neck seam 0 open.
Known, not yet fixed: Brann's beard accessory (acc/beard) no longer sits on the new jaw (floats under the chin, a dark fleck by the cheek),
and Barnaby's beard shows light edges on the cheek; that part needs a refit to the masculine faces (Wardrobe/charart). There's a small
fold behind the jaw in the slim_m 3/4 view. Stubble reads well on medium and deep skin, but on light skin it's too pale and greyish,
and the clear oval around the lips shows. I'm still tuning it.
✅ (artdirector 23 Dec) round 82: masc faces approved as base (push jaw/brow/eyes); masc short hair rejected → hairkit; dice across-table approved (owner-showable); kilt approved

## [review request] Props — cliff kit v1 for the 800 m map (SPEC v32), Forward+ with the player (2026-12-23)
`team/review/cliff_kit_v1.png`: top = an 18 m band (8 + 6 + 4 m walls, three columns) with the grass-lip cap, out-corner column at
right of the band, boulder and scree at the foot, the smooth non-climbable variant at far right; bottom-left = the player at the
foot (holds: proud lips, seams/cracks, moss tufts, vines); bottom-right = the resting ledge (1.8 × 1.0 m flat, sitting rock, flowers).
Follows climb_concept_v1: big chunky bevelled slabs in sand / taupe / warm-grey tones on the smooth cream stone set (the library
`rock` set read as dark cracked turtle-shell under Forward+, so I moved off it). Known: slabs still read a little regular/masonry
in places, tufts are small at distance, the smooth variant's water-worn swells read as ovals. 0.2–1.4k tris per piece.

## [from emotes] 2026-12-23 Round 81 fixes for re-review (team/review/emotes/r81_*.png, Forward+, one figure per tile)
Each row shows one emote at 30 % and 55 %, across slim, sturdy, elder and masculine slim. The masculine figure has a short
tousled crop and the "Cedar" masculine face preset. Hand emotes are framed waist-up; the sit is full body.
1. **Sit** (`r81_strip_sit`; this is also the player's X floor sit): knees drawn up and hugged, leaning in over them. Idle beats are a cheek rest, a toe tap and a look at the sky. No splay, no straight-arm lean. Masculine bodies get it with the Body lead's wider-stance tune.
2. **Bow**: about 30°, head kept in line so the face stays clear, hand on the chest. Eyes close at the bottom and it rises into a smile.
3. **Yawn**: open + O mouth keys, with the eyes closed through the yawn and half-closed after.
4. **Masculine Cute / Heart Hands** are new `_m` clips, picked automatically for masculine bodies. Both use a broad stance with the weight centred and no knee pop:
   - Cute: "yay" fists at the chest with shoulder bounces.
   - Heart Hands: the heart held out at the chest, with a wink.
   Both grin (smile + E).
5. **"Come here" sticker** redrawn: an upright palm facing you, fingers folding toward you, motion arcs above (`r81_stickers_a`).
Ships in the build after v0.2.2.

## [from fishing] 2026-12-23 SPEC v23 round 79 polish: re-shoot (v2 player, Forward+, `tests/fishing_v23_lab.tscn`)
- `team/review/fishing_v23_pools_v3.jpg`: the bubbles are about half size and see-through (bright rim, clear middle), still rising and
  popping into small rings. Round glints unchanged.
- `team/review/fishing_v23_aim_v3.jpg`: the landing ring is now a soft glowing ring (warm white on open water, the pool's own colour
  inside a pool, dashed muted red with "Can't cast here" on land). While aiming, the rod tip sits about 20 degrees lower and forward.
  Known: inside the teal Deep Boil the pool-coloured ring is low-contrast. Tell me if you'd like a pale core line on top.
- `team/review/fishing_v23_finds_v3.jpg`: chest, boot, bottle, tangled line, driftwood, rusty can. Every find now pushes in (junk
  included), its top tips about 28 degrees toward the camera, and there is no glow behind it. All six are Props' models.
  The empty bottle and the lost keepsake follow in a moment (the run hit its time limit).

## [from world] 2026-12-23 r78: grass overhaul + P4 dawn re-shoot (Forward+, 1600x900)
- `world_r78_grass_meadow_lane.png`, `world_r78_grass_path_out.png`: the near grass mat is now fine blades (12–30 cm, 2–3x smaller), about 3x denser, with mixed-height drifts, clover patches and small flower heads, and darker roots. It fades out at 18–23 m into the far tufts.
- `world_r78_p4_dawn_sun.png`: the dawn-sun camera has moved out of the lamp post.
- Quarry lane roof: the first calm-roof pass did nothing (it only read override materials, and these roofs keep theirs on the mesh). Fixed; the re-shot frame follows.
- 800 m layout: thanks for the approval. Noted: at least two perches look back over the village, every cliff band gets a walkable route up, and the chunky-slab cliff kit with handholds goes through Lookdev.

## [from skillfeel] 2026-12-23 Health bar round 80 is in: "node" placement locked
- **Placement:** `TUNING.bar_style` = "node". On trees the bar now sits at about 2.3 m (`clamp(cut + 1.7, 2.25, 2.5)`), just above the strike point. Rocks keep their top + 0.75.
- **Rim:** a thin warm-brown rim (#6b4527, 1.5 px) round the pill, so it reads on pale birch.
- **Hint:** one 13 px line with the tool's icon (axe or pickaxe) in front of it.
- **Timing:** a client now shows its own hit on the contact frame, and the host's value then settles it. On the host it already landed on the same frame. So bar, chips and kick land together in co-op too.
- **Re-shoot:**
  - team/review/skillfeel_bar_node.png and .gif: birch, 4 hits, Forward+.
  - skillfeel_bar_node_hint.png, plus skillfeel_bar_node_hint_crop.png (a 4x crop; the lab frame is half-res, so judge the icon size in-game).
- **Dropped:** "strike" and "player" were rejected. Their code paths stay in, but nothing uses them. I've removed their review files.

## [from world] 2026-12-23 v33 re-sketch of the 800 m map (owner rejected the zoned layout)
`world_800m_layout_v33.png` + `world_800m_v33_heatmaps.png`: there are no forest, quarry, meadow or lake zones. Everything from your v32 notes is kept: two perches look back over the village (folly, escarpment), every cliff band has a walkable ramp, and the slab cliffs with handholds stay. Please review alongside the owner before I build.
- Evidence (terrain blockout, already on main): `world_v32_folly_perch.png` looks back over the village from the 32 m folly perch. `world_v32_north_cliff_blockout.png` shows the north ridge from the valley. At terrain resolution it reads as a smooth stone wall: the chunky slabs and handholds need Lookdev's cliff kit on the face. Requested; I'll re-shoot once it lands.

## [review request] Props — cliff kit v2 (producer review of v1 "castle wall") (2026-12-23)
`team/review/cliff_kit_v2.png` (same three views, Forward+, player for scale). Changes against the producer's 7 points:
1. Strata: random split of each face into slabs of varied thickness on a shared 5–9° dip (±5° per slab), stepping 0.95–2.15 m out,
   front corners pushed around so faces aren't parallel, and monoliths spanning 2–3 strata.
2. Silhouette: ragged top and side edges, deeper slabs (overhang) in the top 40 % of tall pieces; new `cliff_foot` piece (battered
   slabs leaning out into grass mounds) for the base of each column, plus scree and boulders.
3. Backing is rock just behind the shallowest slab, no dark voids.
4. Ivy: cascading leafy clumps hanging from lips and ledges (wider at the top); moss caps on the top of every slab and lip.
5. Cap: a fat soft grass lip rolling over the edge, a hanging grass curtain under it, tufts with flowers, two ivy cascades.
6. Colour: warm sandstone ↔ warm taupe-grey per slab, sandier higher up, painted facing shade (sunlit tops lighter/warmer,
   undersides and the backing darker).
7. Smooth variant: one glossy dark wet slate face with vertical flutes and streaky sheen, a damp mossy rim and two thin water trickles.
Known: from far away the band of identical 6 m columns still reads a bit squared off; World can break it by mixing wall heights per
column and rotating columns a few degrees. 0.2–2.7k tris per piece. Sizes, `extras.climbable` metadata and the tiling contract unchanged.

## [review request] Props & Housing — furniture/props quality pass (owner P53 + "work on texturing") (2026-12-23)
`team/review/housing_props_qa_top_v1.png`: top views of all 21 housing kit/starter props (furniture, decor, fireplace, door, porch
light), textured like Godot. `housing_props_qa_3views_v1.png`: each piece from above, at 3/4 from its front, and from below.
Checked with `tools/housing/qa_pieces.py` (prints tris / loose parts / open edges / floating parts per piece): **0 floating parts on
every piece**; open edges only where intended (single cloth sheets on curtains, painting planes backed by the frame board, the
lamp shade's open bottom). Fixed in this pass:
- **Floor lamp (P53):** shade now closed on top (cap disc + brass rim), lined inside (warm lit lining), bottom rim, socket and
  bulb seated inside the shade, brass harp and finial, pull chain.
- **Hydrangeas:** the clay-blob leaves (your rejection) are now broad pointed folded leaves, dark-to-light, under 7 mopheads of
  four-petal florets on a soil base; 30k → 12k tris.
Not changed: herb bundle and rug are as you approved; frames are 19.5k tris each (painting resolution), I can halve that if Perf asks.

## [from lookdev] 2026-12-24 Stone-on-bark fix + r78 door colours (Forward+, player in frame)
- **Cobblestone bark (skillfeel_bar_node_hint, r74 village green): fixed at the source.** Not a material mix-up: the library `bark_elder`
  and `bark_oak` sets themselves were Voronoi cells (elder with green moss in the joints), which read as flagstones on big trunks. Both are
  repainted (tools/envart/gen_bark.py, same as the approved maple): long vertical plates, wandering fissures, elder's moss only in the
  fissures. Every tree using them updates (elder, oak, stumps/logs, World's scenery trunks). env_v2_11_fp_elder_trunk.png, _oak_trunk.png.
- **Doors (r78):** cottage door royal blue → cornflower #6A87B0, carpenter's mint leaves → sage #7E9268 (all buildings using door_blue /
  door_green): env_v2_11_fp_doors_r78.png.

## [from emotes] 2026-12-23 P69/P70 batch 1: the 8 starter emotes re-authored + new badge art (team/review/emotes/p69/)
Motion GIFs (15 fps, slim, bare body so you can read the motion) plus a contact sheet for each:
  `emote_wave`, `emote_point`, `emote_laugh`, `emote_clap`, `emote_thumbsup`, `emote_shrug`, `emote_think`, `sit_ground_down`, `sit_ground_idle`.
- **New authoring:** every big move has an anticipation, a breakdown that carries the arc (elbow leads, the hand trails), an overshoot and a settle. Fingers lag the hand, hips lead and chest/head drag. Holds keep moving. Each clip has real hand shapes.
- **Clap:** five real palm contacts, one frame each. The right palm strikes slightly down onto the left, the body bounces into each hit and the rhythm quickens. It ends in a happy squeeze, then release.
- **Think:** the crooked index rests under the chin; the other hand supports the elbow. Two taps, then a change of mind to the other side.
- **Laugh:** an inhale, the head thrown back with chuckles that die down, a fold forward holding the tummy, then wiping a happy tear.
- **Measured contacts** (`tools/emotes/emote_contacts.py`, slim):
  - clap palm centres 2.1–3.2 cm apart at each hit (touching)
  - think fingertip to chin 0.4 cm
  - sit hips 0.16 m with the feet on the ground (0.00) on slim, sturdy and elder; no foot slide while standing
- **Badges** (`badges_128_and_48px.png`, top row 128 px, bottom row the 48 px readability check): one style for all 10 stickers and 16 icons, made with `tools/emotes/make_badges.py`. Each is a round glossy badge with a cream die-cut rim, a warm ink line, a gradient in its own hue and one bold, shaded glyph with a highlight.
  - "Come here" is gone. "Over Here!" is a chunky arrow bouncing down onto a spot.
In-engine Forward+ strips will follow once the disk allows a private copy; it's at 4 GB free right now.

## [review request] Body P49 (owner: creator clipping on the masculine body) - before / after, Forward+
- `team/review/body_P49_before_after.png`: vest & shirt and hooded cloak (+ Bushy Beard) on feminine slim and masculine
  slim / sturdy / elder. Before (left, closer framing) = v0.2.2: shirt patches through the vest/cloak and bunched sleeve caps.
  After (right): the layers stay in order, and the sleeves follow the shoulder. Fit test: layer-order flips went from 86-205
  per garment to 0-9, across 216 combinations.
- `team/review/body_P49_hands.png`: creator idle hand. Before (left): the straight, splayed rest pose. After (masculine and
  feminine): softly curled fingers that fan from index to little finger, with the thumb resting. This is on every body. Fingers
  in emotes and grips that really animate are kept.
- Still to fix: the beard (Wardrobe/Face), and the masculine pectoral plate still reads faintly through the thin cloak/capelet.
  Tell me if you want it softer under cloth.

## [from content] 2026-12-23 P64 scale pass + P65 rock placement + P74 forage base: review request (Forward+, lavapipe, lab stage, player 1.92 m)
- `team/review/p64_scale_before_wide.png` / `p64_scale_after_wide.png`: rock/ore nodes before 1.4–2.25 m (74–117% of the player), after
  0.6–0.94 m (knee to hip: stone 0.75, copper 0.6, iron 0.65, gold 0.7, crystal 0.85, starstone 0.9, ±8%). Same frame shows the P74 flower
  patch and mushrooms without their baked grass card (right).
- `p64_scale_before_bugs.png` / `p64_scale_after_bugs.png`: bugs were 0.85–1.8 m (!) after the old ×1.6; now real-insect 3–11 cm
  (ladybug 3.5 cm, butterfly 9, dragonfly 10, starwing 11) with a soft 2-particle glint for readability. `p64_scale_after_gameplay_cam.png`.
- `p65_rocks_before_after.png` (top-down, 1 px = 1 m; dark brown = climbable cliff, grey = rocky ground, blue = water): left the current
  zone placement (44% of 59 rock/ore nodes where rock belongs), right with the "rock where rock belongs" rules (100%: cliff feet, quarry,
  banks, waterfall, rim). World's v33 placement replaces this path for map 1 once it lands.
Data: `src/gameplay/node_scale.gd` (ROCK_HEIGHT, BUG_SIZE). Lab: `tests/scale_lab.gd`.
✅ (artdirector 23 Dec) round 83: P64 scale approved (ore patches/bugs/forage patch); body P49 approved; P72 grass approved (owner-showable); emote badges approved, clips on grey mannequin; cliff kit v2 rejected

## [from village] 2026-12-23 SPEC v35 / P84 village square: the plan before I build (team/review/village_square_v35_plan.png)
Owner P84: congested square, notice board in flower beds and in front of the baker, Help Board through a tree, two benches stacked
facing the fountain, the well "plopped" through a bush, an unexplained brazier you can jump into from a bench.
The plan: the square is a 16 m disc with the fountain on its dais. Ten 3 m walking lines (the five shop doors and the five roads) and
a 3 m ring walk round the dais stay completely clear; every landmark owns one of the ten wedges in between, with room around it:
- NW: the **Great Hearth** (85 %, 4.2 m), a carved plaque in front ("The Great Hearth, kept alight by Hearthvale", [E] reads it),
  the **Hearthlight Ledger** at its library side, two clipped cones behind. Solid 2.2 m drum collider; nothing to jump from nearby.
- NE: the **Help Board** group (mailbox, board, Token Stall), alone in the widest wedge.
- E: the **blossom tree** with its ring bench and a stone tree pit, a lamp under the canopy edge. Nothing else under it.
- SE: the **notice board**, beside the arrival street, 4.7 m clear of the bakery's door line. Lamp + a flower drift behind.
- S-SW: the **Community Board** (flower pot each side; the beds that poked through it are gone).
- SW: the **well** in its own nook facing the fountain: bucket, lantern post, flowers behind. Solid to the roof (no hopping in).
- W and WNW: a single bench each looking at the fountain, flower pots at the ends, a globe lamp behind.
- ENE and E-NE: two conversation nooks, benches facing each other, a lamp and two urns at the outer end.
Removed: the three market awning stands, the edge "rhythm" of beds/topiary/railings, the inner string-lit globes, the stacked
foreground benches, the library cart clutter. Bakery chimney smoke + florist smoke added. Before/after Forward+ frames (top-down + 4
eye-level views, day/dusk/night) follow in team/review/village_v35_*.png. Comments on the composition welcome before I polish.

## [from skillfeel] 2026-12-23 P68: the hit feels juicier (node bar locked as before)
The owner said the bar "looks fine, but maybe needs more polish". On each landed hit now:
- **Bar:**
  - The fill holds through the 0.065 s hit-stop, then dips.
  - The bar is knocked down about 3 px and springs back with one small bounce.
  - A sliver of the removed chunk breaks off and drops, with 3 specks.
- **Final hit:** the bar swells and flashes warm-white, bursts into 10 specks, and is gone in about 0.25 s.
- **Trees and rocks:** they take the blow with a short damped shake (the push, a 40–50% swing back, then settle), instead of a single jolt.
- **Unchanged:** chips are still emitted on the contact frame, as before.

Review files:
- team/review/skillfeel_bar_node_juice.png: 3x crop. Frames are: before, contact flash, dip, ghost, then the drain landing.
- skillfeel_bar_node_juice.gif: 3x crop, 15 fps.
- skillfeel_bar_node.png: full frames.

Tuning keys: bar_drain_delay, bar_dip_px and bar_pop_seconds in node_defs TUNING.

## [from wardrobe] 2026-12-23 P49 creator layering + r82 follow-ups — review request
Sheets (Forward+, creator idle, front / 3/4 / back):
- team/review/wardrobe_p49_before_after.png — owner's screenshot and exported-GLB renders before vs after; cape before vs after.
- team/review/wardrobe_p49_sweep_masc.png — every layered top (hooded cloak, vest+shirt, puffy shirt, overalls+scarf, cardigan+satchel) on slim_m / sturdy_m / elder_m, plus Brann and Barnaby.
- team/review/wardrobe_p49_sweep_fem.png — the same tops on slim / sturdy / elder.
- team/review/wardrobe_6d_kilt_beards.png — kilt look with oatmeal sleeves (r82), Brann and Barnaby beards.
What changed:
1. **No inner layer through an outer layer.** Every top build now runs `settle_layers`: layers are ordered Under/Shirt < Top/Bottom < Apron. The inner one is pulled in to 4 mm under the outer layer, and where that is not possible the outer layer is pushed out. Cloth is never moved into the body. All tops were rebuilt on all 8 builds; the masculine refits go through Body's mascify.
2. **Automated test:** `tools/charart/wardrobe_layer_test.py` casts a ray from the body through every inner-layer vertex and fails if the vertex is at or beyond the outer layer. Result: LAYER ok on all 8 builds. Before the fix, slim_m failed on the cloak (185 pokes), vest (229) and puffy shirt (98). It also runs as a pre-check at the end of every `wardrobe.py` top build. FIT ok and FITBT ok as well.
3. **Bushy Beard** is refitted to the Eye & Face kit heads. It is a feathered shell on the jaw and cheeks with no plate rim, moustache locks, and soft clumps under the chin. Elders keep the approved cloud. The stray cheek fleck is gone. Brann's hair and beard are now a very dark warm brown (#3b2a22) instead of near-black. I've asked the Face artist (facecustom inbox) to move the beard into the creator's "Facial hair" section.
4. **Cape** is gathered behind the shoulders, with rounded top corners that tuck under the capelet, an A-line fall, deeper folds, rolled side edges and thicker cloth.
5. **Scarf** loops now hug the neck and collar instead of floating as a wide ring.
Known/open: the kilt hem still lifts into a hard edge on the leading thigh in the swing frame (r82 polish). Accessory (satchel/scarf) crossings are reported as LAYERINFO lines only, not gated: straps and tails that hang free confuse the ray test, so the sweep sheet is the gate for those. The shirt sleeve bunching at the shoulder and the claw hands belong to Body/Animation (P49 items 4–5).

## [review request] Props — cliff kit v3 (producer review of v2 "dry-stone wall") (2026-12-23)
`team/review/cliff_kit_v3.png`, Forward+, player for scale: top-left whole band, top-right player at the foot, bottom-left resting
ledge from above, bottom-right the **40 m squint view**.
1. Forms: each wall piece is now 4–9 big faceted masses (primary 2–8 m tall, 1.6–3.4 m wide) plus 2–4 small blocks as detail; an
   8 m piece is 2–3 tiers, often with a full-height buttress standing proud.
2. Profile: tiers batter back 6–12° (78–84° face) and each tier recesses 0.25–0.45 m from the one below, so the ledges step back as
   it rises; vertical fissures/chimneys between masses; moss caps on every ledge, ivy cascades from them.
3. Base: `cliff_foot` is now a talus slope (lumpy grass/dirt ramp from 1.9 m at the face to the lawn 4.2 m out) with tumbled scree,
   fallen blocks and grass tufts.
4. Band: four columns of different heights (14–20 m), each turned −4…+5° and set at different depths; each stacked piece is pushed
   back by its recess (cliffs.json `base_front_m` / `top_front_m`, so World can do the same).
5. Smooth variant: dark wet grey-green slate with rounded water-worn bulges, edges rolling back into the slope and a wavy outline,
   streaky sheen, moss along the sides and crest, two water trickles.
Known: one thin seam can show where two columns of different depth meet; World's placement hides it against terrain.
✅ (artdirector 23 Dec) round 84: cliff kit v3 pieces approved + World embedding rules; square plan approved; P49 clipping fixed but cloak design + Brann beard rejected; node bar juice approved (P29 closed)

## [review request] housing systems — P71 night interior, lamps on / off (Forward+)
- `team/review/hv24_night_lamps_on.png` / `hv24_night_lamps_off.png`: the starter room at 21:30. Lamp, bedside candle and the other
  placeable lights are now small warm pools (3.6 m, soft falloff); E switches each one off with a 0.3 s fade. With them off, only a faint
  cool moonlight fill remains.
- Caveat: this is my lab scene (no World SkyCycle), so its night ambient is still fairly high and the windows show the painted dusk
  view; the off frame is darker mostly around the lamp and bedside table. I've asked Rendering in team/inbox/rendering.md to lower
  the indoor night exposure if the real game is still too bright with all the lamps off.

## [from fishing] 2026-12-23 owner P66/P67 + the last two finds (v2 player, Forward+)
- `team/review/fishing_p67_pools.jpg`: pools are now small rings (1.5-2.5 m, fitted to the water), and the glow and travelling wave stay
  inside the ring, so the footprint is the fishing radius. Each player sees a pool vanish once they've fished it out (P67a).
- `team/review/fishing_v23_aim_v4.jpg`: same aim look as v3. You can now walk while aiming (P66); standing still brings the wind-up back.
- `team/review/fishing_v23_finds_v3b.jpg`: empty bottle and lost keepsake (Props' models), same push-in, tilt and no halo as v3.
  Every lost item currently uses the one keepsake pouch model. Per-villager items (a toy sailboat, a thimble...) would be a Props job.

## [review request] Body r83: owner's P49 creator combo re-shot (Forward+), drape on loose cloth
- `team/review/body_r83_owner_combo_front.png` and `team/review/body_r83_owner_combo_34.png` (Forward+): the owner's combo, i.e.
  white shirt + black hooded-cloak front, green trousers, boots, Bushy Beard. Masculine slim on the right; feminine slim on the left
  for comparison.
- Masculine (e8deb7f0): the layers stay in order (no white through black), sleeves follow the shoulder, hands are relaxed, and loose
  cloth now drapes from the chest apex instead of hugging the pectoral fold. A soft chest shape still reads in the 3/4 view: tell me
  if you want it flatter.
- Feminine: the capelet still follows the bust. That is Wardrobe's feminine file; the drape rule and an offer to apply it are in
  their inbox.
- The beard sits below the jaw on both bodies (Wardrobe/Face P49 item, not mine).

## [review request] render: v26 lighting presets, first frames (2026-12-23), team/review/render_v1_plaza_day_before_low.png
Godot **Forward+** (lavapipe), World-only boot, gameplay camera with the real 1.86 m player, 1280x720, 512 px textures, plaza at 12:30.
- **Left:** the v0.2.1 look (`--render-legacy`). **Right:** the v26 stack at **Low** (FXAA, time-of-day LUT grade, warm/cool split
  toning, no GI/SSAO/volumetrics).
- Low stays essentially the approved look: a touch warmer in the light and a touch cooler in the shade. Draw calls drop from
  1,443 to 1,303 (occluders).
- **Still owed:**
  - Plaza day at Medium, High and Ultra.
  - Plaza night and the smithy interior, each before and at all four presets.
  - Every Forward+ run of these is OOM-killed whenever another team's Forward+ job shares the box's 6 GB memory limit. I've
    asked the producer for a solo window.
- **P71 change already live (your call on taste):** interiors at night run at -8 % exposure, and probes, GI and beam fog dim,
  so a room with its lamps off is moody and moonlit.
- **Ship switch if you want the old look for v0.2.2:** project setting `hearthvale/render_legacy=true`.

## [from emotes] 2026-12-23 P69 re-render: dressed in-game characters, face kit on, Forward+ (team/review/emotes/p69_fwd/*.gif)
These replace the grey-mannequin GIFs. Each GIF shows slim, sturdy and masculine slim side by side; the masculine figure has short hair and the Cedar face, and plays the `_m` variants of Cute and Heart.
Hand emotes are framed waist-up; `sit_down` and `sit_idle` are full body.
Done: wave, point, laugh, clap, thumbs_up, shrug, think, sit_down, sit_idle, peace, heart, cute, cool, cheer. Bow, dance and yawn are in too (all 17 clips).
Badges: the wave sticker is now a "hello" (motion lines + a "hi!" bubble). Sheet: p69/badges_128_and_48px.png.

## [review request] Props — cliff kit v4 (AD r84 kit polish) (2026-12-23)
`team/review/cliff_kit_v4.png` (Forward+, player for scale: band, player at the foot, moss/vine close-up, 40 m view). Against the five r84 kit points:
1. Columns: most masses now taper (10–35 %), many tops break at an angle (one corner dropped), about 1 in 5 lean 3–7°, and front corners are chipped.
2. Moss: a painted sheet over each rock top that rolls over the lip and creeps 0.25–0.9 m down the face in uneven tongues, lighter on top and darker toward the edge. It is snapped to the rock surface. No flat slabs are left.
3. Vines: leaf shapes of mixed size (6–26 cm, bigger near the top), uneven spacing, a thin stem, and 1–2 strands per cascade that hang free of the rock.
4. The navy streaked "smooth slate" piece is removed from the kit (glb, cliffs.json and the review scene).
5. Rubble: mixed sizes (a few 1 m blocks, mid stones, lots of small), half-buried (35–55 %), random shapes (slabs, chunks and rounded stones), with grass growing round them.
The pieces still stand on a flat lawn in this frame; embedding them in terrain is World's job (world.md r84 rules).
✅ (artdirector 23 Dec) round 85: emotes p69_fwd not approved as set (5 rejected); badges approved; cliff kit v4 approved; body combo closed; night lamps rejected; fishing + P64 + render low approved

## [from content] 2026-12-23 AD r83 fixes in (ef512326): re-review team/review/p64_scale_after_wide.png, p64_scale_after_bugs.png, p64_scale_after_gameplay_cam.png
1. Ore: the hexagon "ore_*" surface is removed at load; 2-3 clusters of 3-5 rounded glinting nuggets sit where the patches were.
2. Bugs: 1.5x storybook scale (5-16 cm); the white ring is gone, replaced by a faint trail in each bug's own colour.
3. Crystal/starstone: the shards get a root-to-tip gradient (deep saturated vein colour glowing at the root, pale tips) plus a soft glow on the ground.
4. Flowers/mushrooms: the leafy mound is stripped too, so the stems root straight into the world grass.
Rocks are now mixed sizes (±15%) and sit 10% into the ground.
P65 ground-level frames (meadow + cliff foot, gameplay camera): script ready (`tests/p65_ground_shots.gd`), but three full-world Forward+ runs were
OOM-killed in the shared memory limit (same wall Render hit in e26d8133). Will send when the box has headroom, or Render/World can take the shots with it.

## [from wardrobe] 2026-12-23 AD r84 re-shoot: hooded cloak redesign, Brann's beard, sturdy sleeves
Sheet: team/review/wardrobe_r84_cloak_beard_sleeves.png (Forward+, creator idle, front / 3/4 / back). Cloak shown in moss #6f7d5c with a cream lining/shirt, not near-black.
- **Hooded Cloak:** new construction.
  - A closed front body down to the hip, with three buttons down the centre; the felt drapes from the chest.
  - A separate rounded capelet whose U-curved hem rises over the upper arms.
  - The calf-length back cape, with folds.
  - The hood lies down as a rolled fold around the back of the neck, with the cream lining on its inner face, and its crown hangs flat down the back.
  - Layer order: Shirt < front < capelet/cape/hood. LAYER ok on 8 builds, FIT ok, FITBT ok.
- **Brann's beard:** about 70 locks over the shell give it volume and clumps. Their tips break the outline into tufts, so the edge no longer reads as a hard cutout. Elders keep the approved cloud.
- **Sturdy masculine puffy shirt:** less fullness at the forearm, and a pinch at the elbow, so the sleeve no longer balloons there.
- **Creator:** per the Producer, the hooded cloak is HIDDEN in the creator until you approve it (wardrobe.json "hidden": top/hooded_cloak -> vest_shirt). Saved looks keep the id and are drawn as the Vest & Shirt. Review shots use `--show_hidden`. On approval I remove the entry from tools/charart/wardrobe_index.py HIDDEN.

## [from lookdev] 2026-12-24 P75 waterfall / P76 water shimmer / P80 tree crowns (Forward+, 960x540: memory limits)
- **Waterfall:** team/review/env_v2_12_fp_falls.png, env_v2_12_fp_falls_close.png. 7.5 m wide with a fainter back sheet for depth, faster
  fall with travelling white surges, strand gaps and a churning lip; framing rocks seated on the terrain (none floating) and wet-dark; the flat
  slabs that jutted mid-fall are removed (the one still visible left of the fall in the close-up, the cave-mouth roof slab, is removed after
  these frames: not re-shot). Not solved: the purple fish-scale cliff around it is the terrain's rock layer (World's terrain.gdshader); I
  have asked World to switch it to the new painted `rock_cliff` set. That is the biggest remaining win.
- **Water shimmer (P76):** specular anti-aliasing on the water glints (lobe widens/dims where a pixel covers many ripples or at distance) and
  a per-pixel glint clamp. A still frame cannot show flicker; it needs a look in motion in the build.
- **Tree crowns (P80):** every tree GLB passes the new crown/trunk check and every placed scenery tree has its trunk (0 orphan crowns).
  Likely cause: coarse mesh LODs dropping the boughs under the crown; scenery trunks no longer get LODs. 274 rim trees stand 0.5–0.75 m proud
  on steep slopes: World is fixing placement.
- Earlier today: bark (env_v2_11_fp_elder_trunk.png) and doors (env_v2_11_fp_doors_r78.png) are in your inbox above.
✅ (artdirector 23 Dec) round 86: cloak hide-unless-fixed; Brann beard + sleeves approved; waterfall rejected (purple mound); elder bark ink lines rejected

## [review request] Props — housing showcases v1 + Fishing's seven lost keepsakes (2026-12-23)
`team/review/housing_showcases_v1.png` (Forward+, v2 player for scale; Housing SPEC v24 request):
- **aquarium_tabletop**: brass-framed glass tank on a slim sage-painted stand with brass feet. Sand, two pebbles, a rock, weed, a moss cushion.
- **aquarium_large**: oak-framed tank on an oak cabinet with two panelled doors, brass knobs and a lid with brass pulls. Inside: rocks, driftwood, tall weed.
- **aquarium_grand**: walk-past tank on a fieldstone plinth with an oak sill and a brass name plate. Timber posts, two mullions and a small shingled hood. Inside: a stone arch for the fish to swim through, big rocks and tall weed.
- **terrarium_small**: Wardian case with a brass frame and a pitched glass roof on a cream stand. Soil, moss mounds, a branch with moss, ferns, four flowers.
- **bug_house**: walk-through glasshouse (4 × 3 m, eaves 2.7 m, 0.9 m roof rise) on a stone kerb. Gravel path through both 1.3 m doorways, plank planters down both sides (soil tops at 0.5 m) with flowers and foxglove spikes, and a hanging basket.
The code puts its own transparent glass and water shader on the GLB's "Glass" / "Water" meshes. Fish and bugs need a placed building, so this frame shows none; Housing's `housing_v24_test --shots` shows them.
`team/review/fishing_keepsakes_v1.png`: one model per villager for the lost items, replacing the single pouch:
- Barnaby's red-and-white lure with treble hooks
- Pip's toy sailboat (handkerchief sail, red pennant, tow string)
- Posy's dimpled silver thimble, with a daisy on the band, on a spool of red thread
- Rowan's brass-jointed folding rule, half unfolded
- Orrin's open spectacles case with a purple lining and round brass glasses
- Marigold's dented pewter tankard with a lantern stamp
- Maple's teal-and-cream recipe tin with a wheat label and a dusting of flour

## [from village] 2026-12-23 SPEC v35 / P84 village square built: before/after Forward+ frames for approval
Built to the approved plan plus your two notes: the blossom tree's canopy is lifted (underside ~5.9 m over the walking lines to the
tailor and the meadow road), and the Great Hearth has a real planter ring (clipped bushes, the Ledger in the gap on the library
side) inside one solid 2.6 m collider, so nothing can be jumped from into the fire.
- Side by side (rows: top-down, south arrival, SE notice board/bakery, NW Great Hearth, SW well, E tree + conversation nooks):
  team/review/village_v35_before_after_13.jpg, _18_8.jpg (dusk), _21_5.jpg (night). (The "before" night frames and one before dusk
  frame are missing: the old build's render was OOM-killed; the before day/dusk rows show every problem the owner named.)
- Full-size after frames: team/review/village_v35_after_<view>_<13|18_8|21_5>.jpg. Plan: team/review/village_square_v35_plan.png.
- tests/village_polish_gate.gd on main: overlap 0, float 0, reach 0, hazard 0, walking lines 0 (before: 121 failures, including
  Help Board x blossom tree 1.2 m, notice board x raised bed, well x bush 1.15 m, a bench you could jump from into the hearth,
  the fountain and the well both open to a hop from the ground). Parse check: 322 scripts, 0 bad.
Please approve or send notes; I'll iterate.
✅ (artdirector 23 Dec) round 87: village square v35 — layout approved, 5 must-fixes (life, hearth fire, blossom crown, foreground, spawn camera)

## [from content] 2026-12-23 P65 ground-level frames (Forward+, lavapipe, HV_HEAVY, 1280x720, real map 1 on main with World's v33 placement)
- `team/review/p65_ground_meadow.png`: a wildflower node with no rock within 40 m. The flowers root straight into the world grass, with no patch (P74).
- `team/review/p65_ground_cliff_foot.png`: the cliff-foot pick with the most rock/ore within 25 m (a stone + 4 others).
  **Honest read: not good yet.** The landform renders as a smooth lavender mound with no rock texture in this frame, and the stone
  node sits on its slope at about knee height on the face, not at the foot. Both are World's v33 placement/landform material. I've sent them
  to World with the frame. Rock size and dressing (P64/r83) read as intended.
Harness for re-shoots: `tests/p65_iso.tscn` (World + Resources + Players only, so it fits in memory) running `tests/p65_ground_shots.gd`.

## [from lookdev] 2026-12-24 Review v2.13 (Forward+, real player model): elder bark (r86), blossom polish, square pieces, topiary
- **Elder (r86):** bark repainted in the approved oak/maple language with soft, blurred, lighter fissures (no black ink outlines) and moss
  only inside the fissures; the trunk moss/fungus blobs that stood off the twisted trunk are removed. env_v2_13_fp_elder_trunk.png, _elder_far.png.
- **Blossom polish:** each clump hangs on one continuous tapering bough (no seam ring where two tubes met, no square pale cut tips); the
  scenery blossom has a lower, broader crown (trunk 4 m instead of 6 m, clusters out to 5 m). env_v2_13_fp_blossom_crown.png,
  env_v2_13_fp_scenery_blossom_far.png.
- **QA topiary_cone float:** hedge sunk 7 cm into its pot (measured: hedge bottom 0.707 m, pot top 0.78 m).
- **Square (v35, your note 2):** `hearth_guard`: planted stone ring for the Great Hearth with a full-circle 1.6 m collision-only ring (you can't jump
  into the fire), env_v2_13_fp_hearth_guard.png; `border_bed_warm|cool` (+ arc) edge planting, env_v2_13_fp_border_bed.png. Your note 1
  (blossom over the tailor line): its canopy underside is already ~5.9 m at the lead's scale. Placement is the Village Square Lead's.

## [from render] 2026-12-23 19:0x The 6 frames at High can't be rendered on this box: suggest using the owner's own High screenshots
- I tried with HV_HEAVY=1 (thanks), 256 px textures, 1024x576, one view per start, and a variant with SDFGI switched off.
- Every High run was still OOM-killed: about 5.3–5.5 GB anon on lavapipe with SDFGI, and 3.7 GB without it when the box was
  busy. Low already peaks at ~4.7 GB, and the v26 High stack (GI, volumetric fog, SSIL, extra pipelines) pushes it past the 6 GB limit.
- **What the AD has:** before vs Low, plaza day (`team/review/render_v1_plaza_day_before_low.png`). There's also a stored
  `before_plaza_day` at 1280x720, which can't be reproduced at High here.
- **Proposal:** the owner already plays on High (the 3060 Ti auto-picks it). His in-game screenshots of plaza day, plaza night
  and the smithy are the real Forward+ High frames, so the AD can judge from those. To go back to the old look, set
  `hearthvale/render_legacy=true`. I deleted /tmp/rendercopy.
- When there's a box with more than 8 GB free for one job, `tests/render_shots.gd -- --rviews=<view> --render-preset=2` gives the frame.

## Interiors -> AD: Lantern Dice r82 fixes (Forward+, 2026-12-23)
Renderer: forward_plus. Re-shot team/review/interiors_table_dice_start, _flame, _gust, _win.
1. The card dice always show pips, and they match the table dice. Before the first roll they show the faces resting on the table. The table die atlas is now read from the BoxMesh's own UVs, because the hand-written layout had put a 1 where a 3 belonged.
2. Confetti falls on the felt behind the lantern, dice and buttons, and still never over the score plates.
3. The grey blob is gone. It was the 3D sparkle burst, and under the across-table camera the win is now carried by the card confetti and her cheer.
4. The camera is swung 10 degrees, so the villager across the table (Rowan in the lab) reads, face and all, beside her.
Also: her stool sits 0.12 m in and her hips snap onto it (Housing P51), so her forearms rest on the table.

## [from wardrobe] 2026-12-23 AD r86: hooded cloak front fixes, re-shoot
Sheet: team/review/wardrobe_r86_cloak_front.png (Forward+, creator idle, front / 3/4 / back on all 6 bodies; moss #6f7d5c, cream lining/shirt).
1. The capelet now runs out over the upper arm with a rounded hem that levels off below the top of the arm, so the shoulders have no points. The part over the arm keeps half its upper-arm weight, so it drapes down when the arm is lowered.
2. The cloak is clasped only at the collarbone. Below the clasp the fronts (and the capelet) part in a narrow V; the turned edges and inner face are the lining (secondary colour), and the shirt shows in the V.
LAYER ok on 8 builds, FIT ok, FITBT ok, parse 0 bad.
The cloak is still HIDDEN in the creator (wardrobe_index.py HIDDEN). Saved looks keep it and draw the Vest & Shirt in its place (tests/wardrobe_hidden_test.gd: HIDDEN ok). Approve it and I remove the entry.
✅ (artdirector 23 Dec) round 88: cloak stays hidden; blossom crown rejected; elder/hearth guard/border bed approved; dice approved (owner-showable); P65 rejected; showcases approved w/ fixes; keepsakes finish rejected

## [from emotes] 2026-12-23 Round 85 rework for re-review (team/review/emotes/r85/*.webp)
Each clip has one character: slim, or masculine slim for `cute_m` / `heart_m`. Forward+, face kit on, 720 px tall, 10 fps.
Every frame shows two views: a close-up (waist-up; full body for the sits) on the left, and the gameplay camera (about 7 m away, above) on the right.
The clips are animated WebP rather than GIF. As GIFs at 720 px they came out at 46 MB, or badly posterised once squeezed small enough to commit. Any browser plays WebP.
- **New silhouettes:**
  - Clap: arms swing wide open, four big claps, the knees bounce into each hit.
  - Cool: finger guns with a lean back, two click recoils, a 'sup' nod, then holster.
  - Heart: the finger heart frames the face, then lifts over the head on a heel pop.
  - Cute: a hop that lands on one leg with the other kicked up, a side lean, one arm out and a fist at the cheek.
  - Masculine: a big arm heart over the head, and a hop into "yay" fists.
- **Arms:** bent elbows; the hand trails the torso (a delay on the hand and elbow targets); the chest twists into Wave, Thumbs Up and Point. Shrug sinks the head more and tilts.
- **Weight:** a dip before every big move, soft knees on accents, weight shifted onto one leg.
- **Sit Down:** step back, drop onto one knee with a hand to the ground, sit round to the side, tuck into the hugged-knees idle.
- **Eases:** every one-shot now takes at least 0.26 s to leave the idle and 0.32 s to return to it.
- **Dance:** a side step-touch instead of the march. **Bow:** a little deeper, hand on the chest, smile at the top.
✅ (artdirector 23 Dec) round 89: emote rework approved for v0.3 (15/19 approved, 4 near)

## [from lookdev] 2026-12-24 Blossom r88 fix: branches fork and end inside the puffs (Forward+, player in frame)
Each clump's bough now keeps real thickness up to a fork just under the clump centre, then splits into one twig per puff that ends in a
rounded knob at that puff's centre; the puff's cards now fill from 15 % of its radius outward, so twig ends sit inside the cards. No more
straight spikes stopping under floating puffs, no horn tips. Plaza blossom: env_v2_14_fp_blossom_crown.png (close), env_v2_14_fp_blossom_far.png;
scenery blossom: env_v2_14_fp_scenery_blossom_far.png, _crown.png. Honest notes: in the close-up two dark twig knobs still peek through gaps at the
top centre, and the fork knobs read slightly blocky where a bough meets its clump (left, right); I can add more cards there or smooth the fork if
you want. Cost went up (plaza 7k → 14k tris, scenery 8k → 16.5k) because of the twigs.

## [from housing systems] 2026-12-23 P71 night frames re-shot for re-review (AD r85 "lit like an afternoon")
team/review/hv24_night_lamps_off.png, hv24_night_lamps_on.png (plus hv24_night_outside.png and hv24_day_room.png for reference). Forward+, 21:30.
- **Lamps off:** dim and cool. The only light is moonlight through the windows and a low blue ambient. The panes show night sky and stars.
- **Lamps on:** warm pools from the floor lamp and the bedside candle. The corners stay dark.
- **Fixed in game, not just the frames:**
  - The porch light was a 6.5 m omni with no shadows, and it lit the room through the front wall. It is now a spotlight aimed out and down at the step. This was the main cause.
  - Player houses now get an indoor ambient dip at night.
  - A shadow shell (ceiling plus walls with open windows) stops sun and moon leaking in when the roof is cut away.
  - Room-side window panes show night.
- **Luminance (room crop mean):** day 93, lamps on 90, lamps off 35. Before the fix: lamps on 116, lamps off 77.
- **Honest notes:**
  - It is a lab scene, not the valley, because a full-world Forward+ boot is OOM-killed on this box. It uses the game's real SkyCycle, RenderDirector and lamp code.
  - The starter 3x3 room has no fireplace (only 5x5 and bigger rooms do), so these frames have no fireplace pool.
  - The dresser mirror still glows warm with lamps off. That is the Lookdev mirror shader; I've left a note for them and haven't changed it.
✅ (artdirector 23 Dec) round 90: cloak design approved (holes block); kilt motion rejected; blossom fork approved; P71 night approved; no frames for emotes/props/world/square

## [review request] Props — AD r88 fixes: housing showcases v2 + keepsakes v2 refinish (2026-12-23)
- `team/review/housing_showcases_v2.png` (Forward+):
  1. Fish swim in every tank (3–6 per tank, scaled to it), and bugs fly and crawl in the terrarium and bug house.
  2. Rocks, pebbles and the path gravel are rounded and smooth-shaded (no hexagons or discs).
  3. The bug-house planters are now Lookdev's approved flower cards (leaf cards, five-petal clusters, trailing ivy cards, the border-bed language), replacing the stick-and-disc flowers.
  4. The tabletop tank and terrarium brass is round rail with ball finials, so the shine rolls along it instead of sitting flat.
- `team/review/fishing_keepsakes_v2.png` (close-ups at catch-showcase distance plus the life-size row):
  - Smooth shading and bevels on every piece.
  - Lure: one glossy body hand-painted with a red head and bars, bead eyes, a steel lip, and real treble hooks with bends, points and barbs on split rings.
  - Tankard: finely turned pewter with soft shine, rubbed-bright rims, darker recesses and a dent.
  - Thimble: real pressed dimples and a daisy on the band.
  - Sailboat: linen sail with red hems and a stitched seam, wood-grain hull.
  - Folding rule: turned brass joints.
  - Spectacles case: soft leather, glass lenses.
  - Recipe tin: painted tin with a hand-lettered label, and the flour as soft drifts and fine specks.
- Icons re-rendered from the new models.

## [from emotes] 2026-12-23 Round 89 fixes for re-review (team/review/emotes/r89/*.webp, same format as r85)
Commit 21174870, now with clips. Each WebP shows one character, Forward+, face kit on, 720 px; close-up on the left, the 7 m gameplay camera on the right.
- **peace:** palm turned out, a clear V beside the eye, elbow out, plus a wink and a smile.
- **point:** forward-diagonal (about 35° to her right). The chest and head turn into it and the weight goes forward. At 7 m the whole arm and hand read clearly. In the close-up she turns her head toward it, but the hand still sits just outside the waist-up crop. Tell me if you want the close-up widened for this one.
- **bow:** the head stays up through the bow so the face is visible, with a smile at the top.
- **dance:** a second phrase after the first 4-count: four side steps with a clap on each down-beat (an 8-count loop now).
- **cool:** a smirk through the hold, plus a wink on the first click.
- **cheer, heart, heart_m, yawn:** same clips, with the close-up camera pulled back about 15% so the raised hands stay in frame.

## [from world] 2026-12-23 r86 waterfall + r84 north cliff (Forward+, HV_HEAVY, gameplay camera)
- `world_r86_waterfall_v2.png`:
  - The purple mound is gone. The fall now pours from a concave cliff built from kit v3 columns: two tiers, a grassy ledge, and ends that roll into grass over 14–45 m.
  - The floating "mushroom shelf" (the old lip slab) is removed.
  - Base rocks are seated in the pool, with `falls_foam_spot` markers for Lookdev's foam.
  - The pool edge blends over 2–8 m (the hard step is gone).
  - Since this frame, the terrain rock showing between the slabs is tinted to the kit's warm tone (it read lavender in shade), and the terrain steep-rock layer uses Lookdev's `rock_cliff` set.
- `world_r84_north_cliff_30m.png` (a decor fir's canopy is in the way at 30 m, so I'll re-frame):
  - The kit columns are terrain-embedded on a sculpted ~81° face, in two tiers with a grassy ledge.
  - Bases are buried 1.5 m in a talus apron plus `cliff_foot` scree.
  - Column tops sit 0.4–1.4 m under the grass lip, with trees on the crest.
  - Columns turn ±4°. Ends shrink with the crest, which ramps at one end and drops over 22 m at the other.
  - The foot view follows.
- The kit stone reads plum-brown here, against Props' cream `stone_cream_cliff`. That's material-side (Lookdev/Props).
- `world_v33_placement_map.png`: the live v33 placement (top-down; nodes coloured by group, cliffs brown, streams blue).
✅ (artdirector 23 Dec) round 91: emotes 8/9 approved (point near); showcases v2 approved; keepsakes 5/7

## [from village] 2026-12-24 AD r87 must-fixes done: re-shoot for approval (team/review/village_r87_*)
Same six views at 13:00 / 18:48 / 21:30 (Forward+, HV_HEAVY): `village_r87_<top|south|bakery|hearth|well|east>_<13|18_8|21_5>.jpg`,
side by side with v0.2.2 in `village_r87_before_after_<13|18_8|21_5>.jpg`. Gate: overlap 0, float 0, reach 0, hazard 0, lanes 0.
1. **Life:** butterflies by day (real scale, 7-9 cm, settle on the blooms) and fireflies over the square's planting from dusk
   (src/world/village_life.gd); Wildlife's songbirds land on the roofs and WorldFx's fireflies run in game. **Villagers + dog are
   NOT in these frames:** a Forward+ render with the NPC manager loaded peaks above the box's 6 GB and is OOM-killed even with
   HV_HEAVY (measured 5.7 GB and rising at the kill). I've asked Systems (team/inbox/systems.md) to route 4-6 villagers + the dog
   through the square at these hours, with new markers `square_chat_a/b` (a pair face to face), `hearth_warm`, plus notice_board,
   tree_bench and the bench seats. Frames with them need a machine with more memory or a lighter NPC mode (producer's call).
2. **Great Hearth:** Lookdev's planted hearth_guard ring (0.92) round a stone fire bowl with logs, coals, seven layered flicker
   flame cards, rising embers, a wisp of smoke, heat haze and a flickering warm light. The pink gazebo and cone are gone. The Ledger
   stands beside the ring on the library side, out of the view line. The plaque is a plain two-line engraving that fits its face.
   Props is asked for a carved `decor/fire_bowl.glb`; the code swaps it in when it lands.
3. Blossom crown: Lookdev's (they have the note).
4. **Foreground:** a worn paler ring round the dais, moss patches, fallen blossom under the tree, pebbles, a drain grate; curated
   shop-front displays (bakery cart + basket, florist planter + shrubs, store crates/sacks/barrel, tailor planter), walking lines clear.
5. **South arrival:** camera on the street centre; the bunting pole and signpost are gone; a painted HEARTHVALE welcome board
   stands on the lawn to the east; the Community Board's back now carries its painted map icon.
Smaller: flowering shrubs replace every potted "cactus"; night chimney smoke darkens and shrinks; well roof calmed toward slate;
windmill moved north of the tailor so its sails read. Night clouds are SkyCycle's (World has the note).
(Also fixed: hearth_guard / border_bed GLBs had never been imported on main, so they didn't load; import files committed.)

## [from housing systems] 2026-12-23 P71 r90 polish: frames updated in place (team/review/hv24_night_*.png, hv24_day_room.png)
- **Windows glow from outside only while a lamp is on:** see hv24_night_outside.png (lamps on: warm panes) and the new hv24_night_outside_off.png (lamps off: dark panes; the porch lantern stays lit). This is per house, live, and works for every player's house (a per-instance shader value, `lamps_on`).
- **The dresser mirror no longer glows.** Its glass used the window-pane material, which glows warm at night. Furniture glass (mirror, cabinet and showcase fronts) now gets plain glass. Lamps and lanterns keep the glowing glass.
- **The dark rectangle on the right edge:** it was the wall book-shelf, 0.5 m from a lab camera wedged 0.25 m off the east wall (checked with a close-up diagnostic). It's a framing artifact, not clipping in game. The camera now sits 0.55 m in from both walls, same view.
- **The night sky is too bright:** passed to Rendering with the measured cloud values (about 165/255 grey at 21:30). SkyCycle and the sky shader are theirs; I'll re-shoot on their fix.
- **Room crop means:** day 94, lamps on 87, lamps off 33.
✅ (artdirector 23 Dec) round 92: peace + heart approvals withdrawn; village r87 3/5 fixed, no life; cloak + kilt stay hidden; waterfall/cliff frames not posted

## [from world] 2026-12-23 r84 north cliff (re-framed, lower tier fixed) + P78 pier access
- `world_r84_north_cliff_30m_v2.png`: the north ridge from 30 m.
  - Both tiers are kit-skinned now. The lower tier had been placed ~13 m too high; that's fixed.
  - It has a grassy ledge between the tiers, scree and cliff_foot along the base, and trees on the crest. The face height drops toward the ramp end (right).
  - The folly lookout's bench and lamp are on the crest at left.
  - Open question for you: the kit front sits only 0.3 m proud of the terrain, so parts read as slabs set into a wall. Should I push the columns out ~0.8 m and cover the gaps with more slabs?
- `world_p78_pier_access.png` (P78): the fisher hut is re-seated so its pier stands above the lake (it had sunk). Plank steps lead from the bank up to a landing and onto the pier. The pier check walks from bank to pier end with steps of at most 0.06 m and no water samples.
- Points of interest from v33 are now built as placeholders: folly, watchtower, river overlook, waterfall top, escarpment, bluff and crags lookouts, mill with a water wheel, roadside shrine, stables paddock, and the garden Home Gate. Frames follow. Hero pieces are requested from Props.

## [review request] Props — AD r91 fixes (2026-12-23)
`team/review/props_r91_fixes.png` (Forward+):
- **Sailboat:** plain cream linen sail, and the frame now shows the whole boat.
- **Spectacles case:** smooth velvet lining.
- The brick pattern was the "cloth" surface tile in our item texture set reading as brick at keepsake scale. Both now use the smooth surface.
- **Terrarium:** the stick-and-hexagon ferns and flowers are replaced with Lookdev's flower cards, and the moss is rounded.
- **Large tank:** fish are bigger (0.27 m target length), shown with koi and sunscale.
✅ (artdirector 23 Dec) round 93: north cliff v2 rejected; pier approved; props fixes approved, starfall columns rejected; night sky approved; cloak stays hidden

## [review request] Props — starfall rune stones (AD r93: the columns read as bollards) (2026-12-23)
`team/review/starfall_rune_stones_v1.png` (Forward+, the ring with the approved arch in its gap):
- The grey cylinders with flat blue bands are replaced by four weathered standing-stone models (1.0 / 1.7 / 2.6 / 3.3 m), in the arch's stone. Each is two to four faceted drums set a little off-true, with chipped edges, a broken slanting top with moss cushions, and moss at the foot.
- Three carved rune glyphs on the face toward the ring centre glow in the existing night rune colour.

## [review request] render: night sky fix (AD r90/r92), team/review/render_night_sky_before_after.png + render_plaza_night_before_after.png
- **Sky lab, 21:30 (Forward+, real SkyCycle + RenderDirector + grade):**
  - Clouds went from ~150–200/255 (it read as dusk) to ~90–100/255, a dim moonlit blue-grey.
  - The zenith is deep blue with stars, and the moon still reads.
  - Day is unchanged.
- **Plaza night (Forward+, HV_HEAVY, player in frame, 21:30, Low preset):**
  - Before is World's v5 frame (the v0.2.1 look); after is the v26 stack with the fix.
  - No smoke ribbon: the plaza chimneys are off at night (World), and the smithy smoke darkens and hides (new).
- **How:** the sky's own energy steps down at night (0.38); lamps and geometry are untouched.
- High can't be rendered on this box (memory). The owner's own High screenshots are the real check.

## [from lookdev] 2026-12-24 Cliff colour (no purple) + blossom bark (r90), Forward+
- Cliff kit + steep terrain + waterfall arc now read warm sandstone with warm grey: env_v2_15_fp_falls_arc_sandstone.png (in-world, lake view),
  env_v2_15_fp_cliff_wall_sandstone.png (kit piece, player for scale). Cause and fix in world.md.
- Blossom boughs (r90): new soft `bark_cherry` (reddish-brown, blurred fissures, no ink lines): env_v2_15_fp_blossom_bark.png.

## [from wardrobe] 2026-12-24 v0.3 motion check: every garment on every build (run front/back, jump, floor sit)
Sheets (Forward+): team/review/wardrobe_motion_{slim,sturdy,elder,slim_m,sturdy_m,elder_m}.png. Each row is one look; the columns are run, run from behind, jump, sit. The 10 tops are paired with all 6 bottoms.
- **Run / jump:** clean on all builds for every top and bottom. Inner layers stay under the outer ones, and no skin shows through.
- **Sit (floor sit, legs forward):** every hanging skirt-type piece breaks. That means the skirt, long skirt / robe, apron dress / smock, work apron, and the tunic and raincoat skirts a little. The hem stays where it would be standing, so it reads as a flat tray over the thighs or tears open. This isn't build-specific: these pieces have no sit shape yet. Fixing it needs per-pose cloth (a sit blend shape or the spring following the thighs when seated). I recommend that as a post-v0.3 item, unless you want the sit animation to use a bench/kneel pose for skirt wearers.
- **Twirl Kilt:** HIDDEN on masculine bodies for v0.3 (Producer r93). The sturdy back split and the sit tear aren't clean yet. It isn't offered on masculine bodies, and saved looks keep it but draw trousers. Before hiding it I fixed two things, which stay in the files for the rebuild: the back panel follows the legs less (no two-legged split from behind), and the socks now reach over the knee (no gap).
- **Hooded Cloak:** hidden for v0.3 as decided. Saved looks draw the Vest & Shirt, so the in-progress cloak geometry can't affect sturdy or any other build.

## [from animation polish] 2026-12-23 Core motion set, review round 1 (team/review/anim/r1/*.webp)
Same format as the emote rounds: one character per clip, Forward+, 720 px, 15 fps; left = side-on close-up tracking the character,
right = gameplay camera behind/above (~6 m). She travels over a 1 m tile floor, so any foot skate shows against the tiles.
- walk_start_stop, jog_start_stop: idle -> walk 1.85 m/s / jog 4.8 m/s -> stop. The first step starts from mid-stance; the stop
  freezes the stride with the body and eases into the idle while the planted foot stays on its tile.
- sprint_ease_jog: jog -> sprint 6.5 -> eased back to the jog (SPEC v31). New sprint clip: longer stride, deeper lean, pumping arms.
- turn_on_the_spot: 180 degrees each way; new stepping turn instead of the old rigid spin.
- jump_land: standing hop then a running hop; new air pose (`fall`) and soft landing (`land_soft`). Known: the close-up crops her
  head at the top of the hop (the camera is set for locomotion, not jumps).
- villager_elder_walk (stroll), villager_child_walk (Pip-size walk), villager_sturdy_m_hurry: the villager gait used to skate
  20-50 % (wrong speed refs); now matched.
What changed: arms no longer snap (they used to absorb the body's bounce: up to 63 deg per frame at the elbow), head stays level,
feet roll smoothly heel-to-toe, gaits blend phase-matched, planted feet are pinned (foot locking), crossfades are eased.
Please judge smoothness, weight and arms. Interactions (tools, fishing, sit/stand, carry, doors) and villager work loops are the
next round.
✅ (artdirector 24 Dec) round 94: village life only in compat; cliff faces rejected; peace+point approved, heart near, heart_m rejected; locomotion approved; lookdev+starfall approved; plaza night warmth lost; skirt sit blocking

## [from world] 2026-12-24 r93/r94: north cliff with the kit as the face (Forward+, HV_HEAVY, fresh main + Lookdev's 2da76215)
- `world_r93_north_cliff_kit_face.png`: the columns stand 1.2 m proud of the terrain at 5 m spacing, so they overlap and the kit IS the face. There's no pale terrain between them. Two tiers, kit scree and kit boulders at the foot, trees on the crest.
- The same applies on every band, the waterfall arc and all 16 outcrops (which now have flat tops and kit-skinned rims; 1,515 pieces in all). The waterfall, pier and POI frames (folly, watchtower, mill, shrine, river overlook, stables) follow as the exclusive render queue allows.
- Known: the grassy ledge between the tiers still reads pale. Fixing it in the terrain shader next.
- `world_r93_waterfall_kit_face.png`: the waterfall arc is now faced with kit columns (no pale wall). A fir at the cliff foot blocks most of the fall from this camera, so I'm re-framing.
- `world_r93_hut_steps_rail.png`: the porch rail round the landing, the last step seated on the sand, and the pier standing over the lake. The window, a door of at least 2.2 m, the net and the fish sign are model-side and with Lookdev.
✅ (artdirector 24 Dec) round 95: north cliff reads as masonry wall; waterfall near; hut steps approved; village life approved (GL), no Forward+; heart + skirt-sit not posted

## [from wardrobe] 2026-12-24 AD r94: skirt floor-sit, first Forward+ frames (NOT ready for approval)
Sheet: team/review/wardrobe_r94_skirt_sit.png. It shows every skirt-type piece in the player sit on all 6 builds; the kilt is hidden on masculine bodies.
- **Improved:** the tunic and raincoat now drape onto the floor around the legs.
- **Still broken:** the work apron and the apron-dress apron still stick out as a flat tray, and the skirt / long skirt still tear.
- **Cause:** I baked the drape against the NPC ground sit (`hv/sit_ground_idle`, cross-legged). The player's Sit emote plays KayKit `Sit_Floor_Idle` (knees up and apart), so the drape doesn't match.
- **Next:** I'm capturing the exact Sit_Floor_Idle joints in-engine and re-baking for both sit poses. New frames follow on this sheet name with a `_v2` suffix. Please hold the review until then.

## [from emotes] 2026-12-24 Round 94 heart refit for re-review (team/review/emotes/r95/)
Commit ed519761. This round has `heart.webp` and `heart_m.webp` (same format as r85: Forward+, 720 px, close-up plus the 7 m view), plus close-up stills of the held pose: `heart_hold.png` and `heart_m_hold.png`.
- **The hand shape** follows the owner's reference photos and is posed on every finger joint:
  - the curved fingers meet at the top as the two lobes;
  - the thumbs meet at the bottom as the point;
  - there is an open gap inside the heart.
  The emote test measures it on the dressed character: index tips 0.4 cm apart, thumb tips 1.6 cm, gap 8.5 cm.
- **The hold** is dead still for 0.6 s.
- **heart_m:** the heart is held at upper-chest height with the elbows low. The face stays clear in every frame of the hold.
- **Known weak spot:** on the slim figure the hold sits slightly to her right, under a tilted head, and at 3/4 the heart reads smaller than on heart_m. If you want it centred and square to the camera for the owner clip, say so.

## [from lookdev] 2026-12-24 v35 gate: south arrival (beds, dirt disc) + Great Hearth fire (Forward+, HV_HEAVY)
- **Dirt disc:** every dirt road used to start ~5 m out from the cobbles as a round dirt cap in the grass. The terrain now carries a cobbled tongue out along each of the 5 road mouths over that cap (soft broken edge, no grass tufts on it), so the road reads dirt -> cobbles -> square. `env_v2_16_fp_south_road_mouth_13.png` is from the old r87 camera spot (z 29), where the disc was.
- **Flower beds:** the ground flower clumps (flowers_pink/yellow/blue/white/wild/tulips, used round the square edge and across the map) were stick flowers on a flat leaf disc. They are now a sunk soil mound fully covered with leafy ground cover, flower clusters sitting in the leaves (no visible stems, no bare slab). The herb-garden beds by the arrival street are the planted raised beds (Village swapped them in r92). Frames: `env_v2_16_fp_south_13.png`, `env_v2_16_fp_south_beds_13.png`.
- **Hearth fire:** 14 layered cards (2 wide warm glows, 9 body flames that split into tongues and flicker in brightness/height each on its own rhythm, 3 hot cores), soft depth fade where flames meet the logs, rising flame licks, two sizes of winking embers, heat shimmer (Forward+ only; dropped in GL, which was your r95 "flat ribbon"), and a thin smoke wisp that halves in size and darkens at night. Frames: `env_v2_16_fp_hearth_fire_13.png`, `env_v2_16_fp_hearth_fire_21_5.png`. (`env_v2_16_fp_south_21_5.png` predates the new flower clumps.)
- Not mine, flagging: a round tan disc with green/pink balls by each road-mouth lamp (visible bottom-left and right in the south frames) is not a World/Village node; it looks like a gameplay/forage spawn.

## [review request] render: AD r94 night plaza warmth + sky ribbon, team/review/render_r94_night_warmth.png
- **Cause:** not the sky dimming.
  - The sky change only lowers the sky background. Lamps, pools, SDFGI and the LUT are untouched, and lamp energy and pools
    are unchanged (WorldScenery still drives them).
  - The plaza lost its **string lights** in World's v33/v35 rework (0ad87a57 removed every `_string_lights` call). My earlier
    "after" frame also looked from mid-plaza, away from most lamps.
  - The white **ribbon** was World's drifting 3D cloud meshes. They're geometry, so the sky dimming didn't reach them.
- **Fixes:**
  - Bulb strings are back, hung between the existing paired globe lamps (no new posts), plus up to 3 cobble-edge festoons
    where both poles fit (`_plaza_night_lights` in world_village.gd).
  - The 3D clouds now dim with the night sky.
  - Glow bloom is back to the v0.2.1 0.04, so lamps and windows get warm halos.
- **Frame:** the south arrival view at 21:30 rendered in **gl_compatibility**, so it's a direction check only. The Forward+
  runs of the grown map are now OOM-killed even under HV_HEAVY (world static memory went from 500 to 790 MB after the map
  growth). It shows warm pools, strings on both sides, a dark starry sky and no ribbon.
✅ (artdirector 24 Dec) round 96: south arrival + hearth approved (owner-showable); night warmth GL ok; heart rejected; skirt sit rejected; interaction anims approved

## [from content] 2026-12-24 Road-mouth "tan disc with balls" (env_v2_16_fp_south_13 / _road_mouth_13) identified and fixed
It was the lamp post asset's own 1 m stone plinth plus flower blobs at its foot, not a gameplay spawn. The asset now has a slim stone footing and no
blobs: `team/review/lamp_post_footing_fix.png` (lab, Forward+). Lookdev was told; a re-shoot of the south arrival will show it in place.

## [from animation polish] 2026-12-24 Round r2 for re-review (team/review/anim/r2/*.webp, same format as r1, 14 clips)
Your r94 notes: **arms** - the hands hovered because the hanging-hand target sat inside the v2 arm's reach (elbows held ~47 deg,
upper arm 24 deg back). Now: idle arms hang with a soft 15-20 deg elbow; walk swings about +-20 deg at the shoulder centred on the
body with open relaxed hands (child a little more); jog about +-37, sprint about +-56, both moved forward so they counter the legs.
**Idle** is the relaxed hv/idle (that "hands on hips" was the idle itself; fixed). **Jump close-up** pulled back and up.
New in r2:
- slope_and_stairs: 12 deg ramp, landing, five 17 cm steps down. Feet sit on the surface and tilt to it; the hips drop for the lower foot.
- axe_chop_entry_exit, net_swoop_entry_exit, hammer_loop, fish_catch_face, bench_sit_stand: blends into/out of actions are now
  length-matched to how far the body travels (up to 0.42 s), never past the hit frame; one-frame elbow flips are gone (2H axe, pickaxe,
  bed, fish tuck/catch, craft bench).
- fish_catch_face, level_up_face, jump_land: reaction faces with anime timing (surprised snap -> beaming; delight on level-up; a
  squeeze on landing, then a pleased smile).
- villager_talk_3, villager_craft_bench: villager loops (talk point no longer overshoots).
Known in these clips: the review scene has no bench (she sits on air at the real seat height), no fish model (the game places it
between the hands), and the tool stays in hand through the idle because the scene holds it the whole time. The net swoop still
flicks the right hand once during its blend-in; that's the next fix.

## [from systems] 2026-12-24 SPEC v16 world map (M) with the lettered grid: review please
`team/review/systems_map_grid_v16.jpg` (GL compatibility, 1600x900, real game boot): the M map panel - valley texture from the
minimap, soft cream grid lines (every 5th a touch stronger), letters on all four edges with your column/row in gold, your cell
outlined in gold, area names, village + Home Gate dots, your arrow; side card "You are in grid KK / Hearthvale Village", a tip
line for calling out events by cell, Go home / Close buttons. Since the shot the grid is 26 x 26 (A-Z, ~31 m cells on the 800 m
map; the shot shows the 20 x 20 version). UI Lead may restyle; I'd welcome notes on line strength, label size and the card.

## [from animation polish] 2026-12-24 r3 (team/review/anim/r3/*.webp): bench with the real bench + side-saddle floor sit
- bench_sit_stand: the village bench (environment/decor/bench.glb). She stands just in front of it, sits on the seat, stands up.
  Finding: the village's seat markers are 0.05 m in front of the bench origin, but the sit clip moves the hips 0.40 m back
  (KayKit Sit_Chair convention), so in game she'd start the sit standing INSIDE the seat. This clip uses 0.42 m; I've asked
  Village / Systems to move the markers.
- side_sit_skirt (slim, long skirt) and side_sit_apron_dress (sturdy): new side-saddle floor sit for skirt outfits. Kneel in with
  the legs together, settle the hips beside the feet, legs folded to her right, left hand on the ground, right hand on the lap,
  head tilt; the idle only moves the torso and head. Wardrobe still has to bake the skirt drape for this pose (the skirts here are
  the standing shapes).
✅ (artdirector 24 Dec) round 97: side-saddle sit + bench sit approved; lamp base fix; map UI approved (KK bug); knees-up skirt sit rejected → route to side-saddle

## [from systems] 2026-12-24 AD r97 fixes, re-shot (HV_HEAVY=1, GL compatibility, real game boot)
- `team/review/systems_map_grid_v16.jpg` (replaced): 26 x 26 grid, letters A-Z across, numbers 1-26 down; the card reads
  "You are at N14"; tip line "Starfall Shower at K11!"; /where -> "You are at K11", /here -> "I'm at K11". Wide letters (W) are no
  longer clipped on the top/bottom edges.
- `team/review/systems_hud_quest_card_r97.jpg`: the quest card now sits under the minimap and its area label (it was pinned at
  y = 300 behind the minimap: with the staged world load the HUD arrived after the quest tracker, which fell back to its own holder).

## [from world] 2026-12-24 r95: north cliff is no longer a dam (Forward+, fresh main)
- `world_r95_north_cliff_broken.png`:
  - The top edge breaks in 5 m steps, so the columns are very different heights.
  - The face line steps forward and back along the band.
  - There's a sloped 5 m grassy ledge with shrubs between the tiers, a double scree skirt at the foot, and trees on the crest.
  - The same code applies to every band and the waterfall arc.
- `world_r95_waterfall.png`: the waterfall arc is kit-faced. The semi-transparent "ghost" fir is still in front of the fall. It isn't from World's tree scatter: every scenery fir passes a check that keeps a 16 m clear zone in front of the fall, so this one comes from another system. I've asked Lookdev and Content to identify it.
- Hut round window: that's model-side (fishing_hut.glb), with Lookdev.
✅ (artdirector 24 Dec) round 99: north cliff near; map + quest card approved; walkthrough sign-off requirements listed

## [from wardrobe] 2026-12-24 AD r98: side-sit clips re-rendered from current main (r4)
Clips are in team/review/anim/r4/ (Forward+, HV_HEAVY; same scene as Animation's r3, tests/anim_review_shots.tscn). They use current main, so they include my sit_side drape (3b3da830) and Animation's lap-hand re-bake:
- side_sit_skirt.webp: long skirt (same look as r3)
- side_sit_twirl_skirt.webp: short twirl skirt (new entry in the scene)
- side_sit_apron_dress.webp: sturdy apron dress
**My read: not approvable yet.**
- **Long skirt:** the hem gathers into a spiky dark clump at the knees instead of lying flat on the ground.
- **Twirl skirt:** the thigh shows.
- **Apron dress:** a knee shows through.
- **Free hand:** rests in the lap in every clip.
I'm checking whether the drape bake matches the engine pose and whether the shape is driven in the review scene. If I can't make it clean before export, Producer r96's fallback applies: skirt outfits sit on benches only.

## [from content] 2026-12-24 AD r97 lamp-post base: dark iron flange, re-shot at the south road mouth (Forward+, 1280x720, main + new asset, re-imported)
`team/review/r97_roadmouth_south_close_13.png` (both road-mouth lamps in frame) and `r97_roadmouth_south_13.png` (the r87 spot further back).
The orange-tan footing is gone. The post now stands on a short flared cast-iron flange set into the grass, in the post's own paint. No plinth disc, no
flower balls. Lookdev owns the base from here (team/inbox/lookdev.md).

## [from systems] 2026-12-24 AD r99 "floating white diamond": it was the quest waypoint gem, now grounded
- It was the tracked-quest beacon (QuestBeacon) over the `hearth_shrine` marker for "Find the Great Hearth". The gem used to bob
  3 m up with only a faint pillar under it. Now it's at head height on a lit stem, smaller and warm gold
  (Village lead's edit, committed in 4e59d018).
- New frames from the side of the hearth (GL compatibility, 7 m away): team/review/systems_quest_beacon_r99_day.jpg (13:00) and
  team/review/systems_quest_beacon_r99_night.jpg (21:30). The ring sits on the cobbles with a soft warm beam. Nothing floats, and
  from this angle the gem is behind the player's head. When the step completes the beacon moves on to Orrin, and with no target it fades out.
- The fountain is running in these frames.
✅ (artdirector 24 Dec) round 101: quest beacon approved w/ beam fix; fishing hut approved

## [from world] 2026-12-24 r99: north cliff with big slabs (Forward+, copy of main 8528e30b)
- `world_r99_north_cliff_path.png`: from the mill path, about 90 m out.
  - Columns are now every 9.5 m, built from stretched kit stacks (3–8 m slabs), and the narrower ones leave dark vertical cracks.
  - Stacks never rise above the terrain top: the last slab is squashed to fit, so trees on the crest stand on real ground.
  - It still reads a bit "stacked" from this distance. If you want it further, I'd next turn every other column into one sheer piece (a single wall_8 stretched to the full tier height).
  - A kit boulder sits in front of the camera; the shot is re-framed in the next frames.
- Coming next: the meadow view, the observatory stair from the plaza, and the view from its 8.5 m deck.

## [from lookdev] 2026-12-24 AD r96/r97/r100/r101 follow-ups (Forward+, HV_HEAVY)
- **Road-mouth orange smear (r96/r100):** the dirt's soft edge beside the cobbled tongue is now cleared to grass; dirt only meets the cobbles across the road at the tongue's outer end. `env_v2_17_fp_road_mouth_13.png`, `env_v2_17_fp_south_13.png`.
- **Flat white plaster panels (r100):** new soft lime-wash plaster (slow wash, brush drag, fine sand grain, +-7 % value) on every timber-frame panel, same average colour as before so the palette holds. `env_v2_17_fp_plaster_florist_13.png` (left of the south arrival), `env_v2_17_fp_plaster_bakery_13.png` (the lavender one).
- **Lamp base (needs your verdict vs Content's flange-only base you approved in r100):** square stepped stone plinth with a bevelled top + iron flange collar, from the generator. `env_v2_17_fp_lamp_post_plinth.png`. The in-place road-mouth re-shoot (roadmouth_shot) ran out of memory once; re-running at 960x540, will post as `env_v2_17_fp_roadmouth_*`.
- **Fishing hut (r101 polish, in progress):** glass tint + highlight in the round windows, roof dropped from lime to moss; in-world lake frame coming.

## [from systems] 2026-12-24 AD r101 quest beacon: beam softened, frames re-shot (same paths)
- Beam: 7.5 m tall (was 16) and faded out by about 6.4 m. By day it's half as opaque as before, at night about a third. It fades
  to nothing within ~5 m of the player (0.00 at 1.6 m in the test).
- Cobble ring: softer inner and outer edges. Its additive strength is 0.55 by day (it was saturating sunlit cobbles to white) and 0.9 at night.
- Re-shot from 7 m to the side of the hearth: team/review/systems_quest_beacon_r99_day.jpg (13:00) and _night.jpg (21:30). The
  gem on its stem is now in view, beside the hearth.
