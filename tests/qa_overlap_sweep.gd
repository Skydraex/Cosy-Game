extends "res://tests/qa_sweep_base.gd"
## QA sweep 2: static props that interpenetrate (owner v0.2.2: signpost in the planter, shack wall clipping, props in walls).
##   tools/godot.sh --headless res://tests/qa_overlap_sweep.tscn      (or qa_sweep_all.tscn)
##  - PROP x PROP: for every pair of placed props (span < 8 m) whose world AABBs meet, sampled vertices of one are tested
##    against each mesh part box of the other (the part's own oriented box). Two or more vertices deeper than 10 cm
##    inside a part = interpenetration. Testing part boxes, not the whole prop's box, keeps a crate under a stall
##    awning or a chair tucked under a table from counting.
##  - PROP x WALL: each prop's oriented box, shrunk by 10 cm, is queried against static colliders that are not its own and
##    not terrain (building walls, fences, other props' colliders). A hit = the prop pokes more than 10 cm into it.
## ALLOW (intentional overlaps): foliage, rugs/decals, lights/FX, crops, chairs/stools tucked under tables and counters,
## flowers in planters, the fountain on its dais. Extend ALLOW_WORDS / ALLOW_PAIRS rather than loosening the 10 cm rule.

const DEPTH := 0.10
const MAX_SPAN := 8.0
const ALLOW_WORDS := ["rug", "carpet", "decal", "grass", "reed", "lily", "vine", "ivy", "moss", "fern", "leaf", "leaves",
	"light", "glow", "fx", "water", "awning", "bunting", "festoon", "rope", "soil", "paving", "cobble", "shadow", "crop",
	"seed", "petal", "cloud", "label", "icon", "cue", "ring", "mist", "foam", "splash", "path", "puddle", "flowerbed", "weed"]
const ALLOW_PAIRS := [["table", "chair"], ["table", "stool"], ["table", "bench"], ["counter", "stool"], ["bar", "stool"],
	["planter", "flower"], ["planter", "bush"], ["planter", "tree"], ["planter", "plant"], ["fountain", "dais"], ["hearth", "base"],
	["well", "bucket"], ["desk", "chair"], ["bed", "pillow"], ["bed", "blanket"], ["pot", "plant"], ["tub", "flower"],
	["bush", "*"], ["hedge", "*"], ["flower", "*"], ["tree", "bush"], ["tree", "flower"], ["stall", "crate"], ["stall", "basket"],
	["waystone", "sphere"], ["rock", "rock"], ["rock", "boulder"], ["boulder", "boulder"], ["stone", "rock"],
	["hollow_oak", "cylinder"],     # Props: the candles stand inside the hollow on purpose (QA v1 S3)
	["rune", "cylinder"]]           # Props: starfall rune bands wrap their columns by design
## Rock formations (tunnel arch, cave, cliff piles, ruins) are built from overlapping rock pieces on purpose.
const FORMATION_PARENTS := ["/Features/"]

var _terrain_rids: Array = []

func _init() -> void:
	sweep_name = "overlap"

