extends "res://tests/qa_sweep_base.gd"
## QA sweep 1 (owner v0.2.2 "full polish check"): floating and sunk objects, detached parts, tree crowns.
##   tools/godot.sh --headless res://tests/qa_floating_sweep.tscn      (or qa_sweep_all.tscn for all four sweeps)
## For every placed object (village props, World scatter instances, trees, rocks, resource nodes, stations, NPCs and pets at
## spawn) the lowest band of its vertices is probed straight down against terrain, floors and static colliders:
##  - FLOAT: no base vertex within 8 cm of the surface under it (and no wall/prop contact holding it up: wall shelves,
##    lamps on posts and hanging signs count as attached). Water surfaces support things that sit on them.
##  - SUNK: the base sits more than 15 cm under the surface everywhere (median of the base band).
##  - DETACHED PART: inside one object, a mesh part that touches neither the ground nor any other part
##    (e.g. a tree crown above its trunk, a bulb above its lamp). Leaves, lights and hanging pieces stay with their parent.
##  - TREE CROWNS: World's MultiMesh scenery trees are regrouped per tree from World's part cache; every tree must have all
##    its parts, crowns must touch their trunk, and all parts must share one fade distance (else the crown floats at range).

const FLOAT_TOL := 0.08
const SUNK_TOL := 0.15
const DETACH_ALLOW := ["festoon", "bunting", "string", "rope", "flag", "banner", "cloud", "bird", "butterfly", "glow", "halo",
	"flame", "fire", "smoke", "steam", "spark", "mote", "firefly", "fx", "shadow", "label", "icon", "cue", "highlight",
	"bubble", "ring", "light", "beam", "mist", "spray", "foam", "ripple", "water", "splash", "chain", "wire", "line", "sky",
	"windmill", "blade", "sail", "hover", "orb", "wisp", "leaf_fall", "petal"]
const NO_FLOAT_KINDS := ["bug_critter", "fishing_cast_target", "rare_bug", "wl_bird", "wl_flock"]
## Hung from a ceiling, beam or bracket: inside a building these are supported from above.
const HANGING := ["lantern", "chandelier", "rack", "pendant", "hanging", "lamp", "bell", "garland", "wreath", "sign_hang", "herbs_dry", "basket_hang"]
## Sunk on purpose (retaining walls, kerbs, paving, steps, edging): sunk findings for these stay S3.
const SUNK_OK := ["wall", "kerb", "curb", "step", "path", "edging", "paving", "slab", "border", "rock", "boulder", "stone", "pebble", "log", "stump", "root"]
const SUNK_VISIBLE := ["bench", "lamp", "sign", "planter", "barrel", "crate", "table", "chair", "stool", "well", "board", "cart", "stall", "post", "fence", "pot", "basket"]

var _terrain_rids: Array = []
var _hash := {}            # Vector2i cell (8 m) -> [object index] for prop-on-prop support
var _upper_parts := {}     # mesh instance id -> true: MultiMesh tree parts that are not the base (checked per tree instead)

func _init() -> void:
	sweep_name = "floating"

