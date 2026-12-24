extends RefCounted
## P58 (owner v0.2.2, Systems): villagers' job loops must happen AT a real station. Rowan hammered thin air after the
## 800 m map stretch / P48 workshop bay moved his bench away from his work spot.
## For every outdoor schedule entry whose verb puts a tool or hands on something (hammer, bench work, cooking), the tool
## contact point (a fixed spot in front of the villager, per verb kind) must sit within 0.15 m of a real surface. Where
## it doesn't, a station prop is placed under it (anvil for smithing, trestle table for bench work and hammering,
## prep table for cooking), scaled so its top meets the contact height, and the spot's facing is fixed to look at it.
## Deterministic, so every peer builds the same props. Called by NpcManager once the world's colliders exist.

## kind -> [forward m, height m] of the tool / hands contact for a villager standing at the spot.
const CONTACT := {"hammer": [0.55, 0.80], "bench": [0.50, 0.86], "cook": [0.50, 0.90], "forge": [0.55, 0.80]}
const PROPS := {
	"hammer": "res://assets/custom/interiors/trestle_table.glb",
	"forge": "res://assets/custom/interiors/anvil.glb",
	"bench": "res://assets/custom/interiors/trestle_table.glb",
	"cook": "res://assets/custom/interiors/prep_table.glb",
}
const TOL := 0.15
## Places where a table must never be dropped (porches, patios, benches, lawns, shores, doors, the shrine): a villager whose
## schedule asks for bench/hammer work there does a hands-free version instead (station_free), nothing is placed.
const NO_PROP_PLACES := ["patio", "porch", "bench", "lawn", "shore", "picnic", "plaza", "door", "shrine", "well", "square", "hearth"]

static func prop_allowed(place: String) -> bool:
	for w in NO_PROP_PLACES:
		if place.contains(w): return false
	return true
const NO_STATION_VERBS := ["stoke", "bank_fire", "build_fire", "haggle", "fix_fence", "fix_swing", "build_own_house"]

## Verb kind for a schedule entry ("" = no station needed).
static func kind_of(entry: Dictionary) -> String:
	var v := String(entry.get("activity", ""))
	if v in NO_STATION_VERBS: return ""      # the fence / swing / house / fire itself is the station
	if v in ["forge", "tinker"]: return "forge"
	var anim := String(entry.get("anim", ""))
	if anim == "" and NpcVillager.VERB_ANIMS.has(v): anim = String(NpcVillager.VERB_ANIMS[v][0])
	if String(entry.get("do", "")) != "work" and anim == "": return ""
	match anim:
		"hv/hammer_tap": return "hammer"
		"hv/craft_bench": return "bench"
		"hv/cook_stir": return "cook"
	return ""

static func contact_point(feet: Vector3, yaw: float, kind: String) -> Vector3:
	var c: Array = CONTACT.get(kind, [0.5, 0.85])
	return feet + Vector3(sin(yaw), 0, cos(yaw)) * float(c[0]) + Vector3.UP * float(c[1])

## Distance from contact point `c` to the nearest real surface below/at it or straight ahead (villager capsules ignored).
static func surface_gap(space: PhysicsDirectSpaceState3D, c: Vector3, yaw: float) -> float:
	var best := INF
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	for seg in [[c + Vector3.UP * 0.3, c - Vector3.UP * 0.3], [c - fwd * 0.35, c + fwd * 0.3]]:
		var q := PhysicsRayQueryParameters3D.create(seg[0], seg[1], 1)
		var hit := space.intersect_ray(q)
		var n := 0
		while not hit.is_empty() and hit.collider is AnimatableBody3D and n < 4:
			q.exclude = q.exclude + [hit.rid]
			hit = space.intersect_ray(q)
			n += 1
		if not hit.is_empty() and not (hit.collider is AnimatableBody3D):
			best = minf(best, (hit.position as Vector3).distance_to(c))
	return best

## Spots that still need a station (test hook): everything except the hands-free ones.
static func checked_spots(manager: Node) -> Array:
	return spots(manager).filter(func(s): return not manager.places.station_free.has(s.place))

