# Hearthvale v2 Eye & Face kit

Owner: Eye & Face specialist (Character art track). Integrated by Character art onto the v2 heads.
Source + rebuild: `tools/charart/eyekit/` (Blender 4.2 bpy, procedural, original — no Disney/Palia assets or likenesses).

```
source /home/claude/tools/bpyenv/bin/activate
python3 tools/charart/eyekit/paint.py                       # textures (system python3: numpy + PIL)
python tools/charart/eyekit/build.py --build soft --export  # GLBs + sockets JSON for a build (soft | slim | sturdy | elder | child)
python tools/charart/eyekit/build.py --build soft --render team/review/eyekit_<n>.png   # 3-view review sheet (no hair)
```
The kit FITS itself to Character art's cached head (`tools/charart/cache/v2_body_<build>.blend` + `v2_<build>_extra.pkl`):
eye centres come from the MakeHuman helper eyes, the mouth line is detected on the midline profile.

## Files
| file | contents |
|---|---|
| `eyes/eyes_<build>.glb` | `Rig` (v2 skeleton, **LeftEye/RightEye heads moved to the kit eyeball centres**) + per side: `Eye<Side>` (sclera `kit_sclera` + concave iris disc `kit_iris`), `Cornea<Side>` (`kit_cornea`, glossy clear shell with a dome over the iris), `Catchlights<Side>` (2 decals: `kit_catchlight`, `kit_catchlight_small`) — all rigid to `<Side>Eye`; `LidUpper<Side>`, `LidLower<Side>` (role `skin`, vertex colour = lid tint), `LidShadow<Side>` (`kit_lidshadow`), `Liner<Side>` (`kit_liner`), `Lashes<Side>` (`kit_lash`, 7 alpha cards), `LashLower<Side>` (`kit_lash_lower`) — rigid to `Head` |
| `face/face_<build>.glb` | `Rig` + `Head` (stylised head region, skinned like Body_Head, expression keys), `FacePaint` (blush/nose/lid-tint overlay, `kit_facepaint`), `Lips` (shaped glossy lip shell, `kit_lips`) — both skinned with the head's weights and carrying the same keys — and `BrowLeft/BrowRight` (`kit_brow`, rigid `Head`) |
| `face/sockets_<build>.json` | eye centres + radius, mouth line, every parameter used, and the shape-key list per mesh |
| `eyes/textures/` | `iris_<slot>.png` (brown, hazel, green, blue, grey, amber), `iris_mask.png` (tint shader input), `sclera.png`, `catchlight_big/small.png`, `liner.png`, `lash_cards.png`, `lash_lower.png`, `lid_shadow.png` |
| `face/textures/` | `brow.png` (grey value × hair colour, alpha shape), `facepaint.png`, `lips.png` + `lips_rough.png` |
| `eyes/kit_iris.gdshader` | tintable iris: `iris_outer/mid/inner` colours over `iris_mask.png` (slot hex values in the header) |

