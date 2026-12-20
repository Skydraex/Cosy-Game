# Player team — `src/player/`

| file | what |
|---|---|
| `player_manager.gd` | Entry point → node `Players` under WorldRoot. MultiplayerSpawner + spawn/despawn + sync visibility. |
| `player.gd` | `class_name Player` (CharacterBody3D): controller, actions, tool swings, interaction, emotes, net sync. |
| `player_camera.gd` | `class_name PlayerCamera`: orbit camera on a SpringArm3D, mouse capture rules, zoom, kick, interiors. |
| `character_model.gd` | `class_name CharacterModel` (Node3D): mix-and-match KayKit outfit on one skeleton, recolour, AnimationTree, held items, secondary motion, trail. Usable standalone (UI previews, NPCs). |
| `character_life.gd` | SkeletonModifier3D: idle breathing, look-around, head look-at. Added by CharacterModel. |
| `recolor*.gdshader*` | Palette-cell recolour shader on the KayKit atlases + the Look-dev painterly light model. |

Tests: `tests/player_lineup.tscn` (6 random outfits; `-- --shot=/tmp/x.png [--loco] [--back] [--seed=N]`),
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
- signals: `action_ended`, `tool_impact(kind, pos)`, `footstep(pos, sprinting)` (every stride, all peers — for Audio)
- Controls: WASD camera-relative, Shift sprint, Space jump, E / LMB interact, LMB with no focus → `Events.use_item`,
  1–9 and mouse wheel → `Inventory.select`, Ctrl+wheel zoom, Alt frees the cursor, first click recaptures it.
- Water: wades at half speed in shallow water, can't walk into deep water (> 0.9 m below `Layout.WATER_Y`).
- Never falls through terrain (clamped to `World.height_at`), respawns at `Layout.SPAWN` if below -60.
- Local player carries a soft warm `NightGlow` OmniLight that fades in with `World.night_factor()`.

## PlayerCamera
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

### Animation mapping
Locomotion BlendSpace1D: 0 `Idle` → 1 `Walking_A` (~2.2 m/s) → 2 `Running_A` (5.2 m/s), time-scaled above that (sprint 8 m/s).
Air: `Jump_Idle` (squash/stretch on take-off and landing, `Jump_Land` when landing still). Actions crossfade 0.18 s through two
alternating slots (so repeated hits restart cleanly). Tool swings: see `Player.SWINGS`. Emotes: `Cheer`, `Sit_Floor_Down/Idle/StandUp`.

### Extra animation libraries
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
- Remote players are smoothed (exponential interpolation, snap if > 6 m). Actions / swings / sit / appearance go by reliable RPC.
- The owning client moves itself to `GameState.last_position` after spawning (if on land), so saved positions work for clients.

## Humanoid rig (new Disney-style body) — retargeting
- `src/player/retarget/kaykit_bonemap.tres`: BoneMap KayKit → `SkeletonProfileHumanoid` (root, hips, spine, chest, head,
  upperarm/lowerarm/hand, upperleg/lowerleg/foot/toes; wrist/handslot/IK bones are leftovers).
- `src/player/retarget/kaykit_anims.glb` (+ `.import`): a copy of Knight.glb imported with Godot's retargeter
  (bone map, rename bones, unique skeleton `GeneralSkeleton`, rest fixer: overwrite axis, normalize position tracks,
  remove unmapped tracks). Result: all 76 KayKit clips with tracks `%GeneralSkeleton:<HumanoidBone>`.
- CharacterModel picks the rig at creation: if a Charart body GLB whose skeleton has a `Hips` bone exists in
  `assets/custom/characters/body/`, `rig_kind = "humanoid"`: skeleton copied from that body (named `GeneralSkeleton`,
  unique), the retargeted KayKit library + any extra library whose tracks start with `%` (Animation's re-baked hv),
  sockets `RightHandSlot` → `handslot.r` → `RightHand` (+ `HUMANOID_HAND_OFFSET`), life layer on `Head`/`Chest`,
  upper-body filter built from the humanoid bone names, only `ca_` parts. Otherwise the KayKit rig (fallback).
- Player adapts framing to the rig: camera pivot = head height + 0.12, name tag = head + 0.55, capsule from head height.
- New body import settings to use (Charart): bone_map = identity SkeletonProfileHumanoid, rename bones, unique node
  `GeneralSkeleton`, rest fixer as above. Agreed rig spec: team/inbox/charart.md "[from player] new humanoid rig".
- Test without the new body: `CharacterModel.humanoid_body_override = CharacterModel.RETARGET_GLB` (mock), e.g.
  `tests/player_lineup.tscn -- --humanoid` and `tests/player_sandbox.tscn -- --humanoid --steps=res://tests/player_sb_rig.gd`.
  (The mock's skins still use KayKit bind names; they are renamed at attach time — the mock prints harmless skin-bind
  errors while the import is instanced.)

## Known gaps
- Hair is part of the KayKit head meshes (no separate hair styles beyond the five heads).
- Charart parts: wired via `get_options()` (ids `ca_<file>`, body ≠ classic = storybook mode) + catalogue hides/variants;
  labels still come from file names (catalogue labels TODO). UI must call `CharacterModel.get_options()` instead of reading
  the OPTIONS constant to see them.
- Humanoid mode can only be fully judged once Charart's new body exists (foot sliding / grips verified on the mock only).
