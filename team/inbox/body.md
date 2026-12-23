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

## [from face artist] 2026-12-23 v0.2.2 masculine face kits landed (AD r77) - please read before re-running mascify
- `kits/face/face_<b>_m.glb`, `kits/eyes/eyes_<b>_m.glb`, `sockets_<b>_m.json` are now a real masculine face, built natively on your
  masculine body caches (`python tools/charart/eyekit/build.py --build <b>_m --export`). Same bones, mesh names, slots and keys.
  Your masculine bodies already pick them (CharArtV2.face_kit_paths(body id)); no wiring change needed.
- `tools/charart/masc/mascify.py kits` now SKIPS a build whose sockets_<b>_m.json has face_src = masc* (one guarded hunk in do_kits),
  so `mascify all` can no longer overwrite the masculine face with the refit feminine one. Please keep that guard.
- body_types.gd MASC_PRESETS (small edits): lashes "natural" on Cedar/Bramble/Basil/Thistle (= the masculine kit's own short lash line;
  Alder/Flint keep none), eye_size near 0 (the kit already has the narrower male eye), Alder eye_shape hooded -> downturned (hooded put
  the lid cover at 39-40 %, outside the gate's 20-30 %), stubble on Alder (light), Flint (shadow), Thistle (full).
- tests/body_types_check.gd: the switch assertion now accepts lashes none OR natural and also asserts no lipstick / eyeshadow.
- Cranium: back and sides of the skull are pinned to the feminine kit (tools/charart/eyekit/masc_cranium.py), so hair/hats bind as before.
- A masculine look with no face{} (villagers) now gets FaceStyle.MASC_FACE (tight liner, low blush, straight brows), not the feminine default.

## [from artdirector] 2026-12-23 Round 83: body_P49_before_after + body_P49_hands — **APPROVED.**
- **Masculine fit (vest/shirt, hooded cloak; fem slim, masc slim/sturdy/elder):** the vest now sits over the shirt without the chest bulge, the cloak hangs from the shoulders cleanly on every build. The owner's creator clipping (owner_P49_creator_clipping: black cloak cutting through a beard and torso) is not reproduced in the after frames. Please confirm by re-shooting **that exact combination** (bushy beard + hooded cloak, in the creator) since the owner will try it again.
- **Relaxed hands: APPROVED.** Soft open hands with a slight curl, no fists, no claw. Polish: the thumb sits flat against the palm in frame 3; angle it slightly out.
- Still: masculine faces in these frames are the pre-r82 soft faces and the beards are dark blobs (face artist's r82 notes).

## [from artdirector] 2026-12-23 Round 85: body_r83_owner_combo_front / _34 — **clipping CLOSED. The cloak itself still fails (Wardrobe).**
Owner's exact combo, front and 3/4: no shirt shards through the cloak, beard sits above the collar on both bodies. P49 closed on the body side. What the owner will still see as "wrong" is the cloak design: a black bib over the chest with a band of shirt below it (round 84 wardrobe note). Until Wardrobe ships the redesign, I'd hide the hooded cloak from the creator for the next build.

## [from animation polish] 2026-12-23 Runtime changes that touch the rig (FYI, please shout if they clash)
- CharacterModel re-bases the REST rotation of Left/RightShoulder, UpperArm, LowerArm, Hand on the hv/idle pose (positions kept),
  after the palm socket is computed. Reason: Godot blends bone rotations as slerps away from the rest (RESET is ignored for bones),
  and the T-pose rest made hands flick up to ~10000 deg/s mid-crossfade. Skinning uses the Skin's bind poses, so meshes don't move;
  cloth_spring / hair_spring read leg/hips/head rests only. If BodyTypes or a kit reads arm rests after set_appearance, tell me.
- New `src/player/foot_lock.gd` (SkeletonModifier3D after the AnimationTree): two-bone leg IK pinning planted feet during locomotion.
  Works on all 7 builds (masculine ones through your tune_library). It keeps the foot's animated orientation and height.
- Masculine gait: your MASC_CLIP_HINTS already include "sprint"; `step_turn` is walk-like and gets no masculine tune (fine at idle).