## Shape keys (Godot blend shapes; same names on every mesh that has them, so `CharArtV2.set_expression(model, name, w)` drives all)
| key | meshes | what |
|---|---|---|
| `blink` | LidUpper/LidLower, Liner, Lashes, LashLower, LidShadow | upper lid closes onto the lower lid (liner + lashes ride along) |
| `smile` | Head, FacePaint, Lips, lids/liner/lashes/shadow, brows | corners up 5 mm + back + out, cheeks up, lower lid up 5°, upper lid relaxes, brows lift a touch |
| `soft_smile` | same | half-strength smile (use as idle/default "gentle smile") |
| `open` | Head, FacePaint, Lips | jaw open 14° (also the talk "A") |
| `O` | Head, FacePaint, Lips | pucker + small opening |
| `E` | Head, FacePaint, Lips | wide, corners back, small opening |
| `raise` / `furrow` | BrowLeft/BrowRight | brows up & arched / inner ends down & together |
Round 6 additions: `surprised`, `sad`, `wink`, `smirk` (wink/smirk = the character's left side; on Head, FacePaint, Lips, lids, liner, lashes, lid shadow, brows) and
`look_l look_r look_u look_d` on EyeLeft/Right, Cornea*, Catchlights* (18° / 12.6°; eyeballs are rigid to Head, so gaze is a blend shape).
`open` (jaw 10°), `O`, `E`, `surprised` reveal the `Teeth` mesh in face_<build>.glb (upper-teeth strip `kit_teeth` + dark cavity card `kit_mouth`, rigid to Head).
Round 7: `Teeth` = 6-tooth upper arch (`kit_teeth`, shading in COLOR_0), dark cavity card (`kit_mouth`), tongue hint (`kit_tongue`); `look_u`/`look_d` are also on lids, liner, lashes and lid shadow (lids follow the gaze); the iris bowl is matte (a glossy concave iris changes the pupil's value with gaze).
The head mesh node is `HeadKit` (never `Head`: a mesh node with a bone's name makes Godot rename the bind to `Head_2`).
Talk: cycle `open` / `E` / `O` at 0.3–0.8 with a little `soft_smile` underneath.

## Head (round 3+: rebuilt from the clean MakeHuman head; `tools/charart/eyekit/cleanhead.py` + `facekit.py`, order in `build.py build_kit()`)
Character art's cached head carried "big eye / narrow jaw" deformations that read alien, so the kit `Head` is now the CLEAN MakeHuman CC0
head (same topology and skin weights): macro targets + a blend to the MakeHuman child head (`YOUTH`), similarity-fitted on the cached
cranium (every hair/hat kit still fits) and blended into the cached neck by skin weight. Then, in a size-normalised space (so child heads use the same numbers):
lower-face compress to the target W/H, cheek-level widening, slimmer neck, eyes moved to `half_ipd` / raised, mouth (wider, lips flattened toward
a membrane = flush, smile curve, corners), nose (projection, alae, rounded upturned tip, nostrils filled to dimples), cheeks / chin taper / chin forward,
smaller simpler ears, socket remap onto the kit rim (lid margin found from the natural eyeball), orbit + face + neck Taubin smoothing.
Parameters: `EYE`, `FACE`, per-build `PRESETS` (soft/slim hero, sturdy, elder, child) in `facekit.py`; measured numbers per build in `sockets_<build>.json` → `measure`.
- **Lips** mesh = the head's own lip loops (rings 0–9 from the mouth line), UV in canonical lip space: `t = |U−0.5|·2.5` (0 centre → 1 corner),
  `ring = |V−0.5|·20` (upper lip above 0.5 in Blender/below in Godot). `lips.png` alpha = vermilion shape (`paint.py LIP_UP/LIP_LO`).
- **FacePaint** UV = canonical face space (eyes ±0.045, eye line 0, nose tip −0.052, mouth −0.085, chin −0.128 m; frame x ±0.11, z −0.13…+0.09): one texture fits every build.
- Eyeballs, cornea and catch-lights are rigid to `Head` and toe in 2°.
- **Creator keys** on Head/FacePaint/Lips: `fs_oval round heart soft_square long_soft wide_cheek pointed_soft full`, `ns_button upturned soft_straight
  small_round wide_soft broad_flat narrow soft_aquiline`, `ms_full heart wide_smile bow round pouty thin wide_full` (first of each = base). `es_*`/`eye_size` come from kits/facestyle at load.
- **Loader:** `CharArtV2.face_kit_meshes(build)` / `has_face_kit(build)` (switch `CharArtV2.use_face_kit`); `CharacterModel._apply_build` swaps the body's
  `Body_Head, EyeLeft/Right, Brows, Liner, Lashes` for the kit. Idle = `smile` 0.5. In-engine check: `tests/eyeface_shot.tscn`.
- Rebuild: `python3 tools/charart/eyekit/paint.py` (textures) then `python tools/charart/eyekit/build.py --build <b> --export` (bpyenv) for slim soft sturdy elder child.

## Materials (Godot)
The GLBs embed every texture, so any viewer shows the kit. In-game:
- `skin` (lid shells, Head): Character art's skin role (role colour × vertex colour). The lids' vertex colour carries the lid tint.
- `kit_iris`: `kit_iris.gdshader` + `iris_mask.png` (or keep the imported baked `iris_<slot>.png`).
- `kit_brow`: imported material, set `albedo_color` = hair colour × 0.6 (texture is a grey value map).
- `kit_cornea`: StandardMaterial3D, transparency ALPHA, albedo white alpha 0.05, roughness 0.02, specular 0.6.
- `kit_liner`, `kit_lash`, `kit_lash_lower`, `kit_lidshadow`, `kit_facepaint`, `kit_lips`, `kit_catchlight*`: keep the imported
  alpha materials (alpha blend; lashes may use alpha scissor 0.35 + `cull_disabled`). Catch-lights unshaded/emissive white.
- Sort: render_priority Lips/FacePaint +1 over skin; LidShadow +1 over the eyeball; Lashes/Liner +2.

## Masculine kits (SPEC v25, Face Artist v0.2.2, AD round 77)
`face/face_<b>_m.glb`, `eyes/eyes_<b>_m.glb`, `face/sockets_<b>_m.json` for `slim_m`, `sturdy_m`, `elder_m` (the masculine body ids;
`CharArtV2.face_kit_paths(body)` picks them by body id, so masculine bodies get them with no code change).
- Built natively on the masculine body cache: `python tools/charart/eyekit/build.py --build <b>_m --export` (bpyenv). Face source
  `masc` (slim_m, sturdy_m) / `masc_elder` (elder_m): MakeHuman male-leaning head (`cleanhead.FACE_SOURCES`) + `facekit.PRESETS["masc"/"masc_elder"]`
  (FACE_BRIEF 2.1 male column): narrower lidded eyes (h/w ~0.50, E ~0.21 W), no liner wing, short lash cards, no lower lashes, lower flatter
  thicker brow strip, wider nose, wider mouth (~0.95 x iris-centre distance) with thinner flush lips, squarer jaw (`jaw_corner`) and
  stronger chin; elder_m adds heavier lids and lower, softer cheeks. Textures: `eyes/textures_m/`, `face/textures_m/` (`paint.py --masc`).
- Same bones, mesh names, material slots and blend-shape keys as every other kit (gate + binding tests unchanged).
- Cranium: `tools/charart/eyekit/masc_cranium.py` (run by build.py on export) gives the back / sides of the skull the feminine kit's exact
  positions, so hair kits and hats (which use the base build's files) fit unchanged. Neck seam: `neck_seam.py` runs on export, 0 open.
- `tools/charart/masc/mascify.py kits` skips a build whose `sockets_<b>_m.json` has `face_src` = masc* (never overwrites these).
- Facestyle layer: masculine bare lips are matte and close to the skin (`face_lips.gdshader masc_bare`); `face.stubble`
  (none / light / shadow / full) + `stubble_amt` + `stubble_color` paint a soft beard shadow on any body (creator: Face tab, Facial hair);
  elder_m gets soft painted age cues (`age_lines`, FaceStyle.MASC_AGE_LINES). Makeup defaults to none on masculine faces and can be added.
