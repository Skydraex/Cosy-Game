class_name BugCritter
extends Node3D
## One wandering bug (cosmetic, local to each client). Flutters/crawls around its home point,
## flaps WingL/WingR, flees from players running close. Interactable with a bug net.

## tier = minimum bug-net tier (SPEC DESIGN v2 §B).
const SPECIES := {
	"ladybug": {"tier": 1, "fly": false, "speed": 0.35, "flap": 0.0, "amp": 0.0, "hmin": 0.0, "hmax": 0.0, "xp": 12, "color": Color("d9372b"), "wing": Color("d9372b")},
	"butterfly": {"tier": 1, "fly": true, "speed": 1.3, "flap": 7.0, "amp": 1.1, "hmin": 0.7, "hmax": 2.0, "xp": 12, "color": Color("f29b4b"), "wing": Color("ffcf6e")},
	"beetle": {"tier": 2, "fly": false, "speed": 0.45, "flap": 0.0, "amp": 0.0, "hmin": 0.0, "hmax": 0.0, "xp": 20, "color": Color("3f5c3a"), "wing": Color("2f4a2c")},
	"dragonfly": {"tier": 2, "fly": true, "speed": 3.2, "flap": 30.0, "amp": 0.35, "hmin": 0.6, "hmax": 1.8, "xp": 24, "color": Color("3fa7b5"), "wing": Color(0.85, 0.95, 1.0, 0.6)},
	"moth": {"tier": 3, "fly": true, "speed": 1.6, "flap": 12.0, "amp": 0.8, "hmin": 0.9, "hmax": 2.4, "xp": 34, "color": Color("b9a68e"), "wing": Color("d9ccb5")},
	"firefly": {"tier": 3, "fly": true, "speed": 0.9, "flap": 18.0, "amp": 0.5, "hmin": 0.5, "hmax": 2.6, "xp": 36, "color": Color("3d3a2a"), "wing": Color(1, 1, 0.9, 0.6), "glow": Color("ffe36b")},
	"jewel_beetle": {"tier": 4, "fly": false, "speed": 0.55, "flap": 0.0, "amp": 0.0, "hmin": 0.0, "hmax": 0.0, "xp": 60, "color": Color("2fbf8f"), "wing": Color("8f5fd8")},
	"starwing": {"tier": 5, "fly": true, "speed": 1.4, "flap": 6.0, "amp": 1.0, "hmin": 1.0, "hmax": 2.8, "xp": 110, "color": Color("6b5bd8"), "wing": Color(0.75, 0.7, 1.0, 0.8), "glow": Color("b9a8ff")},
}
## P64: real-insect scale (NodeScale.BUG_SIZE); a soft glint keeps them readable instead of size.
const NodeScale := preload("res://src/gameplay/node_scale.gd")

var species := "butterfly"
var spec: Dictionary
var spawner: Node
var point_index := -1
var home := Vector3.ZERO
var origin := Vector3.ZERO
var _target := Vector3.ZERO
var _vel := Vector3.ZERO
var _t := 0.0
var _flee := 0.0
var _caught := false
var _wing_l: Node3D
var _wing_r: Node3D
var _model: Node3D
var _light: OmniLight3D
var _hover := 0.0

func _ready() -> void:
	spec = SPECIES.get(species, SPECIES.butterfly)
	# SPEC v21: no "Press E" on bugs; the net swing (left click) catches them if its sweep contains them
	add_to_group("bug")
	_t = randf() * 10.0
	var it := ItemDB.get_item(species)
	_model = GameplayAssets.instance(it.get("model", ""))
	if _model == null:
		_model = GameplayAssets.build_bug(spec.color, spec.wing)
	var bug_size := NodeScale.fit_bug(_model, species)
	add_child(_model)
	NodeScale.add_glint(self, Color(spec.get("glow", spec.color)).lightened(0.15), bug_size)
	_wing_l = _model.find_child("WingL", true, false) as Node3D
	_wing_r = _model.find_child("WingR", true, false) as Node3D
	GameplayAssets.set_shadows(_model, false)
	if spec.has("glow"):
		var g := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = bug_size * 0.3
		sm.height = bug_size * 0.6
		sm.radial_segments = 8
		sm.rings = 4
		g.mesh = sm
		g.material_override = GameplayAssets.mat(spec.glow, 0.5, 3.0)
		g.position = Vector3(0, 0, bug_size * 0.4)
		add_child(g)
		_light = OmniLight3D.new()
		_light.light_color = spec.glow
		_light.light_energy = 0.6
		_light.omni_range = 2.2
		_light.shadow_enabled = false
		add_child(_light)
	origin = home
	_pick_target()
	global_position = _target if spec.fly else home

