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
const PIER_CHAIN := ["pier_landing", "pier_start", "pier_mid", "pier_end", "pier_bench"]
const MAX_WADE := 0.12        # QA: a villager leg may not cross water deeper than this
const MAX_STEP := 0.5         # QA: nor drop/climb more than this between 1 m samples (ledges, walls) unless on real steps

var world: Node
var _markers: Dictionary = {}
var _astar := AStar3D.new()
var _next_id := 0
var _dock_set: Dictionary = {}      # graph ids on the pier deck (authored chain: never pruned)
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
	if station_pos.has(n): return station_pos[n]      # QA v3 S1: work spot shifted so its station prop clears the scenery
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
	# SPEC v35 (Village Square lead): bench markers are now the exact seat point; the old 0.6 m shift is gone (it sat
	# villagers on air in front of the single benches, P61)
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
## P58: place -> true where no station prop may stand (porch, patio, bench...): villagers do hands-free work there.
var station_free: Dictionary = {}
## QA v3 S1: place -> feet, where NpcWorkStations moved a work spot so its table / anvil doesn't sit in a sack pile or bed.
var station_pos: Dictionary = {}

static func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)

# ------------------------------------------------------------------ routes
## A walkable route from a to b (inclusive of b). Uses the navmesh when available.
func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	if portal_hook.is_valid():   # v13 interiors hook: go through the door of a walk-in building, not through its wall
		var via = portal_hook.call(a, b)
		if via is PackedVector3Array and via.size() >= 2:
			var first: PackedVector3Array = _route_plain(a, via[0])
			# QA v2: between two buildings the portal list jumps from one door straight to the other (44 m across
			# the village through everything); walk the outdoor stretches as normal routes, keep the short indoor ones
			for i in range(1, via.size()):
				var p0: Vector3 = via[i - 1]
				var p1: Vector3 = via[i]
				if Vector2(p1.x - p0.x, p1.z - p0.z).length() > 4.0: first.append_array(_route_plain(p0, p1))
				else: first.append(p1)
			return _smooth_detours(a, first)
	return _smooth_detours(a, _route_plain(a, b))

## QA v2: any leg of a finished route that still cuts through furniture / a counter / a ledge (e.g. an interior's
## counter -> threshold line) gets a small sidestep: one or two points beside the obstacle so both halves are clear.
func _smooth_detours(start: Vector3, r: PackedVector3Array) -> PackedVector3Array:
	if r.is_empty() or not colliders_ready(): return r
	var out := PackedVector3Array()
	var prev := start
	for p in r:
		if not leg_ok(prev, p):
			var d := _detour(prev, p)
			for m in d: out.append(m)
		out.append(p)
		prev = p
	return out

func _detour(a: Vector3, b: Vector3) -> PackedVector3Array:
	var ab := Vector3(b.x - a.x, 0, b.z - a.z)
	if ab.length() < 0.3: return PackedVector3Array()
	var side := Vector3(-ab.z, 0, ab.x).normalized()
	for off in [0.7, -0.7, 1.3, -1.3, 2.0, -2.0, 3.0, -3.0]:
		for t in [0.5, 0.3, 0.7]:
			var m: Vector3 = a.lerp(b, t) + side * float(off)
			m.y = walk_y(m)
			if leg_ok(a, m) and leg_ok(m, b): return PackedVector3Array([m])
	# two points: step out sideways, walk parallel, step back in
	for off in [1.0, -1.0, 2.0, -2.0]:
		var m1: Vector3 = a.lerp(b, 0.2) + side * float(off)
		var m2: Vector3 = a.lerp(b, 0.8) + side * float(off)
		m1.y = walk_y(m1)
		m2.y = walk_y(m2)
		if leg_ok(a, m1) and leg_ok(m1, m2) and leg_ok(m2, b): return PackedVector3Array([m1, m2])
	return PackedVector3Array()