func sweep() -> void:
	var t0 := Time.get_ticks_msec()
	_terrain_rids = _find_terrain_rids()
	var sc := _scenery()
	if sc and sc.get("_parts_cache") is Dictionary:
		for path in sc.get("_parts_cache"):
			for part in sc.get("_parts_cache")[path]:
				var lb: AABB = (part[1] as Transform3D) * (part[0] as Mesh).get_aabb()
				if lb.position.y > 0.3: _upper_parts[(part[0] as Mesh).get_instance_id()] = true
	var objs := objects()
	stats["objects"] = objs.size()
	print("[qa floating] %d objects (%d terrain bodies)" % [objs.size(), _terrain_rids.size()])
	for i in objs.size():
		if not objs[i].mm:
			var bb: AABB = objs[i].aabb
			if bb.size.x > 15.0 or bb.size.z > 15.0: continue
			var c0 := Vector2i(floori(bb.position.x / 8.0), floori(bb.position.z / 8.0))
			var c1 := Vector2i(floori(bb.end.x / 8.0), floori(bb.end.z / 8.0))
			for cx in range(c0.x, c1.x + 1):
				for cz in range(c0.y, c1.y + 1):
					var k := Vector2i(cx, cz)
					if not _hash.has(k): _hash[k] = []
					_hash[k].append(i)
	var counts := {"float": 0, "sunk": 0, "detached": 0, "checked": 0, "water_ok": 0, "contact_ok": 0, "mm_instances": 0}
	for i in objs.size():
		if i % 2000 == 0 and i > 0:
			print("[qa floating] %d/%d (%d ms)" % [i, objs.size(), Time.get_ticks_msec() - t0])
			await get_tree().process_frame
		_check_object(objs, i, counts)
	# World's MultiMesh scatter, streamed (one transient dict per instance)
	var one: Array = [null]
	var done := 0
	for pair in mm_nodes():
		var mmi: MultiMeshInstance3D = pair[0]
		if _upper_parts.has(mmi.multimesh.mesh.get_instance_id()): continue
		for i in mmi.multimesh.instance_count:
			one[0] = mm_object(mmi, pair[1], i)
			_check_object(one, 0, counts)
			counts.mm_instances += 1
			done += 1
			if done % 5000 == 0:
				print("[qa floating] MultiMesh %d instances (%d ms)" % [done, Time.get_ticks_msec() - t0])
				await get_tree().process_frame
	_check_mm_trees(counts)
	await _fell_regrow_cycle(counts)
	for k in counts: stats[k] = counts[k]
	stats["ms"] = Time.get_ticks_msec() - t0

func _find_terrain_rids() -> Array:
	var out: Array = []
	if world == null: return out
	for c in world.get_children():
		if script_name(c) == "terrain_chunks.gd" or String(c.name).to_lower().contains("terrain"):
			out.append_array(bodies_under(c))
	return out

func _obj_verts(o: Dictionary) -> PackedVector3Array:
	if o.mm:
		var out := PackedVector3Array()
		var xf: Transform3D = o.xf
		for v in mesh_verts(o.mesh): out.append(xf * v)
		return out
	return world_verts(o.node)

func _check_object(objs: Array, i: int, counts: Dictionary) -> void:
	var o: Dictionary = objs[i]
	if not is_instance_valid(o.node): return
	var kind: String = o.kind
	if kind in NO_FLOAT_KINDS: return
	var bb: AABB = o.aabb
	if absf(bb.get_center().x) > 440.0 or absf(bb.get_center().z) > 440.0: return    # backdrop beyond the play area
	var excl: Array = [] if o.mm else bodies_under(o.node)
	if player: excl.append(player.get_rid())
	var band := PackedVector3Array()
	var height := bb.size.y
	if kind in ["npc_villager", "npc_pet"] and o.node is Node3D:
		if kind == "npc_villager":
			band.append((o.node as Node3D).global_position)
		else:
			band = base_band(_obj_verts(o), 0.04, 8)
			if band.is_empty(): band.append((o.node as Node3D).global_position)
	else:
		var verts := _obj_verts(o)
		if verts.size() < 3: return
		band = base_band(verts, clampf(height * 0.12, 0.03, 0.25), 12)
	if band.is_empty(): return
	counts.checked += 1
	var gaps: Array = []
	var min_gap := INF
	var under_water := false
	for v in band:
		var g := ground_under(v, excl)
		if g == -INF: continue
		if is_water_at(v.x, v.z) and v.y <= water_y(v.x, v.z) + 0.3 and v.y >= g - 0.2:
			under_water = true
		var d := v.y - g
		gaps.append(d)
		min_gap = minf(min_gap, d)
	if gaps.is_empty(): return
	gaps.sort()
	var median: float = gaps[gaps.size() / 2]
	var base_y := INF
	for v in band: base_y = minf(base_y, v.y)
	var pos := Vector3(bb.get_center().x, base_y, bb.get_center().z)
	if min_gap > FLOAT_TOL:
		if under_water:
			counts.water_ok += 1
		elif not o.mm and _held_by_contact(objs, i, base_y, excl):
			counts.contact_ok += 1
		elif not o.mm and _hung(o):
			counts["hung_ok"] = int(counts.get("hung_ok", 0)) + 1
		else:
			counts.float += 1
			var sev := "S1" if min_gap >= 0.5 else ("S2" if min_gap >= 0.2 else "S3")
			if kind == "npc_pet" or kind == "npc_villager": sev = "S1" if min_gap >= 0.2 else "S2"
			if "{sphere}" in String(o.path) and sev == "S1": sev = "S2"     # glow orbs: placement call for the owner (QA v1 shots)
			add(sev, "float", o.path, pos, o.owner, "%s base %.2f m above the surface (h %.2f m)" % [kind, min_gap, height], min_gap)
	elif median < -SUNK_TOL and kind != "npc_villager" and not (kind in ["reed", "lily"]) and not (o.mm and -median < 0.4):
		var rel := -median / maxf(height, 0.01)
		if rel > 0.12 or -median > 0.4:
			counts.sunk += 1
			var words := (String(o.path) + " " + kind + " " + String(o.get("label", ""))).to_lower()
			var sev := "S3"
			var visible_prop := false
			for w in SUNK_VISIBLE:
				if w in words: visible_prop = true
			for w in SUNK_OK:
				if w in words: visible_prop = false
			if visible_prop and (rel > 0.3 or -median > 0.3): sev = "S2"
			add(sev, "sunk", o.path, pos, o.owner, "%s base %.2f m under the surface (%.0f%% of its %.2f m height)" % [kind, -median, rel * 100.0, height], median)
	if not o.mm and o.part != "Wildlife": _check_parts(o, counts)

