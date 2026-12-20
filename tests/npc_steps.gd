extends RefCounted
## NPC team screenshot steps:
##   tools/godot.sh --shot /tmp/n.png 8 --script=res://tests/npc_steps.gd [--npcout=/tmp/npc]
## Saves <out>_work.png, <out>_plaza.png, <out>_dialogue.png, <out>_night.png and prints villager states.

static func _set_hour(npcs, h: float) -> void:
	GameState.world.time.minute = int(h * 60.0)
	npcs.resync()

static func _dump(npcs, tag: String) -> void:
	for id in npcs.npc_ids():
		var v = npcs.get_npc(id)
		print("[npc] %s %s at %s state=%s do=%s anim=%s hidden=%s" % [tag, id, v.global_position.snapped(Vector3.ONE * 0.1), v.state, v.activity(), v.net_anim, v.net_hidden])

static func _cam(tree: SceneTree, from: Vector3, to: Vector3) -> Camera3D:
	var cam: Camera3D = tree.root.get_node_or_null("NpcTestCam")
	if cam == null:
		cam = Camera3D.new()
		cam.name = "NpcTestCam"
		cam.fov = 55
		tree.root.add_child(cam)
	cam.global_position = from
	cam.look_at(to, Vector3.UP)
	cam.current = true
	return cam

static func run(tree: SceneTree) -> void:
	var out := "/tmp/npc"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--npcout="): out = a.substr(9)
	var npcs = tree.root.get_node_or_null("Main/WorldRoot/NPCs")
	var smoke = tree.root.get_node("SmokeTest")
	print("[npc] source=", npcs.data.source, " ids=", npcs.npc_ids())
	# --- morning work
	_set_hour(npcs, 9.6)
	await tree.create_timer(2.5).timeout
	_dump(npcs, "work")
	var worker = npcs.get_npc("brann") if npcs.get_npc("brann") else npcs.get_npc(npcs.npc_ids()[0])
	var wp: Vector3 = worker.global_position
	var wf: Vector3 = Vector3(sin(worker._yaw), 0, cos(worker._yaw))
	_cam(tree, wp + wf * 4.5 + Vector3(1.5, 2.2, 0), wp + Vector3(0, 1.0, 0))
	await tree.create_timer(1.0).timeout
	await smoke.snap(out + "_work.png")
	# --- noon at the plaza: conversations with bubbles
	_set_hour(npcs, 12.6)
	await tree.create_timer(1.5).timeout
	_dump(npcs, "noon")
	# find the biggest cluster of villagers and frame it
	var best = null
	var best_n := 0
	for id in npcs.npc_ids():
		var v = npcs.get_npc(id)
		if v.net_hidden: continue
		var n := 0
		for id2 in npcs.npc_ids():
			var v2 = npcs.get_npc(id2)
			if not v2.net_hidden and v2.global_position.distance_to(v.global_position) < 6.0: n += 1
		if n > best_n:
			best_n = n
			best = v
	var group: Array = []
	for id2 in npcs.npc_ids():
		var v2 = npcs.get_npc(id2)
		if not v2.net_hidden and v2.global_position.distance_to(best.global_position) < 6.0: group.append(id2)
	print("[npc] cluster ", group)
	if group.size() >= 2:
		npcs._run_convo("test", group.slice(0, 2), [
			{"who": group[0], "text": "Have you tried the honey rolls today? Still warm!"},
			{"who": group[1], "text": "Twice. Don't tell anyone."}])
	await tree.create_timer(0.8).timeout
	var c: Vector3 = best.global_position
	_cam(tree, c + Vector3(5.0, 3.0, 6.0), c + Vector3(0, 1.4, 0))
	await tree.create_timer(0.6).timeout
	await smoke.snap(out + "_plaza.png")
	await tree.create_timer(3.0).timeout
	await smoke.snap(out + "_plaza2.png")
	# --- talk to a villager: dialogue box
	var me = Net.local_player()
	var tv = best
	var tf: Vector3 = Vector3(sin(tv._yaw), 0, cos(tv._yaw))
	me.global_position = tv.global_position + tf * 1.8
	var cam: Camera3D = tree.root.get_node_or_null("NpcTestCam")
	if cam: cam.current = false
	var pc = me.get("camera")
	if pc and pc is Node and pc.has_method("make_current"): pc.make_current()
	Inventory.add("wild_berries", 3)
	for i in 9:
		if Inventory.slots[i].get("id", "") == "wild_berries": Inventory.select(i)
	npcs.open_talk(tv.id, me)
	await tree.create_timer(2.5).timeout
	await smoke.snap(out + "_dialogue.png")
	npcs._box_result.emit(0)          # first choice (gift)
	await tree.create_timer(2.5).timeout
	await smoke.snap(out + "_gift.png")
	npcs._box_result.emit(-2)
	await tree.create_timer(0.5).timeout
	# --- rain
	var w = tree.root.get_node_or_null("Main/WorldRoot/Weather")
	if w and w.has_method("force_weather"):
		w.force_weather("rain", 120, true)
		await tree.create_timer(4.0).timeout
		_set_hour(npcs, 15.5)
		await tree.create_timer(3.0).timeout
		_dump(npcs, "rain")
		var rv = null
		for id in npcs.npc_ids():
			var v = npcs.get_npc(id)
			if not v.net_hidden and v.net_umbrella: rv = v
		if rv:
			_cam(tree, rv.global_position + Vector3(4, 2.5, 4), rv.global_position + Vector3(0, 1.2, 0))
			await tree.create_timer(0.8).timeout
			await smoke.snap(out + "_rain.png")
		w.force_weather("clear", 120, true)
	# --- night: asleep indoors
	_set_hour(npcs, 23.5)
	await tree.create_timer(1.5).timeout
	_dump(npcs, "night")
