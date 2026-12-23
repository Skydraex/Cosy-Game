extends SceneTree
## World team, SPEC v20 (mount-ready terrain): walks a player capsule (r 0.35, 4.5 m/s) and a "mount" capsule (r 1.2, 9 m/s)
## along every main road and reports vertical jitter (second difference of height per physics frame) and stuck points.
##   tools/godot.sh --headless --fixed-fps 60 -s res://tests/world_walk_test.gd -- --no-nav
## Prints one [walk] line per road and body, and "[walk] RESULT PASS|FAIL".
const BODIES := [["player", 0.35, 1.8, 4.5, 0.05], ["mount", 1.2, 2.2, 9.0, 0.08]]   # name, radius, height, speed, jitter limit (m)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	for i in 3:
		await physics_frame
	var ok := true
	var keys: Array = TerrainGen.PATHS.keys()
	for bi in BODIES:
		for pi in keys.size():
			var poly: PackedVector2Array = w.gen.path_polylines[pi]
			var res: Dictionary = await _walk(w, poly, bi)
			var pass_: bool = res.max_jit <= float(bi[4]) and res.stuck == 0 and res.done
			ok = ok and pass_
			print("[walk] %-6s %-7s len=%.0fm time=%.1fs max_jitter=%.3fm (at %s) steep=%.0fdeg stuck=%d %s done=%s %s" % [bi[0], keys[pi],
				res.length, res.time, res.max_jit, str(res.jit_at), res.max_slope, res.stuck, str(res.stuck_at), str(res.done), "ok" if pass_ else "FAIL"])
	print("[walk] RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)

func _walk(w, poly: PackedVector2Array, spec: Array) -> Dictionary:
	var body := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = spec[1]
	cap.height = spec[2]
	cs.shape = cap
	cs.position.y = float(spec[2]) * 0.5
	body.add_child(cs)
	body.floor_max_angle = deg_to_rad(40.0)
	body.floor_snap_length = 0.6
	body.max_slides = 6
	body.collision_mask = 1
	root.add_child(body)
	var start := poly[0]
	body.global_position = Vector3(start.x, w.height_at(start.x, start.y) + 0.3, start.y)
	var length := 0.0
	for k in poly.size() - 1:
		length += poly[k].distance_to(poly[k + 1])
	var speed: float = spec[3]
	var limit := length / speed * 2.0 + 8.0
	var t := 0.0
	var wp := 1
	var ys: Array[float] = []
	var res := {"length": length, "max_jit": 0.0, "jit_at": Vector3.ZERO, "stuck": 0, "stuck_at": [], "done": false, "max_slope": 0.0, "time": 0.0}
	var last_check := body.global_position
	var since := 0.0
	var dt := 1.0 / 60.0
	while t < limit:
		await physics_frame
		t += dt
		var p := body.global_position
		var target := poly[wp]
		var to := Vector2(target.x - p.x, target.y - p.z)
		while to.length() < maxf(1.5, float(spec[1]) + 0.5) and wp < poly.size() - 1:
			wp += 1
			target = poly[wp]
			to = Vector2(target.x - p.x, target.y - p.z)
		if wp == poly.size() - 1 and to.length() < 2.0:
			res.done = true
			break
		var dir := to.normalized()
		var v := body.velocity
		v.x = dir.x * speed
		v.z = dir.y * speed
		v.y = 0.0 if body.is_on_floor() else v.y - 20.0 * dt
		body.velocity = v
		body.move_and_slide()
		if body.is_on_floor():
			res.max_slope = maxf(res.max_slope, rad_to_deg(body.get_floor_angle()))
		ys.append(body.global_position.y)
		var n := ys.size()
		if n >= 3 and t > 0.5:
			var j := absf(ys[n - 1] - 2.0 * ys[n - 2] + ys[n - 3])
			if j > res.max_jit:
				res.max_jit = j
				res.jit_at = body.global_position.snapped(Vector3(0.1, 0.1, 0.1))
		since += dt
		if since >= 2.0:
			if body.global_position.distance_to(last_check) < speed * 2.0 * 0.25:
				var endp := poly[poly.size() - 1]
				if Vector2(body.global_position.x, body.global_position.z).distance_to(endp) < 9.0:
					res.done = true      # arrived at the building the road leads to (the west road ends at the fishing hut)
					break
				res.stuck += 1
				(res.stuck_at as Array).append(body.global_position.snapped(Vector3(0.1, 0.1, 0.1)))
				# hop past the snag and carry on, so one snag doesn't hide later ones
				var nxt := poly[mini(wp + 1, poly.size() - 1)]
				body.global_position = Vector3(nxt.x, w.height_at(nxt.x, nxt.y) + 0.3, nxt.y)
				body.velocity = Vector3.ZERO
				wp = mini(wp + 1, poly.size() - 1)
				ys.clear()
			last_check = body.global_position
			since = 0.0
	res.time = t
	body.queue_free()
	return res
