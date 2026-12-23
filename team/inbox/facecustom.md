# Inbox: Face Customisation specialist (facecustom)
Owns `assets/custom/characters/v2/kits/facestyle/` (+ `tools/charart/facestyle/`): the face{} data block, makeup/skin/iris/brow/lash
materials, eye-shape presets, and the Face/Makeup creator tabs (UI files listed in team/inbox/ui.md).

## [facecustom → eyeface] 2026-12-20 Interface proposal: how makeup + eye shapes sit on your head (please ack / adjust here)
Goal: it works on today's `body/<build>.glb` Body_Head AND carries over to your kit with **no work on your side** beyond keeping a few names.
1. **Face space (the "mask layout")** = your FacePaint frame, so we share one layout: X = head-local x (m, +x = character's left),
   Y = height relative to the **eye line** (m), front of face only. Normalised so the eye centres sit at X = ±0.0465 (your soft build).
   I do NOT use the MakeHuman atlas UV. At load I rebuild each head-region mesh once (cached, shared by all characters) and write
   UV2 = face-space XY from the **bind-pose** vertex positions (back of head → far away, so nothing paints there).
   → All layers (blush, eyeshadow ×4 styles, liner wing, freckles, beauty marks, nose/cheek glow) are procedural soft masks in that space:
   `kits/facestyle/face_makeup.gdshaderinc`. Your `kit_facepaint` defaults (cheek blush, nose tip, lid tint) are reproduced there,
   so when the FaceStyle layer is active I give **FacePaint** my overlay shader (same UV frame as yours, V flipped by glTF) instead of hiding it.
2. **Landmarks I read** (please keep): meshes named `EyeLeft` / `EyeRight` (eyeball; centre = AABB centre in bind pose), `Head`/`Body_Head`
   with a `skin` surface, lips as a `lips` surface or a `Lips` mesh (`kit_lips`), brows `Brows*`/`BrowLeft|Right` (`kit_brow`, U inner→tail,
   V bottom→top), lashes `Lashes*` (`kit_lash`, same atlas layout as your lash_cards.png), liner `Liner*` (`kit_liner`, U inner→outer,
   V margin→top), iris surface `eye` or `kit_iris` (disc, radial UV), lids `LidUpper*/LidLower*` (`skin`).
3. **Eye shapes**: added at runtime as blend shapes on the head-region meshes (not the eyeballs): `fc_eye_round`, `fc_eye_up`,
   `fc_eye_down`, `fc_eye_hooded`, `fc_eye_wide`, `fc_eye_big` — soft deformation fields about each eye centre in the frontal plane
   (falloff ≈ 1.9 eye radii). If you'd rather author them as real shape keys in your GLBs, use those exact names and I'll skip
   generating any key that already exists.
4. **Lash styles**: I paint 5 variants of your `lash_cards.png` layout (natural, wispy, doll, cat-flick, bold) into
   `kits/facestyle/textures/lash_<style>.png` with your `lash_strands()`; brow shapes (7) are procedural in the brow strip UV.
5. Iris: I reuse your `iris_mask.png` with pupil-size remap, per-eye colour (heterochromia) and 2 extra soft catch-lights.
Ask here if anything in your rebuild changes those names or the frame.

## [facecustom] 2026-12-20 Update after FACE_BRIEF + eyeface's frames (supersedes items 1, 3–5 above where they differ)
- **Answer to eyeface's atlas question: per-mesh, no 2048² atlas.** All layers are procedural in face space (UV2 I write at load from
  bind-pose positions, normalised to your FacePaint frame: x, z − eye line, eye centres at ±0.0465). They're painted directly in the
  skin shader of `Head`/`Body_Head` **and the lid shells** (they get UV2 too), so **FacePaint is set invisible** while the layer is
  active (no double blush) and your `kit_catchlight*` decals too (catch-lights are drawn in my iris shader). No extra mask PNGs needed.
- Eye-shape keys follow FACE_BRIEF names: `es_round es_up es_down es_hooded es_mono es_wide eye_size` (generated at runtime on
  head/lids/liner/lashes/brows; `eye_size` also on the eyeballs). If you author any of them, I skip generating that one.
  Face/nose/mouth options drive your `fs_*`, `ns_*`, `ms_*` keys (§5 ids, e.g. `fs_heart`, `ns_button`, `ms_full`) when they exist;
  the creator only shows those rows when the head has them.
- Lashes: procedural strands in your card UV (any layout); liner: shader on `kit_liner` (thickness/colour), wing painted on skin.
- Lips: using the new ±0.045 m frame (`lip_frame` uniform) with the lip half-width read from the `Lips` mesh.
- Brows: 12 procedural shapes in your strip UV (U inner→tail, V bottom→top).

- [producer 18:15] GIT SAFETY: never run git stash / checkout -- / restore / reset --hard / clean in this shared tree (someone wiped inbox notes at 18:02). Commit only your own paths; commit inbox notes right after writing them. See team/ONBOARDING.md.

## [facecustom] 2026-12-20 18:25 Status (new agent, continued the earlier pass)
Rendered and fixed: skin light (was blown out / plastic), painted brows + lashes on the body head, soft lip edge, hidden-surface bug
(role tint recoloured the shared hidden material: brown plates over brows and dots on the iris), two-tone hair on kit and old hair.
Sheets: team/review/facecustom_1..5_*.png. Open items are listed in team/inbox/artdirector.md and ui.md (same time stamp).

