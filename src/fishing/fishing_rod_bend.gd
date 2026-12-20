extends RefCounted
## Bends the held fishing rod toward the fish while it fights (DESIGN v14: rod bend tied to the meter).
## The rod model is rigid, so the mesh itself is re-shaped: every vertex above the grip is pushed sideways by a
## quadratic curve (nothing at the grip, most at the tip). The original mesh is put back on release().
##   const RodBend := preload("res://src/fishing/fishing_rod_bend.gd")
##   var bend := RodBend.new(); bend.attach(player); bend.set_bend(0.6, world_dir); bend.tip(); bend.release()

const GRIP_Y := 0.35        # rod space: below this nothing moves
const TIP_Y := 2.45         # rod space: tip (same value FishingModels.rod_tip uses)
const MAX_OFFSET := 0.62    # rod-space tip deflection at amount 1
const SHORTEN := 0.16       # the tip comes down a little as it bends, so the rod keeps its length

var rod: Node3D
var amount := 0.0
var dir_local := Vector3(0, 0, -1)
var _parts: Array = []      # [{mi, orig: Mesh, arrays: [surface arrays], verts: [PackedVector3Array], to_rod: Transform3D, from_rod: Transform3D}]
var _applied := -1.0
var _applied_dir := Vector3.ZERO

func attach(player: Node3D) -> bool:
	release()
	if player == null or not is_instance_valid(player) or not player.has_method("get_held_node"):
		return false
	var h = player.get_held_node()
	if not (h is Node3D) or not (h as Node3D).is_inside_tree():
		return false
	rod = h
	_collect(rod, Transform3D.IDENTITY, true)
	return not _parts.is_empty()

func _collect(n: Node, xf: Transform3D, is_root: bool) -> void:
	var x := xf
	if not is_root and n is Node3D:
		x = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mesh: Mesh = (n as MeshInstance3D).mesh
		var arrays := []
		var verts := []
		for i in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(i)
			arrays.append(a)
			verts.append(a[Mesh.ARRAY_VERTEX])
		_parts.append({"mi": n, "orig": mesh, "arrays": arrays, "verts": verts, "to_rod": x, "from_rod": x.affine_inverse()})
	for c in n.get_children():
		_collect(c, x, false)

func active() -> bool:
	return rod != null and is_instance_valid(rod) and rod.is_inside_tree() and not _parts.is_empty()

## Offset of a rod-space point for the current bend.
func _offset(p: Vector3, amt: float, d: Vector3) -> Vector3:
	if p.y <= GRIP_Y:
		return Vector3.ZERO
	var k := clampf((p.y - GRIP_Y) / (TIP_Y - GRIP_Y), 0.0, 1.15)
	var k2 := k * k
	return d * (amt * MAX_OFFSET * k2) + Vector3(0, -amt * amt * SHORTEN * k2, 0)

## amount 0..1; world_dir = where the fish pulls the tip (any length).
func set_bend(amt: float, world_dir: Vector3) -> void:
	if not active():
		return
	amount = clampf(amt, 0.0, 1.0)
	var d := rod.global_transform.basis.inverse() * world_dir
	d.y = 0.0
	if d.length() > 0.001:
		dir_local = d.normalized()
	if absf(amount - _applied) < 0.012 and dir_local.distance_to(_applied_dir) < 0.03:
		return
	_applied = amount
	_applied_dir = dir_local
	for part in _parts:
		var mi: MeshInstance3D = part.mi
		if not is_instance_valid(mi):
			continue
		var orig: Mesh = part.orig
		var out := ArrayMesh.new()
		var to_rod: Transform3D = part.to_rod
		var from_rod: Transform3D = part.from_rod
		for i in part.arrays.size():
			var src: PackedVector3Array = part.verts[i]
			var dst := PackedVector3Array()
			dst.resize(src.size())
			for k in src.size():
				var p := to_rod * src[k]
				dst[k] = from_rod * (p + _offset(p, amount, dir_local))
			var arr: Array = part.arrays[i]
			arr[Mesh.ARRAY_VERTEX] = dst
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(i, orig.surface_get_material(i))
		mi.mesh = out

## World position of the (bent) rod tip.
func tip() -> Vector3:
	if not active():
		return Vector3.ZERO
	var p := Vector3(0, TIP_Y, 0)
	return rod.global_transform * (p + _offset(p, amount, dir_local))

func release() -> void:
	for part in _parts:
		if is_instance_valid(part.mi):
			(part.mi as MeshInstance3D).mesh = part.orig
	_parts.clear()
	rod = null
	amount = 0.0
	_applied = -1.0
