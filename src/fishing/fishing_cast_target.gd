class_name FishingCastTarget
extends Node3D
## A single invisible interactable that FishingManager keeps on the water in front of the local
## player (or on a rare pool they're facing). It's how "fish anywhere along the water" plugs into
## the Player's interaction contract: the prompt reads "[E] Cast Line", E / left click casts.

var manager: Node
var info: Dictionary = {}       # {pos, pool_id, text} from FishingManager.find_cast(); {} = inactive

func _ready() -> void:
	add_to_group("interactable")

func get_interact_text(_player) -> String:
	return String(info.get("text", ""))

func get_interact_position() -> Vector3:
	# Report the point at the player's height so the Player's vertical filter never hides it.
	var me := Net.local_player()
	var p: Vector3 = info.get("pos", global_position)
	if me: p.y = me.global_position.y
	return p

func interact_radius() -> float:
	return 14.0

func interact(player) -> void:
	if manager and not info.is_empty():
		manager.start_fishing(player, info)
