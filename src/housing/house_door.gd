class_name HouseDoor
extends Node3D
## Round-topped front door. Origin = hinge. Swings inward (gently, with a little overshoot) when any
## player comes close, and closes again behind them. Purely visual: no collider, so it never blocks.

const OPEN_ANGLE := -1.75     # radians around the hinge (inward)
const NEAR := 2.7
const CHECK := 0.12

var npc_opens := false         # v13 interiors hook: village doors also open for villagers
var leaf: Node3D = null
var is_open := false
var _t := 0.0
var _tw: Tween = null

func _ready() -> void:
	leaf = HouseKit.piece("door_leaf")
	if leaf:
		leaf.name = "Leaf"
		add_child(leaf)

func centre() -> Vector3:
	return global_transform * Vector3(HouseKit.OPEN_HALF, 1.2, 0)

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or leaf == null: return
	_t = CHECK
	var c: Vector3 = centre()
	var near := false
	for p in get_tree().get_nodes_in_group("player"):
		if p is Node3D and (p as Node3D).global_position.distance_to(c) < NEAR:
			near = true
			break
	if npc_opens and not near:
		for v in get_tree().get_nodes_in_group("npc"):
			if v is Node3D and (v as Node3D).visible and (v as Node3D).global_position.distance_to(c) < NEAR * 0.8:
				near = true
				break
	if near != is_open:
		set_open(near)

func set_open(on: bool, instant := false) -> void:
	is_open = on
	if leaf == null: return
	if _tw: _tw.kill()
	if instant:
		leaf.rotation.y = OPEN_ANGLE if on else 0.0
		return
	_tw = create_tween()
	if on:
		_tw.tween_property(leaf, "rotation:y", OPEN_ANGLE * 1.06, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tw.tween_property(leaf, "rotation:y", OPEN_ANGLE, 0.25).set_trans(Tween.TRANS_SINE)
	else:
		_tw.tween_property(leaf, "rotation:y", 0.06, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tw.tween_property(leaf, "rotation:y", 0.0, 0.12)
	HouseFx.sound("door_open" if on else "door_close", c_pos())

func c_pos() -> Vector3:
	return centre()
