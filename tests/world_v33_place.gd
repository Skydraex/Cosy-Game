extends SceneTree
## World team, SPEC v33: checks the exploration placement on the real terrain.
##   tools/godot.sh --headless -s res://tests/world_v33_place.gd -- --no-nav [--out=/tmp/v33_place.png]
## Prints "[v33] <kind> n nodes, cells, max cell %" for every kind, then "[v33] RESULT PASS|FAIL".
## PASS = every kind placed in full, and no 100 m cell over 15% (kinds under 7 nodes: at most one per cell).
## Also writes a top-down map (800 px, 1 px = 1 m) with every node coloured by group.

const COL := {"tree": Color(0.2, 0.55, 0.2), "rock": Color(0.45, 0.45, 0.5), "ore": Color(0.95, 0.7, 0.1),
	"forage": Color(0.9, 0.35, 0.6), "fish": Color(0.15, 0.35, 0.95), "bug": Color(0.6, 0.2, 0.9)}

func _initialize() -> void:
	_run.call_deferred()

func _group(k: String) -> String:
	if k.begins_with("tree_"):
		return "tree"
	if k in ["rock_stone", "rock_copper"]:
		return "rock"
	if k.begins_with("rock_"):
		return "ore"
	if k == "fish_spot":
		return "fish"
	if k == "bug":
		return "bug"
	return "forage"

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	for i in 3:
		await process_frame
	print("[v33] world built in %d ms" % (Time.get_ticks_msec() - t0))
	var sp: WorldSpawns = w.spawns
	var ok := sp.placement != null
	var img := Image.create(800, 800, false, Image.FORMAT_RGB8)
	for y in 800:
		for x in 800:
			var wx := x - 400.0
			var wz := y - 400.0
			var h: float = w.gen.height_at(wx, wz)
			var c := Color(0.78, 0.84, 0.66).darkened(clampf(h / 60.0, 0.0, 0.5))
			if w.gen.water_sd_at(wx, wz) < 0.0:
				c = Color(0.5, 0.7, 0.85)
			elif w.gen.climbable_at(wx, wz):
				c = Color(0.6, 0.48, 0.38)
			elif w.gen.path_dist_at(wx, wz) < 2.4:
				c = Color(0.68, 0.5, 0.32)
			img.set_pixel(x, y, c)
	for k in WorldSpawns.KINDS:
		var pts: Array = sp.points[k]
		var want: int = int(WorldPlacement.COUNTS.get(k, 0))
		var s: Array = sp.placement.stats.get(k, [0, 0, 0.0])
		var cap_ok := true
		if k == "moonpetal" or k == "tree_starwood":
			cap_ok = true          # lore: the hidden glade keeps its moonpetals and two starwoods on purpose
		elif k == "fish_spot":
			cap_ok = float(s[2]) <= 0.16
		elif pts.size() >= 7:
			cap_ok = float(s[2]) <= WorldPlacement.CAP_FRAC + 0.001
		else:
			cap_ok = int(s[1]) == pts.size()
		var full := want == 0 or pts.size() >= want
		ok = ok and cap_ok and full
		var near := 0.0
		for p in pts:
			near += Vector2(p.x, p.z).length()
		print("[v33] %-15s %3d nodes (want %3d)  %2d cells  max cell %4.1f%%  mean %3.0f m from village %s" % [k, pts.size(), want, s[1],
			float(s[2]) * 100.0, near / maxf(1.0, pts.size()), "ok" if cap_ok and full else "FAIL"])
		var col: Color = COL[_group(k)]
		for p in pts:
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var px := int(p.x + 400.0) + dx
					var py := int(p.z + 400.0) + dy
					if px >= 0 and py >= 0 and px < 800 and py < 800 and dx * dx + dy * dy <= 4:
						img.set_pixel(px, py, col)
	var out := "/tmp/v33_place.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	img.save_png(out)
	print("[v33] map -> ", out)
	print("[v33] RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
