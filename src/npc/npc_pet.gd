class_name NpcPet
extends Node3D
## A villager's little dog (Pip's Biscuit): a soft, round, procedurally built pup that trots after its
## owner with a bouncy gait, sits when the owner stops, wags, and can "say" things (woof bubbles).
## Purely cosmetic and deterministic from the owner's replicated position, so no network sync needed.

const FOLLOW_OFFSET := Vector3(0.9, 0, -0.5)   # owner-local: to the right and a little behind
const TROT_SPEED := 4.0

var owner_id := ""
var owner_node: Node3D
var bubble: NpcBubble
var _body: Node3D
var _torso: Node3D
var _head: Node3D
var _tail: Node3D
var _legs: Array = []
var _ears: Array = []
var _yaw := 0.0
var _speed := 0.0
var _t := 0.0
var _sit := 0.0
var _hop := 0.0
var hidden := false

func setup(p_owner_id: String, owner: Node3D, colour := Color("d9a05b")) -> void:
	owner_id = p_owner_id
	owner_node = owner
	name = "Pet_" + p_owner_id
	_build(colour)

func bark(text: String, secs := -1.0) -> void:
	if hidden: return
	bubble.show_text(text, secs)
	_hop = 1.0
	if Audio.has_sound("dog_bark"):
		Audio.play("dog_bark", global_position, -6.0, randf_range(1.1, 1.3))

func set_hidden(on: bool) -> void:
	hidden = on
	visible = not on

func _process(delta: float) -> void:
	if owner_node == null or not is_instance_valid(owner_node): return
	_t += delta
	var ob: Node3D = owner_node.get("body") if owner_node.get("body") else owner_node
	var owner_hidden: bool = bool(owner_node.get("net_hidden"))
	visible = not hidden and not owner_hidden
	if not visible:
		global_position = owner_node.global_position
		return
	var oyaw := ob.global_rotation.y
	var side := Vector3(cos(oyaw), 0, -sin(oyaw))
	var fwd := Vector3(sin(oyaw), 0, cos(oyaw))
	var target := owner_node.global_position + side * FOLLOW_OFFSET.x + fwd * FOLLOW_OFFSET.z
	var to := target - global_position
	to.y = 0
	var dist := to.length()
	if dist > 25.0:
		global_position = target
		dist = 0.0
	var want_speed := 0.0
	if dist > 0.35:
		want_speed = clampf(dist * 2.2, 0.0, TROT_SPEED + (2.0 if dist > 4.0 else 0.0))
	_speed = move_toward(_speed, want_speed, delta * 9.0)
	if _speed > 0.05 and dist > 0.05:
		_yaw = lerp_angle(_yaw, atan2(to.x, to.z), 1.0 - exp(-8.0 * delta))
		global_position += Vector3(sin(_yaw), 0, cos(_yaw)) * minf(_speed * delta, dist)
	else:
		# face the same way as the owner, or look up at them
		_yaw = lerp_angle(_yaw, oyaw, 1.0 - exp(-2.0 * delta))
	var w = get_tree().root.get_node_or_null("Main/WorldRoot/World")
	if w and w.has_method("height_at"):
		global_position.y = lerpf(global_position.y, maxf(w.height_at(global_position.x, global_position.z), owner_node.global_position.y - 0.4), 1.0 - exp(-15.0 * delta))
	_body.rotation.y = _yaw
	_animate(delta)