## Every outdoor station spot in the villagers' schedules: [{id, place, feet, yaw, kind, entry}].
static func spots(manager: Node) -> Array:
	var out: Array = []
	var seen := {}
	for id in manager._order:
		var d: Dictionary = manager.data.by_id[id]
		var lists: Array = [d.get("schedule", []), d.get("rain_schedule", []), d.get("restday_schedule", []), d.get("storm_schedule", [])]
		var story = manager.data.story("schedule_for", [id, 1, "clear"], null)
		if story is Array: lists.append(NpcData._norm_schedule(story))
		for l in lists:
			if not (l is Array): continue
			for e in l:
				if not (e is Dictionary): continue
				var k := kind_of(e)
				var place = e.get("place", "")
				if k == "" or not (place is String) or String(place) == "": continue
				if manager.places.is_indoor_place(place): continue
				var key := "%s|%s" % [place, k]
				if seen.has(key): continue
				seen[key] = true
				var feet: Vector3 = manager.places.entry_pos(place)
				var yaw: float = manager.places.facing(place, feet)
				if is_nan(yaw): yaw = atan2(-feet.x, -feet.z)      # no facing given: face the plaza
				feet.y = manager.places.support_y(feet)
				out.append({"id": id, "place": String(place), "feet": feet, "yaw": yaw, "kind": k, "entry": e})
	return out

## Places a station prop under every contact point that has no surface. Returns the spots that got one.
## QA v3 S1: the prop must not stand in the scenery (sack pile, raised bed, an interior forge). If it would, the whole work
## spot (villager + prop) slides sideways / back by up to ~1 m to the nearest clear place; if there is none the villager
## works hands-free there instead.
static func ensure(manager: Node, parent: Node3D) -> Array:
	var space := parent.get_world_3d().direct_space_state
	var placed: Array = []
	var scenery: Array = []          # [GeometryInstance3D, global AABB] of the visible props, built on first need
	for s in spots(manager):
		var feet: Vector3 = s.feet
		var yaw: float = s.yaw
		var c := contact_point(feet, yaw, s.kind)
		manager.places.station_yaw[s.place] = yaw          # the villager always faces the work
		if surface_gap(space, c, yaw) <= TOL: continue
		if not prop_allowed(String(s.place)):
			manager.places.station_free[s.place] = true       # no table on the tavern porch etc.: hands-free work
			continue
		var n := _prop(String(PROPS.get(s.kind, PROPS.bench)), feet, yaw, c.y - feet.y, parent)
		if n == null: continue
		n.name = "Station_%s_%s" % [s.place, s.kind]
		var fwd := Vector3(sin(yaw), 0, cos(yaw))
		var right := Vector3(fwd.z, 0, -fwd.x)
		var ok := false
		for off in SHIFTS:
			var f: Vector3 = feet + right * float(off.x) + fwd * float(off.y)
			f.y = manager.places.support_y(f)
			if absf(f.y - feet.y) > 0.3: continue                       # stay on the same floor / ground
			n.global_position = f + fwd * 0.78
			if scenery.is_empty(): scenery = _scenery(parent)
			if not _clear(space, n, scenery) or not _stand_clear(space, f, n): continue
			if off != Vector2.ZERO:
				manager.places.station_pos[s.place] = f
			ok = true
			break
		if not ok:
			n.queue_free()
			manager.places.station_free[s.place] = true       # nowhere clear for a table: hands-free work
			continue
		placed.append(s)
	return placed

## Spot shifts tried in order (x = sideways, y = along the facing; negative = back from the work), metres.
const SHIFTS := [Vector2(0, 0), Vector2(0.35, 0), Vector2(-0.35, 0), Vector2(0, -0.35), Vector2(0.35, -0.35), Vector2(-0.35, -0.35),
	Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, -0.7), Vector2(0.7, -0.35), Vector2(-0.7, -0.35), Vector2(0.7, -0.7),
	Vector2(-0.7, -0.7), Vector2(1.05, 0), Vector2(-1.05, 0), Vector2(1.05, -0.35), Vector2(-1.05, -0.35)]
const CLEAR_MARGIN := 0.05

## World-space box of a station prop (its own meshes), shrunk by CLEAR_MARGIN.
static func _box(n: Node3D) -> Array:
	var a := _aabb(n).grow(-CLEAR_MARGIN)
	var xf := n.global_transform
	return [xf, a]

