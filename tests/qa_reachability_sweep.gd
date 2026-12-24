extends "res://tests/qa_sweep_base.gd"
## QA sweep 3: can the player reach every interactable on foot from the plaza, and do villager routes stay on dry ground?
##   tools/godot.sh --headless res://tests/qa_reachability_sweep.tscn      (or qa_sweep_all.tscn)
## Owner v0.2.2: "you can't actually get onto the pier properly", NPCs walking down the pier side into the water.
## Model (walking only, no jumping; deep water blocks unless swimming is enabled for the player):
##  1. Terrain flood fill, 4 m cells over the valley from the player's spawn: 1 m sub-steps, uphill at most the player's
##     floor_max_angle (50 deg), no deep water (> WADE_DEPTH), inside the edge walls.
##  2. Every target (interactables, village doors, World markers: piers, benches, lookouts, stations, nodes, NPC talk spots)
##     gets a cheap check first: the navmesh (village, +-130 m) reaches it, or open terrain within its interact radius is
##     reachable and a player capsule fits there.
##  3. Targets that fail the cheap check get a physics flood fill at 0.5 m within 14 m, seeded from reachable ground:
##     knee ray (blocking faces steeper than 50 deg, steps over 0.42 m), chest ray (walls, rails), floor ray, and a
##     player capsule (r 0.3, 1.6 m) that must fit. Unreachable = no cell within the target's interact radius (and 3 m of
##     its height, the player's scan rule).
##  4. NPC routes: each villager's schedule places in order, routed with the villagers' own NpcPlaces.route(); every
##     0.5 m the route must not be over deep water and the surface under it must not drop away by more than 0.5 m.

const CELL := 4.0
const FINE := 0.5
const STEP := 0.42
const MAX_SLOPE_DEG := 50.0
const FINE_R := 14.0
const CAP_R := 0.3
const CAP_H := 1.6

var _terrain_rids: Array = []
var _reach := PackedByteArray()     # terrain cells reachable
var _n := 0
var _half := 0.0
var _swim := false
var _wade := 0.9
var _swim_climb := 2.6           # MovementTuning.swim_climb_height: climb out of the water onto a bank or deck

func _init() -> void:
	sweep_name = "reachability"

func sweep() -> void:
	var t0 := Time.get_ticks_msec()
	if world:
		for c in world.get_children():
			if script_name(c) == "terrain_chunks.gd": _terrain_rids.append_array(bodies_under(c))
	_swim = bool(player.call("_can_swim")) if player and player.has_method("_can_swim") else false
	_wade = WorldWater.WADE_DEPTH
	if player and player.get("tune") != null and "swim_climb_height" in player.get("tune"): _swim_climb = float(player.get("tune").swim_climb_height)
	stats["swimming_enabled"] = _swim
	var start: Vector3 = player.global_position if player else Vector3(Layout.SPAWN)
	_terrain_fill(start)
	await get_tree().process_frame
	var targets := _targets()
	stats["targets"] = targets.size()
	var counts := {"nav_ok": 0, "terrain_ok": 0, "fine_ok": 0, "unreachable": 0, "skipped_water": 0}
	var i := 0
	for t in targets:
		i += 1
		if i % 100 == 0:
			print("[qa reach] %d/%d %s" % [i, targets.size(), counts])
			await get_tree().process_frame
		_check_target(t, start, counts)
	for k in counts: stats[k] = counts[k]
	await _npc_routes()
	stats["ms"] = Time.get_ticks_msec() - t0

# --------------------------------------------------------------------------------------------- terrain fill
func _idx(c: Vector2i) -> int:
	return c.y * _n + c.x

func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor((p.x + _half) / CELL)), 0, _n - 1), clampi(int(floor((p.z + _half) / CELL)), 0, _n - 1))

func _deep(x: float, z: float) -> bool:
	if _swim: return false
	return world.has_method("depth_at") and float(world.depth_at(x, z)) > _wade

