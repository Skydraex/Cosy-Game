extends ResourceNode
## Boulders, ore veins and crystal clusters. Sparks + chips per hit, chunks break off as it weakens,
## then it shatters into flying fragments and leaves a little rubble until it respawns.

const ROCK_COL := Color("8f8a84")
const STONE_FALLBACKS := ["rock_single_C.gltf", "rock_single_D.gltf", "rock_single_E.gltf", "rock_single_B.gltf"]

var _rubble: Node3D
var _size := 1.0
var _top := 1.0
var _frac := 1.0
var _base_scale := Vector3.ONE
var _crack_mat: StandardMaterial3D

func _build_visual() -> void:
	var rng := node_rng()
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	var vein: Color = def.get("vein", ROCK_COL)
	var species: String = def.get("species", "stone")
	var m := GameplayAssets.instance([def.get("model", ""), def.get("fallback", "")])
	var s := rng.randf_range(0.9, 1.15)
	if species == "starstone" and not GameplayAssets.exists(def.get("model", "")):
		# no dedicated model yet: tint the crystal fallback starsteel-violet
		if m: _tint(m, vein)
		s *= 1.2
	if m == null:
		if species == "stone":
			m = GameplayAssets.instance(GameplayAssets.KK_NATURE + STONE_FALLBACKS[rng.randi() % STONE_FALLBACKS.size()])
			if m: s *= 6.5
		elif species in ["crystal", "starstone"]:
			m = GameplayAssets.build_crystal_cluster(vein)
		else:
			m = GameplayAssets.build_ore(vein, 1.0)
	if m:
		m.scale = Vector3.ONE * s
		m.rotation.y = rng.randf() * TAU
		visual.add_child(m)
		GameplayAssets.lookdev(m)
		var bb := GameplayAssets.local_aabb(visual)
		_size = maxf(0.4, maxf(bb.size.x, bb.size.z) * 0.5)
		_top = maxf(0.4, bb.end.y)
	_base_scale = visual.scale
	GameplayAssets.set_visibility_range(visual, 220.0)
	add_collision(_size * 0.8, _top * 0.9)
	if def.get("species", "") in ["crystal", "starstone"]:
		var light := OmniLight3D.new()
		light.light_color = vein
		light.light_energy = 0.6
		light.omni_range = 4.0
		light.position = Vector3(0, _top * 0.8, 0)
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 40.0
		light.distance_fade_length = 10.0
		visual.add_child(light)
	# rubble left behind
	_rubble = Node3D.new()
	_rubble.visible = false
	add_child(_rubble)
	var dep := GameplayAssets.instance(String(def.get("model", "")).replace(".glb", "_depleted.glb"))
	if dep:
		dep.rotation.y = rng.randf() * TAU
		_rubble.add_child(dep)
		GameplayAssets.lookdev(dep)
	for i in (0 if dep else 3):
		var p := GameplayAssets.instance(GameplayAssets.KK_NATURE + "rock_single_A.gltf")
		if p == null:
			p = GameplayAssets.mesh_node(GameplayAssets._sphere(0.25, 0.25, 6, 3), ROCK_COL)
		else:
			p.scale = Vector3.ONE * rng.randf_range(1.6, 2.4)
		var a := rng.randf() * TAU
		p.position = Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, _size * 0.6)
		p.rotation.y = rng.randf() * TAU
		_rubble.add_child(p)
	GameplayAssets.set_visibility_range(_rubble, 120.0)

func get_interact_position() -> Vector3:
	return global_position + Vector3(0, _top * 0.5, 0)

func interact_radius() -> float:
	return _size * 0.8 + 2.2

func hp_changed(frac: float) -> void:
	# a chunk breaks off as the rock passes 2/3 and 1/3 health
	for th in [0.66, 0.33]:
		if _frac > th and frac <= th:
			_break_chunk()
	_frac = frac
	if visual and state == READY:
		visual.scale = _base_scale * lerpf(0.86, 1.0, frac)

func _break_chunk() -> void:
	var p := global_position + Vector3(randf_range(-0.3, 0.3), _top * 0.7, randf_range(-0.3, 0.3))
	GameplayFx.burst(p, "stone", ROCK_COL.darkened(0.05), 8, 1.2)
	GameplayFx.burst(p, "dust", Color(0.8, 0.76, 0.7, 0.6), 6, 1.0)

func _on_hit_fx(player, _local: bool) -> void:
	_flash(0.5)
	var d := dir_from(player)
	var hit := global_position + Vector3(0, _top * 0.6, 0) - d * _size * 0.7
	var vein: Color = def.get("vein", ROCK_COL)
	GameplayFx.burst(hit, "sparks", Color(1.0, 0.9, 0.55) if _is_stone() else vein.lightened(0.3), 12, 1.0)
	GameplayFx.burst(hit, "stone", ROCK_COL if _is_stone() else vein.darkened(0.1), 6, 0.9)
	GameplayFx.punch_scale(visual, 0.05, 0.22)
	Sfx.play("mine_" + String(def.get("species", "stone")), hit)
	if def.get("species", "") in ["crystal", "starstone"]:
		Sfx.play("sparkle", hit, -4.0)

