class_name InteriorStation
extends GameplayStation
## An interactable fixture inside a village building (forge, anvil, counter, range, mirror, dice table).
## Same contract as the outdoor GameplayStation: a prompt when near, opens a UI panel through Events.open_panel.
## Only usable from inside its building (so nothing is triggered through a wall).

var building: Node3D = null

func _ready() -> void:
	super()
	add_to_group("interior_station")

func get_interact_text(player) -> String:
	if building and player is Node3D and not bool(building.call("contains", (player as Node3D).global_position, 0.4)):
		return ""
	return label

func interact(player) -> void:
	if player and player.has_method("face_towards"):
		player.face_towards(get_interact_position())
	Sfx.play("ui_click")
	var d := panel_data.duplicate(true)
	d["site"] = String(building.get("site_id")) if building else ""
	Events.open_panel.emit(panel, d)
