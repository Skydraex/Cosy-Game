# Movement brief — "fluid, like Palia / Dreamlight Valley" (playtest P6)

Owner, after build v0.1: *"moving around with my playable character seems way too bouncy… I'm looking for something more
like Palia's movement… make it a bit more fluid."* This page is the target feel, what was wrong, and where every number
lives. Sources are public descriptions only (reviews, guides, engine docs); no game files were looked at.

## 1. What the reference games do (public sources)
- **Palia** — a player review calls running, jumping, gliding and climbing fun, smooth and natural, and notes the camera
  stays close behind the character (close enough that some players adjust it).
  (metaphorsandmoonlight.com/game-review-palia-by-singularity-6)
- **Dreamlight Valley** — one steady travel pace with no sprint button; the only speed-up is the "Well Fed" state, which
  also unlocks a glide. Movement is a constant, calm pace, never a burst.
  (progameguides.com/disney-dreamlight-valley/how-to-run-faster-in-disney-dreamlight-valley)
- **Game-feel writing** (gamedeveloper.com "Game Feel Tips III: More on Smooth Movement") — instant speed changes feel
  weightless and bad, especially on direction changes; steep but not instant acceleration with firm friction feels
  responsive; low acceleration with firm friction gives slow starts and clean stops; "floaty" comes from tuning, not ratio.
- **Godot** — physics runs at a fixed tick; anything drawn straight from tick positions judders against a camera that is
  smoothed per frame. Either turn on physics interpolation (Project Settings ▸ Physics ▸ Common) or interpolate the
  visual yourself between ticks. (Godot docs "Physics interpolation"; forum "Jitter Free Camera – 3D Guide")

## 2. Target feel (what we tune to)
| Aspect | Target |
|---|---|
| Pace | You jog by default at one consistent speed (4.8 m/s). Sprint is modest (+35 %, 6.5 m/s), same gait, slightly quicker. |
| Start / stop | Quick response, eased arrival: full speed in about 0.3 s, stop in about half a metre. No instant snap, no ice. |
| Turning | The body turns smoothly (never snaps), carries a short arc at speed and leans a few degrees into the turn. |
| Body | Grounded: hips stay level (a few cm of travel at most), head glides. No squash-and-stretch on the whole body. |
| Feet | Planted: gait playback follows ground speed, so the stance foot does not slide. |
| Blends | Idle ↔ walk ↔ run cross-blend over about a quarter of a second; air / action crossfades 0.22 s. |
| Jump | Low soft hop (about 0.85 m), slightly heavier on the way down, about 0.55 s in the air, lands and carries on at once. |
| Steps / slopes | Small ledges are climbed without a visible pop; slopes are followed at constant speed. |
| Camera | Follows closely with a little lag; height is smoothed separately so it never bobs; a jump barely moves it; pulls in quickly when blocked and eases back out. |
| Poses | Sitting / lying: any move input first plays the get-up; the body never travels in the pose. |
| Co-op | Other players look exactly as smooth: positions are interpolated between received states, gait from a smoothed speed. |
| Safety | Never trapped: deep water puts you back on the nearest shore (until swimming ships), Unstuck in the Esc menu. |

## 3. What made v0.1 "bouncy" (diagnosis)
1. **Locomotion clips with huge hip travel.** The walk / run were the KayKit chibi clips retargeted onto the 1.74 m body.
   The hips offset was scaled by the hip-height ratio (×2.4): the run moved the hips about 25 cm up and down per step, the
   walk 13 cm, and even the idle bobbed 6 cm every second. A natural run is closer to 6–8 cm.
2. **Clips played too fast.** The run clip's natural speed was 3.5 m/s but the player ran at 5.2 (×1.47) and sprinted at
   8.0 (clamped ×1.8, feet sliding): the same bounce, faster.
3. **Elastic squash-and-stretch** of the whole model on every take-off (-10 %) and landing (+16 %) with an elastic rebound.
4. **Tall, floaty jump**: 1.18 m apex, 0.65 s in the air, plus a deep (39 cm) crouch in the landing clip.
5. **Instant speed changes** (32 m/s²) and sprint at 154 % of the run speed.
6. **Camera glued to the tick position**: its height followed every step-up pop and the whole jump arc; the body was drawn
   only at physics ticks (60 Hz) under a per-frame camera.
7. **Step-ups teleported** the body up to 0.45 m in one tick.

## 4. What changed
- `movement_tuning.gd` — **all** numbers in one Resource (below).
- `character_model.gd` — locomotion now uses the Animation team's native `hv/walk_happy` (1.56 m/s) and `hv/jog`
  (4.69 m/s, so the run plays at ×1.02 and sprint at ×1.39); a **hip leveller** (`level_hips`) flattens the vertical hip
  travel of idle / walk / run / landing / tool-swing clips when the libraries load and re-solves both legs with two-bone
  IK so the ankles stay exactly where the animator put them (feet planted, swing clearance kept). Squash is a tiny
  non-elastic cushion. `set_lean(roll, pitch)` tilts the body from the feet.
- `player.gd` — eased acceleration / deceleration, rate-limited smoothed turning with a short arc at speed, lean from turn
  rate and acceleration, low jump with separate up / down gravity, coyote time and jump buffer, eased step-ups, the body
  drawn between physics ticks (`visual_position()`), smoothed gait blend, pose locks (`is_posed()`,
  `move_intent_while_posed`), stand-up lock after sitting, remote players on a snapshot-interpolation buffer,
  water / stuck / fall-out rescue, `unstuck()`, `teleport_to()`, `nearest_standable()`.
