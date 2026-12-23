extends RefCounted
## SPEC v35 showcase frames from the REAL game (villagers on their schedules, the dog, Wildlife's birds, the square's
## butterflies/fireflies, HUD hidden). Run exclusive (Forward+ full world):
##   HV_HEAVY=1 tools/godot.sh --shot /tmp/x.png 8 --script=res://tests/village_game_shots.gd -- --vout=/tmp/vsq --vprefix=show_ --vhours=13,18.8,21.5
## (via a private copy: HV_HEAVY=1 godot.bin --path <copy> ... res://tests/smoke_test.tscn -- --autostart --secs=8 --script=...)
const VIEWS := preload("res://tests/village_shots.gd").VIEWS

static func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.substr(key.length() + 3)
	return def

static func run(tree: SceneTree) -> void:
	var out := _arg("vout", "/tmp/vsq")
	DirAccess.make_dir_recursive_absolute(out)
	var prefix := _arg("vprefix", "show_")
	var hours := _arg("vhours", "13").split(",", false)
	var smoke = tree.root.get_node("SmokeTest")
	var w = tree.get_first_node_in_group("world")
	var npcs = tree.root.get_node_or_null("Main/WorldRoot/NPCs")
	for cl in tree.root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	var me = Net.local_player() if Net.has_method("local_player") else null
	var cam := Camera3D.new()
	cam.name = "VillageShowCam"
	cam.fov = 60.0
	cam.far = 1500.0
	tree.root.add_child(cam)
	for hs in hours:
		var h := float(hs)
		GameState.world.time.minute = int(h * 60.0)
		if w and w.sky: w.sky.force_hour(h)
		if npcs and npcs.has_method("resync"): npcs.resync()
		await tree.create_timer(4.0).timeout
		if npcs:
			for id in npcs.npc_ids():
				var v = npcs.get_npc(id)
				print("[show] %s %s at %s do=%s hidden=%s" % [hs, id, v.global_position.snapped(Vector3.ONE * 0.1), v.activity(), v.net_hidden])
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 46.0
		cam.global_position = Vector3(0, 90, 1.0)
		cam.look_at(Vector3(0, 0, 1.0), Vector3(0, 0, -1))
		cam.current = true
		await tree.create_timer(1.0).timeout
		await smoke.snap("%s/%stop_%s.png" % [out, prefix, hs])
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		for key in VIEWS:
			var v: Array = VIEWS[key]
			var eye: Vector3 = v[0]
			var tgt: Vector3 = v[1]
			if w:
				eye.y += w.height_at(eye.x, eye.z)
				tgt.y += w.height_at(tgt.x, tgt.z)
			if me:   # the player stands beside the camera on the arrival shot, out of the other frames
				if key == "south":
					me.global_position = Vector3(-2.6, w.height_at(-2.6, 22.6) if w else 0.0, 22.6)
					if me.has_method("face_towards"): me.face_towards(Vector3(0, 0, 0))
				else:
					me.global_position = Vector3(eye.x, eye.y - 1.7, eye.z) - (tgt - eye).normalized() * 3.0
			cam.global_position = eye
			cam.look_at(tgt, Vector3.UP)
			cam.current = true
			if w and w.scenery and w.scenery.grass:
				w.scenery.grass.fill_now(eye)
			await tree.create_timer(1.2).timeout
			await smoke.snap("%s/%s%s_%s.png" % [out, prefix, key, hs])
