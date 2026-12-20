class_name HouseBed
extends Node3D
## The starter bed. Sleeping reuses the Farm team's sleep flow (FarmManager.sleep_with) when present.

func _ready() -> void:
	add_to_group("interactable")

func _farm() -> Node:
	return get_node_or_null("/root/Main/WorldRoot/Farm")

func _bedtime() -> bool:
	var f: Node = _farm()
	if f and f.has_method("is_bedtime"): return f.is_bedtime()
	var m := GameState.minute()
	return m >= 18 * 60 or m < 6 * 60

func get_interact_text(_player) -> String:
	return "Sleep" if _bedtime() else "Rest a moment"

func get_interact_position() -> Vector3:
	return global_position

## Farm.sleep_with stands the player here (back to the bed, headboard — local -Z — on their left) for hv/bed_* clips.
func bed_side_point() -> Vector3:
	return global_transform * Vector3(0.8, 0.0, 0.15)

func interact_radius() -> float:
	return 2.2

func interact(player) -> void:
	var f: Node = _farm()
	if _bedtime() and f and f.has_method("sleep_with"):
		await f.sleep_with(player, self)
		return
	if not _bedtime():
		Events.toast.emit("Cosy... but you're not sleepy yet. Come back after 6pm.", "info")
	if player and player.has_method("play_action"):
		if player.has_method("face_towards"): player.face_towards(global_position)
		await player.play_action("Sit_Chair_Down", -1)
