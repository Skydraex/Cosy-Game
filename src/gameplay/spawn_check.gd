extends RefCounted
## Spawn sanity for small ambient/gatherable spawns (QA S2: nothing may spawn inside or under a collider).
## clear_at(): a capsule overlap test at the spot plus a ground ray from above; false if a wall, prop or roof is there.
## No class_name: preload("res://src/gameplay/spawn_check.gd").

const RAY_UP := 4.0

## pos = the foot point on the ground. radius/height = the space the thing needs. `exclude` = RIDs to ignore.
static func clear_at(world: World3D, pos: Vector3, radius := 0.35, height := 0.8, exclude: Array = []) -> bool:
	if world == null:
		return true
	var space := world.direct_space_state
	if space == null:
		return true
	# 1) nothing overhead: a ray from above must land on (about) this ground height, not on a roof, wall top or prop
	var rq := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * RAY_UP, pos + Vector3.DOWN * 0.5)
	rq.exclude = exclude
	var hit := space.intersect_ray(rq)
	if not hit.is_empty() and float(hit.position.y) > pos.y + 0.35:
		return false
	var ex: Array = exclude.duplicate()
	if not hit.is_empty():
		ex.append(hit.rid)        # the ground itself (terrain chunk) under the spot: slopes must not count as "inside"
	# 2) nothing inside: a capsule standing on the spot must not overlap any collider
	var cap := CapsuleShape3D.new()
	cap.radius = radius
	cap.height = maxf(height, radius * 2.0 + 0.01)
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = cap
	sq.transform = Transform3D(Basis.IDENTITY, pos + Vector3.UP * (cap.height * 0.5 + 0.08))
	sq.exclude = ex
	sq.collide_with_areas = false
	return space.intersect_shape(sq, 1).is_empty()

## First of `tries` jittered spots around `center` that is clear (y from ground_y); Vector3.INF when none.
static func find_clear(world: World3D, center: Vector3, jitter: float, tries := 6, radius := 0.35, height := 0.8) -> Vector3:
	for i in tries:
		var p := center + (Vector3(randf_range(-jitter, jitter), 0, randf_range(-jitter, jitter)) if i > 0 else Vector3.ZERO)
		p.y = GameplayAssets.ground_y(p.x, p.z, center.y)
		if clear_at(world, p, radius, height):
			return p
	return Vector3.INF
