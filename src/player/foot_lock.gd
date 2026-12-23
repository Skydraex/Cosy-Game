extends SkeletonModifier3D
## Foot locking (Animation Polish, P69 / v0.3). Runs after the AnimationTree: while a foot is planted (near the ground and
## the lower foot), its ankle is pinned to the spot in the WORLD where it touched down and the leg is re-solved (two-bone
## IK, knee plane kept, foot orientation kept). It removes what the clips alone can't: the last few % of stride/speed
## mismatch, skating while a stop or a turn on the spot blends into the idle, and remote players' speed jitter.
## A lock lets go when the clip lifts the foot, or softly (over `release_time`) when the leg would have to stretch more
## than `max_stretch` - never a pop. CharacterModel sets `locomotion` (locomotion only: off in actions, air, seats, water).
## Humanoid rig only.

const LEGS := [["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"], ["RightUpperLeg", "RightLowerLeg", "RightFoot"]]
var locomotion := true               # set every frame by CharacterModel (locomotion state only)
var max_stretch := 0.16              # m the locked ankle may sit away from the animated one before it lets go
var release_time := 0.12             # s to blend a lock in / out
var plant_height := 0.035            # m above the foot's standing height that still counts as planted
var step_dt := -1.0                  # tests: fixed step (else real time)
## Final ankle positions (world) after this modifier, for tests and footstep tools.
var last_world: Array = [Vector3.ZERO, Vector3.ZERO]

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
	var dt := step_dt
	if dt <= 0.0:
		var now := Time.get_ticks_usec()
		dt = clampf((now - _last_us) / 1000000.0, 0.0, 0.1) if _last_us > 0 else 0.016
		_last_us = now
	var org := model.global_transform.origin
	if _prev_origin != Vector3.INF and org.distance_to(_prev_origin) > 1.5:    # teleport / respawn
		_locked = [false, false]
		_w = [0.0, 0.0]
	_prev_origin = org
	_on = move_toward(_on, 1.0 if locomotion else 0.0, dt / maxf(release_time, 0.01))
	var skg := sk.global_transform
	var inv := skg.affine_inverse()
	var mg := model.global_transform
	var heights := [0.0, 0.0]
	var gp: Array = []
	for li in 2:
		var ids: Array = _ids[li]
		var gu := sk.get_bone_global_pose(ids[0])
		var gl := sk.get_bone_global_pose(ids[1])
		var gf := sk.get_bone_global_pose(ids[2])
		gp.append([gu, gl, gf])
		heights[li] = (mg.affine_inverse() * (skg * gf.origin)).y - float(_rest_h[li])
	for li in 2:
		var gu: Transform3D = gp[li][0]
		var gl: Transform3D = gp[li][1]
		var gf: Transform3D = gp[li][2]
		var ankle_w := skg * gf.origin
		var planted: bool = _on > 0.5 and float(heights[li]) < plant_height and float(heights[li]) <= float(heights[1 - li]) + 0.015
		if planted and not _locked[li] and _w[li] < 0.05:
			_locked[li] = true
			_lock[li] = ankle_w
		elif _locked[li] and not planted:
			_locked[li] = false
		var tgt: Vector3 = _lock[li]
		tgt.y = ankle_w.y
		if _locked[li] and Vector2(tgt.x - ankle_w.x, tgt.z - ankle_w.z).length() > max_stretch:
			_locked[li] = false
		_w[li] = move_toward(_w[li], 1.0 if _locked[li] else 0.0, dt / maxf(release_time, 0.01))
		var weight: float = _w[li] * _on
		if weight < 0.001:
			last_world[li] = ankle_w
			continue
		var goal := inv * ankle_w.lerp(tgt, weight)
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
		sk.set_bone_global_pose(_ids[li][2], Transform3D(gf.basis, ankle_new))
		last_world[li] = skg * ankle_new

static func _arc(u: Vector3, v: Vector3) -> Basis:
	var d := u.dot(v)
	if d > 0.999999 or d < -0.999999: return Basis.IDENTITY
	return Basis(u.cross(v).normalized(), acos(clampf(d, -1.0, 1.0)))
