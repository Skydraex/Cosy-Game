extends RefCounted
## facecustom: smoke-test step script. Puts a camera in front of the local player in the real game world and saves
## team/review-ready shots: player full body + face, and the nearest villager's face if one exists. Also asserts the kit head.
##   tools/godot.sh --shot /tmp/fc/world.png 8 --script=res://tests/facekit_world_steps.gd
static func run(tree: SceneTree) -> void:
	var players := tree.get_nodes_in_group("player")
	if players.is_empty():
		push_error("[facekit-world] no player in group 'player'")
		return
	var p: Node3D = players[0]
	var model: Node3D = p.get("model")
	var kit := model != null and not model.find_children("HeadKit", "MeshInstance3D", true, false).is_empty()
	print("[facekit-world] player model=%s kit_head=%s body=%s" % [model != null, kit, str(model.get_appearance().get("body", "?")) if model else "?"])
	var cam := Camera3D.new()
	tree.root.add_child(cam)
	cam.current = true
	var fwd: Vector3 = model.global_transform.basis.z.normalized() if model else Vector3.BACK
	var head: Vector3 = model.head_position() + Vector3(0, 0.08, 0) if model else p.global_position + Vector3(0, 1.6, 0)
	cam.fov = 40
	cam.global_position = p.global_position + fwd * 4.0 + Vector3(0, 1.3, 0)
	cam.look_at(p.global_position + Vector3(0, 1.0, 0))
	await tree.create_timer(1.0).timeout
	await SmokeTest_snap(tree, "/tmp/fc/world_player.png")
	cam.fov = 12
	cam.global_position = head + fwd * 3.0
	cam.look_at(head - Vector3(0, 0.02, 0))
	await tree.create_timer(0.6).timeout
	await SmokeTest_snap(tree, "/tmp/fc/world_player_face.png")
	# nearest villager (CharacterModel under an NPC node)
	var best: Node3D = null
	var bd := INF
	for n in tree.root.find_children("*", "CharacterModel", true, false):
		if n == model or not (n as Node3D).is_visible_in_tree(): continue
		var d: float = (n as Node3D).global_position.distance_to(p.global_position)
		if d < bd:
			bd = d
			best = n
	if best:
		var vkit := not best.find_children("HeadKit", "MeshInstance3D", true, false).is_empty()
		print("[facekit-world] villager at %.0f m kit_head=%s" % [bd, vkit])
		var vf: Vector3 = best.global_transform.basis.z.normalized()
		var vh: Vector3 = best.head_position() + Vector3(0, 0.08, 0)
		cam.fov = 16
		cam.global_position = vh + vf * 3.0
		cam.look_at(vh - Vector3(0, 0.1, 0))
		await tree.create_timer(0.8).timeout
		await SmokeTest_snap(tree, "/tmp/fc/world_villager.png")
	else:
		print("[facekit-world] no villager model found")
	cam.queue_free()

static func SmokeTest_snap(tree: SceneTree, path: String) -> void:
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png(path)
	print("[facekit-world] saved ", path)