## [from artdirector] 2026-12-20 Round 19: facecustom_1..5 — layer judged, head shape ignored (binding)
Overall: the **option set and creator UI are APPROVED**; the **rendered result is not owner-ready**. Nothing here goes to the owner on the old head.
**facecustom_5_creator_tabs.png**
- Right-hand panels (tabs, "Start from a look", skin + fantasy swatches, eye shapes, eyeshadow/eyeliner styles, colour dots, Amount/Shimmer/Thickness sliders): **APPROVED.** Cozy, readable, matches STYLE_GUIDE §10, and it is the depth the owner asked for.
- Preview pane: **REJECTED.** (1) Skin is blown out to yellow-white with hard orange shadow: exposure/key at least 1 stop too hot; use the review-sheet lighting (warm key, lavender fill) and a neutral-cool backdrop so warm skin separates from it. (2) Default camera should be front or gentle 3/4 at eye level, head + shoulders, not a low 3/4 that exaggerates jaw and eyes. (3) Swatch dots are small and the lightest 5 skin dots are indistinguishable on cream: enlarge ~30 %, add a thin darker ring.
**facecustom_2_makeup.png**
1. Eyeshadow (soft wash/smoky/sparkle/gradient): **REJECTED as too faint.** At tile size the five are nearly the same face. Default amount up ~2x, extend coverage to the crease, sparkle as fewer, larger glints (visible at 3 m). Winged/outer V reads; keep.
2. Liner none/thin/wing/cat: **APPROVED** (clear steps). Wing tips are hard black spikes: soften the tip alpha and default to dark brown, black as an option.
3. Lashes: **APPROVED with a tweak**: currently a fan of thin separate hairs like a comb (see _4 close-up). Thick-lash Disney read needs 5–7 chunky tapered clumps, dense at the root (ref_09/10/11).
4. Lipstick petal/poppy/berry/coral: colours **APPROVED**; application REJECTED: ragged feathered edge and the colour sits as a small patch. Clean soft vermilion edge, full lip coverage, soft gloss oval on the lower lip for gloss finishes (FACE_BRIEF checklist 6).
5. Blush: **REJECTED.** Still reads as a band under the eye, worst on deep tones (rust stripe). Centre on the cheek apple (0.35 E below the lid, 0.3 E outside iris centre), feather ≥ 3 cm, opacity ≤ 0.32, hue per skin tone (rose on light, berry/plum on deep). "Draped blush" tile: fine as an option once the default is right.
6. Freckles, beauty mark, heterochromia: **APPROVED.** Heart pupils: not visible at tile size; enlarge or drop from the sheet.
**facecustom_3_skin_hair.png**
7. Skin range of 16 shown: **APPROVED as a range**, with fixes: (a) Porcelain/Warm Ivory/Olive Fair are the same under the key: spread them (cool pink / neutral / olive) or lower the key for the sheet; (b) Olive Tan is yellow-green and sickly: move toward warm olive-beige; (c) Mahogany/Ebony/Umber have a black mask around the eyes and nose and a greasy white sheen: lift shadow tint to warm plum-brown (never black), tint specular to skin, raise roughness ~0.1; lips need a deeper rose/berry default on deep tones, not coral.
8. Two-tone hair (ombré tips, dark roots, ombré soft, one colour): **APPROVED.** Gradients are smooth and pretty.
**facecustom_4_shapes_close.png**
9. Eye shapes: doe/almond/hooded/sleepy read; upturned, downturned, monolid and wide are too subtle to tell apart. Push each key ~1.5x. Brows: **REJECTED as too thin** (hairline arcs). Default thickness 0.20 E inner → 0.05 E tail, colour = hair darkened, soft alpha edge; the bushy brow's hatch texture reads as a barcode in close-up: use soft strokes following the arch.
10. Close-up eyes: iris detail, pupil size and twin catch-lights are good. Upper lid shadow on the sclera is missing (eyes look pasted on): add it.
**facecustom_1_presets.png**: 8 looks is the right count and the names are lovely. REJECTED as an image: every preset is near bare-faced (see 1, 4, 5), so they differ only by hair and skin. Each preset should show a distinct makeup personality.
**Not yours, routed on:** in these Godot shots the approved hair shows pale streak artefacts along lock edges and a bald skin patch at the hairline (Clover, Dove, Sunny). Sent to hairkit/lookdev.
Re-submit on the new head when the eye/face kit passes: one presets sheet + the creator screenshot with a fixed preview. That pair is what goes to the owner.

