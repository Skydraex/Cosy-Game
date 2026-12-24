extends SceneTree
## SPEC v35 / P84 village polish gate. Builds the village centre the way the game does (World + notice board + Help and
## Community Boards + Hearthlight Ledger + Home Gate) and asserts, within GATE_R of the plaza:
##   1. overlap  : no two static props (mesh OBBs of different props) interpenetrate by more than 5 cm (tiny ALLOW list)
##   2. float    : no prop's base floats more than 5 cm above the ground, or is sunk more than 10 cm
##   3. reach    : every door and interactable is reachable on foot from the spawn (capsule flood fill on the physics world)
##   4. hazards  : nothing (ground or a prop you can stand on) lets the player jump into the fountain, the hearth fire or the well
##   5. lanes    : 3 m walking lines from the fountain dais to every plaza shop door and road mouth are clear of props
## Must report 0 failures.  tools/godot.sh --headless -s res://tests/village_polish_gate.gd [-- --dump]
const GATE_R := 30.0
const OVERLAP_TOL := 0.05
const FLOAT_TOL := 0.05
const SINK_TOL := 0.10
const CELL := 0.35
const CAP_R := 0.34                 # player capsule (player.gd: radius 0.34 once the model is measured)
const STEP := 0.40                  # the capsule's feet may pass over anything lower than this (dais steps, kerbs)
const JUMP := 0.85                  # movement_tuning.jump_height
const JUMP_MARGIN := 0.15
const JUMP_REACH := 4.0             # horizontal metres a running jump can carry you
const LANE_HALF := 1.5
## Soft ground cover: may touch each other, never a solid prop. Overhead pieces are not grounded.
const SOFT := ["flowers_", "grass_", "pebbles", "lily_pads", "mushrooms_", "stepping_stones", "reeds"]
const OVERHEAD := ["string_lights", "bunting", "lantern_row", "wall_lantern", "ivy_wall"]
## Explicitly allowed overlaps: [kind a, kind b] (order free). Keep this tiny.
const ALLOW := [
	["string_lights", "lamp_globe"],     # the bulb string's end loops hang on the lamp heads by design
	["plaza_kerb", "plaza_kerb_arc"],    # kerb segments butt together
	["Dais", "fountain_grand"],          # the basin is bedded 7 cm into the dais top
	["blossom_tree", "TreePit"],         # the stone pit is set round the trunk's root flare by design
]
## Round pieces (footprint tested as a circle, not their square box): basins, braziers, wells, planters, lamps, foliage.
const ROUND := ["hearth_shrine", "well", "fountain_grand", "fountain", "urn_planter", "lamp_globe", "topiary_ball", "topiary_cone",
	"topiary_double", "bush_round", "bush_small", "bush_flowering", "bush_hydrangea", "flower_pot", "flower_pot_yellow", "barrel",
	"barrel_water", "bucket", "HearthlightLedger", "hearth_guard", "GreatHearth"]

var w
var WV = null          # world_village.gd (loaded at run time: -s scripts compile before autoloads exist)
var TG = null
var fails: Array = []
var dump := false

func _initialize() -> void:
	_run.call_deferred()

func _fail(cat: String, msg: String) -> void:
	fails.append("[%s] %s" % [cat, msg])

