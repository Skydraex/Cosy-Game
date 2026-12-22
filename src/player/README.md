# Player team — `src/player/`

| file | what |
|---|---|
| `player_manager.gd` | Entry point → node `Players` under WorldRoot. MultiplayerSpawner + spawn/despawn + sync visibility. |
| `player.gd` | `class_name Player` (CharacterBody3D): controller, actions, tool swings, interaction, emotes, net sync. |
| `player_camera.gd` | `class_name PlayerCamera`: orbit camera on a SpringArm3D, mouse capture rules, zoom, kick, interiors. |
| `character_model.gd` | `class_name CharacterModel` (Node3D): mix-and-match KayKit outfit on one skeleton, recolour, AnimationTree, held items, secondary motion, trail. Usable standalone (UI previews, NPCs). |
| `movement_tuning.gd` | **Every movement / camera / animation-feel number** (a Resource; `MT.current()`). Target feel + diagnosis: `MOVEMENT_BRIEF.md`. |
| `character_life.gd` | SkeletonModifier3D: idle breathing, look-around, head look-at. Added by CharacterModel. |
| `recolor*.gdshader*` | Palette-cell recolour shader on the KayKit atlases + the Look-dev painterly light model. |

Tests: `tests/movement_feel.tscn` (real-input course: walk → run → turn → jump → land, pose locks, water rescue, Unstuck,
boxed-in, fall-out, remote smoothness; PASS/FAIL lines; `--fixed-fps 30 [-- --out=/tmp/mv]`), `tests/movement_world_steps.gd`
(camera before/after + lake rescue in the real world), `tests/player_lineup.tscn` (6 random outfits; `-- --shot=/tmp/x.png [--loco] [--back] [--seed=N]`),
`tests/player_sandbox.tscn` (flat ground + step, no world; `-- --shot=.. --steps=res://tests/player_sb_swing.gd`),
`tests/player_steps.gd` (in the real world via `tools/godot.sh --shot`), `tests/player_coop.tscn` (two-process host/client).

## Player API (SPEC + DESIGN v2)
- `peer_id`, `display_name`, `is_local()`, groups `player` / `local_player`
- `await play_action(anim, duration=-1, held_model="", lock_move=true)` — any KayKit clip or `"hv/<clip>"`; replicated to all
  peers with the held model; loops when duration > clip length. Non-locking actions play on the upper body while you walk.
- `await play_tool_swing(kind, target_pos, held_model="")` — kind: `axe, pickaxe, hoe, hammer, bug_net|net, watering_can, fishing_rod|rod`.
  Faces the target, holds the best tool of that kind from the bag (ItemDB `model` field, any tier) unless `held_model` is given,
  plays anticipation → fast strike → 65 ms hit-stop → follow-through, swing trail, camera kick (local), rod/net whip, can tilt.
  Emits **`tool_impact(kind, target_pos)` exactly once per swing at the impact frame, on every peer** (connect on the local
  player for damage). Returns early (no impact) if cancelled. Higher tiers swing ~8 %/tier faster.
  Uses Animation-team clips when present (`hv/axe_chop_2h`, `hv/pickaxe_strike`, … see `Player.SWINGS`), with impact from
  `hv_anims.json`; else KayKit clips. `Player.swing_clip(kind)` tells which clip.
- `is_busy()`, `cancel_action()`, `face_towards(pos)`, `get_aim_point()`, `set_input_locked(bool)`, `is_input_locked()`
- `set_appearance(dict)` (applies, syncs to everyone incl. late joiners, saves into `GameState.profile`), `get_appearance()`
- `emote("wave"|"sit")` (G / X keys); sitting ends when you move.
- `get_held_node()`, `get_forward()`, `get_focus()`, `set_display_name()`
- **Movement / safety (v0.2):** `visual_position()` (smoothed draw position; cameras and effects should follow this, not
  `global_position`), `is_airborne()`, `is_posed()`, `teleport_to(pos)` (use this instead of setting `global_position` for
  jumps over ~3 m: resets camera, hair and smoothing), `unstuck()` (Esc menu button), `nearest_standable(from, min_radius=0)`.
