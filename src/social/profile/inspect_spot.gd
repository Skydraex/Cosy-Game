extends Node3D
## Interactable on every OTHER player's character (SPEC v22 inspect). Interact key -> small player menu
## (Inspect / Add friend). Left click is a tool swing (SPEC v21), never an inspect: it is handed straight on.

const RADIUS := 2.4

func _ready() -> void:
	add_to_group("interactable")
	position = Vector3(0, 1.0, 0)

func _player() -> Node:
	return get_parent()

func get_interact_text(_p: Node) -> String:
	var who := _player()
	if who == null or not is_instance_valid(who): return ""
	return "Inspect %s" % String(who.get("display_name"))

func interact_radius() -> float:
	return RADIUS

func interact(player: Node) -> void:
	if not Input.is_action_pressed("interact") and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		Events.use_item.emit(Inventory.selected_id(), player)
		return
	var mgr := get_tree().get_first_node_in_group("profiles")
	if mgr: mgr.open_player_menu(String(_player().get("display_name")))