## True when the prop at its current place touches no other collider and no other visible scenery mesh (above the floor).
static func _clear(space: PhysicsDirectSpaceState3D, n: Node3D, scenery: Array) -> bool:
	var b := _box(n)
	var xf: Transform3D = b[0]
	var a: AABB = b[1]
	var floor_y: float = xf.origin.y + 0.12
	# colliders
	var box := BoxShape3D.new()
	box.size = Vector3(a.size.x * xf.basis.get_scale().x, maxf(a.size.y * xf.basis.get_scale().y - 0.12, 0.05), a.size.z * xf.basis.get_scale().z)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	var centre := xf * a.get_center()
	centre.y = floor_y + box.size.y * 0.5
	q.transform = Transform3D(Basis(Vector3.UP, n.global_rotation.y), centre)
	q.collide_with_areas = false
	var own: Array = []
	for body in n.find_children("*", "CollisionObject3D", true, false): own.append((body as CollisionObject3D).get_rid())
	q.exclude = own
	for hit in space.intersect_shape(q, 8):
		var col = hit.collider
		if col is CharacterBody3D or col is AnimatableBody3D or col is RigidBody3D: continue
		if _is_ground(col): continue
		return false
	# visible scenery meshes (props without colliders: sack piles, beds, crates). From the node tree, not the renderer, so a
	# headless host places exactly the same stations as every rendering peer.
	var wa := xf * a
	wa.position.y = maxf(wa.position.y, floor_y)
	for e in scenery:
		var gi: GeometryInstance3D = e[0]
		if gi == null or not is_instance_valid(gi) or n.is_ancestor_of(gi): continue
		var ga: AABB = e[1]
		if ga.end.y <= floor_y: continue                               # paths, rugs, cobble decals
		if ga.intersects(wa): return false
	return true

## Every static visible mesh under the world (terrain, grass batches, particles, labels and anything that moves excluded).
static func _scenery(root: Node) -> Array:
	var out: Array = []
	for o in root.find_children("*", "GeometryInstance3D", true, false):
		if o is MultiMeshInstance3D or o is GPUParticles3D or o is CPUParticles3D or o is SpriteBase3D or o is Label3D: continue
		var gi := o as GeometryInstance3D
		if not gi.is_visible_in_tree() or _is_mobile(gi) or String(gi.name).begins_with("Station_"): continue
		var ga := gi.global_transform * gi.get_aabb()
		if ga.size.x > 30.0 or ga.size.z > 30.0 or ga.size.y > 40.0: continue       # terrain / big slabs / sky
		out.append([gi, ga])
	if out.is_empty(): out.append([null, AABB()])      # built, nothing found (keeps the lazy check from rebuilding)
	return out

## The villager's standing capsule at `f` is clear of props and walls (the station prop itself excluded).
static func _stand_clear(space: PhysicsDirectSpaceState3D, f: Vector3, n: Node3D) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.26
	cap.height = 1.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, f + Vector3(0, 0.25 + 0.65, 0))
	q.collide_with_areas = false
	var own: Array = []
	for body in n.find_children("*", "CollisionObject3D", true, false): own.append((body as CollisionObject3D).get_rid())
	q.exclude = own
	for hit in space.intersect_shape(q, 8):
		var col = hit.collider
		if col is CharacterBody3D or col is AnimatableBody3D or col is RigidBody3D or _is_ground(col): continue
		return false
	return true

static func _is_ground(col) -> bool:
	if col is StaticBody3D:
		for cs in (col as Node).get_children():
			if cs is CollisionShape3D and (cs as CollisionShape3D).shape is HeightMapShape3D: return true
	var nm := String((col as Node).name).to_lower() if col is Node else ""
	return nm.contains("terrain") or nm.contains("ground")

## Villagers, pets, players and wildlife are never scenery.
static func _is_mobile(n: Node) -> bool:
	var cur := n.get_parent()
	while cur != null:
		if cur is CharacterBody3D or cur is RigidBody3D: return true
		var nm := String(cur.name)
		if nm == "NPCs" or nm == "Players" or nm == "Wildlife": return true
		cur = cur.get_parent()
	return false

static func _prop(path: String, feet: Vector3, yaw: float, top_h: float, parent: Node3D) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var n: Node3D = (load(path) as PackedScene).instantiate()
	parent.add_child(n)
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	n.global_position = feet + fwd * 0.78
	n.rotation.y = yaw        # long side across the villager's view
	var aabb := _aabb(n)
	var h := maxf(aabb.end.y, 0.1)
	n.scale = Vector3(1.0, clampf(top_h / h, 0.7, 1.4), 1.0)    # top meets the contact height
	Lookdev.apply(n, "default")
	var body := StaticBody3D.new()
	body.name = "Collider"
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(aabb.size.x, 0.3), h, maxf(aabb.size.z, 0.3))
	cs.shape = box
	cs.position = Vector3(aabb.get_center().x, h * 0.5, aabb.get_center().z)
	body.add_child(cs)
	n.add_child(body)
	return n

## Local-space bounds of all meshes under n (n's own transform excluded).
static func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var xf := Transform3D.IDENTITY
		var cur: Node = m
		while cur != null and cur != n:
			if cur is Node3D: xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var b := xf * m.mesh.get_aabb()
		if first:
			out = b
			first = false
		else:
			out = out.merge(b)
	return out