func _hung(o: Dictionary) -> bool:
	var words := (String(o.path) + " " + String(o.kind) + " " + String(o.get("label", ""))).to_lower()
	var hang := false
	for w in HANGING:
		if w in words: hang = true
	if not hang: return false
	if "interior" in words or "/fixtures/" in words: return true
	# outdoors: something solid within 0.3 m above its top (a bracket, beam, eave)
	var bb: AABB = o.aabb
	if space == null: return false
	var q := PhysicsRayQueryParameters3D.create(bb.get_center() + Vector3(0, bb.size.y * 0.5, 0), bb.get_center() + Vector3(0, bb.size.y * 0.5 + 0.3, 0))
	q.exclude = bodies_under(o.node)
	return not space.intersect_ray(q).is_empty()

## Wall-mounted / post-mounted / prop-on-prop: a static collider (not terrain) touches the grown AABB, or another
## small object's AABB overlaps ours and reaches our base height.
func _held_by_contact(objs: Array, i: int, base_y: float, excl: Array) -> bool:
	var bb: AABB = objs[i].aabb
	if space:
		var box := BoxShape3D.new()
		box.size = bb.size + Vector3(0.12, 0.12, 0.12)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		q.transform = Transform3D(Basis.IDENTITY, bb.get_center())
		q.exclude = excl + _terrain_rids
		q.collide_with_areas = false
		for hit in space.intersect_shape(q, 8):
			if hit.collider is CharacterBody3D: continue
			return true
	var grown := bb.grow(0.05)
	var cell := Vector2i(floori(bb.get_center().x / 8.0), floori(bb.get_center().z / 8.0))
	for j in _hash.get(cell, []):
		if j == i: continue
		var other: Dictionary = objs[j]
		if other.kind in ["waterfall", "bug_critter", "npc_villager", "npc_pet"]: continue
		var ob: AABB = other.aabb
		if ob.intersects(grown) and ob.end.y >= base_y - 0.1 and ob.position.y < base_y + 0.05:
			return true
	return false

