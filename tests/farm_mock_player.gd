extends Node3D
## Minimal stand-in for the Player team's Player (same API surface Farm uses), built on CharacterModel.
## Only used by tests/farm_*.gd while the real player is missing.

var peer_id := 1
var display_name := "Tester"
var model: Node3D = null
var _busy := false

func _ready() -> void:
	add_to_group("player")
	add_to_group("local_player")
	Net.register_player_node(peer_id, self)
	if ResourceLoader.exists("res://src/player/character_model.gd"):
		model = load("res://src/player/character_model.gd").new()
		add_child(model)
		model.rotation.y = PI  # CharacterModel faces +Z; players face -Z
		if model.has_method("set_appearance"):
			model.set_appearance(model.default_appearance())

func is_local() -> bool: return true
func is_busy() -> bool: return _busy
func cancel_action() -> void: _busy = false

func get_aim_point() -> Vector3:
	var f := -global_transform.basis.z
	f.y = 0
	return global_position + f.normalized() * 1.6

func face_towards(p: Vector3) -> void:
	var d := p - global_position
	d.y = 0
	if d.length() > 0.01:
		rotation.y = atan2(-d.x, -d.z)

func play_action(anim: String, duration: float = -1, held_model: String = "", _lock_move := true) -> void:
	_busy = true
	var clip := 1.0
	if model:
		model.set_held(held_model)
		model.play(anim, false)
		clip = model.anim_length(anim)
	await get_tree().create_timer(duration if duration > 0 else clip).timeout
	if model:
		model.set_held("")
		if model.has_method("play_locomotion"): model.play_locomotion()
	_busy = false

func emote(_n: String) -> void: pass
func set_input_locked(_b: bool) -> void: pass
