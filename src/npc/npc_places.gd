class_name NpcPlaces
extends RefCounted
## Resolves named places (team/MARKERS.md) to positions and finds walking routes between them.
##  - Positions: World.markers() first, then sensible fallbacks (aliases, building doors, Layout).
##  - Routes: the World's navigation mesh when one is baked (NavigationServer3D), otherwise our own
##    waypoint graph (AStar3D) over the plaza rings, the dirt roads and the markers.

const FALLBACK := {
	"plaza_centre": Vector3(0, 0, 5),
	"well": Vector3(0, 0, 2.6),
	"market_stall": Vector3(0, 0, -10),
	"bakery_counter": Vector3(-6, 0, 26),
	"smithy_anvil": Vector3(-26, 0, -7),
	"notice_board": Vector3(8, 0, 10.2),
	"tavern_door": Vector3(-20, 0, 18),
	"plaza_bench_1": Vector3(6.6, 0, 2.4),
	"plaza_bench_2": Vector3(-6.6, 0, -2.4),
	"pier_end": Vector3(-100, -0.5, 92),
	"lake_shore_west": Vector3(-96, 0, 84),
}
const VILLAGE_RINGS := [[10.0, 16], [19.0, 20], [26.0, 24]]
const SPOKE_EVERY_DEG := 30.0
const DIRECT_DIST := 9.0

var world: Node
var _markers: Dictionary = {}
var _astar := AStar3D.new()
var _next_id := 0
var _home_doors: Array = []
var _assigned_homes: Dictionary = {}

func _init(w: Node) -> void:
	world = w
	if world and world.has_method("markers"):
		_markers = world.markers()
	for k in _markers:
		var s: String = k
		if s.ends_with("_door") and (s.begins_with("home_") or s.begins_with("house_") or s.contains("cottage") or s.contains("cabin")):
			_home_doors.append(s)
	_home_doors.sort()
	_build_graph()

# ------------------------------------------------------------------ positions
func has_marker(n: String) -> bool:
	return _markers.has(n)

## World position of a place. `place` may be a marker name, a Vector3, or [x, z]/[x, y, z].
func pos(place) -> Vector3:
	if place is Vector3: return _ground(place)
	if place is Array and place.size() >= 2:
		if place.size() >= 3: return _ground(Vector3(place[0], place[1], place[2]))
		return _ground(Vector3(place[0], 0, place[1]))
	var n := String(place)
	if _markers.has(n): return _markers[n]
	var alias := _alias(n)
	if alias != "" and _markers.has(alias): return _markers[alias]
	if FALLBACK.has(n): return _ground(FALLBACK[n])
	if _markers.has("plaza_centre"): return _markers["plaza_centre"]
	return _ground(Vector3(0, 0, 5))

## Facing (yaw, model +Z forward) a villager should take at a place, or NAN if any facing is fine.
func facing(place, at: Vector3) -> float:
	var n := String(place) if place is String or place is StringName else ""
	if station_yaw.has(n): return float(station_yaw[n])      # P58: work spots face their station
	var yaws = world.get("_yaws") if world else null
	if yaws is Dictionary and yaws.has(n) and absf(float(yaws[n])) > 0.0001:
		return float(yaws[n])
	if n.begins_with("plaza_bench") or n.contains("bench") or n.contains("patio"):
		return _yaw_to(at, Vector3(0, at.y, 0))      # benches face the well
	if n.ends_with("_counter") or n.ends_with("_anvil") or n.ends_with("_stall") or n == "notice_board":
		var door := n.get_slice("_", 0) + "_door"
		if _markers.has(door): return _yaw_to(at, _markers[door]) + PI   # back to the door, facing the work
		return _yaw_to(at, Vector3(0, at.y, 0)) + PI
	if n == "pier_end" and _markers.has("pier_start"):
		return _yaw_to(_markers["pier_start"], at)
	return NAN

## Seat point for sitting at a place (benches' markers sit 0.6 m behind the seat).
func seat(place, at: Vector3) -> Vector3:
	var n := String(place) if place is String or place is StringName else ""
	if n.begins_with("plaza_bench"):
		var flat := Vector3(at.x, 0, at.z)
		if flat.length() > 7.0:      # old layout: marker sat 0.6 m behind the seat
			var r := flat.length()
			return at - flat / r * 0.6
	return at

## Where to walk for a place: indoor places (X_inside, inside_<id>, bed_<id>) resolve to their door.
func entry_pos(place) -> Vector3:
	if is_indoor_place(place):
		var n := String(place)
		for door in [_alias(n), n.trim_suffix("_inside") + "_door", "home_" + n.get_slice("_", 1)]:
			if door != "" and _markers.has(door): return _markers[door]
	return pos(place)

func is_indoor_place(place) -> bool:
	var n := String(place) if place is String or place is StringName else ""
	return n.ends_with("_inside") or n.begins_with("inside_") or n.begins_with("bed_")