## v13 interiors hooks (set by src/interiors/interiors_manager.gd).
##  portal_hook(a, b) -> PackedVector3Array: [] for a normal route, else the points to pass (the first is reached by a
##  normal route, the rest are walked in a straight line; the last is b).
##  floor_hook(x, z) -> float: floor height inside a building, or -INF.
static var portal_hook: Callable
static var floor_hook: Callable

func _route_plain(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	b = dry(b)
	var flat := Vector2(b.x - a.x, b.z - a.z).length()
	if flat < DIRECT_DIST and (not colliders_ready() or leg_ok(a, b)):
		out.append(b)
		return out
	var nav := _nav_route(a, b)
	if nav.size() >= 2 and colliders_ready():
		# QA S2: a navmesh path can be older than props placed after the bake: use it only if every leg is clear
		for i in range(1, nav.size()):
			if not leg_ok(nav[i - 1], nav[i]):
				nav = PackedVector3Array()
				break
	if nav.size() >= 2:
		nav.remove_at(0)
		nav[nav.size() - 1] = b
		return nav
	var ia := _closest_reachable(a)
	var ib := _closest_reachable(b)
	if ia >= 0 and ib >= 0 and ia != ib:
		var ids := _astar_path_checked(ia, ib)
		if ids.is_empty(): ids = _astar.get_id_path(ia, ib, true)     # no full way: get as close as the graph goes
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
	# P78/QA: the pier is walked in order landing -> start -> mid -> end -> bench; only the landing (on the bank at the
	# foot of the plank steps) joins the rest of the graph, so nobody cuts from a deck marker straight to the bank
	var chain: Array = []
	for k in PIER_CHAIN:
		if _markers.has(k):
			dock_ids[k] = _add_point(_markers[k])
			chain.append(dock_ids[k])
	for i in range(1, chain.size()):
		_astar.connect_points(chain[i - 1], chain[i])
	for c in chain: _dock_set[c] = true
	if not chain.is_empty():
		_connect_nearest(chain[0], base_ids, 2 if dock_ids.has("pier_landing") else 1)
	for k in _markers:
		if dock_ids.has(k): continue
		var p: Vector3 = _markers[k]
		if Vector2(p.x, p.z).length() < VILLAGE_RINGS[0][0] - 1.0: continue   # plaza interior: walk straight
		var id := _add_point(p)
		_connect_nearest(id, base_ids, 3)

## QA sweep v1: a walking leg is fine when every metre of it is on dry, walkable ground (or a real deck/bridge/step),
## never more than MAX_WADE deep in water, never a sudden MAX_STEP ledge, and (with colliders) not through a solid prop.
func leg_ok(a: Vector3, b: Vector3, check_props := true) -> bool:
	if world == null or not world.has_method("height_at"): return true
	if not check_props or not world.is_inside_tree() or not (world is Node3D):
		return leg_dry(a, b)
	# walk it the way a body would (and the QA sweep does): every 0.5 m stand on the highest solid surface at most 0.6 m
	# above the last one; a drop over 0.6 m (stepped onto a prop, off a wall/deck) or a climb over 0.35 m fails, as does water
	var space := (world as Node3D).get_world_3d().direct_space_state
	var last := _surface(space, a, walk_y(a) + 0.3)
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var n := maxi(1, int(ceil(flat.length() / 0.5)))
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / float(n))
		var g := _surface(space, q, last + 0.6)
		if water_depth_at(q.x, q.z, g) > MAX_WADE: return false
		if last - g > 0.6 or g - last > 0.35: return false
		last = g
	# and no wall / tall prop across the way at chest height (the walker above can't see walls it starts inside)
	var wq := PhysicsRayQueryParameters3D.create(Vector3(a.x, walk_y(a) + 1.1, a.z), Vector3(b.x, walk_y(b) + 1.1, b.z), 1)
	var wh := space.intersect_ray(wq)
	var tries := 0
	while not wh.is_empty() and wh.collider is AnimatableBody3D and tries < 4:
		wq.exclude = wq.exclude + [wh.rid]
		wh = space.intersect_ray(wq)
		tries += 1
	if not wh.is_empty() and not (wh.collider is AnimatableBody3D) and (wh.normal as Vector3).y < 0.7: return false
	return true

