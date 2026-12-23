# Character art v2 — MANIFEST (Dreamlight-style, humanoid rig)

**Use this, not the v1 KayKit-rig parts** (v1 stays in ../ until Player/NPC switch over).
- Base: MakeHuman CC0 mesh (see ../LICENSES.md), stylised to ~6.0–6.3 heads (adults), ~4.5 (child): big soft eyes with
  iris/pupil/catch-light geometry, upper lash line, small nose, small smiling mouth with lip tint, cheek blush, 5-finger hands.
- **Skeleton** `Rig` (Godot SkeletonProfileHumanoid names 1:1 + `LeftHandSlot`/`RightHandSlot`): Root, Hips, Spine, Chest, UpperChest,
  Neck, Head, Jaw, LeftEye, RightEye, L/R Shoulder, UpperArm, LowerArm, Hand, Thumb(Metacarpal/Proximal/Distal),
  Index/Middle/Ring/Little(Proximal/Intermediate/Distal), UpperLeg, LowerLeg, Foot, Toes. T-pose rest with 10° elbow / 4° knee bends.
- **Builds**: `slim` (1.86 m, player default), `sturdy` (1.88 m, player), `elder` (1.74 m), `child` (1.33 m). Each part file
  carries the skeleton of its build: `<slot>/<id>.glb` = slim, `<slot>/<build>/<id>.glb` = other builds (`variants` in catalogue).
- **Body types (SPEC v25)**: every player build exists feminine (`slim`, `sturdy`, `elder`: every save from before v25) and
  masculine (`slim_m`, `sturdy_m`, `elder_m`): flat chest with a soft pectoral plate, shoulders 1.6-2.2 cm wider each side, narrower
  hips and seat, thicker neck base, hands/feet 6-8 % larger. Same rig and bone names; the head chain (Hips..Head, eyes, jaw) has the
  exact feminine rest, so face kit, hair kit and hats bind unchanged. Every garment id has one file per body id
  (`<slot>/<build>_m/<id>.glb`); `Wardrobe.path_for(cat, id, body)` resolves it, so outfits, gifts and mystery items always come in the
  wearer's variant. Source: `tools/charart/masc/` (mascify.py, masc_field.py, fit_bodytypes.py); runtime helper `body_types.gd`; data
  `body_types.json` (garment status refit / needs_design / designed).
- **Body GLB** = Body_Head, Body_Torso, Body_Arms, Body_Hands, Body_Legs, Body_Feet (skin, custom normals) + Brows (role hair) +
  Lashes + EyeLeft/EyeRight (sclera fixed_white, iris role `eye`, fixed_shine catch-light; rigid to the eye bones → eye look-at).
- **Colour roles** = material names (skin, hair, eye, primary, secondary, fixed_*). Final = role colour × vertex colour × fabric detail.
- **Fabric detail**: `fabric[role]` names a tiling texture pair in `textures/` (knit, linen, denim, felt, leather, skin, hair), applied
  triplanar in object space by `charart_v2.gdshader` (Lookdev lighting + skin subsurface + fabric sheen). Loader: `charart_v2.gd`
  (`CharArtV2.instantiate_look(look)`, `CharArtV2.dress(skeleton, look)`).
- **Hides**: clothing lists Body_* meshes it covers; hats hide hair meshes whose names start with `HairTop`.
