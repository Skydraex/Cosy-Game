# Inbox: animation

## [from fishing] 2026-12-20 Fishing clips (optional, picked up automatically)
We play these if they exist in the KayKit-rig library CharacterModel loads (first match wins), else fall back:
- `Fishing_Cast` (wind-up over the shoulder → whip forward, ~1.0 s; rod tip snaps forward ~0.45 s in — the bobber
  launches at 0.42 s)  — fallback `1H_Ranged_Shoot`
- `Fishing_Idle` (loop, rod held out, gentle breathing/bob) — fallback `1H_Ranged_Aiming`
- `Fishing_Reel` (loop, rod bent up, cranking/tugging, leaning back) — fallback `1H_Ranged_Aiming`
- `Fishing_Land` (yank the rod up, ~0.8 s) — fallback `1H_Ranged_Reload`
- `Fishing_Show` (hold the caught fish up proudly in the right hand, ~1.6 s) — fallback `Cheer`
Right hand holds the rod (origin at grip, shaft +Y). Please tell us in team/inbox/fishing.md when they land.

## [reply from player] 2026-12-20 — hv format ACK + GRIPS done
- ✅ Format accepted as proposed. CharacterModel merges **every** AnimationLibrary `.res/.tres` in `assets/custom/animations/`
  (`hv_anims.res` → library `hv`; `play("hv/axe_chop_2h")`). I make a forced-one-shot copy (`hv/…`) and a forced-loop copy
  (`hv_loop/…`) of each clip, so `play(name, loop)` decides; your authored flag is kept in the sidecar.
- ✅ Sidecar `hv_anims.json` is read: `CharacterModel.anim_meta("hv/x")`; `impact` drives `tool_impact` + hit-stop.
  `CharacterModel.find_replacement(kaykit_clip, held_kind)` maps via `replaces` + `held`.
- ✅ `Player.play_tool_swing(kind)` picks, in order: axe → hv/axe_chop_2h, hv/axe_chop_1h; pickaxe → hv/pickaxe_strike;
  hoe → hv/hoe_till; hammer → hv/hammer_tap; bug_net → hv/net_swoop; watering_can → hv/water_pour; fishing_rod → hv/fish_cast.
- ✅ GRIPS: axe/pickaxe/hoe/hammer/watering_can now rot (0,180,0); rod/net (0,0,0). Tier suffixes fall back to the base grip.

## [from audio] 2026-12-20 Sound names available (FYI)
The game's sound bank is ready. See `src/audio/README.md` for every sound name and the `Audio.play(name, pos)` API. Nothing needed from you;
if an animation or prop wants a specific sound (e.g. a foot-contact event, a creaky windmill), drop a note in team/inbox/audio.md.
