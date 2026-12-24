extends "res://tests/qa_sweep_base.gd"
## QA sweep 5: rule checks the owner asked for after v0.2.2.
##   tools/godot.sh ... res://tests/qa_rules_sweep.tscn   (or qa_sweep_all.tscn; GL-compat, see qa_sweep_base.gd)
## 1. CLIMB (SPEC v36.1: climb the landscape, never built or living things). The climb probe reads TerrainGen.climbable_at
##    (1 m grid). Checked on every 2nd climbable cell:
##    - no water / waterfall under a climbable cell;
##    - no non-terrain static collider (building, wall, fence, tree, prop, bridge, pier) standing on a climbable cell,
##      0.3-2.5 m above the terrain: there the probe would let you climb the object;
##    - steep landscape (> 50 deg) that is NOT climbable outside water: a face you can neither walk nor climb (S3);
##    - cliff kit pieces flagged "climbable": false in cliffs.json sitting on climbable terrain (v36: smooth = costs more,
##      not blocked; the flag and the terrain disagree, S3 for World/Lookdev).
## 2. HOME GATE (SPEC v34 / P83): no walk-through trigger near either arch; the [E] Go home prompt shows to a player standing
##    at the gate's arrive point facing it; walking the west road straight through the arch never focuses the gate.
## 4. AD WALK (v35 gate): south arrival -> fountain -> Great Hearth -> bakery -> notice board -> well -> tree bench -> east road.
##    Each leg must have a navmesh route that ends at the next stop, and walking it every 0.5 m the player capsule fits, the
##    floor never steps more than 0.42 m (up) or drops more than 0.6 m, and there is no water. Must be 0 findings.
## 3. SEAT MARKERS (Animation r96: marker = seat centre + 0.40-0.42 m along the facing): for every bench/seat/stool marker the
##    sitter stands clear of the seat (marker outside the seat's box), the hips land on it (marker - facing * 0.40 inside the
##    seat's box), the marker is 0.30-0.55 m in front of the seat's origin, and the spot is standable (floor, capsule fits).

const ClimbScan := 2            # every 2nd 1 m cell

func _init() -> void:
	sweep_name = "rules"

func sweep() -> void:
	var t0 := Time.get_ticks_msec()
	_climb_rules()
	await get_tree().process_frame
	await _home_gate()
	_seat_markers()
	_walk_path()
	stats["ms"] = Time.get_ticks_msec() - t0

# --------------------------------------------------------------------------------------------- climbing
func _terrain_rids() -> Array:
	var out: Array = []
	for c in world.get_children():
		if script_name(c) == "terrain_chunks.gd": out.append_array(bodies_under(c))
	return out

