extends ResourceNode
## Choppable tree: shakes + wood chips per hit, topples away from the chopper, leaves a stump,
## regrows after 2 in-game days.

const CHIP := Color("d7a56b")

var _stump: Node3D
var _height := 6.0
var _base_basis := Basis()
var _base_scale := Vector3.ONE
var _fall_tw: Tween
var _leaf := Color("5f9e3e")
var _chip := CHIP
var _canopy: Node3D

func _build_visual() -> void:
	var rng := node_rng()
	_leaf = def.get("leaf", _leaf)
	_chip = Color(def.get("trunk", CHIP)).lerp(CHIP, 0.4)
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	var jitter := rng.randf_range(0.92, 1.12)
	var m := GameplayAssets.instance(def.get("model", ""))
	if m:
		m.scale *= jitter
	else:
		# Fallback until the Look-dev team's species models land: KayKit tree, sized per species.
		m = GameplayAssets.instance(GameplayAssets.KK_NATURE + String(def.get("fallback", "tree_single_A.gltf")))
		if m:
			m.scale = Vector3.ONE * GameplayAssets.MED_SCALE * float(def.get("scale", 1.0)) * jitter
	if m:
		m.rotation.y = rng.randf() * TAU
		visual.add_child(m)
		GameplayAssets.lookdev(m)
		_canopy = m.find_child("Canopy", true, false) as Node3D
	var bb := GameplayAssets.local_aabb(visual)
	_height = maxf(2.0, bb.end.y)
	_base_basis = visual.transform.basis
	_base_scale = visual.scale
	GameplayAssets.set_visibility_range(visual, 260.0)
	add_collision(float(def.get("trunk_r", 0.45)) + 0.1, 3.0)
	if def.get("species", "") == "starwood":
		var light := OmniLight3D.new()
		light.light_color = _leaf
		light.light_energy = 0.9
		light.omni_range = 7.0
		light.position = Vector3(0, _height * 0.6, 0)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 50.0
		light.distance_fade_length = 15.0
		visual.add_child(light)
	# stump (hidden until felled)
	_stump = GameplayAssets.instance([def.get("stump", ""), "res://assets/custom/nodes/stump.glb"])
	if _stump == null:
		_stump = GameplayAssets.instance(GameplayAssets.KK_NATURE + String(def.get("fallback", "tree_single_A.gltf")).replace(".gltf", "_cut.gltf"))
		if _stump:
			var ss := GameplayAssets.MED_SCALE * float(def.get("scale", 1.0))
			_stump.scale = Vector3(ss, ss * 0.55, ss)
	elif def.get("stump", "") == "" or not GameplayAssets.exists(def.stump):
		_stump.scale *= float(def.get("scale", 1.0))
	if _stump:
		GameplayAssets.lookdev(_stump)
		_stump.name = "Stump"
		_stump.rotation.y = rng.randf() * TAU
		_stump.visible = false
		add_child(_stump)
		GameplayAssets.set_visibility_range(_stump, 160.0)

func get_interact_position() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)

func interact_radius() -> float:
	return float(def.get("trunk_r", 0.45)) + 2.3

func _on_hit_fx(player, _local: bool) -> void:
	_flash(0.35)
	var d := dir_from(player)
	var hit := global_position + Vector3(0, 1.1, 0) - d * 0.45
	GameplayFx.burst(hit, "chips", _chip, 10, 0.9)
	GameplayFx.burst(global_position + Vector3(0, _height * 0.75, 0), "leaves", _leaf, 6, 0.8)
	GameplayFx.shake(visual, 0.03, 0.35)
	if _canopy:
		GameplayFx.shake(_canopy, 0.07, 0.6)
	Sfx.play("chop_" + String(def.get("species", "birch")), hit)
	Sfx.play("leaf_rustle", hit, -6.0)

func _on_deplete_fx(instant: bool, finisher_peer: int) -> void:
	_set_collision(false)
	if _stump:
		_stump.visible = true
	if instant:
		visual.visible = false
		return
	var player = Net.player_nodes.get(finisher_peer)
	var dir := dir_from(player)
	var axis := Vector3.UP.cross(dir).normalized()
	if axis.length() < 0.5: axis = Vector3.RIGHT
	Sfx.play("tree_fall", global_position + Vector3(0, 2, 0))
	GameplayFx.burst(global_position + Vector3(0, _height * 0.8, 0), "leaves", _leaf, 18, 1.2)
	if _fall_tw: _fall_tw.kill()
	_fall_tw = create_tween()
	var set_angle := func(a: float) -> void:
		visual.transform.basis = Basis(axis, a) * _base_basis
	_fall_tw.tween_method(set_angle, 0.0, 1.5, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fall_tw.tween_callback(func() -> void:
		var land := global_position + dir * _height * 0.55 + Vector3(0, 0.3, 0)
		GameplayFx.burst(land, "dust", Color(0.86, 0.8, 0.68, 0.7), 14, 1.6)
		GameplayFx.burst(land + Vector3(0, 0.6, 0), "leaves", _leaf, 22, 1.4))
	_fall_tw.tween_method(set_angle, 1.5, 1.36, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fall_tw.tween_method(set_angle, 1.36, 1.5, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_fall_tw.tween_interval(0.9)
	_fall_tw.tween_callback(func() -> void:
		GameplayFx.burst(global_position + dir * _height * 0.4 + Vector3(0, 0.4, 0), "dust", Color(0.9, 0.84, 0.72, 0.6), 18, 1.8)
		GameplayFx.burst(global_position + dir * _height * 0.4 + Vector3(0, 0.4, 0), "chips", _chip, 12, 1.0))
	_fall_tw.tween_property(visual, "scale", _base_scale * 0.01, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_fall_tw.tween_callback(func() -> void:
		visual.visible = false
		visual.scale = _base_scale
		visual.transform.basis = _base_basis)

func _on_respawn_fx(instant: bool) -> void:
	if _fall_tw: _fall_tw.kill()
	visual.transform.basis = _base_basis
	visual.scale = _base_scale
	visual.visible = true
	if _stump: _stump.visible = false
	_set_collision(true)
	if not instant:
		grow_in(visual, 1.4)
		GameplayFx.burst(global_position + Vector3(0, 0.5, 0), "leaves", _leaf, 10, 0.8)