func _run() -> void:
	dump = OS.get_cmdline_user_args().has("--dump")
	WV = load("res://src/world/world_village.gd")
	TG = load("res://src/world/terrain_gen.gd")
	w = load("res://src/world/world_builder.gd").new()
	w.name = "World"
	root.add_child(w)
	await process_frame
	var st = load("res://src/gameplay/stations.gd").new()
	st.name = "Stations"
	root.add_child(st)
	var soc = load("res://src/social/social_manager.gd").new()
	root.add_child(soc)
	var m: Dictionary = w.markers()
	if m.has("hearth_ledger"):
		var led: Node3D = load("res://src/quests/ledger_spot.gd").new()
		led.name = "HearthlightLedger"
		root.add_child(led)
		var p: Vector3 = m["hearth_ledger"]
		led.global_position = Vector3(p.x, maxf(p.y, w.height_at(p.x, p.z)), p.z)
		led.rotation.y = float(w.get_marker_yaw("hearth_ledger"))
	var h = load("res://src/home/home_plots.gd").new()
	h.name = "Home"
	root.add_child(h)
	for i in 6:
		await physics_frame
	# every community-goal decoration unlocked at once (each has its own spot; none may collide with anything)
	var site = soc.get_node_or_null("Site")
	if site and site.get_script().get_script_constant_map().has("UNLOCK_MODELS"):
		soc.view["unlocked"] = site.UNLOCK_MODELS.keys()
		site._refresh_unlocks()
		for u in site.unlock_root.get_children():
			u.scale = Vector3.ONE
	for i in 4:
		await physics_frame
	var units := _collect_units()
	print("[polish] %d props within %.0f m" % [units.size(), GATE_R])
	if dump:
		for u in units:
			var b: AABB = u.box
			print("[dump] %-22s %-18s at (%6.2f, %5.2f, %6.2f)  size (%4.1f, %4.1f, %4.1f)  base %.2f ground %.2f" % [u.kind, u.group,
				u.pos.x, u.pos.y, u.pos.z, b.size.x, b.size.y, b.size.z, u.bottom, u.ground])
		for r in w.scenery.village._rects:
			print("[rect] ", r[0], " ", r[1], " ", r[2], " ", r[3], " ", w.scenery.village.buildings[r[4]].role if r.size() > 4 else "")
		for k in m:
			if Vector2(m[k].x, m[k].z).length() < 60.0:
				print("[marker] %s %.2f %.2f %.2f" % [k, m[k].x, m[k].z, w.get_marker_yaw(k)])
	_check_overlaps(units)
	_check_grounding(units)
	var grid := await _flood()
	_check_reach(grid)
	_check_hazards()
	_check_lanes(units)
	var by := {}
	for f in fails:
		var c: String = f.get_slice("]", 0).substr(1)
		by[c] = int(by.get(c, 0)) + 1
	for f in fails:
		print("  FAIL ", f)
	print("[polish] overlap=%d float=%d reach=%d hazard=%d lane=%d" % [by.get("overlap", 0), by.get("float", 0) + by.get("sunk", 0),
		by.get("reach", 0), by.get("hazard", 0), by.get("lane", 0)])
	print("VILLAGE_POLISH_GATE %s (%d failures)" % ["PASS" if fails.is_empty() else "FAIL", fails.size()])
	quit(0 if fails.is_empty() else 1)

# ------------------------------------------------------------------------------------------ props
func _kind(n: Node) -> String:
	var f := String(n.scene_file_path)
	if f != "":
		return f.get_file().get_basename()
	return String(n.name).trim_prefix("@").get_slice("@", 0)

func _is_soft(k: String) -> bool:
	for s in SOFT:
		if k.begins_with(s): return true
	return false

func _is_overhead(k: String) -> bool:
	return k in OVERHEAD

