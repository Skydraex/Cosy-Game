class_name GameplayStation
extends Node3D
## A village station the player can use (market stall, wardrobe, workbench, stove, notice board).
## Interaction contract: opens a UI panel through Events.open_panel.

var label := "Use"
var panel := ""
var panel_data: Dictionary = {}
var radius := 3.2
var anim := "Interact"
var focus_offset := Vector3(0, 1.0, 0)

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("station")

func get_interact_text(_player) -> String:
	return label

func get_interact_position() -> Vector3:
	return global_transform * focus_offset

func interact_radius() -> float:
	return radius

func interact(player) -> void:
	if player and player.has_method("face_towards"):
		player.face_towards(global_position)
	Sfx.play("ui_click")
	Events.open_panel.emit(panel, panel_data.duplicate(true))