## The door marker of a villager's home (Narrative's `home` field, or an assigned village house).
func home_door(villager_id: String, home: String, index: int) -> String:
	for cand in [home, home + "_door", "home_" + villager_id, "home_" + villager_id + "_door"]:
		if _markers.has(cand): return cand
	if _assigned_homes.has(villager_id): return _assigned_homes[villager_id]
	if _home_doors.is_empty(): return home
	var pick: String = _home_doors[index % _home_doors.size()]
	_assigned_homes[villager_id] = pick
	return pick

func _alias(n: String) -> String:
	if n.begins_with("inside_"):
		return "home_" + n.substr(7) if _markers.has("home_" + n.substr(7)) else "home_" + n.substr(7) + "_door"
	if n.begins_with("bed_"): return "home_" + n.substr(4)
	if n.ends_with("_inside"): return n.trim_suffix("_inside") + "_door"
	if not n.ends_with("_door") and _markers.has(n + "_door"): return n + "_door"
	if n == "tavern_inside": return "tavern_door"
	return ""

func _ground(p: Vector3) -> Vector3:
	if world and world.has_method("height_at"):
		return Vector3(p.x, maxf(p.y, world.height_at(p.x, p.z)), p.z)
	return p

func ground_y(x: float, z: float, fallback: float) -> float:
	if floor_hook.is_valid():   # v13 interiors hook: stand on the floor of walk-in buildings
		var fy: float = floor_hook.call(x, z)
		if fy > -1000.0: return fy
	if world and world.has_method("height_at"):
		return world.height_at(x, z)
	return fallback

## P54/P61 (Systems): the height a villager may stand/sit at near `p`. Terrain (or an interior floor) unless something solid
## really is there above the terrain (pier deck, bridge, steps, a bench seat): then the top of that surface. A stale y from
## a marker or a navmesh point that floats above the ground (after the 800 m stretch / terrain smoothing) is ignored.
const ELEVATED_MIN := 0.15
func support_y(p: Vector3) -> float:
	var g := ground_y(p.x, p.z, p.y)
	if p.y - g <= ELEVATED_MIN: return g
	var top := surface_above_ground(p)
	return top if top > -INF else g

## Top of a solid surface near p.y (within 0.6 m) that stands higher than the terrain, else -INF.
func surface_above_ground(p: Vector3) -> float:
	if world == null or not world.is_inside_tree() or not (world is Node3D): return -INF
	var g := ground_y(p.x, p.z, p.y)
	var space := (world as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 0.6, p.z), Vector3(p.x, g + 0.05, p.z), 1)
	var hit := space.intersect_ray(q)
	var tries := 0
	while not hit.is_empty() and tries < 3 and hit.collider is AnimatableBody3D:   # villagers' own capsules aren't ground
		q.exclude = q.exclude + [hit.rid]
		hit = space.intersect_ray(q)
		tries += 1
	if hit.is_empty() or hit.collider is AnimatableBody3D: return -INF
	var y: float = (hit.position as Vector3).y
	if y - g < ELEVATED_MIN or (hit.normal as Vector3).y < 0.6: return -INF
	return y

## P58: place -> yaw, set by NpcWorkStations so a villager at a work spot always faces the bench/anvil/table.
var station_yaw: Dictionary = {}

static func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)

# ------------------------------------------------------------------ routes
## A walkable route from a to b (inclusive of b). Uses the navmesh when available.
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	if portal_hook.is_valid():   # v13 interiors hook: go through the door of a walk-in building, not through its wall
		var via = portal_hook.call(a, b)
		if via is PackedVector3Array and via.size() >= 2:
			var first: PackedVector3Array = _route_plain(a, via[0])
			for i in range(1, via.size()): first.append(via[i])
			return first
	return _route_plain(a, b)

## v13 interiors hooks (set by src/interiors/interiors_manager.gd).
##  portal_hook(a, b) -> PackedVector3Array: [] for a normal route, else the points to pass (the first is reached by a
##  normal route, the rest are walked in a straight line; the last is b).
##  floor_hook(x, z) -> float: floor height inside a building, or -INF.
static var portal_hook: Callable
static var floor_hook: Callable

