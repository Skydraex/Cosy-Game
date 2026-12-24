extends Node3D
## AD r99 walkthrough: "E  Sit" on the village square's benches (the plaza benches and the blossom tree's ring bench).
## Stands at the bench's seat marker (0.42 m in front of the bench, facing out); Player.sit_on_seat plays the bench-sit
## clips, whose sit-down moves the hips 0.40 m back onto the seat. Any move input stands you up again (Player).
## Interaction contract as SocialSpot / hearth_plaque.gd. Basis +Z = the way the sitter faces.

const BUSY_R := 0.55       # a villager already sitting here: no prompt

func _ready() -> void:
	add_to_group("interactable")

func _taken() -> bool:
	for n in get_tree().get_nodes_in_group("npc"):
		if n is Node3D and (n as Node3D).global_position.distance_to(global_position) < BUSY_R:
			return true
	return false

func get_interact_text(player) -> String:
	if player and player.has_method("is_sitting") and player.is_sitting(): return ""
	return "" if _taken() else "Sit"

func interact(player) -> void:
	if player == null or not player.has_method("sit_on_seat") or _taken(): return
	var f := global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	# the bench's collider would push the sitter's capsule off the front edge (P51 does the same for home seats):
	# ignore whatever is under the seat while seated, restore it once they stand
	var ignore: Array = []
	if player is PhysicsBody3D:
		var q := PhysicsShapeQueryParameters3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 0.2
		q.shape = sph
		q.transform = Transform3D(Basis(), global_position - f * 0.42 + Vector3.UP * 0.45)   # seat height, clear of the ground
		q.exclude = [(player as PhysicsBody3D).get_rid()]
		for hit in get_world_3d().direct_space_state.intersect_shape(q, 8):
			var body = hit.get("collider")
			if body is StaticBody3D and not ignore.has(body):
				ignore.append(body)
				(player as PhysicsBody3D).add_collision_exception_with(body)
	if not player.sit_on_seat(global_position, global_position + f * 2.0):
		_restore(player, ignore)
		return
	while is_instance_valid(player) and player.is_sitting():
		await get_tree().create_timer(0.1).timeout
	_restore(player, ignore)

func _restore(player, ignore: Array) -> void:
	if not is_instance_valid(player): return
	for body in ignore:
		if is_instance_valid(body): (player as PhysicsBody3D).remove_collision_exception_with(body)

func get_interact_position() -> Vector3:
	return global_position

func interact_radius() -> float:
	return 1.6