func _climb_rules() -> void:
	var gen = world.get("gen")
	if gen == null or not gen.has_method("climbable_at"):
		add("S2", "sweep_gap", "World", Vector3.ZERO, "world", "TerrainGen.climbable_at not found: climb rules not checked")
		return
	var terr := _terrain_rids()
	var excl: Array = terr + ([player.get_rid()] if player else [])
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 2.2, 0.8)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.exclude = excl
	q.collide_with_areas = false
	var n_climb := 0
	var on_water := 0
	var on_object := {}       # object key -> [count, pos, what]
	var steep_no := 0
	var steep_pos: Array = []
	var half := 400.0
	var x := -half
	while x <= half:
		var z := -half
		while z <= half:
			var c: bool = gen.climbable_at(x, z)
			var h := terrain_h(x, z)
			if c:
				n_climb += 1
				var wk := String(world.water_kind_at(x, z)) if world.has_method("water_kind_at") else ""
				if (is_water_at(x, z) and water_y(x, z) > h + 0.05) or wk == "waterfall":
					on_water += 1
					if on_water <= 15:
						add("S1" if wk == "waterfall" else "S2", "climb_on_water", "terrain:climb", Vector3(x, h, z), "world",
							"climbable terrain cell under %s (%.2f m deep): v36.1 says water and waterfalls are never climbable" % [wk if wk != "" else "water", water_y(x, z) - h])
				else:
					q.transform = Transform3D(Basis.IDENTITY, Vector3(x, h + 1.4, z))
					for hit in space.intersect_shape(q, 4):
						var col = hit.collider
						if col == null or col is CharacterBody3D or col is AnimatableBody3D: continue
						var shape_node: Node = col
						if col is CollisionObject3D:
							var ow: int = (col as CollisionObject3D).shape_find_owner(int(hit.shape))
							if ow >= 0: shape_node = (col as CollisionObject3D).shape_owner_get_owner(ow)
						var what := short_path(shape_node)
						if "edgewall" in what.to_lower(): continue
						var key := what.get_base_dir() + "|" + str(Vector2i(floori(x / 8.0), floori(z / 8.0)))
						if not on_object.has(key): on_object[key] = [0, Vector3(x, h, z), what]
						on_object[key][0] += 1
						break
			elif not is_water_at(x, z):
				var nrm: Vector3 = world.normal_at(x, z)
				if nrm.y < cos(deg_to_rad(52.0)) and absf(x) < 395.0 and absf(z) < 395.0:
					steep_no += 1
					if steep_pos.size() < 400: steep_pos.append(Vector3(x, h, z))
			z += ClimbScan
		x += ClimbScan
	# objects standing on climbable rock: one finding per object family per 8 m cell
	var fam := {}
	for k in on_object:
		var e: Array = on_object[k]
		var what: String = e[2]
		var wl := what.to_lower()
		var kind := "prop"
		for w in ["tree", "collide_", "bridge", "pier", "dock", "hut", "wall", "fence", "village", "interior", "features", "station", "resources"]:
			if w in wl:
				kind = w
				break
		if kind == "collide_": kind = "tree/rock collider (World scatter)"
		if kind == "resources": continue           # gatherable rocks on cliff ledges are rock: fine to climb past
		# Producer 24 Dec: the climb probe ignores World's scatter tree/rock cylinders and the landform Features pieces
		# (boulders, outcrop rocks, tunnel/cave rock). Counted in stats, not reported.
		if kind == "tree/rock collider (World scatter)" or kind == "features":
			fam["ignored_" + kind] = int(fam.get("ignored_" + kind, 0)) + 1
			continue
		fam[kind] = int(fam.get(kind, 0)) + 1
		if int(fam[kind]) <= 12:
			var own := "world" if kind in ["bridge", "pier", "dock", "hut", "features", "tree/rock collider (World scatter)"] else ("interiors" if kind == "interior" else "props")
			if kind == "tree": own = "lookdev"
			add("S2" if kind in ["village", "interior", "wall", "bridge", "pier", "hut", "fence"] else "S3", "climb_on_object", what, e[1], own,
				"%s stands on climbable terrain (%d probes in this 8 m cell): the climb probe would let you climb it (v36.1: never buildings, trees, props, bridges or piers)" % [kind, int(e[0])])
	# steep, not climbable, not water: cluster into 16 m cells
	var cl := {}
	for p in steep_pos:
		var k2 := Vector2i(floori(p.x / 16.0), floori(p.z / 16.0))
		if not cl.has(k2): cl[k2] = [0, p]
		cl[k2][0] += 1
	var shown := 0
	for k2 in cl:
		if int(cl[k2][0]) < 4: continue
		shown += 1
		if shown > 20: break
		var cp: Vector3 = cl[k2][1]
		var why := _why_not_climbable(gen, cp)
		add("S2", "steep_not_climbable", "terrain:slope", cp, "world",
			"%d steep (> 52 deg) dry cells in this 16 m cell are not climbable (%s): you can neither walk nor climb them; SPEC v36.1 lists steep slopes, gorges and rock tiers as climbable landscape" % [int(cl[k2][0]), why])
	# cliff kit flags vs terrain
	var kit_off := 0
	var cj = JSON.parse_string(FileAccess.get_file_as_string("res://assets/custom/environment/cliffs/cliffs.json")) if FileAccess.file_exists("res://assets/custom/environment/cliffs/cliffs.json") else null
	var off_names: Array = []
	if cj is Dictionary and cj.get("pieces") is Dictionary:
		for k in cj.pieces:
			if cj.pieces[k] is Dictionary and cj.pieces[k].get("climbable", true) == false: off_names.append(String(k))
	stats["cliff_kit_not_climbable_pieces"] = off_names
	if not off_names.is_empty():
		for n in get_tree().root.find_children("*", "Node3D", true, false):
			var nm := String(n.name) + " " + String(n.scene_file_path).get_file().get_basename()
			var hit_name := ""
			for o in off_names:
				if o != "" and o in nm: hit_name = o
			if hit_name == "": continue
			var p := (n as Node3D).global_position
			if gen.climbable_at(p.x, p.z):
				kit_off += 1
				if kit_off <= 6:
					add("S3", "climb_kit_flag", short_path(n), p, "world",
						"cliff kit piece '%s' is flagged climbable=false in cliffs.json but stands on climbable terrain (v36: smooth rock costs more, it isn't blocked; decide which one rules)" % hit_name)
	stats["climb_cells_checked"] = n_climb
	stats["climb_on_water"] = on_water
	stats["climb_on_object_cells"] = on_object.size()
	stats["climb_on_object_families"] = fam
	stats["steep_not_climbable_cells"] = steep_no
	stats["climb_kit_flag_conflicts"] = kit_off
	print("[qa rules] climb: %d climbable cells (every %d m), water %d, object cells %d %s, steep-not-climbable %d" % [n_climb, ClimbScan, on_water, on_object.size(), fam, steep_no])