func sweep() -> void:
	var t0 := Time.get_ticks_msec()
	if world:
		for c in world.get_children():
			if script_name(c) == "terrain_chunks.gd": _terrain_rids.append_array(bodies_under(c))
	var props: Array = []
	for o in objects():
		if o.mm or not is_instance_valid(o.node): continue
		var bb: AABB = o.aabb
		if bb.size.x > MAX_SPAN or bb.size.z > MAX_SPAN or bb.size.length() < 0.15: continue
		if o.kind in ["npc_villager", "npc_pet", "bug_critter", "fishing_cast_target", "resource_node", "node_forage"]: continue
		if absf(bb.get_center().x) > 440.0 or absf(bb.get_center().z) > 440.0: continue
		props.append(o)
	stats["props"] = props.size()
	# spatial hash 6 m
	var grid := {}
	for i in props.size():
		var bb: AABB = props[i].aabb
		for cx in range(floori(bb.position.x / 6.0), floori(bb.end.x / 6.0) + 1):
			for cz in range(floori(bb.position.z / 6.0), floori(bb.end.z / 6.0) + 1):
				var k := Vector2i(cx, cz)
				if not grid.has(k): grid[k] = []
				grid[k].append(i)
	var seen := {}
	var pairs := 0
	var hits := 0
	var parts_cache := {}
	for k in grid:
		var lst: Array = grid[k]
		for a_i in lst.size():
			for b_i in range(a_i + 1, lst.size()):
				var a: int = lst[a_i]
				var b: int = lst[b_i]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if seen.has(key): continue
				seen[key] = true
				var A: Dictionary = props[a]
				var B: Dictionary = props[b]
				if not (A.aabb as AABB).intersects(B.aabb): continue
				if (A.node as Node).is_ancestor_of(B.node) or (B.node as Node).is_ancestor_of(A.node): continue
				if _allowed(A, B): continue
				pairs += 1
				var d1 := _pen(A, B, parts_cache)
				var d2 := _pen(B, A, parts_cache)
				var d: Array = d1 if d1[0] >= d2[0] else d2
				if float(d[0]) > DEPTH and int(d[1]) >= 2:
					hits += 1
					var sev := "S1" if float(d[0]) > 0.3 else ("S2" if float(d[0]) > 0.18 else "S3")
					# an unnamed primitive piece (sphere / cylinder / box) of a landmark: probably built that way, check by eye
					for prim in ["{sphere}", "{cylinder}", "{box}", "{capsule}"]:
						if prim in String(A.path) or prim in String(B.path): sev = "S3"
					var own := _owner_pair(A, B)
					add(sev, "prop_overlap", "%s  x  %s" % [A.path, B.path], d[2], own,
						"%s pokes %.2f m into %s (%d sample vertices deeper than 10 cm)" % [_label(d1 if d1[0] >= d2[0] else d2, A, B)[0], float(d[0]), _label(d1 if d1[0] >= d2[0] else d2, A, B)[1], int(d[1])], float(d[0]))
		if pairs % 500 == 0: await get_tree().process_frame
	stats["prop_pairs_tested"] = pairs
	stats["prop_overlaps"] = hits
	var wall_hits := 0
	for i in props.size():
		if i % 500 == 0: await get_tree().process_frame
		wall_hits += _wall_check(props[i])
	stats["wall_hits"] = wall_hits
	stats["ms"] = Time.get_ticks_msec() - t0

func _words(o: Dictionary) -> String:
	var n: Node = o.node
	return (String(n.name) + " " + String(n.scene_file_path).get_file() + " " + String(o.kind) + " " + String(o.get("label", ""))).to_lower()

func _allowed(A: Dictionary, B: Dictionary) -> bool:
	for fp in FORMATION_PARENTS:
		if fp in "/" + String(A.path) and fp in "/" + String(B.path): return true
	var wa := _words(A)
	var wb := _words(B)
	for w in ALLOW_WORDS:
		if w in wa or w in wb: return true
	for p in ALLOW_PAIRS:
		if (p[0] in wa and (p[1] == "*" or p[1] in wb)) or (p[0] in wb and (p[1] == "*" or p[1] in wa)): return true
	return false

func _owner_pair(A: Dictionary, B: Dictionary) -> String:
	for o in [A, B]:
		if String(o.path).begins_with("World/Station_"): return "systems"
	for o in [A, B]:
		if o.owner == "interiors" or o.owner == "housing": return o.owner
	return A.owner if A.owner != "world" else B.owner

func _label(d: Array, A: Dictionary, B: Dictionary) -> Array:
	return [String(d[3]), String(d[4])]

