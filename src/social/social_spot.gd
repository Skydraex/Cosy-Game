class_name SocialSpot
extends Node3D
## Interactable used by the Social props (SPEC interaction contract).
## text_fn(player) -> String ("" = not available), act_fn(player) -> void (may await).

var text_fn: Callable
var act_fn: Callable
var radius := 2.6

func _ready() -> void:
	add_to_group("interactable")

func get_interact_text(player) -> String:
	return String(text_fn.call(player)) if text_fn.is_valid() else ""

func interact(player) -> void:
	if act_fn.is_valid():
		await act_fn.call(player)

func get_interact_position() -> Vector3:
	return global_position

func interact_radius() -> float:
	return radius
