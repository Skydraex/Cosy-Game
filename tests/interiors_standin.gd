extends Node3D
## Lab stand-in for the local player (interiors_lab): the real CharacterModel plus the small seat API the interiors
## manager uses on Player (sit_on_seat / is_sitting / _stand_up / seat_lean), so table-game poses and reactions show in frames.

var model: CharacterModel
var seat_lean := 0.0
var _sitting := false

func sit_on_seat(at: Vector3, look_at_pos: Vector3) -> bool:
	global_position = at
	var d := look_at_pos - at
	global_rotation.y = atan2(d.x, d.z)
	_sitting = true
	if model: model.play("hv/sit_bench_idle" if CharacterModel.has_animation("hv/sit_bench_idle") else "Sit_Chair_Idle", true)
	return true

func is_sitting() -> bool:
	return _sitting

func _stand_up() -> void:
	_sitting = false
	seat_lean = 0.0
	if model: model.play("Idle", true)

func _process(_delta: float) -> void:
	if model: model.set_lean(0.0, seat_lean if _sitting else 0.0)     # as Player does while seated