## Highest solid surface under (p.x, p.z) at or below `top` (villager capsules ignored), else the ground.
func _surface(space: PhysicsDirectSpaceState3D, p: Vector3, top: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, top - 10.0, p.z), 1)
	var hit := space.intersect_ray(q)
	var n := 0
	while not hit.is_empty() and hit.collider is AnimatableBody3D and n < 4:
		q.exclude = q.exclude + [hit.rid]
		hit = space.intersect_ray(q)
		n += 1
	if hit.is_empty() or hit.collider is AnimatableBody3D: return ground_y(p.x, p.z, p.y)
	return (hit.position as Vector3).y

## Height a villager walks at near p: a real deck/bridge/step surface there, else the ground.
func walk_y(p: Vector3) -> float:
	var g := ground_y(p.x, p.z, p.y)
	var top := surface_above_ground(Vector3(p.x, maxf(p.y, g) + 0.3, p.z))
	return top if top > -INF else g

## How deep the water is where you would stand (0 on land, on a deck or on a bridge).
func water_depth_at(x: float, z: float, stand_y: float) -> float:
	if world == null or not world.has_method("is_water") or not world.is_water(x, z): return 0.0
	var wy: float = float(world.water_surface_at(x, z)) if world.has_method("water_surface_at") else Layout.WATER_Y
	return maxf(0.0, wy - stand_y)

## A spot a villager can stand at for p: p itself on land / a deck, else the nearest dry land (a marker left under water
## by a terrain change, e.g. lake_shore_east, QA S1).
func dry(p: Vector3) -> Vector3:
	if water_depth_at(p.x, p.z, walk_y(p)) <= MAX_WADE: return p
	if world and world.has_method("nearest_land"):
		var l: Vector3 = world.nearest_land(p, 30.0)
		if l.is_finite(): return l
	return p

## Closest graph point that can be walked to from p in a straight line (dry, no ledge), else the plain closest.
func _closest_reachable(p: Vector3) -> int:
	var cands: Array = []
	for id in _astar.get_point_ids():
		if _astar.is_point_disabled(id): continue
		var q := _astar.get_point_position(id)
		cands.append([Vector2(q.x - p.x, q.z - p.z).length_squared(), id])
	cands.sort_custom(func(x, y): return x[0] < y[0])
	if colliders_ready():
		for i in mini(10, cands.size()):
			if leg_ok(p, _astar.get_point_position(cands[i][1])): return cands[i][1]
	return _astar.get_closest_point(p)

## QA S1/S2: an AStar path whose legs are all walkable. A leg that crosses water or a ledge (checked on first use, when the
## world's colliders - decks, bridges, steps - exist) is cut from the graph for good and the path is searched again.
var _edge_ok: Dictionary = {}
var _colliders_ready := false
func colliders_ready() -> bool:
	if _colliders_ready: return true
	if world == null or not world.is_inside_tree() or not (world is Node3D): return false
	var sp := Vector3(Layout.SPAWN)
	var space := (world as Node3D).get_world_3d().direct_space_state
	_colliders_ready = not space.intersect_ray(PhysicsRayQueryParameters3D.create(sp + Vector3(0, 50, 0), sp - Vector3(0, 50, 0), 1)).is_empty()
	if _colliders_ready: _disable_blocked_points(space)
	return _colliders_ready

