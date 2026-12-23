extends "res://src/content/rare_spot.gd"
const _CRL = preload("res://src/content/rare_look.gd")
const _NS = preload("res://src/gameplay/node_scale.gd")
## Glimmerwing Swarm (SPEC v19 bug-catching family). A small glowing swarm hovering over one spot.
## Caught with a normal net swing (left click with the net, SPEC v21: no "Press E"): the swing's impact
## counts when the swarm is within the net's reach and in front of you.

const N_BUGS := 4
var _bugs: Array = []
var _t := 0.0
var _player: Node3D
var _cb: Callable

func _ready() -> void:
	add_to_group("rare_node")
	var f := fam()
	for i in N_BUGS:
		var b := GameplayAssets.build_bug(Color(f.tint), Color(f.glow))
		if b == null:
			continue
		_NS.fit_bug(b, "", 0.1)          # P64: real-insect scale; the swarm reads by its glow + motes
		add_child(b)
		_CRL.add_rim(b, Color(f.glow), 0.9)
		_bugs.append(b)
	_aura = _CRL.add_aura(self, Color(f.glow), 2.0, 1.0, 0.9)
	_cb = _on_impact

func _process(delta: float) -> void:
	_hook_player()
	if state == GONE:
		return
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(global_position) > 3600.0:
		return             # beyond 60 m: no animation work
	_t += delta
	for i in _bugs.size():
		var a := _t * (0.9 + 0.15 * i) + i * TAU / float(_bugs.size())
		var b: Node3D = _bugs[i]
		b.position = Vector3(cos(a) * 0.45, 1.1 + 0.2 * sin(_t * 2.1 + i), sin(a) * 0.45)
		b.rotation.y = -a
		b.visible = state == READY or i < 2

func _hook_player() -> void:
	var me := Net.local_player()
	if me == _player:
		return
	if is_instance_valid(_player) and _player.is_connected("tool_impact", _cb):
		_player.disconnect("tool_impact", _cb)
	_player = me
	if _player and _player.has_signal("tool_impact"):
		_player.connect("tool_impact", _cb)

func _on_impact(kind: String, _target_pos: Vector3) -> void:
	if kind != "net" or not is_instance_valid(_player) or not can_take(Net.my_id()):
		return
	var f := fam()
	var d := global_position - _player.global_position
	d.y = 0.0
	if d.length() > float(f.reach) + 0.3:
		return
	var fwd := -_player.global_transform.basis.z
	fwd.y = 0.0
	if d.length() > 0.8 and fwd.normalized().dot(d.normalized()) < 0.35:
		return             # swung the other way: a miss (SPEC v21)
	if GameplayTiers.usable_tier("net") < int(f.tier) or Skills.level("bug_catching") < int(f.level):
		Events.toast.emit("You need %s for a %s." % [ResourceNode._a(GameplayTiers.requirement_text("net", int(f.tier))), display_name()], "warn")
		return
	GameplayFx.burst(global_position + Vector3(0, 1.2, 0), "sparkle", Color(f.glow), 14, 0.9)
	Sfx.play("bug_catch", global_position)
	var mgr := _cm()
	if mgr:
		mgr.request_spot_harvest(node_id)

static func _cm() -> Node:
	var t := Engine.get_main_loop() as SceneTree
	return t.get_first_node_in_group("content_manager") if t else null