func _terrain_fill(start: Vector3) -> void:
	_half = minf(float(Layout.WORLD_HALF), 400.0) - 2.0
	_n = int(ceil(_half * 2.0 / CELL))
	_reach.resize(_n * _n)
	_reach.fill(0)
	var s := _cell_of(start)
	_reach[_idx(s)] = 1
	var q: Array = [s]
	var rise := tan(deg_to_rad(MAX_SLOPE_DEG)) + 0.05
	var head := 0
	while head < q.size():
		var a: Vector2i = q[head]
		head += 1
		var ax := -_half + (a.x + 0.5) * CELL
		var az := -_half + (a.y + 0.5) * CELL
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var b: Vector2i = a + d
			if b.x < 0 or b.y < 0 or b.x >= _n or b.y >= _n or _reach[_idx(b)]: continue
			var ok := true
			var h0 := terrain_h(ax, az)
			for k in range(1, 5):
				var x := ax + d.x * k
				var z := az + d.y * k
				var h1 := terrain_h(x, z)
				if h1 - h0 > rise or _deep(x, z):
					ok = false
					break
				h0 = h1
			if ok:
				_reach[_idx(b)] = 1
				q.append(b)
	var n_ok := 0
	for v in _reach: n_ok += v
	stats["terrain_cells_reachable"] = n_ok
	stats["terrain_cells_total"] = _n * _n
	print("[qa reach] terrain flood: %d of %d 4 m cells reachable from %s (swim %s)" % [n_ok, _n * _n, start, _swim])

func _terrain_reachable(p: Vector3) -> bool:
	if absf(p.x) > _half or absf(p.z) > _half: return false
	return _reach[_idx(_cell_of(p))] == 1

# --------------------------------------------------------------------------------------------- targets
func _targets() -> Array:
	var out: Array = []
	var seen := {}
	for n in get_tree().get_nodes_in_group("interactable"):
		if not (n is Node3D) or not (n as Node3D).is_inside_tree() or not (n as Node3D).is_visible_in_tree(): continue
		var p: Vector3 = n.get_interact_position() if n.has_method("get_interact_position") else (n as Node3D).global_position
		if Layout.in_home_space(p.x, p.z): continue       # instanced home plots: Housing's own tests
		if absf(p.x) > 420.0 or absf(p.z) > 420.0: continue
		var r: float = n.interact_radius() if n.has_method("interact_radius") else 2.6
		var kind := script_name(n).get_basename()
		var key := "%s|%.1f|%.1f" % [kind, p.x, p.z]
		if seen.has(key): continue
		seen[key] = true
		out.append({"pos": p, "r": r, "kind": kind, "path": short_path(n), "node": n})
	var ints := get_tree().get_first_node_in_group("interiors")
	if ints and ints.has_method("buildings"):
		for b in ints.buildings():
			if b and b.has_method("door_out_world"):
				out.append({"pos": b.door_out_world(), "r": 1.6, "kind": "door", "path": short_path(b), "node": b})
	if world and world.has_method("markers"):
		var mk: Dictionary = world.markers()
		var key_places := {}
		for name in mk:
			for w in ["pier", "waterfall", "bridge", "hut", "lake_cottage", "observatory", "cabin", "cave", "lookout", "perch"]:
				if w in String(name): key_places[String(name)] = [snappedf(mk[name].x, 0.1), snappedf(mk[name].y, 0.1), snappedf(mk[name].z, 0.1)]
		stats["key_markers"] = key_places
		for name in mk:
			var p: Vector3 = mk[name]
			if absf(p.x) > 420.0 or absf(p.z) > 420.0: continue
			var nm := String(name)
			if nm in ["golden_shoal"] or nm.begins_with("fish"): continue      # open-water spots by design (team/MARKERS.md)
			out.append({"pos": p, "r": 2.0, "kind": "marker", "path": "marker:" + nm, "node": null})
	return out

func _target_owner(t: Dictionary) -> String:
	var k: String = t.kind
	var p: String = String(t.path).to_lower()
	if "pier" in p or "dock" in p or "shack" in p or "hut" in p: return "world"
	if k == "door": return "interiors"
	if k in ["resource_node", "node_tree", "node_rock", "node_forage", "fishing_cast_target"]: return "content"
	if k == "npc_villager": return "systems"
	if k in ["station", "social_spot", "ledger_spot", "inspect_spot"]: return "props"
	if k in ["home_gate", "home_board", "house_bed", "farm_building", "farm_sign", "crop_tile"]: return "housing"
	if k == "ev_interact": return "systems"
	return owner_for(String(t.path), k)