## QA v2: waypoints that ended up inside a bench, planter, border bed or stall after the square was rebuilt are switched
## off (a route through them steps up onto / through the prop). Pier deck points are kept.
var blocked_points: int = 0
func _disable_blocked_points(space: PhysicsDirectSpaceState3D) -> void:
	var sh := SphereShape3D.new()
	sh.radius = 0.4
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.collision_mask = 1
	# (village square lead) closed buildings collide only with their wall shell, so a ring point INSIDE one (the 19 m ring
	# crosses the florist) passed the shape test below: switch off points inside a square building's footprint too
	var sc_node = world.get("scenery") if world else null
	var vil = sc_node.get("village") if sc_node else null
	for id in _astar.get_point_ids():
		if _dock_set.has(id): continue
		var p := _astar.get_point_position(id)
		# (only round the square: by the fishing hut it switched off the points the pier landing joins, World r24)
		if vil and vil.has_method("in_footprint") and Vector2(p.x, p.z).length() < 45.0 and vil.in_footprint(p.x, p.z, 0.3):
			_astar.set_point_disabled(id, true)
			blocked_points += 1
			continue
		var g := walk_y(p)
		var hit_any := false
		for h in [0.55, 1.1]:
			q.transform = Transform3D(Basis(), Vector3(p.x, g + h, p.z))
			for r in space.intersect_shape(q, 6):
				if r.collider is AnimatableBody3D: continue
				var srid: RID = PhysicsServer3D.body_get_shape(r.rid, r.shape)
				if PhysicsServer3D.shape_get_type(srid) == PhysicsServer3D.SHAPE_HEIGHTMAP: continue
				hit_any = true
				break
			if hit_any: break
		if hit_any:
			_astar.set_point_disabled(id, true)
			blocked_points += 1

func _astar_path_checked(ia: int, ib: int) -> PackedInt64Array:
	var first := _astar.get_id_path(ia, ib)
	if not colliders_ready() or first.is_empty(): return first     # decks/bridges not built yet: don't judge edges
	# an edge through water, a prop or off a ledge is cut and the path searched again; if cutting leaves no way at
	# all, the cut edges come back and the original path is kept (then _smooth_detours sidesteps what it can)
	var cut: Array = []
	var ids := first
	for attempt in 80:
		var bad := false
		for i in range(1, ids.size()):
			var u: int = mini(ids[i - 1], ids[i])
			var v: int = maxi(ids[i - 1], ids[i])
			var key := u * 100000 + v
			if not _edge_ok.has(key):
				_edge_ok[key] = (_dock_set.has(u) and _dock_set.has(v)) or leg_ok(_astar.get_point_position(u), _astar.get_point_position(v))
			if not bool(_edge_ok[key]):
				_astar.disconnect_points(u, v)
				cut.append([u, v])
				bad = true
				break
		if not bad: return ids
		ids = _astar.get_id_path(ia, ib)
		if ids.is_empty():
			for c in cut:
				_astar.connect_points(c[0], c[1])
				_edge_ok[int(c[0]) * 100000 + int(c[1])] = true      # the only way through: keep it
			return first
	return ids

## Water only: never wade deeper than MAX_WADE anywhere along a-b (decks and bridges count as dry).
func leg_dry(a: Vector3, b: Vector3) -> bool:
	var n := maxi(1, int(ceil(Vector2(b.x - a.x, b.z - a.z).length() / 0.5)))
	for i in range(1, n + 1):
		var t := float(i) / float(n)
		var p := a.lerp(b, t)
		if water_depth_at(p.x, p.z, walk_y(Vector3(p.x, lerpf(a.y, b.y, t), p.z))) > MAX_WADE: return false
	return true

## Drops graph edges that cross water or ledges (terrain only; props are checked per route). Called after the graph is built.
func _prune_graph() -> void:
	for id in _astar.get_point_ids():
		for nb in _astar.get_point_connections(id):
			if nb < id: continue
			if _dock_set.has(id) and _dock_set.has(nb): continue
			var a := _astar.get_point_position(id)
			var b := _astar.get_point_position(nb)
			if not leg_ok(a, b, false): _astar.disconnect_points(id, nb)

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
