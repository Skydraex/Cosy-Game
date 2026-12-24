extends SkeletonModifier3D
## Foot locking (Animation Polish, P69 / v0.3). Runs after the AnimationTree: while a foot is planted (near the ground and
## the lower foot), its ankle is pinned to the spot in the WORLD where it touched down and the leg is re-solved (two-bone
## IK, knee plane kept, foot orientation kept). It removes what the clips alone can't: the last few % of stride/speed
## mismatch, skating while a stop or a turn on the spot blends into the idle, and remote players' speed jitter.
## A lock lets go when the clip lifts the foot, or softly (over `release_time`) when the leg would have to stretch more
## than `max_stretch` - never a pop. CharacterModel sets `locomotion` (locomotion only: off in actions, air, seats, water).
## Humanoid rig only.
## Phase 2: ground adaptation (slopes, stairs, kerbs). Each foot probes the ground under it (one short ray, world layer 1);
## planted feet sit on the real surface and tilt to it (up to `max_tilt_deg`), the hips drop when the lower foot can't reach,
## and the swing foot blends in as it nears the ground. Skipped beyond `adapt_distance` from the camera.

const LEGS := [["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"], ["RightUpperLeg", "RightLowerLeg", "RightFoot"]]
var locomotion := true               # set every frame by CharacterModel (locomotion state only)
var max_stretch := 0.16              # m the locked ankle may sit away from the animated one before it lets go
var release_time := 0.12             # s to blend a lock in / out
var plant_height := 0.035            # m above the foot's standing height that still counts as planted
var step_dt := -1.0                  # tests: fixed step (else real time)
var adapt_ground := true
var ground_mask := 1                 # world, scenery, buildings (Player.collision_mask)
var max_tilt_deg := 25.0
var max_hip_drop := 0.28             # m
var adapt_distance := 30.0           # m from the active camera
var _dy := [0.0, 0.0]                # smoothed vertical correction per foot (m)
var _hip_drop := 0.0
var _normals := [Vector3.UP, Vector3.UP]
## Re-step (phase 2): when a lock would stretch (a stop, a turn on the spot), the foot does not slide back under the body:
## it lifts and steps there in `step_time` (one foot at a time; the other stays planted).
var step_time := 0.2
var step_lift := 0.07
var _step_t := [-1.0, -1.0]
var _step_from := [Vector3.ZERO, Vector3.ZERO]
var _step_land := [Vector3.ZERO, Vector3.ZERO]
var _step_pinned := [false, false]
var _floor_h := [0.0, 0.0]
var _still := 0.0                    # 1 = the body has stopped (step sooner, one foot after the other, never slide)
var still_stretch := 0.08            # m: stretch that triggers a re-step once the body is still (a stop / turn)
var hold_cap := 0.32                 # m: a foot waiting for the other's step holds its spot up to this far          # each ankle's lowest recent height (its planted height in this gait)
## Final ankle positions (world) after this modifier, for tests and footstep tools.
var last_world: Array = [Vector3.ZERO, Vector3.ZERO]
var processed := 0                   # tests: counts modifier passes (last_world is fresh when it moved on)

var _ids: Array = []
var _rest_h := [0.0, 0.0]            # ankle height above the model origin when standing (model space)
var _locked := [false, false]
var _lock := [Vector3.ZERO, Vector3.ZERO]
var _w := [0.0, 0.0]
var _on := 0.0
var _last_us := 0
var _prev_origin := Vector3.INF
var model: Node3D                    # the CharacterModel (ground reference = its origin)

