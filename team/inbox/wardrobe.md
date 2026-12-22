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
