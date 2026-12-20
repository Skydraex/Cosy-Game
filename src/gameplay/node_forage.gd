extends ResourceNode
## Berry bushes (swap to an empty bush when picked) and forage patches (mushrooms, wildflowers,
## herbs, fiber grass) that vanish when picked and regrow later.

var _empty: Node3D
var _base_scale := Vector3.ONE

func _build_visual() -> void:
	var rng := node_rng()
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	var m := GameplayAssets.instance(def.get("model", ""))
	if m == null:
		m = _fallback(false)
	var s := rng.randf_range(0.9, 1.15)
	if m:
		m.scale *= s
		m.rotation.y = rng.randf() * TAU
		visual.add_child(m)
	GameplayAssets.lookdev(visual)
	if def.has("glow"):
		var l := OmniLight3D.new()
		l.light_color = def.glow
		l.light_energy = 0.7
		l.omni_range = 3.0
		l.position = Vector3(0, 0.5, 0)
		l.shadow_enabled = false
		visual.add_child(l)
	_base_scale = visual.scale
	GameplayAssets.set_visibility_range(visual, 140.0 if kind == "berry_bush" else 90.0)
	if kind != "berry_bush":
		GameplayAssets.set_shadows(visual, false)
	if def.get("model_empty", "") != "":
		_empty = GameplayAssets.instance(def.model_empty)
		if _empty == null:
			_empty = _fallback(true)
		_empty.scale *= s
		_empty.rotation.y = m.rotation.y if m else 0.0
		_empty.visible = false
		add_child(_empty)
		GameplayAssets.set_visibility_range(_empty, 140.0)
	if def.get("solid", false):
		var bb := GameplayAssets.local_aabb(visual)
		add_collision(maxf(0.3, maxf(bb.size.x, bb.size.z) * 0.35), maxf(0.6, bb.end.y))
	else:
		_radius = 0.3

func _fallback(empty: bool) -> Node3D:
	match kind:
		"berry_bush": return GameplayAssets.build_bush(not empty)
		"mushroom": return GameplayAssets.build_mushrooms()
		"flower": return GameplayAssets.build_flowers(Color("f2a6c8"))
		"herb": return GameplayAssets.build_flowers(Color("b6e08a"))
		"moonpetal":
			var f := GameplayAssets.build_flowers(Color("eef4ff"))
			for c in f.get_children():
				if c is MeshInstance3D and (c as MeshInstance3D).mesh is SphereMesh:
					c.material_override = GameplayAssets.mat(Color("eef4ff"), 0.4, 1.5)
			return f
		_: return GameplayAssets.build_grass()

func get_interact_position() -> Vector3:
	return global_position + Vector3(0, 0.3, 0)

func interact_radius() -> float:
	return _radius + 2.0

func _on_hit_fx(_player, _local: bool) -> void:
	var c: Color = def.get("fx", Color("8cc063"))
	var p := global_position + Vector3(0, 0.45, 0)
	GameplayFx.burst(p, "petals" if kind == "flower" else "leaves", c, 10, 0.8)
	Sfx.play("leaf_rustle", p)
	GameplayFx.shake(visual, 0.12, 0.3)

## Picked: the patch looks picked-over (smaller) but others can still take their share.
func _on_grace_fx(instant: bool, _peer: int) -> void:
	var picked := _base_scale * Vector3(0.82, 0.7, 0.82)
	if instant:
		visual.scale = picked
		return
	var tw := create_tween()
	tw.tween_property(visual, "scale", picked, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _on_despawn_fx(instant: bool) -> void:
	if _empty:
		_empty.visible = true
		visual.visible = false
		if not instant:
			GameplayFx.punch_scale(_empty, 0.12, 0.35)
			GameplayFx.burst(global_position + Vector3(0, 0.7, 0), "leaves", Color("5f9e3e"), 8, 0.8)
		return
	if instant:
		visual.visible = false
		return
	var tw := create_tween()
	tw.tween_property(visual, "scale", _base_scale * Vector3(1.25, 0.6, 1.25), 0.08)
	tw.tween_property(visual, "scale", _base_scale * 0.01, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		visual.visible = false
		visual.scale = _base_scale)

func _on_respawn_fx(instant: bool) -> void:
	if _empty:
		_empty.visible = false
	visual.scale = _base_scale
	visual.visible = true
	if not instant:
		grow_in(visual, 0.9)
