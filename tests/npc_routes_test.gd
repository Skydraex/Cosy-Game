extends Node
## QA v1/v2 NPC route legs (Systems): every schedule leg of every villager, routed with NpcPlaces.route(), walked every 0.5 m
## the way qa_reachability_sweep walks it: no water deeper than 0.25 m, no drop over 0.6 m in one step. Prints each bad leg
## with the route points so the cause (portal path through furniture, ford, pier foot) is visible.
##   tools/godot.sh --headless res://tests/npc_routes_test.tscn

var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[routes] %s %s" % ["PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "RouteWalker", "appearance": {}}
	main.start_host(false, "RoutesTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	var npcs: Node = get_tree().root.get_node_or_null("Main/WorldRoot/NPCs")
	var world: Node = get_tree().root.get_node_or_null("Main/WorldRoot/World")
	ok(npcs != null and world != null, "world booted")
	if npcs == null: return _finish()
	await wait(3.0)
	var places = npcs.places
	ok(places.colliders_ready(), "colliders ready (%d waypoints inside props switched off)" % int(places.blocked_points))
	var seen := {}
	var bad := 0
	var total := 0
	for id in npcs._order:
		var d: Dictionary = npcs.data.by_id[id]
		for key in ["schedule", "rain_schedule", "restday_schedule"]:
			var sched: Array = d.get(key, [])
			var pts: Array = []
			for e in sched:
				var pl = e.get("place", "plaza_centre")
				pts.append([str(pl), places.entry_pos(pl)])
			for k in pts.size():
				var a: Array = pts[k]
				var b: Array = pts[(k + 1) % pts.size()]
				if a[0] == b[0]: continue
				var rk := "%s>%s" % [a[0], b[0]]
				if seen.has(rk): continue
				seen[rk] = true
				total += 1
				var route: PackedVector3Array = places.route(a[1], b[1])
				var issue := _walk(world, a[1], route)
				if issue != "":
					bad += 1
					print("[routes] BAD %s %s: %s  route=%s" % [id, rk, issue, Array(route).map(func(p): return "(%.1f,%.1f,%.1f)" % [p.x, p.y, p.z])])
	ok(bad == 0, "%d of %d schedule legs walkable" % [total - bad, total])
	_finish()

func _walk(world: Node, from: Vector3, route: PackedVector3Array) -> String:
	var space := (world as Node3D).get_world_3d().direct_space_state
	var prev := from
	var last_g := _ground(space, world, from, from.y + 0.3)
	for p in route:
		var seg := p - prev
		var n := maxi(1, int(ceil(Vector2(seg.x, seg.z).length() / 0.5)))
		for s in range(1, n + 1):
			var q := prev + seg * (float(s) / n)
			var g := _ground(space, world, q, last_g + 0.6)
			if world.is_water(q.x, q.z):
				var depth: float = float(world.water_surface_at(q.x, q.z)) - g
				if depth > 0.25: return "water %.2f m at (%.1f, %.1f)" % [depth, q.x, q.z]
			if last_g - g > 0.6: return "drop %.2f m at (%.1f, %.1f)" % [last_g - g, q.x, q.z]
			last_g = g
		prev = p
	return ""

## Highest solid surface at most `top` high under (x, z) (villager capsules ignored), else the terrain.
func _ground(space: PhysicsDirectSpaceState3D, world: Node, p: Vector3, top: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, top - 8.0, p.z), 1)
	var hit := space.intersect_ray(q)
	var n := 0
	while not hit.is_empty() and hit.collider is AnimatableBody3D and n < 4:
		q.exclude = q.exclude + [hit.rid]
		hit = space.intersect_ray(q)
		n += 1
	if hit.is_empty(): return float(world.height_at(p.x, p.z))
	return (hit.position as Vector3).y

func _finish() -> void:
	print("[routes] %d checks, %d failures  RESULT: %s" % [checks, fails, "PASS" if fails == 0 else "FAIL"])
	DirAccess.remove_absolute("user://characters/RouteWalker.json")
	DirAccess.remove_absolute("user://worlds/RoutesTest.json")
	get_tree().quit(1 if fails else 0)
