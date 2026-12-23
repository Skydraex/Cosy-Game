class_name FootstepTracker
extends Node
## Plays footsteps on the actual foot plants of a CharacterModel (Audio team, v0.2.2 / P39).
##
## Reads the two foot bones every frame while the character moves near the camera. A step fires when the
## foot that has not planted yet becomes the lower foot (by a small hysteresis) AND has stopped descending:
## that is the heel strike of the walk and the touch-down of the run, whatever mix of the two the blend tree
## is playing. Feet alternate strictly, so walk/run blend changes can never double a step. Without foot bones
## it falls back to a stride-length timer.
##
##   FootstepTracker.attach(owner_body, model, local, speed_fn)   # speed_fn: Callable -> float m/s (ground)
##
## local = the listener's own character (full level); others (remote players, villagers) are quieter and
## only tracked within TRACK_RANGE of the camera.

signal planted(pos: Vector3, running: bool, foot: int)

const TRACK_RANGE := 16.0        # m from the camera; beyond this nobody's steps are audible anyway
const OTHER_DB := -5.0           # remote players / villagers sit under your own steps
const MIN_GAP := 0.16            # s between two plants (any foot): kills jitter doubles
const HYST := 0.012              # m (per metre of model scale): new foot must be this much lower
const DESCEND_STOP := 0.25       # m/s: the foot counts as planted once it falls slower than this
const MOVE_MIN := 0.5            # m/s ground speed to make steps at all
const RUN_FROM := 3.6            # m/s: steps at or above this use the run set

var body: Node3D
var model: Node3D                # CharacterModel (duck-typed: .skeleton, .rig_kind)
var local := true
var speed_fn: Callable
var volume_db := 0.0
var run_from := RUN_FROM         # ground speed (m/s) from which the run set plays (players: sprint only)
var enabled := true
var log_steps := false           # tests: record every plant in `step_log`
var step_log: Array = []

var _skel: Skeleton3D
var _feet := PackedInt32Array([-1, -1])
var _prev_y := PackedFloat32Array([0.0, 0.0])
var _have_prev := false
var _last_foot := -1
var _last_us := 0                # wall clock of the last plant (delta smoothing can bunch frame deltas)
var _stride := 0.0
var _range_t := 0.0
var _in_range := true

static func attach(owner_body: Node3D, char_model: Node3D, is_local: bool, speed: Callable) -> FootstepTracker:
	var t := FootstepTracker.new()
	t.name = "FootstepTracker"
	t.body = owner_body
	t.model = char_model
	t.local = is_local
	t.speed_fn = speed
	t.volume_db = 0.0 if is_local else OTHER_DB
	owner_body.add_child(t)
	return t

func _process(delta: float) -> void:
	if not enabled or body == null or model == null or not is_instance_valid(model) or not model.is_visible_in_tree():
		_have_prev = false
		return
	if not local:
		_range_t -= delta
		if _range_t <= 0.0:
			_range_t = 0.25
			var cam := get_viewport().get_camera_3d()
			_in_range = cam != null and cam.global_position.distance_to(body.global_position) < TRACK_RANGE
		if not _in_range:
			_have_prev = false
			return
	var spd: float = float(speed_fn.call()) if speed_fn.is_valid() else 0.0
	if spd < MOVE_MIN:
		_have_prev = false
		_last_foot = -1
		_stride = 0.55
		return
	if not _bind():
		_fallback(spd, delta)
		return
	var sx := _skel.global_transform
	# Foot heights in the character's own frame (rotation kept, translation dropped): the body stepping up a kerb or
	# the dais, slopes and the model's visual height smoothing move both feet together and used to read as "the foot
	# stopped descending", playing an early extra step (the 0.18 s plaza gap).
	var y0 := (sx.basis * _skel.get_bone_global_pose(_feet[0]).origin).y
	var y1 := (sx.basis * _skel.get_bone_global_pose(_feet[1]).origin).y
	if not _have_prev:
		_prev_y[0] = y0
		_prev_y[1] = y1
		_have_prev = true
		return
	if y0 == _prev_y[0] and y1 == _prev_y[1]:
		return                       # animation not advanced this frame (LOD stride): nothing new to judge
	var v0 := (y0 - _prev_y[0]) / maxf(delta, 0.001)
	var v1 := (y1 - _prev_y[1]) / maxf(delta, 0.001)
	_prev_y[0] = y0
	_prev_y[1] = y1
	var s := maxf(absf(sx.basis.get_scale().y), 0.2)
	if _last_foot < 0:
		# starting off: the lower foot is the one already standing, so the first step is the other foot
		_last_foot = 0 if y0 < y1 else 1
		return
	var foot := 1 - _last_foot
	var lower := (y0 < y1 - HYST * s) if foot == 0 else (y1 < y0 - HYST * s)
	var vy := v0 if foot == 0 else v1
	if lower and vy > -DESCEND_STOP * s and Time.get_ticks_usec() - _last_us >= int(MIN_GAP * 1e6):
		_plant(foot, spd)

func _plant(foot: int, spd: float) -> void:
	_last_foot = foot
	_last_us = Time.get_ticks_usec()
	var pos: Vector3 = body.global_position
	if _skel and foot >= 0 and _feet[foot] >= 0:
		var fp := (_skel.global_transform * _skel.get_bone_global_pose(_feet[foot])).origin
		pos = Vector3(fp.x, body.global_position.y, fp.z)
	if body.has_method("is_local"):
		local = bool(body.is_local())      # peer ids can arrive after attach()
		volume_db = 0.0 if local else OTHER_DB
	var running := spd >= run_from
	var surf := Audio.footstep_auto(pos, running, volume_db)
	planted.emit(pos, running, foot)
	if log_steps:
		step_log.append({"t": Time.get_ticks_msec(), "foot": foot, "surface": surf, "run": running, "speed": snappedf(spd, 0.01)})

func _fallback(spd: float, delta: float) -> void:
	_stride += spd * delta
	var stride := 0.75 if spd < 3.0 else 1.05     # one step = half a gait cycle
	if _stride >= stride:
		_stride = 0.0
		_plant(1 - _last_foot if _last_foot >= 0 else 0, spd)

func _bind() -> bool:
	var sk: Skeleton3D = model.get("skeleton") as Skeleton3D
	if sk == null or not is_instance_valid(sk) or not sk.is_inside_tree():
		return false
	if sk != _skel:
		_skel = sk
		_have_prev = false
		var hum := String(model.get("rig_kind")) == "humanoid"
		_feet[0] = sk.find_bone("LeftFoot" if hum else "foot.l")
		_feet[1] = sk.find_bone("RightFoot" if hum else "foot.r")
	return _feet[0] >= 0 and _feet[1] >= 0