# --------------------------------------------------------------------------------------------- home gate
func _home_gate() -> void:
	var gate: Node3D = get_tree().get_first_node_in_group("home_gate") as Node3D
	if gate == null:
		add("S1", "home_gate_missing", "Home/HomeGate", Vector3.ZERO, "systems", "no node in group home_gate: there is no way to [E] Go home in the valley")
		return
	var gp := gate.global_position
	stats["home_gate_at"] = [snappedf(gp.x, 0.1), snappedf(gp.y, 0.1), snappedf(gp.z, 0.1)]
	# 1) walk-through triggers: any monitoring Area3D within 12 m of the gate or the arch with a body_entered listener
	var arch: Node3D = null
	for n in get_tree().root.find_children("HomeGate", "Node3D", true, false):
		if n != gate and String(n.get_path()).contains("Village"): arch = n
	var centres: Array = [gp]
	if arch: centres.append(arch.global_position)
	stats["home_arch_at"] = [snappedf(arch.global_position.x, 0.1), snappedf(arch.global_position.z, 0.1)] if arch else []
	for a in get_tree().root.find_children("*", "Area3D", true, false):
		var ar := a as Area3D
		if not ar.monitoring or not ar.is_inside_tree(): continue
		for c in centres:
			if ar.global_position.distance_to(c) < 12.0 and (ar.get_signal_connection_list("body_entered").size() > 0 or ar.get_signal_connection_list("area_entered").size() > 0):
				add("S1", "home_gate_trigger", short_path(ar), ar.global_position, "systems", "a monitoring Area3D with an enter listener %.1f m from the Home Gate/arch: v34 says no walk-through trigger, ever" % ar.global_position.distance_to(c))
				break
	# 2) the prompt at the gate: stand at the arrive point facing the gate
	if player and player.has_method("_scan_interactables"):
		var keep := player.global_transform
		var ap: Vector3 = gate.arrive_point() if gate.has_method("arrive_point") else gp - gate.global_transform.basis.z * 2.0
		var g := ground_under(ap + Vector3(0, 1.0, 0), [player.get_rid()], 0.5)
		ap.y = g if g != -INF else terrain_h(ap.x, ap.z)
		var cal := ""
		var nb := get_tree().root.find_child("NoticeStation", true, false) as Node3D
		if nb:
			var nf := nb.global_position - nb.global_transform.basis.z * 1.6
			nf.y = terrain_h(nf.x, nf.z)
			cal = _focus_at(nf, nb.global_position)
			if cal == "":
				nf = nb.global_position + nb.global_transform.basis.z * 1.6
				nf.y = terrain_h(nf.x, nf.z)
				cal = _focus_at(nf, nb.global_position)
		stats["prompt_calibration_notice_board"] = cal
		var got := _focus_at(ap, gp)
		stats["home_gate_prompt_at_gate"] = got
		if got != "Go home":
			add("S1", "home_gate_no_prompt", short_path(gate), ap, "systems", "standing at the gate's arrive point facing it, the [E] prompt is '%s' (want 'Go home')" % got)
		# 3) the west road through the arch: never focus the gate
		var gen = world.get("gen")
		var hits := 0
		var first := Vector3.ZERO
		if gen and arch:
			var polys: Array = gen.get("path_polylines")
			var best: PackedVector2Array
			var bd := INF
			for poly in polys:
				for pt in poly:
					var d := (pt as Vector2).distance_to(Vector2(arch.global_position.x, arch.global_position.z))
					if d < bd:
						bd = d
						best = poly
			for i in range(best.size() - 1):
				var a2: Vector2 = best[i]
				var b2: Vector2 = best[i + 1]
				for s in 6:
					var p2 := a2.lerp(b2, s / 6.0)
					if p2.distance_to(Vector2(arch.global_position.x, arch.global_position.z)) > 16.0: continue
					var dir := Vector3(b2.x - a2.x, 0, b2.y - a2.y).normalized()
					for sgn: float in [1.0, -1.0]:
						var feet := Vector3(p2.x, terrain_h(p2.x, p2.y), p2.y)
						var f := _focus_at(feet, feet + dir * sgn * 3.0)
						if f == "Go home":
							hits += 1
							if first == Vector3.ZERO: first = feet
		stats["home_gate_prompt_on_road_samples"] = hits
		if hits > 0:
			add("S2", "home_gate_prompt_on_road", short_path(gate), first, "systems",
				"walking the west road through the arch, the [E] Go home prompt shows at %d sample points (v34: the gate stands off the path; walking past does nothing)" % hits)
		player.global_transform = keep
		player.call("_scan_interactables")
	var road_d := -1.0
	var gen2 = world.get("gen")
	if gen2 and gen2.has_method("path_dist_at"): road_d = float(gen2.path_dist_at(gp.x, gp.z))
	stats["home_gate_road_dist"] = snappedf(road_d, 0.1)
	if road_d >= 0.0 and road_d < 2.5:
		add("S2", "home_gate_in_path", short_path(gate), gp, "systems", "the Home Gate stands %.1f m from a road centre line (v34: a few metres off the main road)" % road_d)