func _check_target(t: Dictionary, start: Vector3, counts: Dictionary) -> void:
	var p: Vector3 = t.pos
	var r: float = t.r
	# things on the water (fishing pools / cast targets) are reached from the shore within their radius
	if is_water_at(p.x, p.z) and t.kind in ["fishing_cast_target"]:
		counts.skipped_water += 1
		return
	# 1. navmesh (village)
	var map: RID = (wroot as Node3D).get_world_3d().navigation_map
	if map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0 and Vector2(p.x, p.z).length() < 125.0:
		var path := NavigationServer3D.map_get_path(map, start, p, true)
		if path.size() >= 1:
			var e: Vector3 = path[path.size() - 1]
			if Vector2(e.x - p.x, e.z - p.z).length() <= r and absf(e.y - p.y) <= 3.0:
				counts.nav_ok += 1
				return
	# 2. open terrain next to it
	if _terrain_open_near(p, r):
		counts.terrain_ok += 1
		return
	# 3. physics flood fill: walking first, then (if swimming is on) swimming and climbing out of the water
	var keep_swim := _swim
	_swim = false
	var res := _fine_fill(p, r, start)
	_swim = keep_swim
	if res[0]:
		counts.fine_ok += 1
		return
	if _swim:
		var res2 := _fine_fill(p, r, start)
		if res2[0]:
			counts["swim_only"] = int(counts.get("swim_only", 0)) + 1
			var sev2 := "S1" if ("pier" in String(t.path) or "dock" in String(t.path) or t.kind in ["door", "station", "npc_villager"]) else "S2"
			add(sev2, "swim_only", String(t.path), p, _target_owner(t), "%s can only be reached by swimming and climbing out of the water, not on foot (closest walkable floor %.1f m away)" % [t.kind, float(res[1])], float(res[1]))
			return
	# climbing isn't shipped yet (P82, SPEC v36.1): spots on or beside climbable rock are "climb only", not a bug today
	var gen = world.get("gen")
	if gen and gen.has_method("climbable_at"):
		var near_climb := false
		for k in 16:
			var ang := TAU * k / 16.0
			for rr in [1.5, 3.0, 6.0]:
				if gen.climbable_at(p.x + cos(ang) * rr, p.z + sin(ang) * rr): near_climb = true
		if near_climb or gen.climbable_at(p.x, p.z):
			counts["climb_only"] = int(counts.get("climb_only", 0)) + 1
			add("S3", "climb_only", String(t.path), p, _target_owner(t), "%s sits on or beside climbable rock and can't be walked to (closest walkable floor %.1f m away): fine once climbing ships; give it a walk-up if it's meant for everyone" % [t.kind, float(res[1])], float(res[1]))
			return
	counts.unreachable += 1
	var sev := "S1" if (t.kind in ["door", "station", "npc_villager"] or "pier" in String(t.path) or "dock" in String(t.path)) else "S2"
	if t.kind in ["resource_node", "node_forage", "node_rock", "node_tree"]: sev = "S2"
	if t.kind == "marker" and "pier" in String(t.path): sev = "S1"
	elif t.kind == "marker": sev = "S2" if ("bench" in String(t.path) or "seat" in String(t.path) or "lookout" in String(t.path)) else "S3"
	add(sev, "unreachable", String(t.path), p, _target_owner(t), "%s can't be reached on foot from the plaza (closest reachable floor %.1f m away, %s; %d cells searched)" % [t.kind, float(res[1]), String(res[2]), int(res[3])], float(res[1]))

func _terrain_open_near(p: Vector3, r: float) -> bool:
	var th := terrain_h(p.x, p.z)
	if absf(p.y - th) > 1.5: return false               # on a deck, floor or ledge: needs the physics check
	for k in 8:
		var a := TAU * k / 8.0
		for rr in [r * 0.6, r * 0.9]:
			var q := p + Vector3(cos(a) * rr, 0, sin(a) * rr)
			if not _terrain_reachable(q) or _deep(q.x, q.z): continue
			var g := ground_under(Vector3(q.x, terrain_h(q.x, q.z) + 0.2, q.z), [], 1.2)
			if g == -INF or absf(g - terrain_h(q.x, q.z)) > 0.25: continue
			if absf(g - p.y) > 3.0: continue
			if is_water_at(q.x, q.z) and water_y(q.x, q.z) - g > 0.5: continue      # swimming there is not standing next to it
			if _capsule_fits(Vector3(q.x, g, q.z)): return true
	return false

func _capsule_fits(feet: Vector3) -> bool:
	if space == null: return true
	var cap := CapsuleShape3D.new()
	cap.radius = CAP_R
	cap.height = CAP_H
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0, 0.3 + CAP_H * 0.5, 0))
	q.exclude = _terrain_rids + ([player.get_rid()] if player else [])
	q.collide_with_areas = false
	for hit in space.intersect_shape(q, 4):
		if hit.collider is CharacterBody3D or hit.collider is AnimatableBody3D: continue
		return false
	return true

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = [player.get_rid()] if player else []
	q.collide_with_areas = false
	var h := space.intersect_ray(q)
	if not h.is_empty() and h.collider is CharacterBody3D: return {}
	return h

