class_name HomeGate
extends Node3D
## A gate you USE to travel (DESIGN v12, SPEC v34 / P83).
##   kind "home"   → the valley's Home Gate: to your own plot
##   kind "valley" → the return gate inside a plot: back to the village
## SPEC v34: there is NO walk-through trigger any more (running through the village archway used to send the owner home).
## Travel only happens when you press [E] at the gate: the little gate swings open, then the usual fade.
## Front is -Z.

const REARM := 1.2      # seconds after any arrival before the gate can be used again

var home: Node = null
var kind := "home"
var _cool := 0.0
var _leaf: Node3D = null      # the swinging gate leaf (garden gate), if built

## with_structure: build the small garden gate in a hedge with a lantern and a "Home" sign (valley gate placed by
## Systems until World places the final one), or the simple arch inside a plot.
func setup(h: Node, k: String, with_structure := false) -> void:
	home = h
	kind = k
	name = "HomeGate" if k == "home" else "ReturnGate"
	add_to_group("interactable")
	add_to_group("home_gate" if k == "home" else "return_gate")
	if with_structure:
		if k == "home": _build_garden_gate()
		else: add_child(HomePlot.make_arch())
	_cool = REARM

func _process(delta: float) -> void:
	if _cool > 0.0: _cool -= delta

## Called after every arrival so nobody bounces straight back.
func rest() -> void:
	_cool = REARM
	if _leaf: _leaf.rotation.y = 0.0

func _go() -> void:
	if home == null or home.is_travelling() or _cool > 0.0: return
	_cool = REARM
	if _leaf:
		# the gate-open transition: the leaf swings in, then the fade takes over
		var tw := _leaf.create_tween()
		tw.tween_property(_leaf, "rotation:y", -1.35, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await tw.finished
		if not is_inside_tree(): return
	if kind == "home": home.go_home()
	else: home.leave()

# ---------------------------------------------------------------- interactable contract
func get_interact_text(_player) -> String:
	if home == null or home.is_travelling(): return ""
	return "Go home" if kind == "home" else "Return to village"

func interact(_player) -> void:
	_go()

func get_interact_position() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)

func interact_radius() -> float:
	return 2.6

## Where a traveller arriving at this gate stands: a couple of metres in front of it, facing away from it.
func arrive_point() -> Vector3:
	return global_position + global_transform.basis.z * -2.2

# ---------------------------------------------------------------- the garden gate (temporary, until World's model)
const DEC := "res://assets/custom/environment/decor/"

func _deco(item: String, pos: Vector3, yaw: float, scale := 1.0, parent: Node3D = null) -> Node3D:
	var path := DEC + item + ".glb"
	if not ResourceLoader.exists(path): return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	(parent if parent else self).add_child(n)
	n.position = pos
	n.rotation.y = yaw
	n.scale = Vector3.ONE * scale
	Lookdev.apply(n, "default")
	return n

func _build_garden_gate() -> void:
	# hedge either side of a 1.2 m garden gate, a lantern post on the left, the "Home" sign board on the right
	for sx in [-1.0, 1.0]:
		_deco("hedge", Vector3(1.6 * sx, 0, 0.0), 0.0, 1.0)
		_deco("hedge", Vector3(3.4 * sx, 0, 0.0), 0.0, 1.0)
	var hinge := Node3D.new()
	hinge.name = "GateHinge"
	hinge.position = Vector3(-0.6, 0, 0)
	add_child(hinge)
	_leaf = hinge
	var g := _deco("fence_gate", Vector3(0.6, 0, 0), 0.0, 1.0, hinge)
	if g == null:
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.2, 1.0, 0.08)
		box.mesh = bm
		box.position = Vector3(0.6, 0.5, 0)
		hinge.add_child(box)
	_deco("lantern_post", Vector3(-1.0, 0, -0.7), 0.0, 1.0)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffc074")
	lamp.omni_range = 5.0
	lamp.light_energy = 0.8
	lamp.position = Vector3(-1.0, 2.2, -0.7)
	add_child(lamp)
	var sign := _deco("station_sign", Vector3(1.3, 0, -0.8), PI, 0.8)
	if sign: sign.name = "HomeSign"
	# solid hedges (the gate itself is the way in, by [E] only)
	var body := StaticBody3D.new()
	for sx in [-1.0, 1.0]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(3.0, 1.4, 0.8)
		cs.shape = b
		cs.position = Vector3(2.5 * sx, 0.7, 0)
		body.add_child(cs)
	var gcs := CollisionShape3D.new()
	var gb := BoxShape3D.new()
	gb.size = Vector3(1.2, 1.1, 0.2)
	gcs.shape = gb
	gcs.position = Vector3(0, 0.55, 0)
	body.add_child(gcs)
	add_child(body)
