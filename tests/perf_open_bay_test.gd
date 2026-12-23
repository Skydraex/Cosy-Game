extends Node
## P50 + P79 guard (Performance): stand in every open bay or archway (Lookdev "DoorVolume_*_open" doorways and every walk-in
## building entrance), turn the camera 360 degrees, and assert:
##  - no occlusion box is active around the camera or the player (the P50 cause: a box inside the carpenter's walls),
##  - no exterior prop within 40 m stops drawing as the camera turns (visibility state: in tree, range, fade),
##  - the player model is never hidden while the camera is more than 0.6 m away.
##   tools/godot.sh --headless res://tests/perf_open_bay_test.tscn
var fails := 0
var checked := 0

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	checked += 1
	if not ok:
		fails += 1
		if fails <= 40: print("[open_bay] FAIL ", what)

func _run() -> void:
	(load("res://src/perf/world_perf.gd") as GDScript).set("force_headless", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await get_tree().process_frame
	GameState.profile = {"name": "OpenBay", "appearance": {}}
	GameState.last_position = Vector3.ZERO
	load("res://src/gameplay/starting_kit.gd").give()
	main.start_host(false, "openbay", false)
	var t0 := Time.get_ticks_msec()
	while Net.local_player() == null and Time.get_ticks_msec() - t0 < 400000:
		await get_tree().create_timer(0.5).timeout
	var me: Node3D = Net.local_player()
	_check(me != null, "player spawned")
	if me == null: return _done()
	for i in 30: await get_tree().process_frame
	var world: Node3D = get_tree().root.get_node_or_null("Main/WorldRoot/World")
	var occl: Node = get_tree().root.get_node_or_null("RenderDirector/RenderOccluders")
	if occl == null:                                  # headless / legacy renderer: build the same occluders to test them
		occl = load("res://src/render/render_occluders.gd").new()
		get_tree().root.add_child(occl)
		occl.call("build")
	print("[open_bay] occluders %d, skipped (open bay) %s" % [(occl.get("occluders") as Array).size(), str(occl.get("skipped_open"))])
	var perf: Node = world.get_node_or_null("WorldPerf") if world else null
	var cam := Camera3D.new()
	get_tree().root.add_child(cam)
	cam.current = true
	# every open doorway: Lookdev DoorVolume_*_open, and every walk-in building entrance
	var spots: Array = []
	for n in world.find_children("DoorVolume_*", "", true, false):
		if String(n.name).to_lower().contains("open"):
			var p: Vector3 = (n as Node3D).global_position
			if n is VisualInstance3D: p = (n as VisualInstance3D).global_transform * (n as VisualInstance3D).get_aabb().get_center()
			spots.append([str(n.get_parent().name), Vector3(p.x, world.height_at(p.x, p.z), p.z)])
	for b in world.find_children("*", "Node3D", true, false):
		if b is VillageBuilding:
			for e in b.entrances_world(): spots.append([String(b.get("site_id")) + " entrance", e])
			spots.append([String(b.get("site_id")) + " inside door", b.door_in_world()])
	_check(spots.size() > 0, "found open doorways")
	# P79 world sweep: around and under every structure (1 m outside each building's bounds, its centre, under piers and
	# bridges), village markers, and a 16 m grid over the village
	var M: Dictionary = world.call("markers")
	for k in M:
		var ks := String(k)
		if ks.contains("pier") or ks.contains("bridge") or ks.contains("dock") or ks.contains("hut") or ks.contains("door"):
			var mp: Vector3 = M[k]
			spots.append(["marker " + ks, Vector3(mp.x, world.height_at(mp.x, mp.z), mp.z)])
	for n in world.find_children("*", "Node3D", true, false):
		var sp := String(n.scene_file_path)
		if not sp.contains("/buildings/"): continue
		var a: AABB = _scene_aabb(n)
		if a.size == Vector3.ZERO: continue
		var c := a.get_center()
		var pts := [c]
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if dx == 0 and dz == 0: continue
				pts.append(c + Vector3(dx * (a.size.x * 0.5 + 1.0), 0, dz * (a.size.z * 0.5 + 1.0)))
		for q in pts:
			spots.append(["%s %s" % [sp.get_file().get_basename(), "centre" if q == c else "edge"], Vector3(q.x, world.height_at(q.x, q.z), q.z)])
	for gx in range(-64, 65, 16):
		for gz in range(-64, 65, 16):
			spots.append(["grid %d,%d" % [gx, gz], Vector3(gx, world.height_at(gx, gz), gz)])
	_geo_cache = world.find_children("*", "GeometryInstance3D", true, false)
	for sp in spots:
		var pos: Vector3 = sp[1]
		me.global_position = pos
		if perf: perf.set("focus_override", pos)
		await get_tree().process_frame
		var base := {}
		for k in 13:
			var yaw := deg_to_rad(30.0 * k)
			var dist := 3.0 if k < 12 else 0.8
			var focus := pos + Vector3(0, 1.4, 0)
			cam.global_position = focus + Vector3(sin(yaw), 0, cos(yaw)) * dist + Vector3(0, 0.4, 0)
			cam.look_at(focus, Vector3.UP)
			occl.call("guard", cam.global_position, pos)
			if perf:
				perf.call("_update", false)
				for site in perf.get("_sites"): perf.call("_step_fade", site, 10.0)
			for o in occl.get("occluders"):
				if is_instance_valid(o) and (o as Node3D).visible:
					_check(not occl.call("_in_box", o, cam.global_position), "%s yaw %d: an active occluder holds the camera (%s)" % [sp[0], 30 * k, o.get_parent().name])
					_check(not occl.call("_in_box", o, pos), "%s yaw %d: an active occluder holds the player (%s)" % [sp[0], 30 * k, o.get_parent().name])
			var seen := _visible_near(world, pos, cam.global_position, 40.0)
			if k == 0:
				base = seen
			else:
				var lost := 0
				var first := ""
				for id in base:
					if not seen.has(id):
						lost += 1
						if first == "":
							var o2 := instance_from_id(id) as Node
							first = str(o2.get_path()).right(50) if o2 else "?"
				_check(lost == 0, "%s yaw %d: %d exterior objects within 40 m stopped drawing (%s)" % [sp[0], 30 * k, lost, first])
			if cam.global_position.distance_to(focus) > 0.6:
				_check(_player_drawn(me), "%s yaw %d: player hidden with the camera %.1f m away" % [sp[0], 30 * k, dist])
	if perf: perf.set("focus_override", null)
	print("[open_bay] %d doorways, %d checks" % [spots.size(), checked])
	_done()

func _done() -> void:
	print("[open_bay] %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)

func _player_drawn(me: Node3D) -> bool:
	if not me.is_visible_in_tree(): return false
	var any := false
	for g in me.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if gi.is_visible_in_tree() and gi.transparency < 0.99 and gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			any = true
	return any

## Exterior geometry within r of the player that would draw from this camera: in tree, inside its visibility range, not faded.
## (Interior furniture of a building you are not in is allowed to fade by the P35 rule and is left out.)
var _geo_cache: Array = []
static func _scene_aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree(): continue
		var a: AABB = m.global_transform * m.mesh.get_aabb()
		out = a if first else out.merge(a)
		first = false
	return out

func _visible_near(world: Node3D, p: Vector3, cp: Vector3, r: float) -> Dictionary:
	var out := {}
	for g in (_geo_cache if not _geo_cache.is_empty() else world.find_children("*", "GeometryInstance3D", true, false)):
		if not is_instance_valid(g): continue
		var gi := g as GeometryInstance3D
		if str(gi.get_path()).contains("/Fixtures/"): continue
		if not gi.is_visible_in_tree() or gi.transparency >= 0.99: continue
		var a: AABB = gi.global_transform * gi.get_aabb()
		var c := a.get_center()
		if c.distance_to(p) > r: continue
		var dc := cp.distance_to(c)
		if gi.visibility_range_begin > 0.0 and dc < gi.visibility_range_begin - gi.visibility_range_begin_margin: continue
		if gi.visibility_range_end > 0.0 and dc > gi.visibility_range_end + gi.visibility_range_end_margin: continue
		out[gi.get_instance_id()] = true
	return out