## [reached, closest distance, closest floor desc, cells]
func _fine_fill(p: Vector3, r: float, start: Vector3) -> Array:
	var seeds: Array = []
	for k in 24:
		var a := TAU * k / 24.0
		for rr in [FINE_R - 1.0, FINE_R * 0.7, FINE_R * 0.45]:
			var q := p + Vector3(cos(a) * rr, 0, sin(a) * rr)
			if not _terrain_reachable(q) or _deep(q.x, q.z): continue
			var th := terrain_h(q.x, q.z)
			var g := ground_under(Vector3(q.x, th + 0.2, q.z), [], 0.6)
			if g == -INF or absf(g - th) > 0.25: continue
			if not _capsule_fits(Vector3(q.x, g, q.z)): continue
			seeds.append(Vector3(q.x, g, q.z))
			break
	# the navmesh's closest reachable point too
	var map: RID = (wroot as Node3D).get_world_3d().navigation_map
	if map.is_valid() and NavigationServer3D.map_get_iteration_id(map) > 0 and Vector2(p.x, p.z).length() < 125.0:
		var path := NavigationServer3D.map_get_path(map, start, p, true)
		if path.size() >= 1 and Vector2(path[path.size() - 1].x - p.x, path[path.size() - 1].z - p.z).length() < FINE_R:
			seeds.append(path[path.size() - 1])
	if seeds.is_empty(): return [false, INF, "no reachable ground within %.0f m" % FINE_R, 0]
	var fl := {}          # Vector2i -> h
	var q: Array = []
	var origin := Vector2(p.x, p.z)
	for s in seeds:
		var c := Vector2i(int(round((s.x - origin.x) / FINE)), int(round((s.z - origin.y) / FINE)))
		if not fl.has(c):
			fl[c] = s.y
			q.append(c)
	var best := INF
	var best_desc := ""
	var head := 0
	var cos_max := cos(deg_to_rad(MAX_SLOPE_DEG))
	while head < q.size() and head < 4500:
		var a: Vector2i = q[head]
		head += 1
		var ha: float = fl[a]
		var pa := Vector3(origin.x + a.x * FINE, ha, origin.y + a.y * FINE)
		var dh := Vector2(pa.x - p.x, pa.z - p.z).length()
		if dh < best and absf(ha - p.y) <= 3.0:
			best = dh
			best_desc = "floor y %.2f vs target y %.2f" % [ha, p.y]
		var standing := not (is_water_at(pa.x, pa.z) and water_y(pa.x, pa.z) - ha > 0.5)
		if dh <= r and absf(ha - p.y) <= 3.0 and standing:
			return [true, dh, best_desc, head]
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var b: Vector2i = a + d
			if fl.has(b): continue
			var pb := Vector3(origin.x + b.x * FINE, ha, origin.y + b.y * FINE)
			if Vector2(pb.x - p.x, pb.z - p.z).length() > FINE_R + 1.0: continue
			var dir := (pb - pa).normalized()
			# afloat: the player climbs out onto any bank or deck up to swim_climb_height above the feet (player.gd)
			var a_afloat := _swim and is_water_at(pa.x, pa.z) and water_y(pa.x, pa.z) - ha < 0.5 and water_y(pa.x, pa.z) - terrain_h(pa.x, pa.z) > _wade
			if a_afloat:
				var hu := _ray(pb + Vector3(0, _swim_climb + 0.3, 0), pb + Vector3(0, -3.0, 0))
				if not hu.is_empty() and (hu.normal as Vector3).y >= cos_max:
					var hy: float = (hu.position as Vector3).y
					var dry := not (is_water_at(pb.x, pb.z) and water_y(pb.x, pb.z) - hy > 0.5)
					if dry and hy - ha <= _swim_climb and _capsule_fits(Vector3(pb.x, hy, pb.z)):
						fl[b] = hy
						q.append(b)
						continue
			# knee: faces steeper than the walkable slope block (a step over 0.42 m)
			var hk := _ray(pa + Vector3(0, STEP + 0.03, 0), pb + Vector3(0, STEP + 0.03, 0) + dir * CAP_R)
			if not hk.is_empty() and (hk.normal as Vector3).y < cos_max: continue
			# chest: walls, rails
			var hc := _ray(pa + Vector3(0, 1.2, 0), pb + Vector3(0, 1.2, 0) + dir * CAP_R)
			if not hc.is_empty() and (hc.normal as Vector3).y < cos_max: continue
			var hf := _ray(pb + Vector3(0, STEP + 0.6 * FINE / 0.5, 0), pb + Vector3(0, -3.0, 0))
			if hf.is_empty(): continue
			var hb: float = (hf.position as Vector3).y
			if (hf.normal as Vector3).y < cos_max: continue
			if is_water_at(pb.x, pb.z) and water_y(pb.x, pb.z) - hb > _wade:
				if not _swim: continue
				hb = water_y(pb.x, pb.z) - 0.3            # afloat: the body rides at the surface (decks above it are a climb)
				if hb - ha > STEP: continue
			var feet := Vector3(pb.x, hb, pb.z)
			if not _capsule_fits(feet): continue
			fl[b] = hb
			q.append(b)
	return [false, best, best_desc, head]