- **Poses:** while a movement-locking action plays (`play_action(..., lock_move=true)`: lying, bench sitting) the body cannot
  travel; move / jump input emits `move_intent_while_posed` (≤ 4×/s) so the pose owner starts its get-up. Floor sitting (X)
  stands up first (0.55 s) and only then moves.
- **Swimming:** `is_swimming()` (`net_air == 3`). State is built (float at the surface, calm stroke, climb out on any bank) and
  switches on by itself when the `hv/swim_idle` + `hv/swim_forward` clips exist (`MovementTuning.swim_mode`).
- **Never trapped:** deep water (bed > 0.9 m under `Layout.WATER_Y`) → short fade and back to the nearest shore
  (`World.nearest_shore_point` is used when the Water team ships it, else a ring search on `height_at` / `is_water` plus a
  capsule check); wading without headway for 3.5 s → same; wedged in geometry for 3.5 s while trying to move → nearest free
  spot / last breadcrumb; below y = -40 or off the map → back on the ground. Signal `rescued(reason)`.
- signals: `action_ended`, `tool_impact(kind, pos)`, `footstep(pos, sprinting)` (every stride, all peers — for Audio),
  `move_intent_while_posed`, `rescued(reason)`
- Controls: WASD camera-relative (jog 4.8 m/s), Shift sprint (6.5 m/s), Space jump (low, 0.85 m), E / LMB interact, LMB with no focus → `Events.use_item`,
  1–9 and mouse wheel → `Inventory.select`, Ctrl+wheel zoom, Alt frees the cursor, first click recaptures it.
- Water: wades at half speed in shallow water, can't walk into deep water (> 0.9 m below `Layout.WATER_Y`).
- Never falls through terrain (clamped to `World.height_at`), respawns at `Layout.SPAWN` if below -60.
- Local player carries a soft warm `NightGlow` OmniLight that fades in with `World.night_factor()`.

## PlayerCamera
Default view (ENV_BRIEF 2.1, owner refs 23 / 24): pivot at the neck, pitch -8°, 5.0 m, tilted up 4°, FOV 58: the camera sits
2.2 m above the ground close behind the player, so buildings tower over you (`MovementTuning.cam_default_*`); Ctrl+wheel 2.2–14 m;
`set_interior(true, rids)` pulls in to 3.4 m. Follows `Player.visual_position()` with separate horizontal / vertical
smoothing (no bobbing; nearly level through a jump); the boom shortens at once when blocked and eases back out.
`get_yaw()`, `get_camera()`, `snap()`, `kick(strength)`, `set_locked(bool)`, `set_interior(on, exclude_rids)` (Housing),
settings from `user://settings.cfg` `[controls] mouse_sensitivity` (multiplier 0.1–3, default 1) and `invert_y`
(re-read whenever a UI panel closes). Mouse is captured during play; any open panel (`Events.ui_panel_toggled`), input lock or
held Alt frees it.

## CharacterModel
- `const OPTIONS = {categories: [{id, label, options: [{id, label}]}], colors: [{id, label, palette: ["#hex"]}]}`
- Appearance (JSON-safe): `hair` (short/long/neat/beard/hood), `hat` (none/wizard/bear/helmet), `top`, `arms`, `legs`
  (rogue/mage/barbarian/knight), `cape` (none/rogue/mage/knight/barbarian) + colours `skin, hair_color, top_color, legs_color,
  cape_color, hat_color` as `"#rrggbb"`. Hats are hidden with the hood. `sanitize(d)` fills/validates.
- `set_appearance`, `get_appearance`, `static default_appearance()`, `static random_appearance()`
- `play(anim, loop=true)`, `play_locomotion()`, `play_air()`, `set_locomotion(blend 0..2, speed_scale)`,
  **`set_move_speed(mps)`** (NPCs: idle/walk/run from velocity), `play_upper(anim, loop)`, `stop_upper()`, `set_action_speed(s)`
- `set_held(path)` (any tool tier: grips fall back to the base tool name, unknown items are palm-fitted), `get_held_node()`,
  `whip_held()`, `tilt_held()`, `trail(on)`, `squash(amount)` (+ squash / - stretch), `look_at_point(world_pos|null)`, `head_position()`