## A prop = one top-level node under the village root / a Square group / the social, station, ledger and home roots.
func _collect_units() -> Array:
	var tops: Array = []
	var v = w.scenery.village
	for c in v.root.get_children():
		if c is Node3D and String(c.name).begins_with("Square"):
			for g in c.get_children():
				tops.append([g, String(c.name)])
		else:
			tops.append([c, "Village"])
	for path in ["Social/Site", "Social/Site/PlazaUnlocks", "Stations", "Home"]:
		var r := root.get_node_or_null(path)
		if r == null: continue
		for c in r.get_children():
			if c is Node3D and String(c.name) != "PlazaUnlocks":
				tops.append([c, path.get_file()])
	var led := root.get_node_or_null("HearthlightLedger")
	if led: tops.append([led, "Quests"])
	var out: Array = []
	for t in tops:
		var n: Node3D = t[0]
		if not (n is Node3D) or n is Light3D or n is GPUParticles3D or n is CPUParticles3D:
			continue
		if String(n.name).begins_with("Seat_"):      # bench sit spots (bench_seat.gd): markers, no geometry
			continue
		var gp: Vector3 = n.global_position
		if Vector2(gp.x, gp.z).length() > GATE_R and String(t[1]) != "Home":
			continue
		var pieces: Array = []      # [Transform3D (mesh space -> world), AABB]
		var meshes: Array = n.find_children("*", "MeshInstance3D", true, false)
		if n is MeshInstance3D: meshes.append(n)
		var k0 := _kind(n)
		var is_tree := k0.contains("tree") or k0.contains("oak")
		if is_tree:      # a tree's mesh boxes span its whole crown down to the ground: test a trunk, and the crown above 2.4 m
			pieces.append([n.global_transform, AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 2.4, 0.5))])
		for mi in meshes:
			var mm := mi as MeshInstance3D
			if mm.mesh == null or not mm.is_visible_in_tree(): continue
			var a: AABB = mm.mesh.get_aabb()
			if a.size.length() < 0.02: continue
			if is_tree:
				var lo := maxf(a.position.y, 2.4)
				if lo >= a.end.y: continue
				a = AABB(Vector3(a.position.x, lo, a.position.z), Vector3(a.size.x, a.end.y - lo, a.size.z))
			pieces.append([mm.global_transform, a])
		if pieces.is_empty(): continue
		var box := AABB()
		var first := true
		for p in pieces:
			var wa: AABB = (p[0] as Transform3D) * (p[1] as AABB)
			box = wa if first else box.merge(wa)
			first = false
		var k := _kind(n)
		out.append({"node": n, "kind": k, "group": t[1], "pos": gp, "pieces": pieces, "box": box, "bottom": box.position.y,
			"bare": n is MeshInstance3D, "round": k in ROUND,
			"ground": _ground(gp.x, gp.z), "soft": _is_soft(k), "overhead": _is_overhead(k),
			"building": v.buildings.any(func(b): return b.get("interior") == n or (b.has("pos") and Vector2(b.pos.x - gp.x, b.pos.z - gp.z).length() < 0.6)),
			"origin_y": gp.y, "dais": String(n.name) == "Dais"})
	return out

## Walkable ground height: terrain, raised by the fountain dais.
func _ground(x: float, z: float) -> float:
	var g: float = w.height_at(x, z)
	var r := Vector2(x, z).length()
	var dr: Array = WV.DAIS_R
	if r <= float(dr[1]) - 0.1: return maxf(g, WV.DAIS_STEP * 2.0)
	if r <= float(dr[0]) - 0.1: return maxf(g, WV.DAIS_STEP)
	return g

# ------------------------------------------------------------------------------------------ 1. overlaps (OBB SAT)
static func _obb(xf: Transform3D, a: AABB) -> Array:
	var c := xf * a.get_center()
	var ax: Array = []
	var ex: Array = []
	for i in 3:
		var v: Vector3 = xf.basis[i]
		var l := v.length()
		ax.append(v / l if l > 0.0 else Vector3.ZERO)
		ex.append(a.size[i] * 0.5 * l)
	return [c, ax, ex]

static func _proj(o: Array, axis: Vector3) -> float:
	var r := 0.0
	for i in 3:
		r += float(o[2][i]) * absf((o[1][i] as Vector3).dot(axis))
	return r

