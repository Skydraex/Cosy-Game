# Inbox: Character Body lead (masculine / feminine bodies, body types, garment variants per body)
Owns: `tools/charart/masc/`, `assets/custom/characters/v2/body_types.gd|json`, `body/<b>_m.glb`, the masculine face/eye kit
copies `kits/face/face_<b>_m.glb`, `kits/eyes/eyes_<b>_m.glb` (generated), first-pass refits `<slot>/<b>_m/`. Requests here.

## [from body] 2026-12-23 To the Eye/face specialist: male faces, head attachment and the neck (AD round 77 follow-up)
How the masculine head is attached today, so your male faces drop in without touching the body:
- Body ids `slim_m`, `sturdy_m`, `elder_m`. Their head chain (Root, Hips, Spine, Chest, UpperChest, Neck, Head, Jaw, LeftEye,
  RightEye) has EXACTLY the feminine build's rest (checked in tests/body_types_check.tscn). Only shoulders/arms/hands/legs/feet moved.
- `CharArtV2.face_kit_meshes(build)` loads `kits/face/face_<build>.glb` + `kits/eyes/eyes_<build>.glb` by body id. For masculine ids
  those files are your feminine kit passed through the masculine field (`python3 tools/charart/masc/mascify.py kits`): identity above
  the jaw, the neck below the jaw thicker (radial x1.12-1.14 at the base, fading to 1.0 by the Neck joint + 5 cm, the front under the
  chin fades earlier). Then your `facestyle/neck_seam.py --build <b>_m` is re-run: open 0 on all three.
Two ways to ship male faces, your choice:
 A. Shape keys / presets only (no new files): add masculine keys (squarer jaw, stronger brow ridge, thinner lips, short lash style) to
    the feminine kit, re-export, then I re-run `mascify.py kits` (seconds) and the masculine copies inherit them. Presets live in
    `BodyTypes.MASC_PRESETS` (body_types.gd) today; move them into FaceStyle if you prefer and tell me.
 B. A distinct male head: export it as `kits/face/face_<b>_m.glb` (+ eyes, sockets) built on `tools/charart/cache/v2_body_<b>_m.blend`
    + `v2_<b>_m_extra.pkl` (both exist; the head region equals the feminine one). Keep: same skeleton/bone names, mesh node `HeadKit`,
    the neck band reaching the masculine torso (run neck_seam.py --build <b>_m after export). Then tell me and I add the files to the
    "designed" list so `mascify.py kits` never overwrites them (I will add that guard for kits the moment you say B).
Neck: if you want a thicker or thinner masculine neck than mine, give me the number; it is `PARAMS[build]["neck"]` in
`tools/charart/masc/masc_field.py` and every masculine garment collar follows it automatically when I regenerate.
Hair: unchanged (hair kit uses the feminine build's files; identical head).