## How deep sampled vertices of P sit inside Q's mesh part boxes: [max depth, verts deeper than DEPTH, where, P name, Q name].
func _pen(P: Dictionary, Q: Dictionary, cache: Dictionary) -> Array:
	var verts := world_verts(P.node)
	var qparts: Array = cache.get(Q.path, [])
	if qparts.is_empty() and "tree" in _words(Q):
		# trees: only the trunk counts (crown and branch boxes are mostly air): 0.45 m radius, 3 m tall, at the origin
		var o3: Vector3 = (Q.node as Node3D).global_position
		qparts.append([Transform3D(Basis.IDENTITY, o3).affine_inverse(), AABB(Vector3(-0.45, -0.3, -0.45), Vector3(0.9, 3.3, 0.9)), Vector3.ONE])
		cache[Q.path] = qparts
	if qparts.is_empty():
		for mi in meshes_under(Q.node):
			var m := mi as MeshInstance3D
			var lb := m.get_aabb()
			if lb.size.x < 0.25 or lb.size.y < 0.25 or lb.size.z < 0.25: continue      # thin parts (boards, panels): too noisy
			var nm := (String(m.name) + " " + String(m.mesh.resource_name)).to_lower()
			var skip := "canopy" in nm or "crown" in nm or "foliage" in nm or "branch" in nm
			for w in ALLOW_WORDS:
				if w in nm: skip = true
			if skip: continue
			qparts.append([m.global_transform.affine_inverse(), lb, m.global_transform.basis.get_scale()])
		cache[Q.path] = qparts
	var best := 0.0
	var deep := 0
	var where := Vector3.ZERO
	var pb: AABB = Q.aabb
	for v in verts:
		if not pb.has_point(v): continue
		for qp in qparts:
			var lv: Vector3 = (qp[0] as Transform3D) * v
			var lb: AABB = qp[1]
			if not lb.has_point(lv): continue
			var sc: Vector3 = qp[2]
			var dx := minf(lv.x - lb.position.x, lb.end.x - lv.x) * sc.x
			var dy := minf(lv.y - lb.position.y, lb.end.y - lv.y) * sc.y
			var dz := minf(lv.z - lb.position.z, lb.end.z - lv.z) * sc.z
			var d := minf(dx, minf(dy, dz))
			if d > DEPTH: deep += 1
			if d > best:
				best = d
				where = v
	return [best, deep, where, P.path.get_file(), Q.path.get_file()]

## Prop pokes into a static collider (wall, fence, another prop's collider) by more than DEPTH.
func _wall_check(o: Dictionary) -> int:
	if space == null: return 0
	var n: Node3D = o.node
	var inv := n.global_transform.affine_inverse()
	var have := false
	var lb := AABB()
	for mi in meshes_under(n):
		var m := mi as MeshInstance3D
		var b := (inv * m.global_transform) * m.get_aabb()
		lb = b if not have else lb.merge(b)
		have = true
	if not have: return 0
	var sc := n.global_transform.basis.get_scale()
	var size := Vector3(lb.size.x * sc.x, lb.size.y * sc.y, lb.size.z * sc.z) - Vector3.ONE * DEPTH * 2.0
	if size.x <= 0.04 or size.y <= 0.04 or size.z <= 0.04: return 0
	size.y = maxf(size.y - 0.1, 0.04)                 # its bottom may rest on a floor collider
	var box := BoxShape3D.new()
	box.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	var centre := n.global_transform * lb.get_center() + Vector3(0, 0.05, 0)
	q.transform = Transform3D(n.global_transform.basis.orthonormalized(), centre)
	q.exclude = bodies_under(n) + _terrain_rids + ([player.get_rid()] if player else [])
	q.collide_with_areas = false
	var found := 0
	for hit in space.intersect_shape(q, 6):
		var col = hit.collider
		if col == null or col is CharacterBody3D or col is RigidBody3D or col is AnimatableBody3D: continue
		var shape_node: Node = null
		if col is CollisionObject3D:
			var ow: int = (col as CollisionObject3D).shape_find_owner(int(hit.shape))
			if ow >= 0: shape_node = (col as CollisionObject3D).shape_owner_get_owner(ow) as Node
		var what := short_path(shape_node if shape_node else col)
		var wl := what.to_lower()
		var skip := false
		for w in ALLOW_WORDS:
			if w in wl: skip = true
		if skip or "edgewall" in wl or "nav" in wl: continue
		if "/collide_" in wl: continue        # World scenery tree/rock cylinders (generous, ~0.7 x tree scale): not a visual overlap
		if "/features/" in ("/" + String(o.path)).to_lower() and "/features/" in "/" + wl: continue    # rock formations
		# a colliding prop whose own visual pair is allowed (chair under table...) is fine too
		var w2 := _words(o)
		var pair_ok := false
		for p in ALLOW_PAIRS:
			if (p[0] in w2 and (p[1] == "*" or p[1] in wl)) or (p[0] in wl and (p[1] == "*" or p[1] in w2)): pair_ok = true
		if pair_ok: continue
		var wall := "wall" in wl or "building" in wl or "village_building" in wl or "shell" in wl or "room" in wl or "house" in wl
		found += 1
		add("S2" if wall else "S3", "prop_in_collider", "%s  x  %s" % [o.path, what], centre, o.owner,
			"%s (%s) sits more than 10 cm inside collider %s" % [o.path.get_file(), o.kind, what])
		break
	return found