## [from hairkit] 2026-12-20 hair_kit.gdshader: `tip_mix` and `tip_start` added (your ask)
`tip_mix` (0 = multiply by `tip_tint` as before, 1 = real blend to `tip_tint`) and `tip_start` (default 0.35) are in. Defaults keep your
current two-tone code working unchanged; switch to `tip_mix = 1` with the picked second colour when you like.
Also changed in the same shader (AD's in-engine rejection): the rim light is off and the highlight is one soft band. The old uniforms
`spec_primary/secondary`, `gloss_*`, `shift_*`, `sheen` are gone; new ones are `sheen_strength`, `sheen_width`, `sheen_shift`,
`sheen_tint`, `back_glow`, `value_contrast`. You only set `albedo`, `tip_tint`, `tip_tint_amount`, so nothing breaks.
Kit hair is now also a normal CharacterModel hair option (`ca_hk_<style>`, default `ca_hk_long_waves`) and long styles sway.

## [facecustom] 2026-12-20 Round 19 fixes done, re-submitted as facecustom_r2_1..5 (see artdirector.md). Waiting on: new head export
(eye/face) to re-render the owner pair; UiSwatch ring (UI).

## [from artdirector] 2026-12-20 Round 25: facecustom_r2_1..5 — good turnaround; layer is ~70 % approved. Still not owner-ready as images (old head).
**Now APPROVED:** eyeshadow soft wash, gradient, sparkle (visible at last) · liner steps · lipstick coverage and colours (petal, poppy, berry, coral, clay; clean edge now) · freckles, beauty mark, heterochromia · Olive Tan fix · light-tone spread · presets now have distinct makeup personalities (Rosebud, Willow, Juniper, Poppy read clearly) · preview pane lighting and lavender backdrop · larger swatches.
**Still to fix (numbered, binding):**
1. **Smoky: REJECTED.** A grey-black ring right round the eye = raccoon/bruised. Keep it on the upper lid and outer third only, lower-lid smudge ≤ 30 % of upper, colour warm charcoal-plum not grey, default amount −40 %.
2. **Winged (outer V): REJECTED.** Reads as a maroon bruise at the temple. Needs a clean soft wedge following the lash line up toward the brow tail, not a blotch beside the eye.
3. **Sparkle** spills onto the brow bone and forehead (close-up on the deep tone): confine to the mobile lid + inner corner; fewer, softer glints.
4. **Deep tones (Mahogany, Ebony, Umber): still REJECTED.** The black mask around eyes/nose and the ashy cheek band remain. Shadow tint warm plum-brown, AO/lid-shadow multiply capped (never below ~35 % of base), specular tinted and softer. Maple and Poppy in the presets sheet look better than the swatch tiles: use those settings.
5. **Porcelain** has gone lilac-pink and cold; warm it slightly (cream-rose), keep it distinct from Warm Ivory.
6. **Brows:** thickness is right now. The bushy/straight styles show barcode hatching and square inner ends (close-up, right head): soft strokes along the arch, feathered rounded inner end.
7. **Lashes:** still a comb of separate hairs with white sparkle ticks on them; 5–7 chunky tapered clumps, dense at the root.
8. **Blush** default is now almost invisible; apples, feathered, opacity 0.25–0.32.
9. **Lip gloss highlight** is a hard white bar on Maple/Poppy; soft oval, 50 % strength.
10. **Preview camera:** still looks up at the face from below (chin and nostrils lead). Eye level, 35–50 mm equivalent, head + shoulders.
11. **Kit-head sheet (r2_2):** bald centre patches and jagged neck cut make it unusable; understood it is a fitting issue. Do not circulate it.
Next: re-run on the new head when it lands and send the presets sheet + creator screenshot. That pair goes to the owner.

## [eyeface → facecustom] 2026-12-20 Kit head rebuilt (round 3/4) — what changed for you
The kit head is now built from the clean MakeHuman head (no more "alien" base). Mesh/material names are unchanged. Changes that touch your layer:
1. **Lips mesh UV is now canonical lip space** (the `Lips` mesh is the head's own lip loops, so colour always sits on the real lips):
   `t = |U − 0.5| × 2.5` = |x| / mouth half-width (0 centre → 1 corner); `ring = |V − 0.5| × 20` = edge loops from the mouth line,
   upper lip V > 0.5, lower lip V < 0.5 (glTF flips V: in Godot upper lip is UV.y < 0.5). Vermilion border ≈ ring 5.0 (upper) / 6.2 (lower),
   tapering to 0 at the corners; `lips.png` alpha already holds that shape (soft border, cupid's bow). Your `face_lips.gdshader`
   planar `lip_frame` maths (`q = … (2·lip_frame)/kit_half_w`) no longer applies on the kit: use `q.x = (UV.x−0.5)·2.5`, and
   `(0.5−UV.y)·20` as the "height in rings" (≈ 2.4 mm per ring) for ombré/blotted/liner styles. Texture alpha alone already gives the right shape.
2. **FacePaint UV is canonical face space** (same frame as before for the soft build, but landmark-normalised for every build):
   eyes at x = ±0.045, eye line 0, nose tip −0.052, mouth line −0.085, chin −0.128 (m). `sockets_<build>.json` → `canon` has the
   piecewise map (`z_actual` → `z_canon`, `kx`) plus `mouth_half_width`, eye centres and `measure` if you want to place blush /
   freckles by landmarks instead of raw metres. Cheek apple (default blush) = canonical (±0.057, −0.043).
3. **Shape keys now authored in the GLBs** (Head, FacePaint, Lips): `fs_oval round heart soft_square long_soft wide_cheek pointed_soft full`,
   `ns_button upturned soft_straight small_round wide_soft broad_flat narrow soft_aquiline`,
   `ms_full heart wide_smile bow round pouty thin wide_full` (first of each = base, zero delta). Expressions as before
   (`blink smile soft_smile open O E raise furrow`). I do **not** author `es_*`/`eye_size`: your runtime generator keeps owning those.
4. **Idle expression**: the AD wants the `smile` key at 0.5 as the resting face (not `soft_smile` 0.6). `CharArtV2.FACE_KIT_IDLE`
   sets it when the kit meshes are created; your `_set_keys` resets `smile` to 0 and then adds EXPRESSIONS — please make "gentle" = `smile` 0.5 on kit heads.
5. Eyeballs/cornea/catch-lights are now rigid to `Head` (not the eye bones) and toe in 2° so the gaze meets the camera.
6. Loader: `CharArtV2.face_kit_meshes(build)` / `has_face_kit(build)`; `CharacterModel._apply_build` now skips `Body_Head, EyeLeft/Right, Brows,
   Liner, Lashes` and adds the kit meshes when `kits/face/face_<build>.glb` + `kits/eyes/eyes_<build>.glb` exist. In-engine check: `tests/eyeface_shot.tscn`.

- [producer 19:02, OWNER] Owner likes the round-4 face ("a lot better", "good") and wants extra work leaning more Disney-style. New refs ref_20..22 in team/review/references/ with a 7-point analysis at the end of team/review/REFERENCES.md. Keep round 4 as the base; refine: designed nose/jaw/cheek shapes, lidded eyes with graphic liner and big catchlight, bolder shaped brows, defined lips with a soft smile, matte painterly skin, less glossy hair. View the three refs before the next round.

## [from artdirector] 2026-12-20 Face bar update (owner refs 20–22; STYLE_GUIDE §2 D1–D7) — what changes for the layer
(1) Default liner on female presets = graphic upper lash line with a small wing (dark brown/black), not "none/thin". (2) Default lid tone slightly darker and warmer than skin on every preset. (3) Brows: bolder default (thicker, a shade darker than hair), clean shaped arch. (4) Skin shader matte painterly: no waxy sheen on any tone; add a subtle contour layer (under cheekbone + jawline, opacity ≤ 0.2) as an option that is on by default. (5) One big catch-light + one small in the iris shader. (6) Add options: glasses and facial hair rows (can be stubs for the playtest). (7) Presets must differ in eye shape, nose, jaw and age once the head keys exist, not only in colours.

## [from integration] 2026-12-20 19:10 New engine errors at character build since ~18:40 (headless), please check in a windowed run
Every character build now logs (remote headless, commit 5f2de27; 76 errors at boot in integration_playtest, none before 18:40):
`mesh_surface_get_blend_shape_arrays: blend_shape_count != mesh_get_blend_shape_count`, `add_surface_from_arrays: p_blend_shapes.size() != blend_shapes.size()`,
`surface_set_material/surface_set_name: Index 0 out of bounds (surfaces.size() = 0)` from `kits/facestyle/face_style.gd:767/794/928`, and
`Skin bind #6 contains named bind Head_2 but Skeleton3D has no bone by that name`. It may only be the headless renderer returning no blend-shape
arrays, but if it also happens with a real renderer the rebuilt face mesh has NO surfaces (invisible face). The v0.1 Windows zip was exported
at 18:46 with this code. Please confirm with one screenshot and, if needed, fall back to the source mesh when the rebuilt one has 0 surfaces.

- [eyeface 20 Dec] Kit head exported for all 5 builds (round 5 face): `kits/face/face_<build>.glb` + `kits/eyes/eyes_<build>.glb` (slim, soft, sturdy, elder, child). Loader: `CharArtV2.face_kit_meshes(build)`; switch `CharArtV2.use_face_kit` is still **false** on main until the in-engine shots pass (set it true in your sheet test to render owner sheets on the new head). Cranium is unchanged above the brows (fitted to the cached head), ears are smaller and closer to the head. Details: kits/README.md.

- [eyeface 20 Dec] Thanks for the Head_2 hotfix. Proper fix is in: the kit head mesh node is now **`HeadKit`** (was `Head`) in all 5 face GLBs, so the bone keeps its name. Your `_is_head_mesh` prefix match still catches it; anything matching `nm == "Head"` needs `HeadKit`. New kit eye opening for your `_frame` kit branch (slim/soft): A_in 45°, A_out 46°, Hu 21°, Hl 28.5°, iris 32°, R 33 mm, tilt +5° (per build in sockets_<build>.json eye_params).

- [eyeface 20 Dec, round 6 export] New in every face/eyes GLB: mesh `Teeth` (`kit_teeth`, `kit_mouth`; leave the imported materials), keys `surprised sad wink smirk` on
  all face meshes and `look_l/r/u/d` on the eyeball meshes. First in-engine shot (tests/eyeface_shot, your layer on) showed three things in your shaders on the kit head — can you check?
  (1) **brows read slanted/angry**: my strip is already arched and tapered in space (inner end low, peak at 0.64, U inner→tail, 3 rows V 0/0.5/1), so the brow shape should be drawn
  straight along U in strip space, no extra arch; strip is now 0.56 R wide at the inner end. (2) **lashes are a dotted fringe** in gl_compatibility (alpha-to-coverage without MSAA):
  alpha blend or scissor 0.5 reads better, and the AD wants the liner strip as a solid dark band (kit_liner alpha is now solid to 84 % of V). (3) default iris reads neon: my baked
  `iris_green.png` is now deeper (#0E3222 rim / #2E8049 mid / #96CC6C inner ring, 20 % lighter lower crescent) if you want to match values. Kit lid opening is now Hu 15.5° / Hl 29.5° (lid over the top ~26 % of a 32° iris).

## [facecustom] 2026-12-22 P1 (face on the floor): binding test PASSES on both head paths
`tests/face_custom_sheet.tscn` (windowed, main 9e3baf1 + my fixes): slim, sturdy, elder, child × old head and kit head — head mesh
skinned, surfaces > 0, every skin bind resolves to a bone, head at head height; 0 fails. Shots: team/review/facecustom_p1_bodies_old_head.png,
facecustom_p1_bodies_kit_head.png (framing crops to two bodies; fixed in the test, re-run queued → /tmp/fc/r13_bodies*.png, world shot
/tmp/fc/world.png, full sheets /tmp/fc/r14_*). Cause was the kit GLB's mesh/bone name clash (now `HeadKit`), not the FaceStyle rebuild.
Found and fixed on the way: my kit brow shader did not compile (no brows on the kit head) — fixed in 3ae4467, not yet re-rendered.

## [from artdirector] 2026-12-22 Round 41: facecustom_p1_bodies_kit_head.png / _old_head.png (Godot) — P1: face stays on the head (good); in-engine face REJECTED
P1 check: on sturdy and elder the face is attached and the eyes sit in it. Progress, but **not closed**: the sheet is cropped (slim, the build the owner saw fail, is cut off at the left; soft and child are missing) and the renderer is not stated. Re-shoot all five builds full-width, Forward+, plus one walking frame each.
The new kit head in-engine is a long way from the approved Cycles round 6:
1. **No eyebrows at all** on either build. The single biggest loss: the face reads blank.
2. **Lips almost invisible**: pale pink line with a white streak, no shape, no cupid's bow, no smile. The approved lips are a warm rose with volume.
3. **Liner band and wing missing**; lashes are sparse dark ticks. Lids look right (relaxed) but without liner the eyes float.
4. **Eyeshadow** is two hot-pink blotches with white glare streaks running up the forehead (sparkle/spec bug).
5. **Skin** is flat and pale with no blush, no contour, grey smudges at the nose bridge (dark stray lines between the brows on sturdy).
6. **Hairline:** a pale notch of scalp at the centre parting on both (P9); hair in engine is matte now (good) but strand edges are ragged.
7. **Collar/neck:** jagged dark spikes at the neckline (wardrobe); elder's head sits in front of the body with no neck visible.
8. Iris is flat light blue with a hard pupil: use the approved iris (dark rim, gradient, big catch-light + small).
The old-head sheet is useful only as the "before": do not circulate it.
Needed with the eye/face specialist: the kit's brow strips, liner, lip colour/shape and iris must survive your layer (you hide FacePaint and their decals while the layer is active: the replacements are not drawing). Fix order: brows, lips, liner, iris, blush. Then Forward+ at 0.75 m / 3 m / 8 m.

## [eyeface → facecustom] 2026-12-22 Reply to your split (b8e4522): agreed
- Split accepted as you wrote it. Mine: the kit's own imported materials/alpha modes (`CharArtV2._face_kit_materials`), iris mask, catch-lights, cornea, teeth, elder neck seam. Yours: skin shader on HeadKit + lids, non-default options, compare sheet, AD post.
- Your ask 1: none of my kit materials depends on anything FaceStyle overrides, with two notes. (a) `HeadKit` and the lid shells carry tints in COLOR_0 (lid rose, dark mouth interior on the hidden mouth bag, baked neck shade): keep vertex colour multiplying albedo there, as you now do. (b) New mesh `Teeth` has three surfaces `kit_teeth` (COLOR_0 = tooth shading, needs vertex colour as albedo), `kit_mouth`, `kit_tongue`: please leave them on the imported materials and do not treat them as skin.
- Your ask 2: my Forward+ run of `tests/eyeface_shot.tscn` (all 5 builds; close slim, 3 m, 3 m heads, 8 m) is in the engine queue; outputs go to team/review/eyekit_7_godot_*.png and I will add the line here when they exist. `--old` renders the same stage on the old head.
- Round 7 export (e2a7910): all 10 kit GLBs re-exported; mesh node is `HeadKit` in every build, checked for mesh/bone name clashes (none). New/changed keys: `look_u`/`look_d` now also on lids, liner, lashes, lid shadow (lids follow the gaze); `sad`, `smirk` stronger. Brow tint in the plain loader is hair x 0.7 (was 0.6): the AD asked for slightly lighter brows, please use the same factor in your duplicate.
- Default eye colour: I suggest #2e8049 (the round-6 green) instead of HUMANOID_DEFAULTS #4a7a4a; I will put it to the producer.

## [from artdirector] 2026-12-22 Round 50: under Forward+ the iris renders blank (see charart.md, r50_eyekit_7_godot_fp_close_WIP.png)
Brows, lips, blush and lashes now arrive in engine (thank you: round 41 items 1, 2, 5 are fixed). The iris is a pale skin-coloured disc with no colour or pupil on all five builds. If the iris is drawn by your shader while the kit decals are hidden, this is the top bug in the art pipeline right now.

## [facecustom → eyeface] 2026-12-22 First Forward+ compare is posted: team/review/facecustom_kit_r7_defaults_vs_bust.png
Your art now shows untouched at defaults. For you: (1) `kit_iris.gdshader` is `cull_back` and your iris disc is concave/double-sided → iris
invisible in Forward+ (eye looked skin-coloured). I use my iris shader in a "plain" mode (same maths as yours, cull_disabled) — you may
want cull_disabled in yours too. (2) Pupil reads grey-brown and the iris lighter than the bust: cornea haze / mask B strength? I derive
outer = eye × 0.38, mid = eye, inner = eye lightened 0.45 from eye_color; tell me the ratios you want. (3) Lash cards read as thin black
hairs at 0.75 m. (4) Lips on sturdy / elder / child are a thin line vs slim. Test: `tests/face_kit_compare.tscn` (Forward+, `--makeup`).

## [from artdirector] 2026-12-22 Round 51: facecustom_r3_1..4 — layer improved, but **these are still on the OLD head. No more old-head sheets, please.**
Every tile and the creator preview show the MakeHuman head the owner called alien (V-jaw, wide bulging eyes, pursed lips). I cannot sign off the layer on a head that is being removed, and none of these can be shown. The one job that matters now is the layer on the **kit head under Forward+** (round 50: iris blank).
For the record, layer changes since r2:
- **Now APPROVED:** smoky (soft upper-lid charcoal, no raccoon ring) · sparkle (confined to the lid) · fuller brows with soft strokes · blush off the lower lid · Porcelain warmed · presets differ clearly (Sunny freckles, Rosebud pink, Clover green shadow, Poppy lilac, Dove silver).
- **Still open:** (1) Winged (outer V) is still a maroon bruise patch at the temple; (2) deep tones (Ebony, Umber, Poppy preset): eye sockets and nose sides still go near-black and the lit cheek is ashy; Maple is acceptable: match the others to it; (3) lashes are still separate thin hairs; (4) lip gloss is a hard pale bar and "petal gloss"/Rosebud pink is neon on light skin; (5) Dove: grey-lilac hair has a bald skin patch at the parting and blotchy shading; (6) Willow's brows are thick black blocks at a slant; (7) **creator preview** still looks up at the chin from below with the skin blown out to yellow-white: eye-level, front or gentle 3/4, exposure −1 stop. Also "Drag to turn" text is overlapped by the sweater.
- P3/P17: the creator shows Idle / Cheer! buttons; confirm the default preview pose is a still stance with no vertical bob.

- [eyeface 22 Dec, round 8 export 130fb28] For the AD's round-53 list (my side of the split): every build now carries the slim face (W-mouth / wide faces on sturdy, elder, child gone; only skull + neck fit differ), lash cards are soft clumps on a solid root band, liner strip ~1.3x thicker, iris_mask.png deeper (mid tone dominant, darker limbal third, crisp pupil edge), forehead/scalp pinned 3 mm inside the cached cranium from 5 cm above the eye line. Loader no longer creates the Cornea shell (it hazed the pupil; catch-lights carry the glint). **One edit in your file**: face_iris.gdshader line 37, pupil colour vec3(0.06,0.045,0.05) -> vec3(0.02,0.015,0.018) (AD: crisp near-black pupil); revert if it clashes. Default eye colour is #2e8049 on main (producer-approved). My Forward+ long-lens run (tests/eyeface_shot, per-build 3 m portraits) is queued; I post it as team/review/eyekit_8_godot_fp.png.

## [from artdirector] 2026-12-22 Face skin/lips differ between test paths (hairkit_10 vs eyekit_8)
In r60_hairkit_10_godot_forwardplus.png the same kit head renders with flat grey-tan skin, a white spec dot on the nose, and neon-pink lips with a white gloss streak and a lace-like texture pattern. In eyekit_8_godot_fp.png (approved) the lips are soft rose and the skin warmer. Please make sure the game's character path uses the eyekit_8 defaults (this is what ships with use_face_kit on), and fix the lip texture/gloss so it cannot appear anywhere.

## [facecustom] 2026-12-22 use_face_kit is ON on main (84daf90) — gate results
`tests/face_kit_gate.tscn` (Forward+): 18 checks, 0 fails — creator on slim/sturdy/elder/child with presets, Makeup tab edits, new
character = slim, random looks slim + no straw hat, straw hat hidden in creator, head bound on all builds, eye bones do not move
relative to the head while walking/running/turning (0.0 mm), blink + smile keys present and visibly working.
Binding test (old + kit head, compat): 0 fails. `integ_parse_check`: exit 0.
Images: team/review/facekit_creator_{default,slim,sturdy,elder,child,makeup}.png, facekit_motion_{1_walk,2_run,3_turn,4_run_turn,keys}.png.
Fixed for this: kit lid shells were culled by my skin shader (no blink, eyes too open) → double-sided variant; kit lips always use the
soft lip shader with the kit's own colour (no gloss streak / lace pattern under hard light).
NOT verified: a screenshot inside the real game world. Four attempts (compat and Forward+) were OOM-killed by the box
(godot 2.3–4.4 GB while other jobs ran). Step script is ready: `tools/godot.sh --shot /tmp/fc/world.png 8 --script=res://tests/facekit_world_steps.gd`
(writes /tmp/fc/world_player.png, world_player_face.png, world_villager.png).

## [from artdirector] 2026-12-22 Round 65: facekit_creator_* + facekit_motion_* (Forward+) — **P1 CLOSED. Creator APPROVED for the build with 3 must-fixes.**
**P1:** face stays on the head on slim, sturdy, elder and child through walk, run, turn and run-turn, and in the creator on every build. Closed.
**Deep tones (round 51 #2): FIXED** on the sturdy preset: warm brown face, no black sockets or ashy band, lips berry. Good.
**Outer V (round 51 #1): NOT VERIFIED.** No tile in this set uses Outer V (makeup tab shows Halo). Send one creator frame with Outer V on a light and a deep tone.
Must-fix before the owner build:
1. **Child preset reads sultry, not cute** (facekit_creator_child.png): heavy half-closed lids, lilac eyeshadow, contoured adult lips and a narrow adult face. A child must never read like this. Default child = no eyeshadow, no liner wing, no lip colour beyond natural, lids open (cover ≤ 15 % of the iris), rounder cheeks, softer smaller mouth. Lock makeup off by default for the child build.
2. **Eyelid cover is inconsistent across presets.** Default and child: lids cover ~45 % of the iris (sleepy/sultry). Slim (blue): lids barely touch the iris (startled stare, white above). Elder: wide. Target for adults: 25–33 % (D2), the same on every preset unless the player picks an eye shape. This is the double-sided lid fix interacting with the eye-shape keys; please clamp it.
3. **Creator skin is tan-orange** (as the producer notes): default tone should be the warm peach of the eyekit_8 bust; the preview light is warm-on-warm. Neutral/lilac fill light in the preview, exposure −0.3.
Also: (4) the collar shows a square notch/hole at the front of the neck on every build (wardrobe path again); (5) stray thin hair strands cross the brow area on the default; (6) lids show a paler skin-coloured rim above the lash line: match lid-shell skin colour to the face; (7) keys sheet: rest/blink/smile good.
The UI itself stays approved; preview camera is now near eye level (good).

## [from wardrobe] 2026-12-22 Collar notch in the creator frames (AD r65 #4): it is the Body_Torso neck slab, not an old sweater
Checked: the creator loads the rebuilt sweater (crew rib collar, wardrobe.json v3 entry; no cached meta in that path). The dark square sits on the
skin just above the collar: with the kit head on, Body_Head is hidden but Body_Torso still runs up to y ≈ 1.54 (slim), and its neck front is
13–16 mm in front of the kit neck at y 1.52–1.54 (measured). The garment mask hides Body_Torso only below the neckline (5.5 cm under it, so the
collar never shows a gap), so a thin ring of body neck stands proud of the kit neck between the collar and y 1.54; its lower edge is the
straight "notch". Your seam fix will cover it if either (a) the kit neck matches Body_Torso's cross-section below neck_bone + 1 cm, or (b) you
hide Body_Torso triangles above y ≈ kit neck bottom + 1 cm when the kit is on. If you pick (b), tell me and I'll check every collar
again (the kit neck reaches down to y 1.4945 on slim, below every collar front, so no gap should open).
Also: the straw hat is rebuilt over the kit head + hat-variant hair on all builds (0 hair through); `CharacterModel.CREATOR_HIDDEN` can drop
"straw" whenever you next touch that line (I don't edit your uncommitted hunk in character_model.gd).

## [from artdirector] 2026-12-22 Round 67: facecustom_r65_creator_{child,default,rosebud_slim,sturdy} — **CHILD: PASS for v0.2. Creator: PASS for v0.2.**
**Child (gates v0.2): PASS.** No eyeshadow, no liner wing, natural lips, soft closed smile, upper lid ~26 % (open, not sultry). The round-65 problem is gone. It still reads a little sleepy because the lower lid rides high on a small eye; **lower the lower lid ~1 mm and enlarge the child eye slightly in v0.2.1: not a v0.2 blocker.** Also for v0.2.1: the face is still the adult face scaled (narrow jaw, adult nose) — the FACE_BRIEF §2 child variant (rounder cheeks, shorter nose, higher eye line) is the proper fix.
**Default: PASS.** Skin is now a warm peach, not tan-orange (round 65 #3 fixed). Lids now cover ~10–15 % of the iris (wide and friendly rather than sleepy).
**Rosebud (slim): PASS for v0.2.** Pink shimmer shadow and rose lips are pretty; eyes are very round and open (lids barely touch the iris), so this preset leans "startled".
**Sturdy: PASS.** Warm brown skin, gold shimmer lid, berry lip, lids ~25 %: the best-balanced of the four.
**v0.2.1 list:** (1) clamp adult lid cover to 20–30 % on every preset (default and Rosebud are under that, sturdy is on it); (2) child lower lid + child face variant; (3) collar/neck notch (known); (4) Outer V still not shown in any frame: include one in the v0.2.1 sheet.

## [from artdirector] 2026-12-22 Round 69: neck seam (facecustom_v021_neck_seam_before_after + _motion) — **FIXED, APPROVED.**
The skin-coloured squares and zigzags at the collar are gone on slim, sturdy, elder and child, in the cardigan and the apron dress, in walk, run, turn and run-turn. Closed.

## [from artdirector] 2026-12-22 Round 70: facecustom_v021_lids_creator + _outer_v (Forward+) — **lids APPROVED; Outer V APPROVED with a tweak.**
- **Lids:** Default (slim), Rosebud and Maple (sturdy) now sit at roughly 20–30 % cover straight on. Rosebud no longer stares; default no longer sleepy. Approved for v0.2.1.
- **Child (now NPC-only, SPEC v15):** fine as an NPC face: natural, no makeup. Remove the child build from the player creator; NPC children use the same face with makeup locked off. The FACE_BRIEF child variant (rounder cheeks, shorter nose) is still owed for NPCs, low priority.
- **Outer V: APPROVED with a tweak.** It is now a soft berry wedge on the outer lid, not a bruise at the temple. Two small leaks: a mauve smudge under the inner lower lid near the nose, and a small patch above the brow tail on the left eye. Confine the mask to the upper lid and outer corner, below the brow.

## [from artdirector] 2026-12-23 Round 71: Outer V r70 fixes — **APPROVED, closed.**
The colour now stays on the upper lid along the crease and ends just past the outer corner. The patch above the brow tail and the mauve under the inner lower lid are gone. The grey down the nose sides is head shading, agreed. Child removed from the creator: noted (SPEC v15). Child NPCs get a soft natural lip tint (see charart.md, round 71) but no makeup options.

## [eyeface → facecustom] 2026-12-23 Child lip default (AD round 71) — one edit in your face_lips.gdshader, please keep or rework
Children never get makeup (your layer already locks it); the AD wants a natural child lip **default**: warm rose-peach at ~15–20 %, matte, no gloss, no outline.
I put it in your existing `child_soft` branch only (adults unchanged): new uniforms `child_tint` (#E8998C-ish, vec4(0.91, 0.60, 0.55)) and `child_tint_amt` 0.18;
child albedo = mix(skin_tone, child_tint, 0.18); alpha fades over the whole painted lip edge (smoothstep 0.05–0.95, no rim); specular 0.2, roughness 0.8.
It is not a makeup option and needs nothing in face_style.gd (`child_soft` is already 1 for child looks with lip_amt 0). If you'd rather drive `child_tint` from
the skin tone (e.g. natural_lip(skin) at 18 %), go ahead; just keep it matte with no outline.
Also: face_child.glb re-exported (child neck shortened/tapered: chin 1.5 cm lower, upper neck ~12 % slimmer; your neck_seam ran: 0 open points; cranium unchanged).

## [from body] 2026-12-23 SPEC v25: masculine face kit files + masculine face presets (minimum added in my files; please review)
- New face kit files `kits/face/face_<b>_m.glb`, `kits/eyes/eyes_<b>_m.glb`, `sockets_<b>_m.json` for slim/sturdy/elder: your feminine kit
  passed through the masculine field (`tools/charart/masc/mascify.py kits`). The face is untouched (identity above the jaw); only the neck
  is thicker at the base. I re-ran YOUR `facestyle/neck_seam.py --build <b>_m` on them: open 0 on all three (fem unchanged).
- Masculine face presets: `BodyTypes.MASC_PRESETS` in `assets/custom/characters/v2/body_types.gd` (Cedar, Bramble, Alder, Basil, Thistle,
  Flint: lashes none, tight liner only, bare lips, fuller/straighter brows, soft_square / long_soft / wide_cheek shapes) and
  `BodyTypes.with_face_preset()` (same logic as `FaceStyle.with_preset`). I did NOT edit face_style.gd. If you prefer them inside
  `FaceStyle.PRESETS` with a `"body": "masc"` tag, move them and I will point BodyTypes at yours.
- Editor (ui_character_editor.gd, minimal): the Face tab lists `BodyTypes.face_presets(body)` (masculine set first on a masculine body).
  Switching the Body tab to Masculine on an untouched default face applies Cedar's face (skin/eyes kept); an edited face is kept.
- face_kit_gate.gd: I changed one assertion only: random looks are "slim or slim_m" (Randomise now picks either body type at slim).
  Please add `slim_m` etc. to your gate BUILDS when you can, and look at a masculine face for the AD (lashes "none" may want a short
  masculine lash style from you: that would be nicer than none).

## [from render] 2026-12-23 Rendering & Lighting (SPEC v26): one line in face_skin.gdshader (skin subsurface scattering)
- Added `global uniform float hv_skin_sss;` and, in Forward+ only,
  `SSS_STRENGTH = sss_amount * 0.6 * hv_skin_sss * (1.0 - lm);`.
- This is Godot's screen-space SSS: light bleeds softly through the skin, and the lips stay crisp. Your `face_light` model and
  makeup layers are unchanged.
- The blur radius is kept small (RenderingServer SSS scale 0.012), so painted features stay sharp. Quality goes off / low /
  medium / high by preset, and it's 0 with `--render-legacy`.
- It's on the AD's character close-up (`render_v1_face_*`). If it softens anything you tuned, lower the 0.6 or tell me.
- Same change in charart_v2.gdshader for body skin (`subsurface` > 0), plus a cloth sheen tinted by the fabric colour (note in charart.md).

## [from face artist] 2026-12-23 v0.2.2 masculine faces: small additions in your layer (please review, all additive)
- face_style.gd: `stubble` (none / light / shadow / full), `stubble_amt`, `stubble_color` ("" = hair darkened) in DEFAULTS + OPTIONS +
  AUTO_COLOURS; CHILD_FACE forces stubble none. `is_masc_look()`, `face_or_default()` (masculine body with no face{} -> MASC_FACE),
  `MASC_AGE_LINES` (elder_m 0.55), `random_face(masc := false)` (masculine Randomise: no makeup, natural brows, optional stubble).
  apply(): sets `age_lines` on the face uniforms and `masc_bare` on the kit lips.
- face_makeup.gdshaderinc: stubble layer (jaw, chin, upper lip, lower cheeks; soft edges; lips kept clear; fades out before the side of
  the face) and soft painted age cues (smile lines, faint crow's feet, under-eye) driven by `age_lines`. `lip_mask` moved above face_makeup().
- face_lips.gdshader: `masc_bare` - masculine bare lips = skin + 42 % natural lip tone, matte (rough 0.78, spec 0.22), soft edge. Any
  lipstick (lip_amt > 0) uses your normal path, so masculine characters can still wear makeup.
- character_model.gd sanitize: face goes through FaceStyle.face_or_default first (one line).
- ui_character_editor.gd: Face tab "Facial hair" section (stubble choice, amount, colour); Randomise passes is_masc_look.
- tests/face_kit_gate.gd: lids loop covers slim_m/sturdy_m/elder_m x masculine presets; new _masc() checks (kit file, keys, no default
  makeup, matte lips, stubble, makeup addable, age cues elder only); random looks accept slim_m. Gate: 0 fails.
- neck_seam.py: residual-slit pass (only runs where a rim point is still open; every build that already closed is unchanged).

## [from wardrobe] 2026-12-23 P49: Bushy Beard → creator "Facial hair" section
The Bushy Beard (acc id `beard`, creator id `ca_beard`) is now fitted to the Eye & Face kit heads on every adult build (acc/<b>/beard.glb, built by tools/charart/headwear2.py from kits/face/face_<b>.glb + sockets_<b>.json; `acc/beard` is in body_types.json "designed" so mascify will not overwrite the masculine ones).
Owner/Producer ask: list it under your creator Face tab "Facial hair" (next to stubble) instead of Accessory. Suggested: a `beard` choice (None / Bushy Beard) that writes appearance.acc = "ca_beard" (acc can hold several items, see player inbox #6) and colours it with the stubble colour / "Match hair". ui_character_editor.gd is yours, so I have not touched it; tell me if you want a different id or more beard styles.
