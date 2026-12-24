# Hearthvale custom animations (Animation team)

**Current rig: Character art's v2 humanoid** (`assets/custom/characters/v2/body/*.glb`, SkeletonProfileHumanoid names,
58 joints, `LeftHandSlot`/`RightHandSlot`). Tracks address **`%GeneralSkeleton:<Bone>`** (CharacterModel's unique-name
skeleton). Clips are baked natively per body build (no runtime retarget needed):

| file | library | body |
|---|---|---|
| `hv_anims.res` (+ `hv_anims.json`) | `hv` | **slim** (default, 1.86 m) |
| `builds/hv_sturdy_anims.res` | load as `hv` for sturdy (1.88 m) | sturdy |
| `builds/hv_elder_anims.res` | load as `hv` for elder (1.74 m) | elder |
| `builds/hv_child_anims.res` | load as `hv` for child (1.33 m, Pip) | child |
| `hv_kaykit_anims.res` (+ `.json`) | `hv_kaykit` | **old KayKit fallback** (tracks `Rig/Skeleton3D:<bone>`) until Player switches over |

`builds/` is a subfolder so CharacterModel's auto-loader doesn't pick the per-build files up as extra libraries; pick the
file matching the body build and register it as `hv` (same clip names, same sidecar — impacts/events are identical per build;
only `speed` differs, see each `builds/*.json`). Hips carry position tracks (absolute heights: per-build files matter for
seats/bed/child height). 49 clips + 5 fishing aliases. Hands have finger poses; `Jaw` opens on yawn/laugh/eat/drink/wow.

KayKit fallback tracks: `Rig/Skeleton3D:<bone>`, 23 deform bones; humanoid: all 58 joints (incl. fingers, Jaw, eyes at rest); position tracks for Root/Hips,
30 fps baked, linear. `loop_mode` is set (LOOP_LINEAR for loops). Loops are whole frames with last frame == first.
No root motion (all in place).

## Conventions
- **Held tools** sit in `handslot.r` with `CharacterModel.GRIPS` positions and **rot (0,180,0) for axe, pickaxe, hoe,
  hammer, watering_can** (rod/net (0,0,0)) — Player team has applied this. 2H clips (axe 2H, pickaxe, hoe, rod) put the
  left hand on the shaft by IK; it slides along the handle where needed.
- Swing targets (character faces -Z in Godot / forward):
  axe 2H: horizontal chop at ~0.8 m height, blade ~1.2 m in front · axe 1H: diagonal chop, ~0.85 m ·
  pickaxe: rock top 0–0.6 m, ~1 m in front · hoe: blade into the soil ~1 m in front, then dragged back ·
  hammer: waist height ~0.6 m in front · net: sweep right→left at ~0.8 m, ends ~1.3 m in front ·
  water: spout sweeps right→left over ~1.2 m in front between `pour_start` and `pour_end`.
- **impact** = the frame the tool connects (fire `tool_impact`, hit-stop, chips/sparks, SFX there).
  Fishing: `fish_cast` releases the line at `release`; `fish_catch` lifts the fish out at `fish_out`.
- **Locomotion** clips are in-place cycles; `speed` = natural ground speed. Play with
  `speed_scale = velocity / speed` (they are springy enough to be sped up 2x). Events `step_l`/`step_r` = heel strikes.
- **Seats** (`sit_bench_*`): same placement as KayKit `Sit_Chair_*` — stand in front of the seat with your back to it;
  seat height 0.5 m (KayKit chairs/stools). Chibi legs dangle and swing.
- **Ground sit** (`sit_ground_*`): same placement as KayKit `Sit_Floor_*`.
- **Bed** (`bed_get_in` → `bed_sleep` loop → `bed_get_out`): stand on the floor beside the bed's long side with your
  **back to the bed** (like sitting on a chair). The sleeper ends lying on their back along the bed, hips **0.80 m behind**
  the start point, hips lie at **0.81 m** on every build (mattress top 0.65 m on the new furniture; KayKit beds 0.55 m need the model raised), **head towards the character's left**.
  So: place the player at `bed_side_point`, face away from the bed, with the headboard on the player's left.