- static: `has_animation(name)`, `anim_length(name)`, `anim_meta(name)`, `find_replacement(kaykit_clip, held_kind)`, `has_grip(basename)`
- `secondary_motion` (bool): cape/hat spring motion, idle breathing and glances.
- **Hair (v2 humanoid, hairkit)**: hair options `ca_hk_<style>` come from `kits/hair/hair_kit.json` (8 lock-built styles, listed
  first so the default hair is one of them). Long styles (long_waves, long_curls, braided_pigtails, shoulder_straight, messy_bun)
  sway: `_attach_hair_kit` loads `<style>_spring.glb`, adds its `Hair<L|R|B>_1..3` bones to the shared skeleton and attaches
  `kits/hair/hair_spring.gd` (a `SkeletonModifier3D`, node `HairSpring`). It is simulated locally on every client (nothing synced),
  follows `secondary_motion`, and snaps on teleports (`reset_hair()` forces it). Wearing a hat swaps to the rigid `_hat` file.
  Tuning per style: `hair_kit.json` → `spring_tuning` (edit `tools/charart/hairkit/hk_tuning.py`, run `hk_index.py`).
  Test: `tests/hair_sway.tscn` (`--fixed-fps 30 -- --all [--out=/tmp/dir] [--hair=<style>] [--body=<build>]`).

### Animation mapping
Locomotion BlendSpace1D: 0 `Idle` → 1 walk → 2 run. Clips come from `MovementTuning.walk_clips / run_clips` (first that the
rig has): v2 uses the native `hv/walk_happy` (1.56 m/s) and `hv/jog` (4.69 m/s), else `Walking_A` / `Running_A`;
`loco_clips()`, `loco_speeds()` tell which and how fast. Playback speed follows ground speed (run ×1.02, sprint ×1.39).
**Hip leveller:** when the libraries load, `level_hips()` flattens the vertical hip travel of idle / walk / run / `Jump_Land`
/ tool-swing clips (per `hips_keep_*`, capped at `hips_max_travel`) and re-solves the legs (two-bone IK) so the ankles
stay where they were authored; `CharacterModel.level_report` lists before / after per clip. `set_lean(roll, pitch)` tilts
the body from the feet (Player: into turns and acceleration). `squash()` is a small non-elastic cushion now.
Idle = `MovementTuning.idle_clips` (`hv/idle_stand`: generated still standing pose, arms relaxed; `play("Idle")` maps to it).
Walk / run hips ride 3 / 5.5 cm under standing height. Per-build `hv` libraries have their position tracks divided by the
build's `motion_scale` at load (they are absolute per build). All four builds are checked by the feel test.
Air: `Jump_Idle` (`Jump_Land` when landing still). Actions crossfade 0.18 s through two
alternating slots (so repeated hits restart cleanly). Tool swings: see `Player.SWINGS`. Emotes: `Cheer`, `Sit_Floor_Down/Idle/StandUp`.

### Extra animation libraries (per rig/build — never a mismatched library)
`hv` is registered from the file matching the model's rig: KayKit → `hv_kaykit_anims.res`; v2 → `hv_anims.res` (slim) or
`builds/hv_<build>_anims.res` (sturdy/elder/child; swapped when `appearance.body` changes). Other libraries are added only
if their track bone names match the rig. Humanoid tracks are normalised to `%GeneralSkeleton:<Bone>` (the v2 skeleton is
unique-named `GeneralSkeleton`). Static `has_animation/anim_meta/find_replacement` answer for the default rig.

### Extra animation libraries (original note)
Every `AnimationLibrary` `.res/.tres` in `assets/custom/animations/` is merged: `hv_anims.res` → library `hv`
(`play("hv/axe_chop_2h")`); looping and one-shot copies are made automatically. `hv_anims.json` sidecar = per-clip metadata.

### Recolouring
KayKit atlases are 8×4 cells of vertical gradients. `TINT` lists, per mesh, which cells take which colour slot; skin cells
per model in `SKIN_CELLS`. The shader keeps the original shading (texel luminance ÷ reference cell luminance, sampled
in-shader so it is correct on both Forward+ and Compatibility) and uses the Look-dev painterly light model.