func get_interact_text(_player) -> String:
	if _caught:
		return ""
	var tier: int = spec.get("tier", 1)
	if GameplayTiers.usable_tier("net") < tier:
		return "%s  ·  needs %s" % [ItemDB.display_name(species), GameplayTiers.requirement_text("net", tier)]
	return "Catch %s" % ItemDB.display_name(species)

func get_interact_position() -> Vector3:
	return global_position

func interact_radius() -> float:
	return 3.2

func interact(player) -> void:
	if spawner and not _caught:
		spawner.swing(player, self)

func is_caught() -> bool:
	return _caught

func _pick_target() -> void:
	var a := randf() * TAU
	var r := randf_range(0.5, 3.5)
	var p := home + Vector3(cos(a) * r, 0, sin(a) * r)
	var gy := GameplayAssets.ground_y(p.x, p.z, home.y)
	p.y = gy + (randf_range(spec.hmin, spec.hmax) if spec.fly else 0.04)
	_target = p
	_hover = randf_range(0.3, 1.5) if species == "dragonfly" else 0.0

## Startle: fly off away from a threat for a moment.
func startle(from: Vector3) -> void:
	if _caught or _flee > 0.0:
		return
	_flee = 2.2
	var away := global_position - from
	away.y = 0
	away = away.normalized() if away.length() > 0.01 else Vector3.RIGHT
	home = origin + (home - origin + away * 4.0).limit_length(10.0)
	_target = global_position + away * 6.0 + Vector3(0, 2.5 if spec.fly else 0.0, 0)
	if not spec.fly:
		_target.y = GameplayAssets.ground_y(_target.x, _target.z, global_position.y) + 0.04
	Sfx.play("bug_flutter", global_position)

func _process(delta: float) -> void:
	if _caught:
		return
	_t += delta
	var speed: float = spec.speed
	if _flee > 0.0:
		_flee -= delta
		speed *= 3.2
		if _flee <= 0.0:
			_pick_target()
	if _hover > 0.0:
		_hover -= delta
		speed = 0.0
	var to := _target - global_position
	if to.length() < 0.25 and _flee <= 0.0 and _hover <= 0.0:
		_pick_target()
	var desired := to.normalized() * speed if to.length() > 0.01 else Vector3.ZERO
	_vel = _vel.lerp(desired, 1.0 - exp(-(4.0 if species == "dragonfly" else 2.0) * delta))
	var p := global_position + _vel * delta
	if species == "butterfly" or species == "moth":
		p.y += sin(_t * 5.0) * 0.6 * delta * 2.0
	elif species == "firefly":
		p.y += sin(_t * 1.3) * 0.15 * delta
	if not spec.fly:
		p.y = GameplayAssets.ground_y(p.x, p.z, p.y) + 0.04
	global_position = p
	var flat := Vector3(_vel.x, 0, _vel.z)
	if flat.length() > 0.05:
		var yaw := atan2(-flat.x, -flat.z)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-6.0 * delta))
	# wings
	if _wing_l and spec.flap > 0.0:
		var f: float = spec.flap * (1.6 if _flee > 0.0 else 1.0)
		var a: float = (sin(_t * TAU * f) * 0.5 + 0.5) * spec.amp
		if species == "butterfly":
			a = (sin(_t * TAU * f * (0.6 + 0.4 * sin(_t * 1.7))) * 0.5 + 0.5) * spec.amp  # lazy, irregular
		_wing_l.rotation.z = a
		if _wing_r: _wing_r.rotation.z = -a
	if _light:
		_light.light_energy = 0.25 + 0.55 * (0.5 + 0.5 * sin(_t * 2.2))

func caught(by: Node3D) -> void:
	_caught = true
	remove_from_group("interactable")
	var dest := by.global_position + Vector3(0, 1.4, 0) if is_instance_valid(by) else global_position
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "global_position", dest, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.35)
	tw.chain().tween_callback(queue_free)