## Penetration depth of two OBBs (0 when separated): the smallest overlap over the 15 SAT axes.
static func _pen(a: Array, b: Array) -> float:
	var axes: Array = []
	for i in 3: axes.append(a[1][i])
	for i in 3: axes.append(b[1][i])
	for i in 3:
		for j in 3:
			var c: Vector3 = (a[1][i] as Vector3).cross(b[1][j])
			if c.length_squared() > 1e-6: axes.append(c.normalized())
	var d: Vector3 = b[0] - a[0]
	var best := INF
	for axv in axes:
		var axis: Vector3 = axv
		if axis == Vector3.ZERO: continue
		var o := _proj(a, axis) + _proj(b, axis) - absf(d.dot(axis))
		if o <= 0.0: return 0.0
		best = minf(best, o)
	return best

## Footprint polygon (xz) of a mesh piece's oriented box, and its height range.
static func _foot(p: Array) -> PackedVector2Array:
	var xf: Transform3D = p[0]
	var a: AABB = p[1]
	var out := PackedVector2Array()
	for c in [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)]:
		var w3: Vector3 = xf * (a.position + a.size * c)
		out.append(Vector2(w3.x, w3.z))
	return out

static func _yr(p: Array) -> Vector2:
	var wa: AABB = (p[0] as Transform3D) * (p[1] as AABB)
	return Vector2(wa.position.y, wa.end.y)

## Circle (centre, radius) for a round unit: its node position, half its larger box side (scaled).
static func _circle(u: Dictionary) -> Array:
	var c := Vector2(u.pos.x, u.pos.z)
	if u.kind == "HearthlightLedger": return [c, 0.45]
	var r := 0.0
	for p in u.pieces:
		var xf: Transform3D = p[0]
		var a: AABB = p[1]
		var pc: Vector3 = xf * a.get_center()
		var ext := maxf(a.size.x * xf.basis.x.length(), a.size.z * xf.basis.z.length()) * 0.5
		r = maxf(r, Vector2(pc.x, pc.z).distance_to(c) + ext)
	return [c, r]

## Penetration when one or both props are round: circle vs circle, or circle vs the other's oriented footprints.
func _round_pen(a: Dictionary, b: Dictionary) -> float:
	var ab: AABB = a.box
	var bb: AABB = b.box
	if ab.end.y <= bb.position.y or bb.end.y <= ab.position.y: return 0.0
	if a.round and b.round:
		var ca := _circle(a)
		var cb := _circle(b)
		return maxf(0.0, float(ca[1]) + float(cb[1]) - (ca[0] as Vector2).distance_to(cb[0]))
	var r: Dictionary = a if a.round else b
	var o: Dictionary = b if a.round else a
	var c := _circle(r)
	var worst := 0.0
	for p in o.pieces:
		var yr := _yr(p)
		if yr.y <= (r.box as AABB).position.y or yr.x >= (r.box as AABB).end.y: continue
		var poly := _foot(p)
		var d := 0.0 if Geometry2D.is_point_in_polygon(c[0], poly) else _poly_dist(c[0], poly)
		worst = maxf(worst, float(c[1]) - d)
	return worst

static func _poly_dist(q: Vector2, poly: PackedVector2Array) -> float:
	var best := INF
	for i in poly.size():
		best = minf(best, Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()]).distance_to(q))
	return best

func _allowed(ka: String, kb: String) -> bool:
	for p in ALLOW:
		if (ka == p[0] and kb == p[1]) or (ka == p[1] and kb == p[0]): return true
	return false

func _check_overlaps(units: Array) -> void:
	var obbs: Array = []
	for u in units:
		var l: Array = []
		for p in u.pieces: l.append(_obb(p[0], p[1]))
		obbs.append(l)
	for i in units.size():
		var a: Dictionary = units[i]
		for j in range(i + 1, units.size()):
			var b: Dictionary = units[j]
			if a.soft and b.soft: continue
			if a.bare and b.bare: continue          # code-built composites (steps + treads, walls + caps) are made of touching parts
			if not (a.box as AABB).grow(0.01).intersects(b.box): continue
			if _allowed(a.kind, b.kind): continue
			# overhead strings and bunting hang above head height between their own poles: only tall things can touch them
			if (a.overhead and (b.box as AABB).end.y - float(b.ground) < 2.2) or (b.overhead and (a.box as AABB).end.y - float(a.ground) < 2.2): continue
			var worst := 0.0
			if a.round or b.round:
				worst = _round_pen(a, b)
			else:
				for oa in obbs[i]:
					for ob in obbs[j]:
						worst = maxf(worst, _pen(oa, ob))
						if worst > 1.0: break
			if worst > OVERLAP_TOL:
				_fail("overlap", "%s (%s) at %s  x  %s (%s) at %s : %.2f m" % [a.kind, a.group, _v(a.pos), b.kind, b.group, _v(b.pos), worst])