# --------------------------------------------------------------------------------------------- NPC routes
func _npc_routes() -> void:
	var npcs := get_tree().root.get_node_or_null("Main/WorldRoot/NPCs")
	if npcs == null or npcs.get("places") == null or npcs.get("data") == null:
		add("S3", "sweep_gap", "NPCs", Vector3.ZERO, "systems", "NPC manager/places not found: routes not checked")
		return
	var places = npcs.get("places")
	var data = npcs.get("data")
	var segs := 0
	var bad := 0
	var reported := {}
	for id in data.by_id:
		var d: Dictionary = data.by_id[id]
		for sched_key in ["schedule", "rain_schedule", "restday_schedule"]:
			var sched: Array = d.get(sched_key, [])
			if sched.size() < 2: continue
			var pts: Array = []
			for e in sched:
				var place = e.get("place", "plaza_centre")
				var pos: Vector3 = places.entry_pos(place) if places.has_method("entry_pos") else Vector3.ZERO
				if pos == Vector3.ZERO or not pos.is_finite(): continue
				pts.append([str(place), pos])
			for k in pts.size():
				var a: Array = pts[k]
				var b: Array = pts[(k + 1) % pts.size()]
				if a[0] == b[0]: continue
				var rk := "%s>%s" % [a[0], b[0]]
				if reported.has(rk): continue
				reported[rk] = true
				segs += 1
				var route: PackedVector3Array = places.route(a[1], b[1])
				var res := _route_issue(a[1], route)
				if res.is_empty(): continue
				bad += 1
				add("S1" if res.kind == "water" else "S2", "npc_route_" + String(res.kind), "NPCs/%s %s: %s -> %s" % [id, sched_key, a[0], b[0]], res.pos, "systems",
					"%s's route %s -> %s %s" % [id, a[0], b[0], res.detail], float(res.value))
			if segs % 20 == 0: await get_tree().process_frame
	stats["npc_route_segments"] = segs
	stats["npc_route_bad"] = bad

## Walks the route every 0.5 m on the surface a villager would stand on (the highest solid surface at most 0.6 m above
## the previous step). Water: the surface under the walker is more than 0.25 m under the water (no deck / bridge there).
## Ledge: the walking surface drops by more than 0.6 m within one 0.5 m step (stepping off a deck, wall or bank).
func _route_issue(from: Vector3, route: PackedVector3Array) -> Dictionary:
	var prev := from
	var last_g := ground_under(Vector3(from.x, from.y + 0.3, from.z), [], 0.6)
	if last_g == -INF: last_g = terrain_h(from.x, from.z)
	for p in route:
		var seg := p - prev
		var n := maxi(1, int(ceil(Vector2(seg.x, seg.z).length() / 0.5)))
		for s in range(1, n + 1):
			var q := prev + seg * (float(s) / n)
			var g := ground_under(Vector3(q.x, last_g, q.z), [], 0.6)
			if g == -INF: g = terrain_h(q.x, q.z)
			if is_water_at(q.x, q.z):
				var depth := water_y(q.x, q.z) - g
				if depth > 0.25:
					return {"kind": "water", "pos": Vector3(q.x, g, q.z), "detail": "walks into water %.2f m deep (no deck or bridge under it)" % depth, "value": depth}
			if last_g - g > 0.6:
				return {"kind": "ledge", "pos": Vector3(q.x, g, q.z), "detail": "drops %.2f m in one step: the route runs over a solid object or off a ledge (prop, wall top, deck or bank edge)" % (last_g - g), "value": last_g - g}
			last_g = g
		prev = p
	return {}
