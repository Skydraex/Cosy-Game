extends Resource
## ONE place for every movement / camera / animation-feel number (see MOVEMENT_BRIEF.md).
## Used through `const MT := preload("res://src/player/movement_tuning.gd")` + `MT.current()` (no class_name on purpose:
## nothing depends on the class cache). To try other values without touching code, save a copy of this resource as
## `res://src/player/movement_tuning.tres`: it is picked up at start.

# ------------------------------------------------------------------ ground movement
@export_group("Ground")
## Default pace: an easy jog (you run by default, like Palia).
@export var run_speed := 4.8
## Modest sprint (about +35 %), never a different "mode".
@export var sprint_speed := 6.5
## SPEC v31: no stamina bar. After a long unbroken sprint the pace eases back to the jog by itself; a short rest restores it.
## Full sprint for this long (s) ...
@export var sprint_full_seconds := 13.0
## ... then blends down to run_speed over this long (s) ...
@export var sprint_ease_seconds := 3.0
## ... and stopping, walking or jogging (not sprinting) for this long restores a full sprint from fully eased (s).
@export var sprint_recover_seconds := 3.5
@export var wade_factor := 0.55
## Speed-up: quick start, soft arrival at full speed. Top rate (m/s²) and how sharply the last bit eases in (1/s).
@export var accel := 22.0
@export var accel_ease := 9.0
## Slow-down: a short glide to a stop (about half a metre from a run), no hard stop and no ice.
@export var decel := 26.0
@export var decel_ease := 14.0
## Share of ground control you keep in the air.
@export var air_control := 0.35
## Body turn smoothing (1/s) and the fastest it may spin (deg/s).
@export var turn_sharpness := 10.0
@export var turn_max_deg := 620.0
## How much the travel direction may run ahead of the body while turning (0 = always moves where the body faces).
@export var strafe_slip := 0.35

# ------------------------------------------------------------------ lean (body tilts into turns / acceleration)
@export_group("Lean")
@export var lean_turn_deg := 7.0          # max roll into a turn at run speed
@export var lean_turn_gain := 0.03        # roll degrees per (deg/s of turning × speed fraction)
@export var lean_accel_deg := 3.0         # max forward / back pitch from speeding up / braking
@export var lean_sharpness := 7.0

# ------------------------------------------------------------------ jump
@export_group("Jump")
## Low, soft hop: apex height in metres and gravity going up / coming down (heavier fall = quick settle).
@export var jump_height := 0.85
@export var gravity_up := 21.0
@export var gravity_down := 27.0
@export var max_fall_speed := 30.0
## Forgiveness: jump still works this long after leaving a ledge / this long before touching down.
@export var coyote_time := 0.10
@export var jump_buffer := 0.12
## Squash & stretch on take-off / landing (0 = none). Kept tiny and never elastic: no pogo.
@export var takeoff_stretch := 0.0
@export var land_squash := 0.035
@export var land_settle_time := 0.16
## A fall shorter than this never shows the air pose or a landing (kerbs, slopes, steps).
@export var air_pose_delay := 0.16

# ------------------------------------------------------------------ steps / slopes
@export_group("Steps")
@export var step_height := 0.42
@export var floor_snap := 0.5
@export var floor_max_angle_deg := 50.0
## Step-ups and small ground pops are hidden by easing the visible body (and camera) over this time.
@export var step_smooth_time := 0.14