static func _v(p: Vector3) -> String:
	return "(%.1f, %.1f)" % [p.x, p.z]

# ------------------------------------------------------------------------------------------ 2. grounding
## Organic pieces are modelled with their base below the origin (roots, soil, bedded stones): sinking them is intended.
const DEEP_SINK := 0.35

func _check_grounding(units: Array) -> void:
	for u in units:
		if u.overhead or u.dais: continue
		# resting on another prop (a tread on its slab, goods on a table) counts as support
		var support := -INF
		var cx: float = (u.box as AABB).get_center().x
		var cz: float = (u.box as AABB).get_center().z
		for o in units:
			if o == u or o.soft: continue
			var ob: AABB = o.box
			if cx < ob.position.x or cx > ob.end.x or cz < ob.position.z or cz > ob.end.z: continue
			if ob.end.y <= float(u.bottom) + 0.06 and ob.end.y > support:
				support = ob.end.y
		var box: AABB = u.box
		# sample the ground under the footprint (centre + 4 inset corners)
		var gs: Array = []
		for q in [Vector2(0.5, 0.5), Vector2(0.2, 0.2), Vector2(0.8, 0.2), Vector2(0.2, 0.8), Vector2(0.8, 0.8)]:
			gs.append(_ground(box.position.x + box.size.x * q.x, box.position.z + box.size.z * q.y))
		var g_min: float = maxf(gs.min(), support)
		var g_c: float = gs[0]
		var bottom: float = u.bottom
		if u.bare and support > -INF and absf(bottom - support) < 0.06: continue
		if u.building:
			if bottom - g_min > FLOAT_TOL * 2.0:
				_fail("float", "building %s at %s: base %.2f above the lowest ground under it" % [u.kind, _v(u.pos), bottom - g_min])
			continue
		if bottom - g_min > FLOAT_TOL:
			_fail("float", "%s (%s) at %s floats %.2f m" % [u.kind, u.group, _v(u.pos), bottom - g_min])
		elif g_c - float(u.origin_y) - float(WV.SUNK_BASE.get(u.kind, 0.0)) * (u.node as Node3D).scale.y > SINK_TOL and not u.bare:
			_fail("sunk", "%s (%s) at %s stands %.2f m below the ground" % [u.kind, u.group, _v(u.pos), g_c - float(u.origin_y)])
		elif g_c - bottom > DEEP_SINK and not u.soft:
			_fail("sunk", "%s (%s) at %s is buried %.2f m" % [u.kind, u.group, _v(u.pos), g_c - bottom])

# ------------------------------------------------------------------------------------------ 3. reachability (flood fill)
var gx0 := -56.0
var gz0 := -34.0
var gw := 0
var gh := 0

func _cell_pos(i: int, j: int) -> Vector3:
	var x := gx0 + (i + 0.5) * CELL
	var z := gz0 + (j + 0.5) * CELL
	return Vector3(x, _ground(x, z), z)

