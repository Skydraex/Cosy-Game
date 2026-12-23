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
		strip_ground_cards(m)              # P74: the world's own grass is the base, not a baked grass card
		m.position.y -= 0.02               # seated a touch into the terrain grass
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

var _bend_tw: Tween
var _base_basis := Basis()

## Picked (DESIGN v14): the plant is pulled toward the hand, snaps, and springs back upright with nothing left
## over. No wobble, no squash.
func _on_hit_fx(player, _local: bool) -> void:
	var c: Color = def.get("fx", Color("8cc063"))
	var p := global_position + Vector3(0, 0.45, 0)
	var d := dir_from(player)                    # from the picker to the plant
	var axis := Vector3.UP.cross(-d).normalized()
	if axis.length() < 0.5:
		axis = Vector3.RIGHT
	if _bend_tw: _bend_tw.kill()
	else: _base_basis = visual.transform.basis
	var base := _base_basis
	var set_bend := func(a: float) -> void:
		visual.transform.basis = Basis(axis, a) * base
	_bend_tw = create_tween()
	_bend_tw.tween_method(set_bend, 0.0, 0.30, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)      # pulled toward the hand
	_bend_tw.tween_callback(func() -> void:                                                                     # snap
		GameplayFx.burst(p, "petals" if kind == "flower" else "leaves", c, 9, 0.7, -d + Vector3(0, 1.4, 0), 40.0)
		Sfx.play("pickup", p, -8.0, 1.5))
	_bend_tw.tween_method(set_bend, 0.30, 0.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)     # released: back upright
	Sfx.play("leaf_rustle", p)

## P73: picking takes the whole plant. For whoever picked it, it pops out at once (pluck VFX + sound); players who
## haven't picked it yet still see it for the shared harvest window (SPEC v5), then it's gone for everyone and
## regrows later through the normal respawn timer (like trees and rocks). Berry bushes swap to the empty bush.
var _popped := false

func _on_grace_fx(instant: bool, _peer: int) -> void:
	if Net.my_id() in harvested_by:
		_pop_out(instant, 0.10)

func grace_taken(peer: int) -> void:
	super(peer)
	if peer == Net.my_id():
		_pop_out(false, 0.10)

func _on_despawn_fx(instant: bool) -> void:
	_pop_out(instant, 0.0)

func _pop_out(instant: bool, delay: float) -> void:
	if _popped:
		return
	_popped = true
	if _empty:
		_empty.visible = true
		visual.visible = false
		if not instant:
			GameplayFx.shiver(_empty, 0.03, 0.3)
			GameplayFx.burst(global_position + Vector3(0, 0.7, 0), "leaves", Color("5f9e3e"), 8, 0.8)
		return
	if instant:
		visual.visible = false
		return
	var c: Color = def.get("fx", Color("8cc063"))
	var p := global_position + Vector3(0, 0.3, 0)
	var tw := create_tween()
	tw.tween_interval(delay)          # on the snap of the pluck
	tw.tween_callback(func() -> void:
		visual.visible = false
		GameplayFx.burst(p, "petals" if kind == "flower" else "leaves", c, 12, 0.8, Vector3(0, 1.6, 0), 55.0)
		GameplayFx.burst(p, "sparkle", c.lightened(0.5), 5, 0.5)
		Sfx.play("pickup", p, -6.0, 1.7))

func _on_respawn_fx(instant: bool) -> void:
	_popped = false
	if _empty:
		_empty.visible = false
	visual.scale = _base_scale
	visual.visible = true
	if not instant:
		grow_in(visual, 0.9)

# ------------------------------------------------------------------ P74: no baked grass cards
static var _strip_cache: Dictionary = {}   # mesh instance id -> Mesh (the same mesh with ground cards removed)

## Removes flat, wide ground-card surfaces (a baked grass/leaf base or mound: in the lower half of the model and spanning at
## least 60% of its width) from every mesh under `root`. Cached per source mesh.
static func strip_ground_cards(root: Node) -> void:
	if root is MeshInstance3D and (root as MeshInstance3D).mesh:
		var mi := root as MeshInstance3D
		var key := mi.mesh.get_instance_id()
		if not _strip_cache.has(key):
			_strip_cache[key] = _stripped(mi.mesh)
		mi.mesh = _strip_cache[key]
	for c in root.get_children():
		strip_ground_cards(c)

static func _stripped(mesh: Mesh) -> Mesh:
	if not (mesh is ArrayMesh) or mesh.get_surface_count() < 2:
		return mesh
	var total := mesh.get_aabb()
	if total.size.y < 0.01:
		return mesh
	var keep: Array = []
	for i in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(i)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var lo := verts[0]
		var hi := verts[0]
		for v in verts:
			lo = lo.min(v)
			hi = hi.max(v)
		var flat := (hi.y - total.position.y) <= 0.5 * total.size.y     # AD r83: the leafy mound under the flowers goes too
		var wide := maxf(hi.x - lo.x, hi.z - lo.z) >= 0.6 * maxf(total.size.x, total.size.z)
		if not (flat and wide):
			keep.append(i)
	if keep.size() == mesh.get_surface_count() or keep.is_empty():
		return mesh
	var out := ArrayMesh.new()
	for i in keep:
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(i), mesh.surface_get_arrays(i))
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(i))
	return out
