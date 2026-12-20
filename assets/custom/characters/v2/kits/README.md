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
Talk: cycle `open` / `E` / `O` at 0.3–0.8 with a little `soft_smile` underneath.

## Head stylisation (baked into `Head` of face_<build>.glb; functions in `facekit.py`, agreed with Character art)
- `hv_cranium` larger, rounder cranium above the brows (wider/deeper more than taller) + forehead forward.
- `hv_jaw` softer, narrower jaw, small chin (shorter lower face), soft cheek apples.
- `hv_eyes` the head's oversized eye openings are remapped onto the kit's almond rim (soft upper crease, flush lower lid,
  skin inside tucks behind the eyeball) and the old orbit ring is ironed out (Taubin smoothing, no shrink).
- `hv_lips` mouth widened to the inner-iris line, fuller lips, cupid's-bow peaks, corners lifted (soft-smile rest).
Parameters: `FACE`, `EYE` dicts in `facekit.py` (eye opening angles, lid thickness, iris size…).

## Materials (Godot)
The GLBs embed every texture, so any viewer shows the kit. In-game:
- `skin` (lid shells, Head): Character art's skin role (role colour × vertex colour). The lids' vertex colour carries the lid tint.
- `kit_iris`: `kit_iris.gdshader` + `iris_mask.png` (or keep the imported baked `iris_<slot>.png`).
- `kit_brow`: imported material, set `albedo_color` = hair colour × 0.6 (texture is a grey value map).
- `kit_cornea`: StandardMaterial3D, transparency ALPHA, albedo white alpha 0.05, roughness 0.02, specular 0.6.
- `kit_liner`, `kit_lash`, `kit_lash_lower`, `kit_lidshadow`, `kit_facepaint`, `kit_lips`, `kit_catchlight*`: keep the imported
  alpha materials (alpha blend; lashes may use alpha scissor 0.35 + `cull_disabled`). Catch-lights unshaded/emissive white.
- Sort: render_priority Lips/FacePaint +1 over skin; LidShadow +1 over the eyeball; Lashes/Liner +2.