func _flood() -> PackedByteArray:
	gw = int((40.0 - gx0) / CELL)
	gh = int((44.0 - gz0) / CELL)
	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = CAP_R
	cap.height = 1.9 - STEP
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collide_with_areas = false
	var free := PackedByteArray()
	free.resize(gw * gh)
	for j in gh:
		for i in gw:
			var p := _cell_pos(i, j)
			q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, STEP + cap.height * 0.5, 0))
			free[j * gw + i] = 1 if space.intersect_shape(q, 1).is_empty() else 0
		if j % 40 == 0:
			await physics_frame
	# flood from the spawn; steps up to 0.45 m between neighbours (terrain on the streets stays gentle)
	var reach := PackedByteArray()
	reach.resize(gw * gh)
	var sp: Vector3 = w.markers().get("spawn", Vector3(0, 0, 10))
	var s := _idx(sp)
	if s < 0 or free[s] == 0:
		_fail("reach", "spawn %s is blocked" % _v(sp))
		return reach
	var stack: Array[int] = [s]
	reach[s] = 1
	while not stack.is_empty():
		var c: int = stack.pop_back()
		var ci := c % gw
		var cj := c / gw
		var cy := _cell_pos(ci, cj).y
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ni: int = ci + d.x
			var nj: int = cj + d.y
			if ni < 0 or nj < 0 or ni >= gw or nj >= gh: continue
			var n := nj * gw + ni
			if reach[n] == 1 or free[n] == 0: continue
			if absf(_cell_pos(ni, nj).y - cy) > 0.45: continue
			reach[n] = 1
			stack.append(n)
	var tot := 0
	for k in reach.size(): tot += reach[k]
	print("[polish] walkable cells reached from spawn: %d of %d free" % [tot, Array(free).count(1)])
	return reach

func _idx(p: Vector3) -> int:
	var i := int(floor((p.x - gx0) / CELL))
	var j := int(floor((p.z - gz0) / CELL))
	if i < 0 or j < 0 or i >= gw or j >= gh: return -1
	return j * gw + i

func _near_reached(reach: PackedByteArray, p: Vector3, r: float) -> bool:
	var n := int(ceil(r / CELL))
	var c := _idx(p)
	if c < 0: return false
	var ci := c % gw
	var cj := c / gw
	for dj in range(-n, n + 1):
		for di in range(-n, n + 1):
			var i := ci + di
			var j := cj + dj
			if i < 0 or j < 0 or i >= gw or j >= gh: continue
			if reach[j * gw + i] == 1 and Vector2(_cell_pos(i, j).x - p.x, _cell_pos(i, j).z - p.z).length() <= r:
				return true
	return false

## Interactables: [marker, stand-off in front of it (m, along the marker's facing), radius to find a free cell]
const TARGETS := [["notice_board", 0.0, 1.0], ["help_board", 1.6, 1.0], ["community_board", 1.6, 1.0], ["hearth_ledger", 1.1, 1.0],
	["hearth_shrine", 0.0, 1.0], ["well", 0.0, 1.0], ["fountain", 0.0, 1.0], ["spawn", 0.0, 0.5], ["tree_bench", 0.0, 1.2],
	["plaza_centre", 0.0, 1.0], ["trading_post", 0.0, 4.0], ["chat_spot_1", 0.0, 0.8], ["chat_spot_2", 0.0, 0.8],
	["chat_spot_3", 0.0, 0.8], ["chat_spot_4", 0.0, 0.8], ["square_chat_a", 0.0, 0.6], ["square_chat_b", 0.0, 0.6], ["hearth_warm", 0.0, 0.6]]

func _check_reach(reach: PackedByteArray) -> void:
	if reach.is_empty(): return
	var m: Dictionary = w.markers()
	var list: Array = TARGETS.duplicate()
	for k in m:
		var ks := String(k)
		if (ks.ends_with("_door") or ks.begins_with("plaza_bench") or ks.begins_with("plaza_unlock")) and Vector2(m[k].x, m[k].z).length() < GATE_R + 12.0:
			list.append([ks, 0.0, 1.0])
	# the SPEC v34 Home Gate: [E] from its front
	var home := root.get_node_or_null("Home")
	if home and home.has_method("valley_gate"):
		var g = home.valley_gate()
		if g == null:
			_fail("reach", "no valley Home Gate")
		elif not _near_reached(reach, g.get_interact_position(), 1.4):
			_fail("reach", "Home Gate at %s is not reachable on foot" % _v(g.global_position))
	for t in list:
		if not m.has(t[0]):
			continue
		var p: Vector3 = m[t[0]]
		var yaw: float = w.get_marker_yaw(t[0])
		p += Vector3(-sin(yaw), 0, -cos(yaw)) * float(t[1])
		if not _near_reached(reach, p, float(t[2])):
			_fail("reach", "%s at %s is not reachable on foot" % [t[0], _v(p)])

