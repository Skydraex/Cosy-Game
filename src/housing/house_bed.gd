class_name HouseBed
extends Node3D
## The starter bed. SPEC v11: decor only. Lying down uses the Farm team's FarmManager.lie_down_with when present.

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
	var f: Node = _farm()
	if f and f.has_method("lie_down_with"):   # SPEC v11: no sleeping, beds are decor (patched by Farm)
		return "Get up" if f.has_method("is_lying") and f.is_lying() else "Lie down"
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
	if f and f.has_method("lie_down_with"):   # SPEC v11: lie down / get up only, never a time skip
		await f.lie_down_with(player, self)
		return
	if _bedtime() and f and f.has_method("sleep_with"):
		await f.sleep_with(player, self)
		return
	if not _bedtime():
		Events.toast.emit("Cosy... but you're not sleepy yet. Come back after 6pm.", "info")
	if player and player.has_method("play_action"):
		if player.has_method("face_towards"): player.face_towards(global_position)
		await player.play_action("Sit_Chair_Down", -1)

## Floor point beside the bed's long side (+X, head towards the player's left) for the hv/bed_* clips —
## same contract as FarmBuilding.bed_side_point(), sized for furn_bed (1.15 m wide).
func bed_side_point() -> Vector3:
	return global_transform * Vector3(0.575 + 0.3, 0, 0)
