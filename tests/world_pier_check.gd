extends SceneTree
## World P78 check: the fisher pier is reachable on foot from the bank. Raycasts down every 0.25 m along
## pier_landing -> pier_start -> pier_mid -> pier_end and reports floor height, the largest step between samples and any
## sample whose floor is water. Also checks the lake-shore markers stand on dry land.
##   tools/godot.sh --headless -s res://tests/world_pier_check.gd -- --no-nav
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	for i in 4:
		await physics_frame
	var M: Dictionary = w.markers()
	var ok := true
	var route := ["pier_landing", "pier_start", "pier_mid", "pier_end"]
	for k in route:
		if not M.has(k):
			print("[pier] missing marker ", k)
			ok = false
	if ok:
		var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
		var prev_y := INF
		var max_step := 0.0
		var wet := 0
		for r in route.size() - 1:
			var a: Vector3 = M[route[r]]
			var b: Vector3 = M[route[r + 1]]
			var n := maxi(1, int(Vector2(b.x - a.x, b.z - a.z).length() / 0.25))
			for s in n + 1:
				var p := a.lerp(b, float(s) / n)
				var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, maxf(a.y, b.y) + 3.0, p.z), Vector3(p.x, -20.0, p.z))
				var hit := space.intersect_ray(q)
				var y: float = hit.position.y if hit else -20.0
				if y < Layout.WATER_Y + 0.15:
					wet += 1
				if prev_y < INF:
					max_step = maxf(max_step, absf(y - prev_y))
				prev_y = y
			print("[pier] %s -> %s  %.1f m, floor at end %.2f (water %.2f)" % [route[r], route[r + 1], Vector2(b.x - a.x, b.z - a.z).length(), prev_y, Layout.WATER_Y])
		print("[pier] max step %.2f m, wet samples %d" % [max_step, wet])
		ok = max_step <= 0.45 and wet == 0
	for k in ["lake_shore_west", "lake_shore_east", "lake_shore_south", "pier_landing", "lake_cottage_door"]:
		if M.has(k):
			var p: Vector3 = M[k]
			var dry: bool = not w.is_water(p.x, p.z) and p.y > Layout.WATER_Y + 0.1
			ok = ok and dry
			print("[pier] marker %-18s %s y %.2f %s" % [k, str(Vector2(p.x, p.z).round()), p.y, "dry" if dry else "WET"])
	print("[pier] RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
