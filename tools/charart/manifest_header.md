# Character art — MANIFEST

Stylised "storybook" characters (Palia × Dreamlight look) skinned to the **KayKit Rig** (same bone names and rest pose as
`assets/kaykit/characters/*.glb`), so every KayKit clip and the Animation team's clips play on them unchanged.
Sources/pipeline: `tools/charart/` (Blender 4.2 bpy + numpy SDF modelling → marching cubes → decimate → auto/transfer weights).

## Conventions
- Each GLB = armature `Rig` + one or more skinned meshes, no animations. Re-skin onto any KayKit-named Skeleton3D
  (`MeshInstance3D.mesh/skin` + `skeleton = ..`), see `charart_parts.gd` (`CharArtParts.dress`).
- **Colour = material name of each surface (role)**: `skin`, `hair`, `eye`, `primary`, `secondary`, `fixed_<name>`.
  Final colour = role colour × vertex colour `COLOR_0` (soft baked shading, blush, AO; for `fixed_*` the vertex colour IS the colour,
  so use white albedo). Role → appearance key per slot: `catalogue.json → slot_colours`.
- **Body** (`body/slim.glb`, `body/sturdy.glb`): region meshes `Body_Torso, Body_Pelvis, Body_Neck, Body_UpperArms, Body_Forearms,
  Body_Hands, Body_Thighs, Body_Shins, Body_Feet` (one surface `skin`, custom normals so seams don't show). Clothing lists what it hides.
- **Faces** (`face/*.glb`): `Head` (skin + baked blush), `Eyes` (fixed sclera/pupil/lash/shine + `eye` iris; blend shapes `blink`, `happy`),
  `Brows` (role `hair`; `raise`, `frown`), `Mouth` (`smile`, `open`). All rigid to `head`.
- **Hair** (`hair/*.glb`): `Hair` (role `hair`, baked sheen band), `HairTopCap`/`HairTop` = everything above the hat line — hats hide
  meshes whose name starts with `HairTop`. `HairTies` (role `secondary` → hair_color2). Long styles blend head→chest below the neck.
- **Clothing**: slim fit in `<slot>/<id>.glb`, sturdy fit in `<slot>/sturdy/<id>.glb` (catalogue `variants`). Hats, glasses and
  beard are build-independent and rigid to `head`.
- Scale: ~1.85 m tall storybook proportions (head ≈ 0.55 m) on the KayKit skeleton.