# ------------------------------------------------------------------ animation
@export_group("Animation")
## Locomotion clips, first that exists wins (hv = Animation team's native clips, then retargeted KayKit).
## Standing idle. "hv/idle_stand" is generated at load: the neutral standing pose that opens the clip named in
## idle_pose_from, held still (breathing is added on the chest only; no vertical bob: playtest P3 / P17).
@export var idle_clips: PackedStringArray = ["hv/idle", "hv/idle_stand", "Idle"]
@export var idle_pose_from := "nod"
## The generated idle lowers the arms to this angle from vertical (relaxed at the sides, not held out).
@export var idle_arm_angle_deg := 12.0
@export var walk_clips: PackedStringArray = ["hv/walk_happy", "Walking_A"]
@export var run_clips: PackedStringArray = ["hv/jog", "Running_A"]
## Vertical hip travel kept from the authored clip (1 = as authored). Legs are re-solved so the feet stay planted.
@export var hips_keep_walk := 0.35
@export var hips_keep_run := 0.30
@export var hips_keep_idle := 0.25
@export var hips_keep_land := 0.40
@export var hips_keep_swing := 0.65       # tool swings: keep anticipation / follow-through, lose the pogo
## Hard cap (metres, on the slim build) on the vertical hip travel of walk / run after the scaling above.
@export var hips_max_travel := 0.035
## Where the levelled hips sit between the lowest (0) and highest (1) point of the authored cycle. High = upright,
## legs fairly straight at contact (a glide); low = a crouched, bent-knee gait.
@export var hips_level := 0.8
## Walk / run: how far below the standing (rest) height the levelled hips ride. Small = upright with long legs;
## large = a crouched, bent-knee gait (the authored hv walk sat 6 to 22 cm low, which read as sneaking).
@export var hips_drop_walk := 0.03
@export var hips_drop_run := 0.055
## Gait playback follows ground speed (feet do not slide) within these limits.
@export var gait_scale_min := 0.7
@export var gait_scale_max := 1.45
## Idle ↔ walk ↔ run blend follows speed with this smoothing (1/s) — the blend time between gaits.
@export var blend_sharpness := 9.0
## Crossfade between locomotion, air and action clips (seconds).
@export var xfade := 0.22
## Head / chest breathing amount while idle (1 = old value).
@export var idle_breath := 0.5

# ------------------------------------------------------------------ camera
@export_group("Camera")
## Follow lag: sideways / forward and vertical are smoothed separately (vertical is slower, so no bobbing).
## Default view (ENV_BRIEF 2.1, owner refs 23 / 24): close behind at shoulder height, nearly level, so buildings tower.
## The orbit pivot sits this far below the head bone; the camera is tilted up a little so the player sits low in frame.
@export var cam_pivot_below_head := 0.12
@export var cam_default_pitch_deg := -8.0
@export var cam_default_zoom := 5.0
@export var cam_tilt_up_deg := 4.0
@export var cam_follow := 16.0
@export var cam_follow_vertical := 6.0
## While airborne the camera barely follows height (a jump does not bounce the view) unless you leave this band (m).
@export var cam_air_follow := 1.2
@export var cam_air_band := 1.4
@export var cam_zoom_sharpness := 9.0
## Camera pulls in fast when something blocks it and eases back out slowly.
@export var cam_collide_in := 30.0
@export var cam_collide_out := 5.0
@export var cam_kick_scale := 0.6         # tool-impact punch (1 = old)

# ------------------------------------------------------------------ co-op
@export_group("Co-op")
## Remote players are drawn this far in the past and interpolated between received states (seconds).
@export var net_delay := 0.11
## How long a remote player may coast on its last velocity when a packet is late.
@export var net_extrapolate := 0.15
@export var net_snap_distance := 6.0

# ------------------------------------------------------------------ swimming
@export_group("Swimming")
## "auto" = swim once the swim clips exist (hv/swim_idle, hv/swim_forward); "on" / "off" force it. While it is off,
## deep water puts you back on the nearest shore.
@export var swim_mode := "auto"
@export var swim_speed := 2.6
@export var swim_sprint_speed := 3.4
@export var swim_accel := 6.0
@export var swim_ease := 3.0
## How far below the surface the feet float (the water line sits at the upper chest of a 1.74 m body).
@export var swim_float_depth := 1.25
## Highest bank (above the feet while afloat) you can climb out onto by swimming against it.
@export var swim_climb_height := 2.6

# ------------------------------------------------------------------ water / safety
@export_group("Safety")
## Deeper than this below the water surface counts as deep water (no swimming yet: you are put back on the shore).
@export var deep_water := 0.9
@export var rescue_fade := 0.28
## Automatic rescue when you cannot move at all for this long while trying to (stuck in geometry).
@export var stuck_seconds := 3.5
@export var fall_out_y := -40.0

static var _current: Resource = null

## The shared tuning (res:// or user:// override if present, else the defaults above).
static func current() -> Resource:
	if _current == null:
		for p in ["res://src/player/movement_tuning.tres"]:
			if ResourceLoader.exists(p):
				var r = load(p)
				if r is Resource and "run_speed" in r:
					_current = r
					break
		if _current == null:
			_current = (load("res://src/player/movement_tuning.gd") as GDScript).new()
	return _current

func jump_velocity() -> float:
	return sqrt(2.0 * gravity_up * jump_height)