# ------------------------------------------------------------------------------------------ 4. hazards
## Fire and water you must never be able to jump into: [name, centre, opening radius (where the water/fire is)]
func _hazards() -> Array:
	var v = w.scenery.village
	var out: Array = [["fountain", Vector3.ZERO, 3.6]]
	out.append(["hearth fire", v.hearth_centre(), 1.0] if v.has_method("hearth_centre") else ["hearth fire", WV.HEARTH_POS, 1.0])
	var wp: Vector3 = v.well_centre() if v.has_method("well_centre") else WV.WELL_POS
	out.append(["well", wp, 0.45])
	return out

func _top_at(space: PhysicsDirectSpaceState3D, x: float, z: float) -> float:
	var rq := PhysicsRayQueryParameters3D.create(Vector3(x, 30, z), Vector3(x, -5, z))
	var hit := space.intersect_ray(rq)
	return float(hit.position.y) if not hit.is_empty() else -INF

func _check_hazards() -> void:
	var space: PhysicsDirectSpaceState3D = root.world_3d.direct_space_state
	var shapes := _shape_boxes()
	for hz in _hazards():
		var c: Vector3 = hz[1]
		var r: float = hz[2]
		# barrier height over the opening: the lowest collider top found above it
		var bar := INF
		for k in 9:
			var a := TAU * k / 8.0
			var rr := 0.0 if k == 8 else r * 0.7
			bar = minf(bar, _top_at(space, c.x + cos(a) * rr, c.z + sin(a) * rr))
		var g := _ground(c.x + r + 0.8, c.z)
		g = maxf(g, _ground(c.x - r - 0.8, c.z))
		if g + JUMP + JUMP_MARGIN > bar:
			_fail("hazard", "%s at %s: a jump from the ground (%.2f) clears its barrier (%.2f)" % [hz[0], _v(c), g, bar])
			continue
		for sb in shapes:
			var b: AABB = sb[0]
			if b.size.x < 0.25 or b.size.z < 0.25: continue          # posts and poles: nothing to stand on
			if sb[2]: continue                                       # building walls (trimesh): nothing to stand on
			var top := b.end.y
			if top < g + STEP + 0.05: continue                       # walkable: covered by the ground jump above
			if top > g + JUMP + STEP: continue                       # too tall to climb onto in the first place
			var cx := clampf(c.x, b.position.x, b.end.x)
			var cz := clampf(c.z, b.position.z, b.end.z)
			var d := Vector2(cx - c.x, cz - c.z).length() - r
			if d < 0.0 or d > JUMP_REACH: continue                   # (its own body sits inside the opening)
			if top + JUMP + JUMP_MARGIN > bar:
				_fail("hazard", "%s at %s: you can jump in from %s (top %.2f, %.1f m away; barrier %.2f)" % [hz[0], _v(c), sb[1], top, d, bar])

## World AABBs of every static collision shape within the gate, with a readable name.
func _shape_boxes() -> Array:
	var out: Array = []
	for body in root.find_children("*", "StaticBody3D", true, false):
		for cs in (body as Node).find_children("*", "CollisionShape3D", true, false):
			var s := cs as CollisionShape3D
			if s.shape == null or s.disabled: continue
			var gp := s.global_position
			if Vector2(gp.x, gp.z).length() > GATE_R + 6.0: continue
			if s.shape is HeightMapShape3D or s.shape is WorldBoundaryShape3D: continue
			var dm := s.shape.get_debug_mesh()
			if dm == null: continue
			var a: AABB = s.global_transform * dm.get_aabb()
			if a.size.x > 30.0 or a.size.z > 30.0: continue
			out.append([a, "%s/%s at %s" % [body.name, s.name, _v(gp)], s.shape is ConcavePolygonShape3D])
	return out

