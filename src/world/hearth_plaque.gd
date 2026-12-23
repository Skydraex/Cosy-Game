extends Node3D
## SPEC v35 / P84: the carved plaque in front of the Great Hearth (the owner couldn't tell what the brazier was).
## Interactable (SPEC interaction contract, same as SocialSpot): "E  Read the plaque" shows what the hearth is for.

const TEXT := "The Great Hearth: lit when Hearthvale was founded and kept by everyone who lives here. Bring what the Hearthlight Ledger asks for, and the hearth burns brighter."

func _ready() -> void:
	add_to_group("interactable")

func get_interact_text(_player) -> String:
	return "Read the plaque"

func interact(_player) -> void:
	var ev := get_node_or_null("/root/Events")       # (looked up at run time: World scripts also load in tool tests)
	if ev: ev.toast.emit(TEXT, "info")

func get_interact_position() -> Vector3:
	return global_position

func interact_radius() -> float:
	return 2.2