func _route_plain(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var flat := Vector2(b.x - a.x, b.z - a.z).length()
	if flat < DIRECT_DIST:
		out.append(b)
		return out
	var nav := _nav_route(a, b)
	if nav.size() >= 2:
		nav.remove_at(0)
		nav[nav.size() - 1] = b
		return nav
	var ia := _astar.get_closest_point(a)
	var ib := _astar.get_closest_point(b)
	if ia >= 0 and ib >= 0 and ia != ib:
		var ids := _astar.get_id_path(ia, ib)
		for id in ids:
			var p := _astar.get_point_position(id)
			# skip graph points that would make us double back at the ends
			if out.is_empty() and (p - a).length() < 1.0: continue
			out.append(p)
		# drop the first point if the second is closer to where we stand (start mid-edge)
		if out.size() >= 2 and Vector2(out[1].x - a.x, out[1].z - a.z).length() < Vector2(out[0].x - out[1].x, out[0].z - out[1].z).length():
			out.remove_at(0)
		# likewise at the destination
		if out.size() >= 2:
			var last := out[out.size() - 1]
			var prev := out[out.size() - 2]
			if Vector2(prev.x - b.x, prev.z - b.z).length() < Vector2(prev.x - last.x, prev.z - last.z).length():
				out.remove_at(out.size() - 1)
	out.append(b)
	return out

func _nav_route(a: Vector3, b: Vector3) -> PackedVector3Array:
	if world == null or not world.is_inside_tree(): return PackedVector3Array()
	var map: RID = (world as Node3D).get_world_3d().navigation_map
	if not map.is_valid() or NavigationServer3D.map_get_regions(map).is_empty(): return PackedVector3Array()
	if NavigationServer3D.map_get_iteration_id(map) == 0: return PackedVector3Array()
	var p := NavigationServer3D.map_get_path(map, a, b, true)
	if p.size() >= 2 and (p[p.size() - 1] - b).length() < 3.0:
		return p
	return PackedVector3Array()

func _add_point(p: Vector3) -> int:
	var id := _next_id
	_next_id += 1
	_astar.add_point(id, _ground(Vector3(p.x, 0, p.z)) if p.y == 0.0 else p)
	return id

func _build_graph() -> void:
	# plaza rings + spokes
	var rings: Array = []
	for r in VILLAGE_RINGS:
		var ids: Array = []
		var n: int = r[1]
		for i in n:
			var a := TAU * float(i) / n
			ids.append(_add_point(Vector3(cos(a) * r[0], 0, sin(a) * r[0])))
		for i in n:
			_astar.connect_points(ids[i], ids[(i + 1) % n])
		rings.append(ids)
	for ri in rings.size() - 1:
		var inner: Array = rings[ri]
		var outer: Array = rings[ri + 1]
		var deg := 0.0
		while deg < 360.0:
			var a := deg_to_rad(deg)
			var pi := _closest_in(inner, Vector3(cos(a), 0, sin(a)) * VILLAGE_RINGS[ri][0])
			var po := _closest_in(outer, Vector3(cos(a), 0, sin(a)) * VILLAGE_RINGS[ri + 1][0])
			_astar.connect_points(pi, po)
			deg += SPOKE_EVERY_DEG
	var outer_ring: Array = rings[rings.size() - 1]
	# roads (World's smoothed path polylines)
	var gen = world.get("gen") if world else null
	var polys = gen.get("path_polylines") if gen != null else null
	if polys is Array:
		for poly in polys:
			var pts: PackedVector2Array = poly
			var prev := -1
			var start_i := 0
			# skip polyline points still inside the plaza ring
			while start_i < pts.size() and pts[start_i].length() < VILLAGE_RINGS[VILLAGE_RINGS.size() - 1][0] + 1.0:
				start_i += 1
			var idxs: Array = range(start_i, pts.size(), 3)
			if not idxs.is_empty() and idxs[idxs.size() - 1] != pts.size() - 1: idxs.append(pts.size() - 1)
			for i in idxs:
				var q := pts[i]
				var id := _add_point(Vector3(q.x, 0, q.y))
				if prev < 0:
					_astar.connect_points(id, _closest_in(outer_ring, Vector3(q.x, 0, q.y)))
				else:
					_astar.connect_points(prev, id)
				prev = id
	# markers: connect each to its nearest existing graph points
	var base_ids := _astar.get_point_ids()
	var dock_ids := {}
	for k in ["pier_start", "pier_end"]:
		if _markers.has(k): dock_ids[k] = _add_point(_markers[k])
	if dock_ids.has("pier_start"):
		_connect_nearest(dock_ids["pier_start"], base_ids, 2)
		if dock_ids.has("pier_end"): _astar.connect_points(dock_ids["pier_start"], dock_ids["pier_end"])
	for k in _markers:
		if dock_ids.has(k): continue
		var p: Vector3 = _markers[k]
		if Vector2(p.x, p.z).length() < VILLAGE_RINGS[0][0] - 1.0: continue   # plaza interior: walk straight
		var id := _add_point(p)
		_connect_nearest(id, base_ids, 2)

func _connect_nearest(id: int, candidates: PackedInt64Array, k: int) -> void:
	var p := _astar.get_point_position(id)
	var best: Array = []
	for c in candidates:
		if c == id: continue
		var d := Vector2(_astar.get_point_position(c).x - p.x, _astar.get_point_position(c).z - p.z).length()
		best.append([d, c])
	best.sort_custom(func(x, y): return x[0] < y[0])
	for i in mini(k, best.size()):
		if i > 0 and best[i][0] > best[0][0] * 2.5 + 4.0: break
		_astar.connect_points(id, best[i][1])

func _closest_in(ids: Array, p: Vector3) -> int:
	var best := -1
	var bd := INF
	for id in ids:
		var q := _astar.get_point_position(id)
		var d := Vector2(q.x - p.x, q.z - p.z).length_squared()
		if d < bd:
			bd = d
			best = id
	return best