- `eat` / `drink` / `fish_show` hold the item in the right hand (Player's fit-to-palm path). `plant_seed` holds the seed bag.
- `craft_bench`: work surface ~0.9 m in front · `cook_stir`: pot rim ~0.75 m, stirring hand circles 0.4 m in front.
- Talk clips (`talk_1..4`, `listen`) are loops that start/end near a neutral stance, so NPCs can cut between them
  with the usual 0.2 s crossfade. `nod`, `talk_laugh` are one-shots.

## Clips
| clip | length s | loop | impact (normalized, sec, frame@30) | events (normalized) | authored with | replaces | notes (speed = slim) |
|---|---|---|---|---|---|---|---|
| `axe_chop_1h` | 0.87 | once | 0.508 (0.44s, f13) | – | axe | 1H_Melee_Attack_Chop | Lighter one-handed diagonal chop (higher tiers / quick hits). Loop per hit. |
| `axe_chop_2h` | 1.07 | once | 0.525 (0.56s, f17) | – | axe | 1H_Melee_Attack_Chop | Two-handed horizontal chop into a trunk in front (~0.8 m high, ~1.2 m away). Loop it per hit. |
| `bed_get_in` | 2.40 | once | – | on_bed 0.292 | – | Lie_Down | Sit on the bed edge, swing the legs up and flop onto the pillow. Ends in bed_sleep. |
| `bed_get_out` | 2.20 | once | – | – | – | Lie_StandUp | Reverse of bed_get_in with a stretch: sit up, swing legs down, hop off the bed. |
| `bed_sleep` | 4.40 | loop | – | – | – | Lie_Idle | Loop: asleep on the back, slow breathing, head turned on the pillow. See README for bed placement convention. |
| `cook_stir` | 1.20 | loop | – | – | – | – | Loop: stirring a pot in front (spoon/ladle in the right hand, optional), hand on hip, swaying. |
| `craft_bench` | 3.20 | loop | 0.050 (0.16s, f5) | tap1 0.050, tap2 0.181, tap3 0.312 | – | Interact | Loop at a workbench: three taps, fiddly two-hand twisting, holds it up to inspect. |
| `drink` | 2.30 | once | 0.165 (0.38s, f11) | sip 0.165 | – | – | Mug up, head back, three gulps, refreshed 'ahh!'. |
| `eat` | 2.20 | once | 0.204 (0.45s, f13) | bite 0.204 | – | Use_Item | Lift the food, chomp, happy chewing wiggle, 'mmm!' tummy pat with a little heel lift. |
| `emote_clap` | 0.43 | loop | 0.500 (0.22s, f6) | – | – | – | Loop: one enthusiastic clap per cycle (impact = hands meet). |
| `emote_dance` | 1.60 | loop | – | beat 0.000 | – | – | Loop: bouncy 4-beat happy dance (100 bpm-ish): fist up, jazz arms, other fist, spirit fingers. |
| `emote_laugh` | 2.07 | once | – | slap 0.610 | – | – | Big belly laugh: rocks back holding the tummy with quick chuckles, then knee slaps. |
| `emote_shrug` | 1.50 | once | – | – | – | – | Dip, then palms-up shrug with a head tilt, hold, relax. |
| `emote_think` | 3.20 | loop | – | – | – | – | Loop: hand on chin, head tilted, finger taps, eyes drift. |
| `emote_wave` | 1.87 | once | – | – | – | Cheer | Bright friendly wave: dip, hand pops up beside the head, five waves with a bob, hand on hip. |
| `emote_yawn` | 3.40 | once | – | – | – | – | Big stretch-yawn with arms up and head back, then a droopy eye rub. |
| `fish_cast` | 1.20 | once | 0.400 (0.48s, f14) | release 0.400 | fishing_rod | 1H_Ranged_Shoot | Wind the rod back behind the head, whip forward, line released at 'release'; settles into fish_wait. |
| `fish_catch` | 1.10 | once | 0.291 (0.32s, f10) | fish_out 0.291 | fishing_rod | 1H_Ranged_Reload | Dip then yank the rod up over the shoulder, weight rocking onto the back foot (feet planted, v14); fish leaves the water at 'fish_out'. |
| `fish_lift` | 0.55 | once | 0.291 (0.16s, f5) | catch 0.291 | – | – | Catch showcase 1/4: both hands reach out, the fish lands in the palms (dip under its weight), gathered in to the chest. |
| `fish_present` | 0.65 | once | – | pose 0.738 | – | – | Catch showcase 2/4: small dip, then the fish is raised and offered to the camera, proud lean back. Player node turns to the camera meanwhile. |
| `fish_present_hold` | 2.40 | loop | – | – | – | – | Catch showcase 3/4: holding the fish out in both palms, glance down to admire it, back up at the camera. No bounce. |
| `fish_tuck` | 0.60 | once | – | stow 0.500 | – | – | Catch showcase 4/4: lowered to the bag on the right hip, a pat, back to idle. |
| `fish_reel` | 0.50 | loop | – | – | fishing_rod | 1H_Ranged_Reload | Loop: leaning back against the fish, left hand cranks, rod tip twitches. |
| `fish_show` | 2.20 | once | – | pose 0.227 | – | – | Proudly hoists the catch (held model in the right hand) with a happy bounce; ends holding the pose. |
| `fish_wait` | 3.20 | loop | – | – | fishing_rod | 1H_Ranged_Aiming | Loop: patient rod bob, slow breathing, glance at the water. |
| `hammer_tap` | 0.63 | loop | 0.323 (0.20s, f6) | – | hammer | 1H_Melee_Attack_Chop | Looping build/repair taps aimed at waist height ~0.6 m in front; left hand steadies the work. |
| `harvest_pull` | 1.90 | once | 0.526 (1.00s, f30) | pop 0.526 | – | PickUp | Crouch, grab with both hands, two tugs, pops the crop out overhead rising onto the toes (feet stay down, v14), admires it. |
| `hoe_till` | 1.20 | once | 0.417 (0.50s, f15) | pull_end 0.650 | hoe | 2H_Melee_Attack_Chop | Raise, chop the blade into the soil ~1 m in front, drag it back towards the feet, recover. |
| `hug_self_cold` | 1.60 | loop | – | – | – | – | Loop: hugging yourself against the cold/rain, hunched, quick shivers then a still moment. |
| `jog` | 0.53 | loop | – | step_l 0.000, step_r 0.500 | – | Running_A | 4.69 m/s Springy jog with a flight phase and pumping arms (in place). |
| `lean_counter` | 4.00 | loop | – | – | – | – | Loop: leaning on a counter (top at 1.0 m, front edge ~0.45 m ahead), weight on the hands, one heel kicked up, idly looking about. |
| `listen` | 3.60 | loop | – | – | – | – | NPC listen loop: hands clasped, weight shift, small attentive nod. |
| `net_swoop` | 1.27 | once | 0.410 (0.52s, f16) | – | bug_net | 1H_Melee_Attack_Slice_Horizontal | Wind-up to the right, lunge step forward, net sweeps right-to-left and claps down over the bug. |
| `nod` | 1.10 | once | – | – | – | – | Two friendly nods ('yes!'). |
| `pickaxe_strike` | 1.10 | once | 0.527 (0.58s, f17) | – | pickaxe | 2H_Melee_Attack_Chop | Overhead pick strike at a rock in front (ground..0.6 m high), springy bounce-back. Loop per hit. |
| `plant_seed` | 2.40 | once | 0.675 (1.62s, f49) | seed_drop 0.542, pat 0.675, pat2 0.767 | seed_bag | Interact | Crouch, left hand scoops a hole, right drops a seed, two pats, proud little stand. Held: seed bag. |
| `point_sky` | 2.60 | once | – | point 0.238 | – | – | Looks up, points at the sky ('look, a rainbow!'), sweeps the finger, relaxes. |
| `read_book` | 5.00 | loop | – | page_turn 0.680 | – | – | Loop: reading a book held open in the left hand (attach to the LEFT hand socket), turns a page. |
| `sit_bench_down` | 1.00 | once | – | seated 0.550 | – | Sit_Chair_Down | Glance back, reach for the seat, plop down with a bounce. Ends in sit_bench_idle. |
| `sit_bench_idle` | 4.80 | loop | – | – | – | Sit_Chair_Idle | Loop: seated on a bench/chair (seat 0.5 m, same placement as Sit_Chair_Idle), legs swinging, hands on the seat, looking around. |
| `sit_bench_up` | 0.80 | once | – | – | – | Sit_Chair_StandUp | Lean, push off the seat, hop up to standing. |
| `sit_ground_down` | 1.10 | once | – | seated 0.564 | – | Sit_Floor_Down | Squat and plop onto the ground; ends in sit_ground_idle. |
| `sit_ground_idle` | 5.00 | loop | – | – | – | Sit_Floor_Idle | Loop: sitting on the grass leaning back on the hands, toes wiggling, gazing about. |
| `sit_ground_up` | 1.10 | once | – | – | – | Sit_Floor_StandUp | Rock forward onto the hands and pop back up. |
| `sweep` | 1.40 | loop | – | – | – | – | Loop: sweeping with a broom held in both hands (right hand on top, broom head on the ground ~0.9 m in front), swishing right-to-left. Attach the broom like a tool (origin at the top grip). |
| `talk_1` | 2.80 | loop | – | – | – | – | NPC talk loop: explaining with open-palm offers. |
| `talk_2` | 2.60 | loop | – | – | – | – | NPC talk loop: animated storytelling, 'it was THIS big!'. |
| `talk_3` | 3.00 | loop | – | – | – | – | NPC talk loop: points off to the side, then turns back to you. |
| `talk_4` | 2.80 | loop | – | – | – | – | NPC talk loop: hands on hips, sassy head bobs, a hand flick for emphasis. |
| `talk_laugh` | 1.70 | once | – | – | – | – | Giggle behind a hand with shaking shoulders. |
| `walk_carry` | 0.90 | loop | – | step_l 0.000, step_r 0.500 | – | – | 1.17 m/s Carrying something in both hands in front of the chest (attach the item between the palms / chest). |
| `walk_happy` | 0.83 | loop | – | step_l 0.000, step_r 0.500 | – | Walking_A | 1.56 m/s Bouncy happy walk (in place). Natural ground speed in 'speed'. |
| `water_pour` | 1.80 | once | 0.289 (0.52s, f16) | pour_start 0.289, pour_end 0.722 | watering_can | Use_Item | Lift, tilt and sweep the spout right-to-left over the tile(s) in front, tip back. |

Aliases (same Animation resource, for the Fishing team's lookup): `Fishing_Cast`→`fish_cast`, `Fishing_Idle`→`fish_wait`,
`Fishing_Reel`→`fish_reel`, `Fishing_Land`→`fish_catch`, `Fishing_Show`→`fish_show`.

## How they're made (tools/anim/, Animation team)
- `tools/anim/hvanim/` — Python (bpy 4.2 headless) authoring toolkit: pose keys in character space
  (`P(right, fwd, up)`, `R(fwd, side, turn)`), IK hand targets (`Hand`, `Tool(pos, shaft, blade)`, `OnTool` for the
  second hand), IK feet, our own curve engine (Catmull-Rom arcs + per-segment easing `in/out/inout/back/hold`, stop keys
  for pose-to-pose holds, per-channel overlap delays: hips lead, chest/head drag behind), baked to per-frame FK.
- `tools/anim/hvanim/clips/*.py` — the clip definitions (tools_swing, farm, fishing, locomotion, emotes, social).
- Rebuild: `source /home/claude/tools/bpyenv/bin/activate && python tools/anim/build.py` (→ `tools/anim/baked/*.json`),
  then `tools/godot.sh --headless -s res://tools/anim/make_library.gd` (→ `hv_anims.res` + `.json`).
- Preview: `python tools/anim/build.py <clip> --preview [--frames=8 --view=front34|side|front --views=side]` renders a
  Cycles contact sheet (with the Art team's tool GLB in the hand, impact frame marked red) to `/tmp/hvprev/<clip>.png`.
- Godot check: `tests/anim_lineup.tscn -- --shot=/tmp/a.png --clips=axe_chop_2h@0.53,pickaxe_strike@0.5 --held=axe,pickaxe`.

## Humanoid re-bake pipeline (how the v2 libraries are made)
The clip definitions are rig-independent. `tools/anim/hvanim/profiles.py` maps the KayKit "logical" bones onto Godot
`SkeletonProfileHumanoid` names (Chest→Chest+UpperChest, head→Neck+Head, wrist→Hand, fingers), and
`hvanim/remap.py` re-fits every target to the new proportions: hands/tools relative to the *posed* shoulder (hips+spine+chest
rotation) × arm-length ratio; face contacts (`Hand(face=True)`: mouth, chin, eye rub) relative to the head × head size;
world surfaces (`Hand(world=True)`: seat, counter) stay put; strides × leg length, hops gentler; seated keys
(`_seated`: bench, ground, bed) keep absolute furniture heights. IK poles are auto-calibrated per rig.
- **Fingers**: when the rig has finger bones every clip gets hand shapes (`engine.HANDS`: relaxed, fist, hold, point,
  open, flat, cup): automatic fist on tool handles (both hands on 2H tools), `point` in talk_3/point_sky, open waves and
  shrugs, flat palms on seats/clap, cupped book/listen, "hold" for food/mugs/fish/seed bag.
- **Held-item socket**: the v2 rig's `RightHandSlot`/`LeftHandSlot` bones (fallback if a rig lacks them: on `RightHand`, palm centre =
  0.45 × hand length along the fingers and 0.022 m towards the palm; basis X = finger direction (left hand: −finger),
  Z = back of hand, Y = Z × X. Same semantics as KayKit `handslot.r`), so the current GRIPS (incl. 180° rotations) still apply.
- Re-bake: `HV_RIG=humanoid HV_RIG_GLB=/abs/path/body.glb python tools/anim/build.py` → `tools/anim/baked_humanoid/`,
  then `tools/godot.sh --headless -s res://tools/anim/make_library.gd -- --src=res://tools/anim/baked_humanoid/
  --out=res://assets/custom/animations/hv_anims.res` (the JSON carries rest poses, bone names, skeleton path
  `HV_SKEL_PATH`). Verified end-to-end on a 1.82 m stand-in (`tools/anim/testrig/`, output in `tools/anim/out/`).
- Blinks: recommended procedurally in Player (random timer on the `Eyes` `blink` blend shape); clips don't key eyes yet.

## Added 22 Dec (Skill-feel as animator)
| clip | length s | loop | notes |
|---|---|---|---|
| `idle` | 5.0 | loop | Hand-made standing idle: feet under the hips, relaxed hanging arms, slow weight shift. Hips height is constant (no bob). Picked by `MovementTuning.idle_clips`. |
| `swim_idle` | 2.4 | loop | Treading water upright, sculling arms, gentle kick. Player floats the feet `swim_float_depth` below the surface (scaled per build). |
| `swim_forward` | 1.6 | loop | Calm breaststroke: glide, out-sweep, in-sweep, kick (event `kick`). About 2.6 m/s. |
| `sit_table_idle` | 6.0 | loop | Seat 0.46 m, table top 0.76 m, forearms on the top (world-fixed hands), feet under the chair. Placement as `sit_bench_idle`. |
`jog` and `walk_happy` have new arms (relaxed open hands, soft elbows, swing from the shoulder with a small lag); `axe_chop_2h` winds up
over the right shoulder; `pickaxe_strike` hits at about 0.85 m. Pose coordinates in `tools/anim/hvanim/clips` are in the AUTHORING space
(KayKit proportions: a hanging hand is at about 0.61, shoulders at 1.15), remapped per rig; world-fixed and seated keys are in metres.
Check any clip on all builds with `tests/anim_build_probe.tscn` (headless; prints hips and head per build).

## Catch showcase clips (DESIGN v14, Skill-feel)
`fish_lift` → `fish_present` → `fish_present_hold` → `fish_tuck`: the fish model is not a held item; the game places it between the
two hand slots each frame (`src/fishing/fishing_showcase.gd`), lying across the body so the camera sees its side. All four keep the
feet planted. Rule for every skill clip since v14: anticipation ≥ 30% of the clip, strike ≤ 0.16 s, feet planted (no hops).

## Known gaps
- Face: only the Jaw is keyed; brows/eyes/blinks are blend shapes → procedural in Player.
- Bed clips assume the KayKit bed height (0.55 m); other beds need the model offset vertically.
- Transitional frames (bed leg swing, ground-sit getting up) have hand targets a little out of reach; poses read fine.

## Animation Polish pass (v0.3, P69): locomotion
New clips (all builds + KayKit): `sprint` (same cycle and phase as `jog`, longer stride, deep lean, pumping arms), `step_turn`
(turning on the spot, 36 degrees per planted step, played backwards for a left turn), `fall` (air loop, replaces KayKit
`Jump_Idle` in the air state), `land_soft` (cushion + settle into `hv/idle` frame 0, replaces `Jump_Land`). `walk_happy`,
`jog`, `walk_carry`: same names, lengths and `step_l`/`step_r` events; the arms no longer pop (hand targets now ride with the
hips' bounce and share its timing: the elbow used to snap 40-75 degrees in one frame), smooth C1 foot curves (no heel slap),
stabilised head (it cancels the chest's bob, roll and twist).
Runtime (CharacterModel): walk / jog / sprint / step_turn are seeked to ONE shared stride phase (no leg crossing while
blending clips of different lengths); cadence = real ground speed / the build's measured stride (`stance_speed()`), so the
planted foot travels with the ground; `drive_locomotion(speed, delta)` is the one call for players, villagers and remotes
(`set_locomotion` still works for old callers). `foot_lock.gd` (SkeletonModifier3D) pins planted feet in the world during
locomotion and re-solves the legs. Arm bone rests are re-based on the idle pose so crossfades blend the short way round.
Check: `tools/godot.sh --headless res://tests/anim_quality_test.tscn` (foot slide cm/step, stride match, transition pops,
stop and turn skate, entry/exit distance of every clip). Review clips: `tests/anim_review_shots.tscn` +
`tools/anim/review_webp.py` -> `team/review/anim/`.

## Animation Polish phase 2 (v0.3)
- Bakes: every non-emote clip goes through `hvanim/stable.py` (elbow swivel <= 22 deg/frame; wrist / tool targets and impact frames
  unchanged); jog/sprint wrists low-passed around the cycle. `build.py ... --nostable` bakes the old way.
- `idle` / `walk_happy` / `jog` / `sprint` arms re-posed (AD r94): constants `IDLE_HAND`, `IDLE_HIPS_DZ`, `ARM_UP/ARM_FWD`, `RUN_FWD`
  in locomotion.py. The old hand targets sat inside the v2 arm's reach and held the elbows ~47 deg bent.
- Runtime: blend length into/out of actions follows the pose gap (0.15-0.42 s, <= 60 % of the time to the impact);
  `CharacterModel.react_face("land" | "catch" | "level_up")`; FootLock adapts planted feet to slopes / stairs and re-steps a foot
  (lift + place) instead of sliding it when a stop or turn stretches the lock.
- Blend reference (phase 2b): before every crossfade the arm bones' rests are re-based halfway between the pose being left
  and the clip being entered (Godot slerps each bone away from its rest the short way; a hand 170-179 deg from the rest
  flipped mid-blend - the net-swoop flick). FootLock re-steps one foot at a time once the body is still and pins a stepping
  foot as it sets down. Known list in anim_quality_test is empty.
- `sit_side_down` / `sit_side_idle` / `sit_side_up` (r96): side-saddle floor sit for skirt outfits (Player swaps to them via
  `Wardrobe.drapes()`); legs together folded to her right, placement as `sit_ground_*`; tune in social.py `SIDE_SIT`.