func _focus_at(feet: Vector3, look_at: Vector3) -> String:
	player.global_position = feet + Vector3(0, 0.02, 0)
	var d := look_at - feet
	d.y = 0
	if d.length() > 0.01:
		var yaw := atan2(-d.x, -d.z)          # player.gd: _forward() = (-sin(_yaw), 0, -cos(_yaw))
		if "_yaw" in player: player.set("_yaw", yaw)
		player.rotation.y = yaw
	if "_input_locked" in player: player.set("_input_locked", false)
	if "_sitting" in player: player.set("_sitting", false)
	player.call("_scan_interactables")
	var foc = player.get("_focus")
	if foc == null or not is_instance_valid(foc): return ""
	return String(foc.get_interact_text(player)) if foc.has_method("get_interact_text") else ""

# --------------------------------------------------------------------------------------------- seat markers
func _seat_markers() -> void:
	if not world.has_method("markers"): return
	var mk: Dictionary = world.markers()
	var seats_checked := 0
	for name in mk:
		var nm := String(name)
		if not ("bench" in nm or "seat" in nm or "stool" in nm or "chair" in nm): continue
		if "tavern" in nm or "dice" in nm or nm.begins_with("workbench") or "workbench" in nm: continue   # tavern/dice: Interiors' seat test; workbench is a station
		var m: Vector3 = mk[name]
		var yaw: float = world.get_marker_yaw(nm) if world.has_method("get_marker_yaw") else NAN
		if is_nan(yaw):
			add("S2", "seat_no_yaw", "marker:" + nm, m, "props", "seat marker has no facing yaw")
			continue
		var f := Vector3(sin(yaw), 0, cos(yaw))
		var hips := m - f * 0.40
		# the seat: the nearest bench/seat object whose box holds the hips point (xz)
		var best: Dictionary = {}
		var bd := INF
		for n in _seat_nodes():
			var d0 := Vector2(n.global_position.x - hips.x, n.global_position.z - hips.z).length()
			if d0 < bd and d0 < 2.5:
				bd = d0
				best = {"node": n, "path": short_path(n), "aabb": world_aabb(n), "mm": false}
		for o in ([] if not best.is_empty() else objects()):
			if o.mm: continue
			var w := (String(o.path) + " " + String(o.kind) + " " + String(o.get("label", ""))).to_lower()
			if not ("bench" in w or "seat" in w or "stool" in w or "chair" in w or "log" in w or "swing" in w): continue
			var bb: AABB = o.aabb
			var d := Vector2(bb.get_center().x - m.x, bb.get_center().z - m.z).length()
			if d < bd and d < 3.0:
				bd = d
				best = o
		seats_checked += 1
		if best.is_empty():
			add("S2", "seat_no_bench", "marker:" + nm, m, "props", "no bench/seat object within 3 m of the seat marker")
			continue
		var sb: AABB = (best.aabb as AABB)
		var flat := AABB(Vector3(sb.position.x, -1000, sb.position.z), Vector3(sb.size.x, 2000, sb.size.z))
		var issues: Array = []
		# oriented check in the seat's own frame where possible
		var on: Node3D = best.node
		var inv := on.global_transform.affine_inverse()
		var lb := AABB()
		var have := false
		for mi in meshes_under(on):
			var b := (inv * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
			lb = b if not have else lb.merge(b)
			have = true
		var lm := inv * m
		var lh := inv * hips
		var in_m := have and lb.grow(-0.02).has_point(Vector3(lm.x, lb.get_center().y, lm.z))
		var in_h := have and lb.grow(0.05).has_point(Vector3(lh.x, lb.get_center().y, lh.z))
		if not have:
			in_m = flat.has_point(Vector3(m.x, 0, m.z))
			in_h = flat.grow(0.05).has_point(Vector3(hips.x, 0, hips.z))
		if in_m: issues.append("the marker is inside the seat's footprint (the sit starts standing in the seat)")
		if not in_h: issues.append("marker - facing x 0.40 (where the hips land) misses the seat")
		var off := (m - on.global_position)
		off.y = 0
		var along := off.dot(f)
		if "bench" in nm and (along < 0.30 or along > 0.55) and not "tree" in nm:
			issues.append("marker is %.2f m in front of the bench origin (want ~0.42)" % along)
		var g := ground_under(m + Vector3(0, 0.6, 0), [player.get_rid()] if player else [], 0.2)
		if g == -INF or absf(g - m.y) > 0.25: issues.append("no floor within 0.25 m under the marker (y %.2f, floor %.2f)" % [m.y, g])
		if not issues.is_empty():
			add("S2" if Vector2(m.x, m.z).length() < 60.0 else "S3", "seat_marker", "marker:" + nm, m, "props",
				"%s (seat %s): %s" % [nm, String(best.path).get_file(), "; ".join(issues)])
	stats["seat_markers_checked"] = seats_checked

var _seats_cache: Array = []
## Every instanced seat model (bench, chair, stool, log seat) anywhere under the world, whatever holder it sits in.
func _seat_nodes() -> Array:
	if not _seats_cache.is_empty(): return _seats_cache
	for n in wroot.find_children("*", "Node3D", true, false):
		var f := String(n.scene_file_path).get_file().to_lower()
		var nm := String(n.name).to_lower()
		if f == "" and not (nm.begins_with("bench") or nm.begins_with("furnchair") or nm.begins_with("stool") or nm.begins_with("chair")): continue
		var w := f + " " + nm
		if ("bench" in w or "chair" in w or "stool" in w) and not ("workbench" in w or "table" in w):
			if not meshes_under(n).is_empty(): _seats_cache.append(n)
	return _seats_cache

# --------------------------------------------------------------------------------------------- AD walked path
func _walk_stops() -> Array:
	var mk: Dictionary = world.markers() if world.has_method("markers") else {}
	var out: Array = []
	var gen = world.get("gen")
	var south := Vector3(-4.0, 0, 40.0)
	if mk.has("village_gate"): south = mk["village_gate"]
	out.append(["south arrival", south])
	for n in ["fountain", "great_hearth"]:
		if mk.has(n): out.append([n.replace("_", " "), mk[n]])
	# the bakery isn't a walk-in building: its front door comes from World's village plan (WorldVillage.buildings, role "bakery"),
	# one step out from the door; a walk-in bakery (Interiors' site "bakery") wins if it exists
	var bakery := Vector3.INF
	var ints := get_tree().get_first_node_in_group("interiors")
	if ints and ints.has_method("buildings"):
		for b in ints.buildings():
			if b and String(b.get("site_id")) == "bakery" and b.has_method("door_out_world"): bakery = b.door_out_world()
	var sc = world.get("scenery")
	var vil = sc.get("village") if sc != null else null
	if bakery == Vector3.INF and vil != null and vil.get("buildings") is Array:
		for b in vil.buildings:
			if b is Dictionary and String(b.get("role", "")) == "bakery" and b.has("door"):
				var f: Vector3 = b.get("facing", Vector3.ZERO)
				bakery = (b.door as Vector3) + f.normalized() * 1.2
	if bakery != Vector3.INF: out.append(["bakery door", Vector3(bakery.x, 0.0, bakery.z)])
	else: add("S2", "sweep_gap", "walk:bakery", Vector3.ZERO, "world", "AD walk: the bakery's door wasn't found (no walk-in site, no village plan entry with role bakery)")
	var nb := wroot.find_child("NoticeStation", true, false) as Node3D
	if nb: out.append(["notice board", nb.get_interact_position() if nb.has_method("get_interact_position") else nb.global_position])
	for n in ["well", "tree_bench"]:
		if mk.has(n): out.append([n.replace("_", " "), mk[n]])
	var east := Vector3(33.0, 0, 9.4)
	if gen and gen.get("path_polylines") is Array:
		var polys: Array = gen.path_polylines
		var keys: Array = TerrainGen.PATHS.keys()
		if keys.has("meadow"):
			var pl: PackedVector2Array = polys[keys.find("meadow")]
			if pl.size() > 3: east = Vector3(pl[3].x, 0, pl[3].y)
	out.append(["east road", east])
	for e in out:
		var v: Vector3 = e[1]
		if absf(v.y) < 0.001: v.y = terrain_h(v.x, v.z)
		e[1] = v
	return out

func _walk_path() -> void:
	var stops := _walk_stops()
	stats["walk_stops"] = stops.map(func(e): return "%s %.1f/%.1f" % [e[0], e[1].x, e[1].z])
	var map: RID = (wroot as Node3D).get_world_3d().navigation_map
	var issues := 0
	for i in range(stops.size() - 1):
		var a: Vector3 = stops[i][1]
		var b: Vector3 = stops[i + 1][1]
		var leg := "%s -> %s" % [stops[i][0], stops[i + 1][0]]
		var path := NavigationServer3D.map_get_path(map, a, b, true)
		if path.size() < 2 or Vector2(path[path.size() - 1].x - b.x, path[path.size() - 1].z - b.z).length() > 2.5:
			issues += 1
			add("S1", "walk_path_no_route", "walk:" + leg, b, "props", "no walkable route for the AD's village walk leg %s (navmesh path ends %.1f m short)" % [leg, (Vector2(path[path.size() - 1].x - b.x, path[path.size() - 1].z - b.z).length() if path.size() > 0 else INF)])
			continue
		var prev := a
		var last_g := ground_under(Vector3(a.x, a.y + 0.3, a.z), [player.get_rid()] if player else [], 0.6)
		if last_g == -INF: last_g = terrain_h(a.x, a.z)
		var leg_bad := ""
		var where := Vector3.ZERO
		for p in path:
			var seg := p - prev
			var n := maxi(1, int(ceil(Vector2(seg.x, seg.z).length() / 0.5)))
			for k in range(1, n + 1):
				var q := prev + seg * (float(k) / n)
				var g := ground_under(Vector3(q.x, last_g, q.z), [player.get_rid()] if player else [], 0.6)
				if g == -INF: g = terrain_h(q.x, q.z)
				if is_water_at(q.x, q.z) and water_y(q.x, q.z) - g > 0.25: leg_bad = "water %.2f m deep" % (water_y(q.x, q.z) - g)
				elif g - last_g > 0.42 + 0.3: leg_bad = "a %.2f m step up in 0.5 m" % (g - last_g)
				elif last_g - g > 0.6: leg_bad = "a %.2f m drop in 0.5 m" % (last_g - g)
				elif Vector2(q.x - b.x, q.z - b.z).length() > 1.5 and Vector2(q.x - a.x, q.z - a.z).length() > 1.5 and not _capsule_ok(Vector3(q.x, g, q.z)): leg_bad = "the player capsule doesn't fit (prop or wall in the way)"
				if leg_bad != "":
					where = Vector3(q.x, g, q.z)
					break
				last_g = g
			if leg_bad != "": break
			prev = p
		if leg_bad != "":
			issues += 1
			add("S2", "walk_path_blocked", "walk:" + leg, where, "props", "AD village walk, leg %s: %s" % [leg, leg_bad])
	stats["walk_path_legs"] = stops.size() - 1
	stats["walk_path_issues"] = issues

func _capsule_ok(feet: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0, 0.3 + 0.8, 0))
	if _terr_cache.is_empty(): _terr_cache = _terrain_rids()
	q.exclude = _terr_cache + ([player.get_rid()] if player else [])
	q.collide_with_areas = false
	for hit in space.intersect_shape(q, 4):
		if hit.collider is CharacterBody3D or hit.collider is AnimatableBody3D: continue
		return false
	return true

var _terr_cache: Array = []

## Which of TerrainGen._build_climb's opt-outs dropped this steep cell (it reads the 1 m terrain gradient, the river
## distance and the water level, and skips 7 m around the waterfall).
func _why_not_climbable(gen, p: Vector3) -> String:
	if gen.get("river_sd") is PackedFloat32Array and gen.has_method("_idx"):
		var k: int = gen._idx(p.x, p.z)
		if float(gen.river_sd[k]) < 0.5: return "inside the river/lake mask (river_sd < 0.5) though dry here"
	if p.y < float(Layout.WATER_Y) + 0.2: return "below water level + 0.2 m though dry here"
	if Vector2(p.x - WorldFeatures.FALLS.x, p.z - WorldFeatures.FALLS.z).length() < 7.0: return "within 7 m of the waterfall"
	return "the 1 m heightfield gradient is under 50 deg though the rendered normal is steeper (a seam, a stamped feature or the smoothing pass)"