## Detached parts inside one object.
func _check_parts(o: Dictionary, counts: Dictionary) -> void:
	var parts := meshes_under(o.node)
	if parts.size() < 2 or parts.size() > 300: return
	var boxes: Array = []
	for p in parts: boxes.append((p as MeshInstance3D).global_transform * (p as MeshInstance3D).get_aabb())
	var n := parts.size()
	var grounded := PackedByteArray()
	grounded.resize(n)
	var excl: Array = bodies_under(o.node)
	for a in n:
		var b: AABB = boxes[a]
		var g := ground_under(Vector3(b.get_center().x, b.position.y, b.get_center().z), excl, 0.3)
		if g != -INF and b.position.y <= g + 0.12: grounded[a] = 1
		elif b.position.y <= (o.aabb as AABB).position.y + 0.05: grounded[a] = 1
	# flood from grounded parts through touching boxes
	var stack: Array = []
	for a in n:
		if grounded[a]: stack.append(a)
	while not stack.is_empty():
		var a: int = stack.pop_back()
		var ga: AABB = (boxes[a] as AABB).grow(0.04)
		for b in n:
			if grounded[b]: continue
			if ga.intersects(boxes[b]):
				grounded[b] = 1
				stack.append(b)
	for a in n:
		if grounded[a]: continue
		var nm := (String(parts[a].name) + " " + String(parts[a].get_parent().name) + " " + String((parts[a] as MeshInstance3D).mesh.resource_name)).to_lower()
		var allowed := false
		for w in DETACH_ALLOW:
			if w in nm: allowed = true
		if allowed: continue
		var b: AABB = boxes[a]
		if b.size.length() < 0.05: continue
		# gap to the nearest box under it
		var gap := INF
		for c in n:
			if c == a: continue
			var cb: AABB = boxes[c]
			var xz_overlap := cb.position.x <= b.end.x and cb.end.x >= b.position.x and cb.position.z <= b.end.z and cb.end.z >= b.position.z
			if xz_overlap and cb.end.y <= b.position.y + 0.04: gap = minf(gap, b.position.y - cb.end.y)
		var g2 := ground_under(Vector3(b.get_center().x, b.position.y, b.get_center().z), excl, 0.3)
		if g2 != -INF: gap = minf(gap, b.position.y - g2)
		if gap == INF: gap = 0.0
		counts.detached += 1
		var is_crown := "crown" in nm or "leaf" in nm or "leaves" in nm or "canopy" in nm or "foliage" in nm
		var sev := "S1" if (gap >= 0.3 or (is_crown and gap >= 0.1)) else ("S2" if gap >= 0.1 else "S3")
		if "/bridge/" in short_path(parts[a]).to_lower() and sev == "S1": sev = "S2"     # plank decks on rail posts (QA v1 shot qa01)
		add(sev, "detached_part", short_path(parts[a]), b.get_center(), o.owner if not is_crown else ("content" if o.part == "Resources" else "lookdev"),
			"part '%s' of %s (%s) touches nothing: %.2f m gap to the part/ground under it" % [parts[a].name, o.path, o.kind, gap], gap)

