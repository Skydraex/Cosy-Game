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
- **Shaders**: `face_skin` (all skin; light model in `face_light.gdshaderinc`: wrapped soft terminator that still rolls off like Lambert,
  warm SSS band, lavender shadow lift, skin-tinted broad sheen, warm lit-side rim; face layers + `lip_mode` for the body's lips surface),
  `face_lips` (kit Lips overlay), `face_iris` (kit iris_mask, pupil size/shape, per-eye colour, lower crescent glow, 2 catch-lights),
  `face_brow` (12 shapes in a kit brow strip; shapes shared via `face_brow_shape.gdshaderinc`), `face_lash` (kit lash cards + liner strip),
  `face_hidden` (discard), `face_hair2` (two-tone fallback).
- **Today's body head (no kit strips/cards)**: brows and lashes are PAINTED in face space by the skin shader (`brow_on`, `lash_on`), so
  all 12 brow shapes and 8 lash styles read with soft edges. The body `Brows` mesh only gives the place (then hidden); the body `Liner`
  strip keeps the liner band. Lips: `_lip_fade` writes COLOR.a = distance from the lip border, so lipstick fades into the skin.
  With the eye/face kit (LidUpper*, Lashes*, BrowLeft/Right present) the kit strips/cards are used instead, no code change.
- Hidden while active (ShaderMaterial `face_hidden`, so CharacterModel's role tint cannot recolour it): kit `FacePaint`,
  `kit_catchlight*`, body `fixed_shine`, body `Brows`.
- Skin tones: `_skin_albedo` keeps a little headroom on the lightest tones; deeper tones get a touch more sheen and less blush opacity.
- **Hair two-tone** (`hair_pattern` none / ombre / roots, `hair_color2`, `hair_blend`): hair-kit hair uses `hair_kit.gdshader`'s tip tint
  (it multiplies, so `_tint_ratio` passes the ratio that lands on the second colour); any other hair gets `face_hair2` with a
  bind-pose height gradient baked into UV2.

## Review / test
`tests/face_custom_sheet.tscn`: logic checks (old save -> defaults, sanitize, JSON round trip, palettes), builds the creator and opens
the Face and Makeup tabs, and writes the sheets (presets, makeup eyes/lips, shapes, skin tones, hair, close-ups, creator tabs).
Command is in the script header. Last sheets: team/review/facecustom_1..5_*.png.
