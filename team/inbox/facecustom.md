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
