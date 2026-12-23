extends SceneTree
## World team: prints the village plan (building footprints, doors, facings) for layout work. Headless:
## tools/godot.sh --headless -s res://tests/world_layout_dump.gd -- --no-nav
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	var v = w.scenery.village
	for b in v.buildings:
		print("[layout] %-12s %-16s door=%s facing=%s depth=%.1f width=%.1f" % [b.role, b.model, str(b.get("door", Vector3.ZERO)), str(b.get("facing", Vector3.ZERO)), float(b.depth), float(b.get("width", 0.0))])
	for r in v._rects:
		print("[rect] c=%s ax=%s hw=%.1f hd=%.1f" % [str(r[0]), str(r[1]), float(r[2]), float(r[3])])
	for k in ["home_gate", "village_gate", "trading_post", "help_board", "community_board", "spawn"]:
		print("[marker] ", k, " ", w.get_marker(k) if w.markers().has(k) else "-")
	for sl in w.gen.lane_slots:
		print("[slot] %s %s front=%s y=%.2f" % [sl.role, sl.model, str(sl.front), float(sl.y)])
	for p in [Vector2(40, 12), Vector2(46, 15), Vector2(30, -34), Vector2(36, -40), Vector2(0, 0), Vector2(-7, 55)]:
		print("[h] ", p, " ", w.height_at(p.x, p.y))
	quit()