# --------------------------------------------------------------------------------------------- MultiMesh tree crowns
## World's scenery trees are MultiMesh parts (WorldScenery._decor_tree: one instance per GLB part with the tree's
## transform times the part's local transform). Regroup the instances per tree and check them.
func _check_mm_trees(counts: Dictionary) -> void:
	var sc := _scenery()
	if sc == null or not (sc.get("_parts_cache") is Dictionary):
		add("S3", "sweep_gap", "World", Vector3.ZERO, "world", "WorldScenery part cache not found: MultiMesh tree crowns not checked")
		return
	var part_of := {}      # mesh instance id -> [species, part index, part xf, local aabb]
	var cache: Dictionary = sc.get("_parts_cache")
	for path in cache:
		var parts: Array = cache[path]
		for pi in parts.size():
			var m: Mesh = parts[pi][0]
			part_of[m.get_instance_id()] = [String(path).get_file().get_basename(), pi, parts[pi][1], m.get_aabb(), parts.size()]
	var trees := {}        # key -> {species, n_parts, parts: {pi: [aabb, vis_end]}, origin}
	var st: Array = [sc]
	while not st.is_empty():
		var c: Node = st.pop_back()
		if c is MultiMeshInstance3D:
			var mmi := c as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm and mm.mesh and part_of.has(mm.mesh.get_instance_id()):
				var info: Array = part_of[mm.mesh.get_instance_id()]
				var gx := mmi.global_transform
				for i in mm.instance_count:
					var ixf := gx * mm.get_instance_transform(i)
					var txf := ixf * (info[2] as Transform3D).affine_inverse()
					var key := "%s|%.1f|%.1f" % [info[0], txf.origin.x, txf.origin.z]
					if not trees.has(key): trees[key] = {"species": info[0], "n": info[4], "parts": {}, "origin": txf.origin, "y": txf.origin.y}
					trees[key].parts[info[1]] = [ixf * (info[3] as AABB), mmi.visibility_range_end, short_path(mmi)]
		for k in c.get_children(): st.push_back(k)
	var tree_issues := {"missing_part": 0, "crown_gap": 0, "fade_mismatch": 0}
	var species_seen := {}
	for key in trees:
		var t: Dictionary = trees[key]
		species_seen[t.species] = int(species_seen.get(t.species, 0)) + 1
		var o: Vector3 = t.origin
		if absf(o.x) > 440.0 or absf(o.z) > 440.0: continue
		if (t.parts as Dictionary).size() != int(t.n):
			tree_issues.missing_part += 1
			add("S1", "tree_missing_part", "World/Scenery/Batches (%s)" % t.species, o, "lookdev",
				"%s tree has %d of %d parts in the MultiMesh batches (a crown or trunk is missing)" % [t.species, (t.parts as Dictionary).size(), t.n])
			continue
		# trunk = the part reaching lowest; every other part must touch the union of the parts below it
		var vis := {}
		var lowest := -1
		var lo := INF
		for pi in t.parts:
			var b: AABB = t.parts[pi][0]
			vis[snappedf(float(t.parts[pi][1]), 1.0)] = true
			if b.position.y < lo:
				lo = b.position.y
				lowest = pi
		if vis.size() > 1:
			tree_issues.fade_mismatch += 1
			if tree_issues.fade_mismatch <= 20:
				add("S2", "tree_fade_mismatch", String(t.parts[lowest][2]), o, "lookdev",
					"%s tree parts fade at different distances %s: the crown or trunk vanishes alone at range" % [t.species, vis.keys()])
		var connected := {lowest: true}
		var changed := true
		while changed:
			changed = false
			for pi in t.parts:
				if connected.has(pi): continue
				var b: AABB = (t.parts[pi][0] as AABB).grow(0.05)
				for qi in connected:
					if b.intersects(t.parts[qi][0]):
						connected[pi] = true
						changed = true
						break
		for pi in t.parts:
			if connected.has(pi): continue
			var b: AABB = t.parts[pi][0]
			var trunk: AABB = t.parts[lowest][0]
			var gap := b.position.y - trunk.end.y
			tree_issues.crown_gap += 1
			counts.detached += 1
			if tree_issues.crown_gap <= 60:
				add("S1" if gap > 0.15 else "S2", "tree_crown_gap", String(t.parts[pi][2]), b.get_center(), "lookdev",
					"%s tree part %d floats free of its trunk (gap %.2f m above the trunk top)" % [t.species, pi, gap], gap)
	stats["mm_trees"] = trees.size()
	stats["mm_tree_species"] = species_seen
	stats["mm_tree_issues"] = tree_issues
	print("[qa floating] %d MultiMesh scenery trees regrouped %s issues %s" % [trees.size(), species_seen, tree_issues])

func _scenery() -> Node:
	if world == null: return null
	for c in world.get_children():
		if script_name(c) == "world_scenery.gd": return c
	return null

## P80: crowns can come loose at runtime (fell -> crown burst -> regrow). Fell and regrow one choppable tree per species
## with the real animations, then re-run the part check on it.
func _fell_regrow_cycle(counts: Dictionary) -> void:
	var picked := {}
	for n in get_tree().get_nodes_in_group("resource_node"):
		if script_name(n) != "node_tree.gd" or not n.has_method("set_depleted"): continue
		var k := String(n.get("kind"))
		if picked.has(k): continue
		picked[k] = n
	if picked.is_empty(): return
	var cm: Dictionary = (picked.values()[0] as Node).get_script().get_script_constant_map()
	for k in picked: picked[k].set_state(int(cm.get("GRACE", 1)), false, 0)
	await wait(9.0)
	for k in picked: picked[k].set_state(int(cm.get("GONE", 2)), false, 0)
	await wait(3.0)
	for k in picked: picked[k].set_state(int(cm.get("READY", 0)), false, 0)
	await wait(9.0)
	var before := findings.size()
	for k in picked:
		var n: Node3D = picked[k]
		_check_parts({"node": n, "path": short_path(n), "kind": "node_tree (after fell+regrow)", "aabb": world_aabb(n), "owner": "content", "part": "Resources"}, counts)
		# the canopy must be back at its own scale and visible
		var canopy := n.find_child("Canopy", true, false) as Node3D
		if canopy and (not canopy.is_visible_in_tree() or canopy.scale.length() < 0.05):
			add("S1", "tree_regrow_canopy", short_path(canopy), n.global_position, "content", "%s regrew without its canopy (visible %s, scale %s)" % [k, canopy.is_visible_in_tree(), canopy.scale])
	stats["fell_regrow_species"] = picked.keys()
	stats["fell_regrow_new_findings"] = findings.size() - before
