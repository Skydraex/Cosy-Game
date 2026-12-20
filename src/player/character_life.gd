extends SkeletonModifier3D
## Procedural "alive" layer applied after the AnimationTree (CharacterModel adds it to the skeleton):
##  - idle breathing (chest), occasional look-around (head) while idle
##  - optional look-at target (NPC chats, facing the thing you interact with)
## Weights are blended so it never fights tool swings or locomotion.

var head_bone := "head"
var chest_bone := "chest"
var breath_scale := 1.0           # MovementTuning.idle_breath (1 = full)
var idle_weight := 0.0            # 0..1, set by CharacterModel (1 = standing idle)
var look_target = null            # world-space Vector3 or null
var _w := 0.0
var _t := 0.0
var _look := Vector2.ZERO         # current yaw/pitch offset of the head
var _look_goal := Vector2.ZERO
var _next_glance := 2.0
var _last_us := 0
var _head := -1
var _chest := -1

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null: return
	if _head < 0:
		_head = sk.find_bone(head_bone)
		_chest = sk.find_bone(chest_bone)
		if _head < 0 or _chest < 0: return
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _last_us) / 1000000.0, 0.0, 0.1) if _last_us > 0 else 0.016
	_last_us = now
	_t += dt
	_w = move_toward(_w, idle_weight, dt * 2.5)

	# look target or idle glances
	if look_target is Vector3:
		var head_g := sk.global_transform * sk.get_bone_global_pose(_head)
		var to: Vector3 = (look_target as Vector3) - head_g.origin
		var local := sk.global_transform.basis.inverse() * to
		var yaw := atan2(local.x, local.z)          # model faces +Z
		var pitch := -atan2(local.y, Vector2(local.x, local.z).length())
		_look_goal = Vector2(clampf(yaw, -1.0, 1.0), clampf(pitch, -0.4, 0.35))
	elif _w > 0.5:
		_next_glance -= dt
		if _next_glance <= 0.0:
			_next_glance = randf_range(2.5, 6.0)
			_look_goal = Vector2.ZERO if randf() < 0.4 else Vector2(randf_range(-0.6, 0.6), randf_range(-0.15, 0.12))
	else:
		_look_goal = Vector2.ZERO
	_look = _look.lerp(_look_goal, 1.0 - exp(-4.0 * dt))
	var look_w := 1.0 if look_target is Vector3 else _w

	# breathing: gentle chest rise + tiny head bob
	var breath := sin(_t * 1.7)
	if _w > 0.01:
		var c := sk.get_bone_global_pose(_chest)
		c.basis = Basis(Vector3.RIGHT, breath * 0.025 * _w * breath_scale) * c.basis
		c.basis = c.basis.scaled(Vector3(1.0, 1.0 + breath * 0.012 * _w * breath_scale, 1.0 + breath * 0.008 * _w * breath_scale))
		sk.set_bone_global_pose(_chest, c)
	if look_w > 0.01 and _look.length() > 0.001:
		var h := sk.get_bone_global_pose(_head)
		h.basis = Basis(Vector3.UP, _look.x * look_w) * Basis(Vector3.RIGHT, _look.y * look_w) * h.basis
		sk.set_bone_global_pose(_head, h)
