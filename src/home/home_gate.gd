class_name HomeGate
extends Node3D
## A gate you walk through to travel (DESIGN v12).
##   kind "home"   → the valley's Home Gate: to your own plot
##   kind "valley" → the return gate inside a plot: back to the valley
## Walking through the arch triggers it; the [E] prompt does the same for anyone who stops in front of it.
## Front is -Z (the direction of travel through the valley gate, see World marker `home_gate`).

const REARM := 1.2      # seconds after any arrival before a gate can fire again

var home: Node = null
var kind := "home"
var _area: Area3D
var _cool := 0.0

func setup(h: Node, k: String, with_placeholder := false) -> void:
	home = h
	kind = k
	name = "HomeGate" if k == "home" else "ReturnGate"
	add_to_group("interactable")
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = 2          # players
	_area.monitorable = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 3.0, 1.0)
	cs.shape = box
	cs.position = Vector3(0, 1.5, 0)
	_area.add_child(cs)
	add_child(_area)
	_area.body_entered.connect(_on_body)
	if with_placeholder: add_child(HomePlot.make_arch())
	_cool = REARM

func _process(delta: float) -> void:
	if _cool > 0.0: _cool -= delta

## Called after every arrival so nobody bounces straight back through.
func rest() -> void:
	_cool = REARM

func _on_body(body: Node) -> void:
	if _cool > 0.0 or home == null or not body.is_in_group("local_player"): return
	if body.has_method("is_local") and not body.is_local(): return
	_go()

func _go() -> void:
	if home.is_travelling(): return
	_cool = REARM
	if kind == "home": home.go_home()
	else: home.leave()

# ---------------------------------------------------------------- interactable contract
func get_interact_text(_player) -> String:
	if home == null or home.is_travelling(): return ""
	return "Go home" if kind == "home" else "Return to the valley"

func interact(_player) -> void:
	_go()

func get_interact_position() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)

func interact_radius() -> float:
	return 3.2
