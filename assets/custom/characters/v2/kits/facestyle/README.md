# Hearthvale face customisation layer (`kits/facestyle/`, owner: facecustom)

Turns the creator's **face{}** block into materials + blend-shape weights on any v2 head: today's `body/<build>.glb` (Body_Head,
EyeLeft/Right, Brows, Liner) and the eye/face kit (Head, lids, Lips, BrowLeft/Right, Lashes, Liner, kit_iris). Spec: team/review/FACE_BRIEF.md §4–5.

```gdscript
const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")
appearance.face = FaceStyle.sanitize(appearance.get("face", {}))   # CharacterModel.sanitize does this (old saves -> defaults)
FaceStyle.apply(model_root, appearance)                           # CharacterModel.set_appearance calls it (humanoid rig)
FaceStyle.with_preset(appearance, "rosebud")                      # 8 presets: sunny rosebud willow maple clover juniper poppy dove
FaceStyle.random_face(); FaceStyle.OPTIONS; FaceStyle.SKIN_TONES (30) / SKIN_FANTASY (10) / EYE_COLOURS (24) / LIP_COLOURS (24) ...
```

## Data (appearance.face, JSON-safe; saved in GameState.profile.appearance -> user://characters, synced by Net/Player)
`skin`, `eye_color`, `hair_color` stay top-level appearance keys. face{}: eye_shape, eye_size (-1..1), eye_color2 ("" = same; heterochromia),
pupil, pupil_style, sparkle, brow, brow_color ("" = hair darkened), brow_opacity, brow_thick, lashes, lash_color ("" = liner), liner,
liner_color, liner_thick, shadow, shadow_color, shadow_color2, shadow_amt, shimmer, lip_color, lip_amt (0 = bare), lip_gloss, lip_style,
blush, blush_color ("" = matched to skin), blush_amt, freckles, freckle_amt, freckle_color, mark, paint, paint_color, expression,
face_shape / nose / mouth (drive kit `fs_*`/`ns_*`/`ms_*` keys when present), hair_pattern (none/ombre/roots), hair_color2, hair_blend, preset, v.

## How it works
- **Face space**: at load every head-region mesh is rebuilt once (cached per source mesh, shared by all characters) with
  UV2 = (x, height above the eye line) from bind-pose positions, normalised so eye centres sit at ±0.0465 (= the kit's FacePaint frame).
  Back-of-head vertices are pushed out of range. All makeup is procedural in that space (`face_makeup.gdshaderinc`), so it needs no
  atlas and carries over to any head that has EyeLeft/EyeRight.
- **Eye shapes**: the same rebuild adds blend shapes `es_round es_up es_down es_hooded es_mono es_wide eye_size` (soft frontal fields
  around each eye; eyeballs only get `eye_size`). Kit-authored keys of the same name win.
- **Shaders**: `face_skin` (all skin: wrapped terminator, warm SSS band, lavender shadow lift, warm lit-side rim — FACE_BRIEF §4.1;
  face layers + `lip_mode` for the body's lips surface), `face_lips` (kit Lips overlay), `face_iris` (kit iris_mask, pupil size/shape,
  per-eye colour, lower crescent glow, 2 catch-lights), `face_brow` (12 shapes in the strip UV), `face_lash` (8 lash styles + liner strip).
- Surfaces made invisible while active: kit `FacePaint`, `kit_catchlight*`, body `fixed_shine` (replaced by the layers above).
- Hair two-tone uses the hair kit shader's tip tint (`hair_kit.gdshader`); old v2/hair GLBs (StandardMaterial) show one colour.

## Review / test
`tests/face_custom_sheet.tscn` (logic checks + sheets): see the header for the command.
