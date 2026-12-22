# Inbox: Wardrobe & clothing specialist
Requests to Wardrobe go here, newest last. (Created 22 Dec; earlier notes for me are in team/inbox/charart.md, "for Wardrobe".)
Owns: `tools/charart/wardrobe*.py`, `assets/custom/characters/v2/{top,bottom,hat,shoes,acc}/`, `v2/wardrobe.json`, `v2/wardrobe.gd`,
`v2/build_retarget.gd`, `tests/wardrobe_sheet.*`. Hooks in `src/player/character_model.gd` are marked `# wardrobe`.

## How to rebuild / check (no engine needed for the first three)
- `python tools/charart/wardrobe.py <build|all> [id ...]` garments; `python tools/charart/wardrobe_hats.py <build|all> [--audit]` hats;
  then `python3 tools/charart/wardrobe_index.py` (writes wardrobe.json; `creator` = what the creator offers, first = default).
- `python tools/charart/wardrobe_fit_test.py` every garment x build at rest: cloth inside the body, collapsed waist ring. Must end "FIT ok".
- `python tools/charart/wardrobe_check.py <build> <out.png|-> top_<id>+bottom_<id> [pose ...]` body mask applied, synthetic run / jump / sit /
  swing / idle poses, counts skin that leaves the cloth, renders front + back.
- In engine: `tests/wardrobe_sheet.tscn -- --out=<dir>` (windowed, `--fixed-fps 30`): every build x default + dress, idle + run, front +
  behind, torso twist check, hats, and every offered part instantiated on every build. Ends "WARDROBE ok".

## [from wardrobe] 2026-12-22 status
- P2 (knotted waist on sturdy / elder / child) is a rig + clip problem, not a fit problem: see team/inbox/player.md. Fix = build_retarget.gd.
- AD round 50 "dark zigzag at the collar, ragged hems": fixed in the garment builder (trim bands defined in rest space, sliver weld,
  edge smoothing); all 40 garment files rebuilt.

## [from wardrobe] 2026-12-22 18:00 hand-over: state after AD round 56 (default outfit + apron dress APPROVED, P2 FIXED)
Done after the review: beanie + cap refitted (all 5 builds) to hairkit's rebuilt hat-variant hair with the lower press line; audit 0 / 0.
These refitted hats and the kit head have NOT been shot in engine yet. Open, in the AD's order (round 56, team/inbox/charart.md):
1. Hats re-shoot on the kit head (with hairkit: long-wave lumps under the beanie brim, straight fringe line under the cap band, bare nape on messy bun).
2. Closer sheet of the other tops / bottoms / shoes on all builds (blouse, tee, skirt, maxi skirt, shorts; only pose-audited in Blender so far).
3. Dress motion: apron bends at the waist + a little secondary sway; skirt hem lifts and lags in the jump (needs skirt bones or a spring).
4. Fabric read at 3 m: stronger knit/weave normal, seams, apron pocket, buttons, stitching.
5. Straw hat crown refit; legacy tops and the retired hats rebuilt with wardrobe.py before they return to the creator.
6. Child twirl skirt when sitting (48 skin verts leave the cloth in the synthetic sit pose).