- `player_camera.gd` — separate horizontal / vertical follow, near-level during jumps, boom that pulls in fast and eases
  out, default view lowered to shoulder height (pitch -9°, 5.5 m; was -18°, 7.5 m) so buildings read as buildings,
  closer indoors (`set_interior`: 3.4 m).

### Round 2 (22 Dec, after the Art Director's review and the owner's village references)
- **Upright gait.** The native `hv/walk_happy` / `hv/jog` were authored 6–22 cm below standing height (a bent-knee "sneak").
  The leveller now sets the ride height: hips 3 cm (walk) / 5.5 cm (run) under standing height, legs re-solved.
- **Idle.** `hv/idle_stand` is generated at load from the opening pose of `nod` (feet under the hips), arms lowered to 12° from
  vertical, held still; breathing is chest-only. `play("Idle")` (creator preview) uses it too. A hand-made `hv/idle` replaces it
  the moment Animation ships one.
- **Camera default** matches ref_23 / ref_24: pivot at the neck, pitch -8°, 5.0 m, tilted up 4° so the player sits low in the frame
  and buildings rise over them (camera 2.2 m above the ground; v0.1 was 4.1 m up and 7.6 m away).
- **Child / elder builds** ran 25 / 12 cm under the ground: per-build clips carry absolute hip heights but the skeleton scaled them
  again (`motion_scale`). Undone at load (`_unscale_positions`).
- **Swimming** (state only): afloat at the surface in deep water, calm 2.6 m/s stroke with a long glide, no jumping, automatic
  climb-out onto any bank up to 1.35 m above the water. `swim_mode = "auto"` turns it on when `hv/swim_idle` and `hv/swim_forward`
  exist; until then deep water still puts you back on the shore.

## 5. Tunables — `src/player/movement_tuning.gd`
Change the defaults there, or save a copy as `src/player/movement_tuning.tres` and edit it in the inspector.

| Group | Fields |
|---|---|
| Ground | `run_speed` 4.8, `sprint_speed` 6.5, `wade_factor`, `accel` / `accel_ease`, `decel` / `decel_ease`, `air_control`, `turn_sharpness`, `turn_max_deg`, `strafe_slip` |
| Lean | `lean_turn_deg` 7, `lean_turn_gain`, `lean_accel_deg` 3, `lean_sharpness` |
| Jump | `jump_height` 0.85, `gravity_up` 21, `gravity_down` 27, `max_fall_speed`, `coyote_time`, `jump_buffer`, `takeoff_stretch` 0, `land_squash` 0.035, `land_settle_time`, `air_pose_delay` |
| Steps | `step_height`, `floor_snap`, `floor_max_angle_deg`, `step_smooth_time` |
| Swimming | `swim_mode` ("auto" / "on" / "off"), `swim_speed` 2.6, `swim_sprint_speed`, `swim_accel`, `swim_ease`, `swim_float_depth` 1.25, `swim_climb_height` |
| Animation | `idle_clips`, `idle_pose_from`, `idle_arm_angle_deg`, `hips_drop_walk` 3 cm, `hips_drop_run` 5.5 cm, `walk_clips`, `run_clips`, `hips_keep_walk/run/idle/land/swing`, `hips_max_travel` 3.5 cm, `hips_level`, `gait_scale_min/max`, `blend_sharpness`, `xfade`, `idle_breath` |
| Camera | `cam_default_pitch_deg` -8, `cam_default_zoom` 5.0, `cam_pivot_below_head`, `cam_tilt_up_deg` 4, `cam_follow`, `cam_follow_vertical`, `cam_air_follow`, `cam_air_band`, `cam_zoom_sharpness`, `cam_collide_in/out`, `cam_kick_scale` |
| Co-op | `net_delay` 0.11 s, `net_extrapolate`, `net_snap_distance` |
| Safety | `deep_water`, `rescue_fade`, `stuck_seconds`, `fall_out_y` |

"More bounce" for taste: raise `hips_keep_walk/run` and `hips_max_travel`. "Snappier": raise `accel` / `decel`.
"Higher jump": `jump_height`.

## 6. How it is checked
`tests/movement_feel.tscn` drives a local Player with real input actions (walk → run over a step → turn → jump → land →
stop), measures hip / head / camera travel, speeds, jump apex and air time, lean and stop distance, then pose locks,
water rescue, Unstuck, boxed-in rescue, fall-out and remote-player smoothness; it prints PASS / FAIL lines.
`tests/movement_world_steps.gd` does the camera before / after frames and the lake rescue in the real world.

## 7. Next (not in this pass)
- Swim clips from Animation (`swim_idle`, `swim_forward`, later `swim_climb_out`) switch swimming on; ripples through the Water
  team's `set_disturbance`; then the shore rescue only remains as the stuck-safety net.
- Runtime foot IK on steps and slopes (a foot plants on the step instead of the body gliding up it).
- Hand-made `hv/idle` with a weight shift; jog arms closer to the body (requested from Animation).
- Footsteps from the clips' `step_l` / `step_r` events instead of the stride timer.
- A softer authored walk / jog from Animation (the leveller then only trims).
