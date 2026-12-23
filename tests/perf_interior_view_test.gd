extends SceneTree
## P35 guard (Performance): walking up to and into walk-in buildings, and pitching the camera from level to straight down,
## must never make nearby things disappear. Headless; forces WorldPerf on.
##   tools/godot.sh --headless -s res://tests/perf_interior_view_test.gd
const SITES := ["tavern", "store", "smithy"]
const PITCHES := [-8.0, -30.0, -60.0, -88.0]
const NEAR := 12.0
var w: Node3D
var perf: Node
var cam: Camera3D
var fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	(load("res://src/perf/world_perf.gd") as GDScript).set("force_headless", true)
	w = load("res://src/world/world_builder.gd").new()
	root.add_child(w)
	cam = Camera3D.new()
	root.add_child(cam)
	cam.current = true
	await process_frame
	perf = w.get_node_or_null("WorldPerf")
	_check(perf != null and not (perf.get("_sites") as Array).is_empty(), "WorldPerf built proxies")
	for b in w.find_children("*", "Node3D", true, false):
		if b is VillageBuilding and SITES.has(String(b.get("site_id"))):
			_walk(b)
	print("[perf_view] %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("[perf_view] FAIL ", what)

func _walk(b) -> void:
	var sid := String(b.get("site_id"))
	var d_out: Vector3 = b.door_out_world()
	var d_in: Vector3 = b.door_in_world()
	var out := Vector3(d_out.x - d_in.x, 0, d_out.z - d_in.z).normalized()
	var site: Dictionary = {}
	for s in perf.get("_sites"):
		if s.b == b: site = s
	var inner: Array = site.get("inner", [])
	var steps := [20.0, 15.0, 12.0, 8.0, 4.0, 1.5, 0.0, -1.5]       # metres in front of the door (negative = inside)
	for dist in steps:
		var p: Vector3 = (d_out if dist >= 0.0 else d_in) + out * maxf(dist, 0.0)
		if dist < 0.0: p -= out * (-dist - 1.5)
		b.set("inside", b.contains(p, 0.0))
		perf.set("focus_override", p)
		var base := {}
		for pi in PITCHES.size():
			_place_cam(p, -out, PITCHES[pi])
			_settle()
			var seen := _visible_near(p)
			if pi == 0:
				base = seen
			else:
				var lost := []
				for id in base:
					if not seen.has(id): lost.append(id)
				var names := []
				for id in lost.slice(0, 5):
					var o := instance_from_id(id) as Node
					if o: names.append("%s (%s, range %.0f-%.0f)" % [str(o.get_path()).right(60), o.get_class(), o.visibility_range_begin, o.visibility_range_end])
				_check(lost.is_empty(), "%s at %.1f m: %d nearby objects vanished at pitch %d: %s" % [sid, dist, lost.size(), int(PITCHES[pi]), ", ".join(names)])
			# interior furniture seen from 15 m in front of the door, and inside
			if dist <= 15.0 and not inner.is_empty():
				var shown := 0
				for h in inner:
					if is_instance_valid(h) and (h as Node3D).is_visible_in_tree(): shown += 1
				_check(shown == inner.size(), "%s at %.1f m pitch %d: furniture %d/%d shown" % [sid, dist, int(PITCHES[pi]), shown, inner.size()])
			# the shell is always drawn: proxy or live pieces, never neither
			_check(_shell_drawn(site), "%s at %.1f m pitch %d: shell not drawn" % [sid, dist, int(PITCHES[pi])])
		print("[perf_view] %s %.1f m: %d objects near, furniture %s" % [sid, dist, base.size(), "on" if float(site.get("fade_to", 1.0)) > 0.5 else "off"])
	b.set("inside", false)

func _place_cam(p: Vector3, fwd: Vector3, pitch_deg: float) -> void:
	var pitch := deg_to_rad(-pitch_deg)
	var focus := p + Vector3(0, 1.2, 0)
	cam.global_position = focus - fwd * cos(pitch) * 5.0 + Vector3(0, sin(pitch) * 5.0, 0)
	if absf(pitch_deg) > 85.0:
		cam.look_at(focus, fwd)
	else:
		cam.look_at(focus, Vector3.UP)

func _settle() -> void:
	perf.call("_update", false)
	for site in perf.get("_sites"):
		perf.call("_step_fade", site, 10.0)

## Geometry within NEAR m of the player that would draw: in tree, not range-culled from this camera, not faded out.
func _visible_near(p: Vector3) -> Dictionary:
	var out := {}
	var cp := cam.global_position
	for g in w.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree() or gi.transparency >= 0.99:
			continue
		var a: AABB = gi.global_transform * gi.get_aabb()
		var c := a.get_center()
		if Vector3(c.x - p.x, 0, c.z - p.z).length() > NEAR:
			continue
		var dc := cp.distance_to(c)
		if gi.visibility_range_begin > 0.0 and dc < gi.visibility_range_begin - gi.visibility_range_begin_margin:
			continue
		if gi.visibility_range_end > 0.0 and dc > gi.visibility_range_end + gi.visibility_range_end_margin:
			continue
		out[gi.get_instance_id()] = true
	return out

func _shell_drawn(site: Dictionary) -> bool:
	for pm in site.get("proxies", []):
		if is_instance_valid(pm) and (pm as Node3D).is_visible_in_tree(): return true
	for g in site.get("sources", []):
		if is_instance_valid(g) and (g as GeometryInstance3D).visibility_range_begin < 1.0: return true
	return (site.get("proxies", []) as Array).is_empty()
