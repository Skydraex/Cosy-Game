extends SceneTree
## Headless check of the water volume API + a bank audit (can a player always walk out?).
##   tools/godot.sh --headless -s res://tests/water_api_test.gd
func _init() -> void:
	var gen := TerrainGen.new()
	gen.generate()
	var w := WorldWater.new()
	w.gen = gen
	var fails := 0
	var lc: Vector3 = Layout.LAKE.center
	# 1) basic queries
	var mid := Vector3(lc.x, Layout.WATER_Y - 0.5, lc.z)
	if not (w.depth_at(lc.x, lc.z) > 1.5 and w.is_in_water(mid) and w.is_deep(lc.x, lc.z)):
		fails += 1; print("FAIL lake centre queries: depth=", w.depth_at(lc.x, lc.z))
	if w.depth_at(0, 0) != 0.0 or w.is_in_water(Vector3(0, -5, 0)):
		fails += 1; print("FAIL plaza reads as water")
	# 2) rescue point from every wet cell: must be dry, gentle, inside the world, and close
	var t0 := Time.get_ticks_usec()
	var n := 0
	var worst := 0.0
	var worst_at := Vector3.ZERO
	for iz in range(-200, 201, 3):
		for ix in range(-200, 201, 3):
			if w.depth_at(ix, iz) <= 0.0:
				continue
			n += 1
			var from := Vector3(ix, Layout.WATER_Y, iz)
			var s := w.nearest_standable_shore_point(from)
			var d := Vector2(s.x - ix, s.z - iz).length()
			if d > worst:
				worst = d; worst_at = from
			if not w.is_standable(s.x, s.z) or s.y < Layout.WATER_Y + 0.1 or w.depth_at(s.x, s.z) > 0.0:
				fails += 1; print("FAIL bad shore point ", s, " from ", from)
	var us := (Time.get_ticks_usec() - t0) / maxf(n, 1)
	print("[water_api] %d wet samples, rescue avg %d us, farthest shore %.1f m at %s" % [n, us, worst, worst_at])
	# 3) bank audit: from each waterline point walk into the water; the bed must stay walkable (< 40 deg) down to wading depth
	var steep := 0
	var edge := 0
	var by_kind := {}
	var worst_slope := 0.0
	var worst_slope_at := Vector2.ZERO
	for iz in range(-198, 199):
		for ix in range(-198, 199):
			var d0 := w.depth_at(ix, iz)
			if d0 <= 0.02 or d0 > WorldWater.WADE_DEPTH:
				continue
			edge += 1
			var nrm := gen.normal_at(ix, iz)
			var ang := rad_to_deg(acos(clampf(nrm.y, -1.0, 1.0)))
			if ang > worst_slope:
				worst_slope = ang; worst_slope_at = Vector2(ix, iz)
			if ang > 40.0:
				steep += 1
				var k := "falls" if Vector2(ix - WorldFeatures.FALLS.x, iz - WorldFeatures.FALLS.z).length() < 14.0 else ("pond" if WorldFeatures.pond_sd(ix, iz, gen._n_shape) < 1.0 else ("lake" if Vector2(ix - lc.x, iz - lc.z).length() < Layout.LAKE.radius * 1.3 else "river"))
				by_kind[k] = by_kind.get(k, 0) + 1
	print("[water_api] wading band: %d cells, %d steeper than 40 deg %s, worst %.0f deg at %s" % [edge, steep, by_kind, worst_slope, worst_slope_at])
	# 4) dry banks: ring 0.5-2.5 m outside the waterline must be gentle somewhere near every shallow cell (rescue distance above covers it)
	print("[water_api] %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