## Multiplayer
- Host spawns a Player per peer on `Net.peer_ready(id)` (incl. itself) with `{peer_id, name, appearance, position}`; node name
  = peer id; authority = owning peer. Disconnect → host frees the node → despawned everywhere.
- `MultiplayerSynchronizer` "Sync": `net_pos, net_yaw, net_speed, net_air` (always, 20 Hz) + `net_appearance` (on change).
  Visibility filter = host's list of world-ready peers (pushed to ready peers by RPC), so nothing is sent before a peer's
  world (and our spawner) exists; late joiners receive everyone.
- Remote players are drawn 0.11 s in the past and interpolated between received states (even speed, short coast on a late
  packet, snap if > 6 m); their gait blend and lean use the same smoothed values as the local player. Actions / swings / sit / appearance go by reliable RPC.
- The owning client moves itself to `GameState.last_position` after spawning (if on land), so saved positions work for clients.

## v2 humanoid rig (Charart's Dreamlight-style bodies) — default when present
- Detection: `assets/custom/characters/v2/body/slim.glb` + `src/player/retarget/kaykit_v2.res` exist →
  `CharacterModel.rig_kind = "humanoid"` (force the KayKit fallback in tests with `CharacterModel.force_rig = "kaykit"`).
- Skeleton = copy of the v2 body's `Rig/Skeleton3D` (SkeletonProfileHumanoid names, T-pose, +Z). Builds `slim/sturdy/elder/child`
  share bone names: changing `appearance.body` swaps the rests and sets `Skeleton3D.motion_scale` = build hips / slim hips.
- Animations: `kaykit_v2.res` = the 76 KayKit clips baked onto v2 by `src/player/retarget/bake_kaykit_v2.gd`
  (global-rotation delta retarget from KayKit's T-pose, hips offset × hip-height ratio, relaxed finger curl, arms lowered
  22° in the rest frame for adult proportions). Re-run after a rig change:
  `tools/godot.sh --headless -s res://src/player/retarget/bake_kaykit_v2.gd`. Extra libraries whose tracks use humanoid
  bone names (Animation's re-baked `hv_anims.res`) are added on top; KayKit-track libraries are skipped on v2.
- Foot locking: `natural_speed(clip)` measures each locomotion clip's ground speed on the current build (planted-foot
  stride); Player scales playback = speed / natural speed (walk ≈1.6 m/s, run ≈3.5 m/s on slim; run plays ×1.47 at 5.2 m/s).
- Hand socket: `RightHandSlot` if the rig has it, else a palm socket on `RightHand` (0.8 × hand→MiddleProximal, 2.2 cm toward
  the palm, X = fingers, Z = back of hand = KayKit handslot frame) so GRIPS carry over; tools scaled ×0.68 (made for 2.35 m KayKit).
- Parts: `v2/<slot>/<id>.glb` (hair, top, bottom→legs, shoes, hat, acc) → ids `ca_<id>`; per-build variants in
  `v2/<slot>/<build>/<id>.glb`. Recolour by material role (`skin, hair, eye, primary, secondary`, `.001` suffixes ok,
  `fixed_*` untouched) on a per-instance copy of the part's own material (vertex colours × role colour).
- `get_options()` on v2: body, hair, top, legs (bottoms), shoes/hat/acc (+none); colours skin, hair, eye, top + trim,
  bottoms + trim, shoes, hat, accessory. Player framing from the head bone: camera pivot head+0.12, tag head+0.55, capsule.
- Earlier KayKit→humanoid import experiment (`kaykit_bonemap.tres`) is kept as the bone map the bake uses.

## Known gaps
- Hair is part of the KayKit head meshes (no separate hair styles beyond the five heads).
- Charart parts: wired via `get_options()` (ids `ca_<file>`, body ≠ classic = storybook mode) + catalogue hides/variants;
  labels still come from file names (catalogue labels TODO). UI must call `CharacterModel.get_options()` instead of reading
  the OPTIONS constant to see them.
- v2 uses retargeted KayKit clips until Animation's native hv re-bake lands: tool swings read less crisply on adult
  proportions (axe strikes at hip height, watering can held low); the hv clips replace them automatically.
- v2 eye meshes have no `blink` blend shape yet (blinks are wired; they start working when Charart adds the shape).