# ------------------------------------------------------------------------------------------ 5. walking lines
func _check_lanes(units: Array) -> void:
	var v = w.scenery.village
	var lanes: Array = []      # [name, a, b]
	for b in v.buildings:
		if not b.has("door") or not b.has("facing"): continue
		var door: Vector3 = b.door
		if Vector2(door.x, door.z).length() < 18.5:
			var dir := Vector2(door.x, door.z).normalized()
			lanes.append([String(b.role) + " door", dir * (float(WV.DAIS_R[0]) + 0.3), Vector2(door.x, door.z) + Vector2((b.facing as Vector3).x, (b.facing as Vector3).z) * 0.6])
	for key in TG.PATHS:
		var p0: Vector2 = TG.PATHS[key][0]
		lanes.append([String(key) + " road", p0.normalized() * (float(WV.DAIS_R[0]) + 0.3), p0])
	for u in units:
		if u.soft or u.overhead or u.building: continue
		var box: AABB = u.box
		if box.position.y - u.ground > 2.2: continue            # hanging overhead (lantern arms)
		if u.group == "Village" and v.buildings.any(func(b): return b.get("interior") == u.node): continue
		if u.dais or u.kind.begins_with("fountain") or String(u.node.name) == "Fountain": continue
		for ln in lanes:
			var a: Vector2 = ln[1]
			var b2: Vector2 = ln[2]
			# distance from the lane centreline to the prop's footprint (its box, shrunk to the mesh pieces)
			var dmin := INF
			if u.round:
				var c := _circle(u)
				dmin = Geometry2D.get_closest_point_to_segment(c[0], a, b2).distance_to(c[0]) - float(c[1])
			else:
				for p in u.pieces:
					if _yr(p).x - u.ground > 2.2: continue
					dmin = minf(dmin, _seg_poly(a, b2, _foot(p)))
			if dmin < LANE_HALF:
				_fail("lane", "%s (%s) at %s stands %.2f m from the %s walking line (needs %.1f)" % [u.kind, u.group, _v(u.pos), dmin, ln[0], LANE_HALF])

## Distance from segment ab to a convex polygon (0 when they touch or cross).
static func _seg_poly(a: Vector2, b: Vector2, poly: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(a, poly) or Geometry2D.is_point_in_polygon(b, poly): return 0.0
	var best := INF
	for i in poly.size():
		var c0: Vector2 = poly[i]
		var c1: Vector2 = poly[(i + 1) % poly.size()]
		if Geometry2D.segment_intersects_segment(a, b, c0, c1) != null: return 0.0
		var q := Geometry2D.get_closest_points_between_segments(a, b, c0, c1)
		best = minf(best, (q[0] as Vector2).distance_to(q[1]))
	return best

## Distance from segment ab to a rectangle (0 when they cross).
static func _seg_rect(a: Vector2, b: Vector2, r: Rect2) -> float:
	if r.has_point(a) or r.has_point(b): return 0.0
	var cs := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var best := INF
	for i in 4:
		var c0: Vector2 = cs[i]
		var c1: Vector2 = cs[(i + 1) % 4]
		if Geometry2D.segment_intersects_segment(a, b, c0, c1) != null: return 0.0
		best = minf(best, Geometry2D.get_closest_point_to_segment(c0, a, b).distance_to(c0))
		var q := Geometry2D.get_closest_points_between_segments(a, b, c0, c1)
		best = minf(best, (q[0] as Vector2).distance_to(q[1]))
	return best
