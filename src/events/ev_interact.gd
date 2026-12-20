extends Node3D
## Generic interactable used by world events (SPEC interaction contract).
## The owning event supplies callables:
##   text_fn(player) -> String   ("" = not available right now)
##   act_fn(player) -> void      (may await)
## Optional: radius (m) and a focus highlight callback.

var text_fn: Callable
var act_fn: Callable
var radius := 2.6
var aim_offset := Vector3(0, 0.6, 0)
var tag := ""          # free-form id the event uses (e.g. "shard:3")
var busy := false

func _ready() -> void:
	add_to_group("interactable")

func get_interact_text(player) -> String:
	if busy or not text_fn.is_valid():
		return ""
	return String(text_fn.call(player))

func interact(player) -> void:
	if busy or not act_fn.is_valid():
		return
	busy = true
	await act_fn.call(player)
	if is_instance_valid(self):
		busy = false

func get_interact_position() -> Vector3:
	return global_position + aim_offset

func interact_radius() -> float:
	return radius

func disable() -> void:
	remove_from_group("interactable")
	text_fn = Callable()
	act_fn = Callable()