## Broken open: a cracked, sunken rock stays for the shared harvest window.
func _on_grace_fx(instant: bool, _peer: int) -> void:
	_frac = 1.0
	if _crack_mat == null:
		_crack_mat = StandardMaterial3D.new()
		_crack_mat.albedo_color = Color(0.18, 0.15, 0.13, 0.35)
		_crack_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_crack_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_apply_overlay(visual, _crack_mat)
	_flash_mat = null   # overlay slot now holds the crack tint
	var cracked := _base_scale * Vector3(1.06, 0.72, 1.06)
	if instant:
		visual.scale = cracked
		return
	var vein: Color = def.get("vein", ROCK_COL)
	var centre := global_position + Vector3(0, _top * 0.5, 0)
	Sfx.play("rock_break", centre)
	GameplayFx.burst(centre, "stone", ROCK_COL.lerp(vein, 0.3), 14, 1.4)
	GameplayFx.burst(centre, "dust", Color(0.82, 0.78, 0.72, 0.7), 12, 1.4)
	var tw := create_tween()
	tw.tween_property(visual, "scale", cracked, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func grace_label() -> String:
	return "Gather from Broken %s" % display_name()

func _on_grace_hit_fx(player) -> void:
	var hit := global_position + Vector3(0, _top * 0.4, 0) - dir_from(player) * _size * 0.6
	GameplayFx.burst(hit, "stone", ROCK_COL, 8, 0.9)
	Sfx.play("mine_" + String(def.get("species", "stone")), hit)

## Grace over: the cracked rock shatters away and leaves rubble until it regrows.
func _on_despawn_fx(instant: bool) -> void:
	_set_collision(false)
	_rubble.visible = true
	_frac = 1.0
	_apply_overlay(visual, null)
	if instant:
		visual.visible = false
		visual.scale = _base_scale
		return
	var vein: Color = def.get("vein", ROCK_COL)
	var centre := global_position + Vector3(0, _top * 0.5, 0)
	Sfx.play("rock_break", centre)
	GameplayFx.burst(centre, "dust", Color(0.82, 0.78, 0.72, 0.75), 18, 1.8)
	GameplayFx.burst(centre, "sparks", vein.lightened(0.3), 16, 1.4)
	_shatter(centre, vein)
	var tw := create_tween()
	tw.tween_property(visual, "scale", _base_scale * 0.2, 0.12).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		visual.visible = false
		visual.scale = _base_scale)
	if not _is_stone():
		GameplayFx.burst(centre, "sparkle", vein.lightened(0.4), 10, 1.0)

## Flying low-poly fragments with simple ballistic motion.
func _shatter(centre: Vector3, vein: Color) -> void:
	var parent := get_parent()
	for i in 9:
		var mi := GameplayAssets.mesh_node(GameplayAssets._sphere(randf_range(0.14, 0.28) * _size, randf_range(0.2, 0.4) * _size, 5, 2),
			vein if (not _is_stone() and i % 3 == 0) else ROCK_COL.lerp(Color("6f6a64"), randf()))
		parent.add_child(mi)
		mi.global_position = centre
		var a := randf() * TAU
		var v := Vector3(cos(a) * randf_range(2.0, 4.0), randf_range(3.0, 6.0), sin(a) * randf_range(2.0, 4.0))
		var spin := Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
		var ground := global_position.y + 0.1
		var tw := mi.create_tween()
		tw.tween_method(func(t: float) -> void:
			var p := centre + v * t + Vector3(0, -9.8, 0) * t * t * 0.5
			p.y = maxf(p.y, ground)
			mi.global_position = p
			mi.rotation = spin * t, 0.0, 0.9, 0.9)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.6).set_delay(0.4)
		tw.tween_callback(mi.queue_free)

func _on_respawn_fx(instant: bool) -> void:
	_apply_overlay(visual, null)
	_flash_mat = null
	_rubble.visible = false
	visual.scale = _base_scale
	visual.visible = true
	_frac = 1.0
	_set_collision(true)
	if not instant:
		grow_in(visual, 1.0)
		GameplayFx.burst(global_position + Vector3(0, 0.3, 0), "dust", Color(0.82, 0.78, 0.72, 0.6), 10, 1.2)

func _is_stone() -> bool:
	return def.get("species", "stone") == "stone"

## Overlay a translucent emissive tint on every mesh (fallback look for starstone).
func _tint(n: Node, c: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.6
	_apply_overlay(n, m)
