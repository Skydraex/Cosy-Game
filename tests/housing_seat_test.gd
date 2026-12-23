extends RefCounted
## P51 / P52 (owner v0.2.2): sit on every Farm seat type and lie on the bed, each in 4 rotations, with the REAL Player:
##   hips within 5 cm of the seat anchor (flat) / of the bed's long axis, facing within 5°, no drift while seated or
##   lying (WASD can't move the body), and a clean stand-up (any move input stands you up, clear of the furniture).
##   tools/godot.sh --headless res://tests/farm_iso.tscn -- --players=1 --script=res://tests/housing_seat_test.gd
## Prints "[seat] PASS|FAIL ..." and "[seat] RESULT pass=N fail=N". (Interiors' tavern / dice stools: team/inbox/interiors.md.)

static var passes := 0
static var fails := 0

static func check(c: bool, what: String) -> bool:
	if c: passes += 1
	else: fails += 1
	print("[seat] %s %s" % ["PASS" if c else "FAIL", what])
	return c

static func wait(tree: SceneTree, s: float) -> void:
	await tree.create_timer(s).timeout

static func flat_angle(a: Vector3, b: Vector3) -> float:
	a.y = 0.0
	b.y = 0.0
	if a.length() < 0.001 or b.length() < 0.001: return 180.0
	return rad_to_deg(a.normalized().angle_to(b.normalized()))

static func run(tree: SceneTree) -> void:
	var farm: FarmManager = load("res://tests/farm_logic.gd").ensure_farm(tree)
	var me: Node3D = null
	for i in 120:
		me = Net.local_player()
		if me: break
		await tree.process_frame
	check(me != null and me.has_method("sit_on_seat"), "real Player spawned")
	if me == null: return _done()
	for it in [{"id": "plank", "name": "Plank"}, {"id": "fiber", "name": "Fiber"}, {"id": "iron_bar", "name": "Iron Bar"}]:
		if not ItemDB.has(it.id): ItemDB.register(it)
	Skills.add_xp("building", 300000)
	var pid := 1
	farm.claim_plot(pid)
	await tree.process_frame
	var c: Vector3 = FarmManager.plot_center(pid)
	# a floor the body can stand on (the iso scene has only a picture of grass)
	var floor := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(80, 1, 80)
	cs.shape = bs
	cs.position = Vector3(c.x, -0.5, c.z)
	floor.add_child(cs)
	tree.root.get_node("Main/WorldRoot").add_child(floor)
	var i := 0
	for id in ["chair", "armchair", "couch", "bed"]:
		for r in [0.0, 90.0, 180.0, 270.0]:
			var spot := c + Vector3(-10.0 + (i % 4) * 5.0, 0, -8.0 + (i / 4) * 5.0)
			i += 1
			Inventory.add(id, 1)
			farm.place_building(pid, id, spot, r, true)
			await wait(tree, 0.3)
			var node: FarmBuilding = null
			for b in farm.plot_nodes[pid].buildings.values():
				if b.bid == id and b.global_position.distance_to(spot) < 0.05: node = b
			if not check(node != null, "%s placed at %d°" % [id, int(r)]): continue
			me.global_position = node.global_position + Vector3(0, 0.05, 2.2)
			me.velocity = Vector3.ZERO
			await wait(tree, 0.3)
			if id == "bed": await _lie(tree, farm, me, node, r)
			else: await _sit(tree, farm, me, node, id, r)
	_done()

static func _sit(tree: SceneTree, farm: FarmManager, me: Node3D, seat: FarmBuilding, id: String, r: float) -> void:
	var tag := "%s %d°" % [id, int(r)]
	farm.sit_with(me, seat)   # (runs until you stand up)
	await wait(tree, CharacterModel.anim_length("hv/sit_bench_down") + 0.8)
	check(me.is_sitting(), tag + ": seated")
	var hp: Variant = FarmManager.hips_of(me)
	var anchor := seat.seat_anchor()
	var off := Vector2(hp.x - anchor.x, hp.z - anchor.z).length() if hp != null else 9.0
	check(off <= 0.05, tag + ": hips on the seat anchor (%.3f m)" % off)
	var fwd := seat.global_transform.basis.z
	var face := -me.global_transform.basis.z
	var ang := flat_angle(face, fwd)
	check(ang <= 5.0, tag + ": facing the seat's front (%.1f°)" % ang)
	# no drift: one second seated, the body stays put
	var p0 := me.global_position
	await wait(tree, 1.0)
	check(me.global_position.distance_to(p0) < 0.01 and me.is_sitting(), tag + ": no drift while seated (%.3f m)" % me.global_position.distance_to(p0))
	# a move key stands you up (no floating around in the pose), clear of the seat
	Input.action_press("move_forward")
	await wait(tree, 0.15)
	Input.action_release("move_forward")
	await wait(tree, 0.3)
	check(not me.is_sitting(), tag + ": a move key stands you up")
	await wait(tree, 0.8)
	check(_clear(me), tag + ": standing clear of the furniture after getting up")

static func _lie(tree: SceneTree, farm: FarmManager, me: Node3D, bed: FarmBuilding, r: float) -> void:
	var tag := "bed %d°" % int(r)
	farm.lie_down_with(me, bed)
	await wait(tree, CharacterModel.anim_length("hv/bed_get_in") + 1.0)
	check(farm.is_lying(), tag + ": lying")
	var ax: Array = bed.bed_axis()
	var hp: Variant = FarmManager.hips_of(me)
	var perp := 9.0
	var ang := 180.0
	if hp != null:
		var rel := Vector3(hp.x - ax[0].x, 0, hp.z - ax[0].z)
		perp = (rel - ax[1] * rel.dot(ax[1])).length()
		var sk: Skeleton3D = me.get("model").get("skeleton")
		var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("Head")).origin
		ang = flat_angle(head - (hp as Vector3), -ax[1])   # head toward the headboard (-Z of the bed)
	check(perp <= 0.05, tag + ": hips on the bed's long axis (%.3f m)" % perp)
	check(ang <= 5.0, tag + ": lying along the bed, head to the pillow (%.1f°)" % ang)
	var p0 := me.global_position
	await wait(tree, 0.8)
	check(me.global_position.distance_to(p0) < 0.01 and farm.is_lying(), tag + ": no drift while lying (%.3f m)" % me.global_position.distance_to(p0))
	# a move key gets you up (beside the bed); the body never slides around in the lying pose
	Input.action_press("move_left")
	await wait(tree, 0.1)
	Input.action_release("move_left")
	await wait(tree, CharacterModel.anim_length("hv/bed_get_out") + 0.8)
	check(not farm.is_lying(), tag + ": a move key gets you up")
	check(_clear(me), tag + ": standing clear of the bed after getting up")

## The player's capsule (a slightly slimmer one) overlaps no furniture collider.
static func _clear(me: Node3D) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), me.global_position + Vector3(0, 1.05, 0))
	q.exclude = [(me as CollisionObject3D).get_rid()]
	for h in me.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var col: Object = h.collider
		if col is Node and (col as Node).get_parent() is FarmBuilding: return false
	return true

static func _done() -> void:
	print("[seat] RESULT pass=%d fail=%d" % [passes, fails])