func _animate(delta: float) -> void:
	var moving := clampf(_speed / 2.0, 0.0, 1.0)
	_sit = move_toward(_sit, 0.0 if moving > 0.1 else 1.0, delta * 2.5)
	_hop = maxf(0.0, _hop - delta * 3.0)
	var phase := _t * (9.0 + _speed * 2.0)
	var bounce := absf(sin(phase)) * 0.07 * moving + sin(_hop * PI) * 0.25
	_torso.position.y = 0.3 + bounce - _sit * 0.06
	_torso.rotation.x = -_sit * 0.45 + sin(phase * 2.0) * 0.04 * moving
	_head.rotation.x = _sit * 0.35 + sin(_t * 1.3) * 0.05
	_head.rotation.y = sin(_t * 0.7) * 0.3 * (1.0 - moving)
	_tail.rotation.z = sin(_t * (14.0 if moving < 0.2 else 10.0)) * 0.6
	for i in _legs.size():
		var leg: Node3D = _legs[i]
		var off := 0.0 if i in [0, 3] else PI
		leg.rotation.x = sin(phase + off) * 0.7 * moving
		if i >= 2: leg.rotation.x -= _sit * 1.2   # back legs fold when sitting
	for i in _ears.size():
		(_ears[i] as Node3D).rotation.x = -0.3 + sin(phase + i) * 0.25 * moving + sin(_hop * PI) * 0.5

const BODY_SCALE := 0.8
func _build(col: Color) -> void:
	_body = Node3D.new()
	_body.scale = Vector3.ONE * BODY_SCALE      # P59: a real corgi, ~0.42 m at the shoulder, ~0.62 m to the ear tips
	add_child(_body)
	var fur := StandardMaterial3D.new()
	fur.albedo_color = col
	fur.roughness = 0.9
	var belly := StandardMaterial3D.new()
	belly.albedo_color = Color("fff1dc")
	belly.roughness = 0.9
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("3a2a22")
	dark.roughness = 0.4
	var pink := StandardMaterial3D.new()
	pink.albedo_color = Color("f08ca0")
	_torso = Node3D.new()
	_body.add_child(_torso)
	_torso.add_child(_blob(Vector3(0, 0, 0), Vector3(0.26, 0.22, 0.36), fur))
	_torso.add_child(_blob(Vector3(0, -0.05, 0.05), Vector3(0.2, 0.15, 0.28), belly))
	_head = Node3D.new()
	_head.position = Vector3(0, 0.16, 0.3)
	_torso.add_child(_head)
	_head.add_child(_blob(Vector3(0, 0.05, 0), Vector3(0.2, 0.19, 0.19), fur))
	_head.add_child(_blob(Vector3(0, -0.02, 0.15), Vector3(0.11, 0.08, 0.1), belly))
	_head.add_child(_blob(Vector3(0, 0.02, 0.245), Vector3(0.04, 0.03, 0.03), dark))
	for sx in [-1.0, 1.0]:
		_head.add_child(_blob(Vector3(sx * 0.085, 0.1, 0.15), Vector3(0.03, 0.035, 0.02), dark))
		var ear := Node3D.new()
		ear.position = Vector3(sx * 0.13, 0.2, -0.02)
		ear.rotation.z = sx * 0.5
		_head.add_child(ear)
		ear.add_child(_blob(Vector3(0, 0.0, 0.0), Vector3(0.06, 0.11, 0.04), fur))
		_ears.append(ear)
	_head.add_child(_blob(Vector3(0, -0.07, 0.2), Vector3(0.035, 0.02, 0.04), pink))
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.12, -0.33)
	_tail.rotation.x = -0.9
	_torso.add_child(_tail)
	_tail.add_child(_blob(Vector3(0, 0.1, 0), Vector3(0.05, 0.13, 0.05), fur))
	for i in 4:
		var leg := Node3D.new()
		var x := -0.12 if i % 2 == 0 else 0.12
		var z := 0.2 if i < 2 else -0.2
		leg.position = Vector3(x, 0.2, z)
		_body.add_child(leg)
		leg.add_child(_blob(Vector3(0, -0.1, 0), Vector3(0.06, 0.11, 0.06), fur))
		leg.add_child(_blob(Vector3(0, -0.19, 0.02), Vector3(0.06, 0.035, 0.07), belly))
		_legs.append(leg)
	bubble = NpcBubble.new()
	bubble.name = "Bubble"
	bubble.position = Vector3(0, 0.8, 0)
	add_child(bubble)

static func _blob(pos: Vector3, radii: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.scale = radii
	mi.position = pos
	mi.material_override = mat
	return mi