func _setup(sk: Skeleton3D) -> bool:
	_ids.clear()
	for leg in LEGS:
		var ids: Array = []
		for b in leg:
			var i := sk.find_bone(b)
			if i < 0:
				_ids.clear()
				return false
			ids.append(i)
		_ids.append(ids)
	if model == null: return false
	var to_model := model.global_transform.affine_inverse() * sk.global_transform
	for li in 2:
		_rest_h[li] = (to_model * sk.get_bone_global_rest(_ids[li][2]).origin).y
	return true

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or model == null: return
	if _ids.is_empty() and not _setup(sk): return
	processed += 1
	var dt := step_dt
	if dt <= 0.0:
		var now := Time.get_ticks_usec()
		dt = clampf((now - _last_us) / 1000000.0, 0.0, 0.1) if _last_us > 0 else 0.016
		_last_us = now
	var org := model.global_transform.origin
	if _prev_origin != Vector3.INF and org.distance_to(_prev_origin) > 1.5:    # teleport / respawn
		_locked = [false, false]
		_w = [0.0, 0.0]
		_step_t = [-1.0, -1.0]
	var body_speed := 0.0
	if _prev_origin != Vector3.INF and dt > 0.0:
		body_speed = Vector2(org.x - _prev_origin.x, org.z - _prev_origin.z).length() / dt
	_still = lerpf(_still, 1.0 if body_speed < 0.3 else 0.0, 1.0 - exp(-12.0 * dt))
	_prev_origin = org
	_on = move_toward(_on, 1.0 if locomotion else 0.0, dt / maxf(release_time, 0.01))
	var skg := sk.global_transform
	var inv := skg.affine_inverse()
	var mg := model.global_transform
	var heights := [0.0, 0.0]
	var gp: Array = []
	var probe := adapt_ground and _on > 0.01 and _near_camera(org)
	for li in 2:
		var ids: Array = _ids[li]
		var gu := sk.get_bone_global_pose(ids[0])
		var gl := sk.get_bone_global_pose(ids[1])
		var gf := sk.get_bone_global_pose(ids[2])
		gp.append([gu, gl, gf])
		heights[li] = (mg.affine_inverse() * (skg * gf.origin)).y - float(_rest_h[li])
	# --- ground under each foot (relative to the body's own floor = the model origin)
	var k_s := 1.0 - exp(-18.0 * dt)
	for li in 2:
		var want := 0.0
		var nrm := Vector3.UP
		if probe:
			var aw: Vector3 = skg * (gp[li][2] as Transform3D).origin
			var hit := _ray(Vector3(aw.x, org.y + 0.55, aw.z), Vector3(aw.x, org.y - 0.65, aw.z))
			if not hit.is_empty():
				want = clampf(float(hit.position.y) - org.y, -0.5, 0.5)
				nrm = hit.normal
		# the swing foot follows the terrain only as it comes down (full at the ground, none 25 cm up)
		var near := clampf(1.0 - float(heights[li]) / 0.25, 0.0, 1.0)
		_dy[li] = lerpf(float(_dy[li]), want * near * _on, k_s)
		_normals[li] = (_normals[li] as Vector3).slerp(nrm, k_s).normalized()
	# hips drop when the lower foot is below the body's floor (downhill foot on a slope, stair below)
	var drop := clampf(minf(float(_dy[0]), float(_dy[1])), -max_hip_drop, 0.0)
	_hip_drop = lerpf(_hip_drop, drop, k_s)
	var hips_i := sk.find_bone("Hips")
	if hips_i >= 0 and absf(_hip_drop) > 0.0005:
		var hg := sk.get_bone_global_pose(hips_i)
		var down := inv.basis * Vector3(0, _hip_drop, 0)
		hg.origin += down
		sk.set_bone_global_pose(hips_i, hg)
		for li in 2:                        # the legs hang from the moved hips
			gp[li] = [Transform3D((gp[li][0] as Transform3D).basis, (gp[li][0] as Transform3D).origin + down),
				Transform3D((gp[li][1] as Transform3D).basis, (gp[li][1] as Transform3D).origin + down),
				Transform3D((gp[li][2] as Transform3D).basis, (gp[li][2] as Transform3D).origin + down)]
	for li in 2:
		var gu: Transform3D = gp[li][0]
		var gl: Transform3D = gp[li][1]
		var gf: Transform3D = gp[li][2]
		var ankle_w := skg * gf.origin
		_floor_h[li] = minf(float(heights[li]), float(_floor_h[li]) + dt * 0.08)
		var floor_h: float = minf(float(_floor_h[li]), plant_height)
		# once the body has stopped, a foot coming down is pinned a little before it touches (its last few cm of glide
		# toward the idle stance were the remaining stop skate); the re-step then moves it if it has to
		var plant_h := plant_height * (1.0 + 1.2 * _still)
		var planted: bool = _on > 0.5 and float(heights[li]) < floor_h + plant_h and float(heights[li]) <= float(heights[1 - li]) + 0.015 + 0.03 * _still and _step_t[li] < 0.0
		if planted and not _locked[li] and _w[li] < 0.05:
			_locked[li] = true
			_lock[li] = ankle_w
		elif _locked[li] and not planted:
			_locked[li] = false
		var tgt: Vector3 = _lock[li]
		tgt.y = ankle_w.y
		var trigger := lerpf(max_stretch, still_stretch, _still)
		if _locked[li] and Vector2(tgt.x - ankle_w.x, tgt.z - ankle_w.z).length() > trigger:
			if float(_step_t[1 - li]) < 0.0:
				_step_t[li] = 0.0                       # step it over instead of sliding it
				_step_pinned[li] = false
				_step_from[li] = _lock[li]
				_locked[li] = false
				_w[li] = 0.0
			elif Vector2(tgt.x - ankle_w.x, tgt.z - ankle_w.z).length() > hold_cap:
				_locked[li] = false                     # only past the hold cap: the later one slides softly
		var stepping: bool = float(_step_t[li]) >= 0.0
		if stepping:
			_step_t[li] = float(_step_t[li]) + dt / maxf(step_time, 0.05)
			if float(_step_t[li]) >= 1.0:
				_step_t[li] = -1.0
				stepping = false
		var blend_t := lerpf(release_time, 0.04, _still) if _locked[li] else release_time
		_w[li] = move_toward(_w[li], 1.0 if _locked[li] else 0.0, dt / maxf(blend_t, 0.01))
		var weight: float = _w[li] * _on
		var lift: float = float(_dy[li]) - _hip_drop          # how far this ankle must rise vs. the (dropped) body
		if weight < 0.001 and absf(lift) < 0.002 and float(_step_t[li]) < 0.0:
			last_world[li] = ankle_w
			continue
		var goal_w := ankle_w.lerp(tgt, weight)
		goal_w.y = ankle_w.y + lift                          # = animated ankle height + the ground under this foot
		if stepping:
			# a real step: the foot lifts first, travels while it is up, and sets down in place (no scuff at either end)
			var u := float(_step_t[li])
			var e := clampf((u - 0.2) / 0.6, 0.0, 1.0)
			e = e * e * (3.0 - 2.0 * e)
			var from: Vector3 = _step_from[li]
			goal_w = Vector3(lerpf(from.x, ankle_w.x, e), ankle_w.y + lift + step_lift * pow(sin(PI * u), 0.6), lerpf(from.z, ankle_w.z, e))
			if u >= 0.8 and _still > 0.5:                  # stopped: set down in place, from here the foot only lowers
				if not _step_pinned[li]:
					_step_land[li] = Vector3(goal_w.x, 0.0, goal_w.z)
					_step_pinned[li] = true
				goal_w.x = (_step_land[li] as Vector3).x
				goal_w.z = (_step_land[li] as Vector3).z
			_step_land[li] = Vector3(goal_w.x, 0.0, goal_w.z) if not _step_pinned[li] else _step_land[li]
		var goal := inv * goal_w
		var hip := gu.origin
		var knee := gl.origin
		var ankle := gf.origin
		var la := (knee - hip).length()
		var lb := (ankle - knee).length()
		var to := goal - hip
		if la < 0.001 or lb < 0.001 or to.length() < 0.001 or (ankle - hip).length() < 0.001:
			last_world[li] = ankle_w
			continue
		var c := clampf(to.length(), absf(la - lb) + 0.0005, (la + lb) * 0.9995)
		var dir0 := (ankle - hip).normalized()
		var that := to.normalized()
		var pole := (knee - hip) - dir0 * (knee - hip).dot(dir0)
		if pole.length() < 0.0005: pole = (sk.get_bone_global_pose(_ids[li][0]).basis * Vector3(0, 0, 1))
		pole = _arc(dir0, that) * pole
		pole = (pole - that * pole.dot(that)).normalized()
		var x := (la * la - lb * lb + c * c) / (2.0 * c)
		var y := sqrt(maxf(la * la - x * x, 0.0))
		var knee_new := hip + that * x + pole * y
		var ankle_new := hip + that * c
		var r1 := _arc((knee - hip).normalized(), (knee_new - hip).normalized())
		var r2 := _arc((r1 * (ankle - knee)).normalized(), (ankle_new - knee_new).normalized())
		sk.set_bone_global_pose(_ids[li][0], Transform3D(r1 * gu.basis, hip))
		sk.set_bone_global_pose(_ids[li][1], Transform3D(r2 * r1 * gl.basis, knee_new))
		var fb := gf.basis
		var n_local: Vector3 = (inv.basis * (_normals[li] as Vector3)).normalized()
		var up_local := (inv.basis * Vector3.UP).normalized()
		if n_local.angle_to(up_local) > 0.01:
			var tilt := minf(n_local.angle_to(up_local), deg_to_rad(max_tilt_deg)) * clampf(1.0 - float(heights[li]) / 0.12, 0.0, 1.0)
			var ax := up_local.cross(n_local)
			if ax.length() > 1e-5: fb = Basis(ax.normalized(), tilt) * fb
		sk.set_bone_global_pose(_ids[li][2], Transform3D(fb, ankle_new))
		last_world[li] = skg * ankle_new

static func _arc(u: Vector3, v: Vector3) -> Basis:
	var d := u.dot(v)
	if d > 0.999999 or d < -0.999999: return Basis.IDENTITY
	return Basis(u.cross(v).normalized(), acos(clampf(d, -1.0, 1.0)))

func _near_camera(org: Vector3) -> bool:
	var vp: Viewport = model.get_viewport() if model.is_inside_tree() else null
	var cam: Camera3D = vp.get_camera_3d() if vp else null
	return cam == null or cam.global_position.distance_to(org) < adapt_distance

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	if not model.is_inside_tree(): return {}
	var w3 := model.get_world_3d()
	if w3 == null: return {}
	var q := PhysicsRayQueryParameters3D.create(from, to, ground_mask)
	var body: Node = model.get_parent()
	while body and not (body is CollisionObject3D): body = body.get_parent()
	if body: q.exclude = [(body as CollisionObject3D).get_rid()]
	return w3.direct_space_state.intersect_ray(q)
