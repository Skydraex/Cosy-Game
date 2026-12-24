extends Node
## P36 (owner v0.2.1): sprinting along any building wall sped the player up massively, and you could clip into the
## greenhouse beside Juniper's house. This sprints (real input: move_forward + sprint, camera yaw sets the direction)
## along every wall of every village building and the home-plot buildings, pushing slightly into the wall, and asserts:
##  - horizontal speed (0.1 s windows) never exceeds the sprint speed by more than 5 %
##  - the player's capsule never overlaps a building / prop collider (terrain excluded), and is never rescued/teleported
##   tools/godot.sh --headless res://tests/wall_slide_test.tscn            (user args: "quick" = village ring only, 1 angle)

var fails := 0
var checks := 0
var me: CharacterBody3D
var world: Node
var worst := {"speed": 0.0, "where": ""}
var report: Array = []

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c: fails += 1
	print("[wallslide] %s %s" % ["PASS" if c else "FAIL", what])

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	main.set_meta("autostart", true)
	get_tree().root.add_child(main)
	await wait(0.2)
	GameState.profile = {"name": "WallTester", "appearance": {}}
	main.start_host(false, "WallSlideTest", false)
	var t := 0.0
	while Net.local_player() == null and t < 120.0:
		await wait(0.5)
		t += 0.5
	me = Net.local_player()
	world = get_tree().root.get_node_or_null("Main/WorldRoot/World")
	ok(me != null and world != null, "world booted")
	if me == null or world == null: return _finish()
	await wait(2.0)
	var sprint: float = float(me.tune.sprint_speed)
	var limit := sprint * 1.05
	print("[wallslide] sprint speed %.2f m/s, limit %.2f" % [sprint, limit])
	var quick := OS.get_cmdline_user_args().has("quick")
	var only := ""
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("only="): only = String(a).substr(5)
	var village = world.scenery.village
	var rects: Array = village._rects
	var names: Array = []
	for b in village.buildings: names.append(String(b.get("model", b.get("role", "?"))))
	ok(rects.size() >= 8, "village has %d building footprints" % rects.size())
	var rescues := [0]
	me.rescued.connect(func(_r): rescues[0] += 1)
	for ri in rects.size():
		var r: Array = rects[ri]
		# walk-in buildings add one rect per room, so rect index != building index: World stores the building index in r[4]
		var bi: int = int(r[4]) if r.size() > 4 else ri
		var label: String = (String(names[bi]) if bi >= 0 and bi < names.size() else "rect%d" % ri) + "#%d" % ri
		if only != "" and not label.contains(only): continue
		await _slide_rect(label, Vector3(r[0].x, 0, r[0].y), Vector3(r[1].x, 0, r[1].y), float(r[2]), float(r[3]), limit,
			[18.0] if quick else [5.0, 30.0], [1.0] if quick else [1.0, -1.0])
	ok(rescues[0] == 0, "no rescue / unstuck teleports during the village runs (%d)" % rescues[0])
	# home plot: the starter house and anything solid on it
	var home: Node = get_tree().get_first_node_in_group("home_plots")
	if home and home.has_method("go_home") and not quick:
		home.go_home()
		for i in 60:
			await wait(0.25)
			if int(home.current_pid()) >= 0 and not (home.has_method("is_travelling") and home.is_travelling()): break
		await wait(1.5)
		var pid := int(home.current_pid())
		ok(pid >= 0, "travelled to the home plot (%d)" % pid)
		var boxes := _solid_boxes_near(home.center(pid), 40.0, 3.0)
		print("[wallslide] home plot: %d solid shapes larger than 3 m" % boxes.size())
		for i in boxes.size():
			var bx: Dictionary = boxes[i]
			await _slide_rect("home_shape#%d" % i, bx.c, bx.ax, bx.hw, bx.hd, limit, [5.0, 30.0], [1.0, -1.0])
	ok(worst.speed <= limit, "fastest 0.1 s window anywhere %.2f m/s (limit %.2f) at %s" % [worst.speed, limit, worst.where])
	_finish()

## Sprint along the four sides of an oriented rectangle (centre c, unit axis ax along the first half-extent hw, hd across).
func _slide_rect(label: String, c: Vector3, ax: Vector3, hw: float, hd: float, limit: float, angles: Array, dirs: Array = [1.0, -1.0]) -> void:
	var nx := Vector3(-ax.z, 0, ax.x)       # across
	var sides := [[nx, ax, hd, hw], [-nx, ax, hd, hw], [ax, nx, hw, hd], [-ax, nx, hw, hd]]
	var side_fail := 0
	var side_overlap := 0
	for si in sides.size():
		var N: Vector3 = sides[si][0]
		var T: Vector3 = sides[si][1]
		var dist_out: float = sides[si][2]
		var half_len: float = sides[si][3]
		for dir_sign in dirs:
			for ang in angles:
				var Tt: Vector3 = T * dir_sign
				var start: Vector3 = c + N * (dist_out + 0.75) - Tt * (half_len + 1.0)
				var dir: Vector3 = Tt.rotated(Vector3.UP, 0.0)
				# turn a little into the wall (towards -N)
				var into := -N
				dir = (Tt * cos(deg_to_rad(ang)) + into * sin(deg_to_rad(ang))).normalized()
				var res := await _run_once(start, dir, minf(half_len * 2.0 + 2.0, 12.0))
				var tag := "%s side %d %s %d°" % [label, si, "+" if dir_sign > 0 else "-", int(ang)]
				if res.max_speed > worst.speed:
					worst.speed = res.max_speed
					worst.where = tag
				if res.max_speed > limit:
					side_fail += 1
					print("[wallslide] NOTE %s: %.2f m/s (max frame %.2f) at %s" % [tag, res.max_speed, res.max_frame, res.at])
				if not res.overlaps.is_empty():
					side_overlap += 1
					print("[wallslide] NOTE %s: capsule inside %s at %s" % [tag, res.overlaps, res.at_overlap])
	ok(side_fail == 0, "%s: no speed gain sprinting along its walls" % label)
	ok(side_overlap == 0, "%s: never inside its colliders" % label)

func _ground(p: Vector3) -> Vector3:
	# a ray down onto whatever is there (home plots are their own ground far outside the valley), else the terrain
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 60.0, p.z), Vector3(p.x, -30.0, p.z), 1, [me.get_rid()])
	var hit := me.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and (hit.normal as Vector3).y > 0.7: return (hit.position as Vector3) + Vector3(0, 0.05, 0)
	return Vector3(p.x, float(world.height_at(p.x, p.z)) + 0.05, p.z)

func _run_once(start: Vector3, dir: Vector3, length: float) -> Dictionary:
	var cam = me.camera
	var s := _ground(start)
	if me.has_method("_capsule_free_at") and not me._capsule_free_at(s):
		return {"max_speed": 0.0, "max_frame": 0.0, "at": s, "overlaps": [], "skipped": true}
	me.global_position = s
	me.velocity = Vector3.ZERO
	var yaw := atan2(-dir.x, -dir.z)
	cam.yaw = yaw
	me._yaw = yaw
	me._target_yaw = yaw
	for i in 3: await get_tree().physics_frame
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var pos: Array = [me.global_position]
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var travelled := 0.0
	var max_frame := 0.0
	var overlaps: Array = []
	var at_overlap := Vector3.ZERO
	var frames := 0
	var teleports := 0
	while frames < int(2.6 / dt) and travelled < length:
		cam.yaw = yaw
		await get_tree().physics_frame
		frames += 1
		var p: Vector3 = me.global_position
		var step := Vector2(p.x - pos.back().x, p.z - pos.back().z).length()
		if step > 1.0:          # a rescue / teleport, not running: reported separately
			teleports += 1
			pos.clear()
			pos.append(p)
			continue
		max_frame = maxf(max_frame, step / dt)
		travelled += step
		pos.append(p)
		var hit := _overlap(p)
		if hit != "" and not overlaps.has(hit):
			overlaps.append(hit)
			at_overlap = p
	Input.action_release("move_forward")
	Input.action_release("sprint")
	var max_speed := 0.0
	var W := 6
	for i in range(W, pos.size()):
		var d := Vector2(pos[i].x - pos[i - W].x, pos[i].z - pos[i - W].z).length()
		max_speed = maxf(max_speed, d / (W * dt))
	for i in 4: await get_tree().physics_frame
	if teleports > 0: overlaps.append("TELEPORTED x%d" % teleports)
	return {"max_speed": max_speed, "max_frame": max_frame, "at": me.global_position, "overlaps": overlaps, "at_overlap": at_overlap}

## Name of a non-terrain collider the player's body overlaps (a slightly slimmer capsule than the real one), else "".
func _overlap(feet: Vector3) -> String:
	var space := me.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	# 8 cm slimmer (as the original 0.34 vs 0.42) than the player's own capsule (it was hard-coded 0.34, which became the player's full radius when the humanoid
	# rig moved to 0.34: plain contact with a wall at safe_margin then read as "inside"). Real penetration > 8 cm still fails.
	var pr: float = float(me._capsule.radius) if "_capsule" in me and me._capsule else 0.42
	cap.radius = maxf(0.2, pr - 0.08)
	cap.height = 1.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis(), feet + Vector3(0, 1.05, 0))
	q.collision_mask = 1
	q.exclude = [me.get_rid()]
	for h in space.intersect_shape(q, 8):
		var srid: RID = PhysicsServer3D.body_get_shape(h.rid, h.shape)
		if PhysicsServer3D.shape_get_type(srid) == PhysicsServer3D.SHAPE_HEIGHTMAP: continue
		var col: Object = h.collider
		if col is Node and (col as Node).is_in_group("no_wall_test"): continue
		return "%s/%d" % [String(col.name) if col is Node else "?", int(h.shape)]
	return ""

## Oriented boxes for the big solid shapes within `radius` of `c` (home plot): {c, ax, hw, hd}.
func _solid_boxes_near(c: Vector3, radius: float, min_size: float) -> Array:
	var out: Array = []
	for n in get_tree().root.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		if cs.disabled or cs.shape == null: continue
		var body := cs.get_parent()
		if not (body is StaticBody3D): continue
		if ((body as StaticBody3D).collision_layer & 1) == 0: continue
		var g := cs.global_transform
		if Vector2(g.origin.x - c.x, g.origin.z - c.z).length() > radius: continue
		var aabb := AABB()
		if cs.shape is BoxShape3D:
			var sz: Vector3 = (cs.shape as BoxShape3D).size
			aabb = AABB(-sz * 0.5, sz)
		elif cs.shape is ConcavePolygonShape3D or cs.shape is ConvexPolygonShape3D:
			var pts: PackedVector3Array = (cs.shape as ConcavePolygonShape3D).get_faces() if cs.shape is ConcavePolygonShape3D else (cs.shape as ConvexPolygonShape3D).points
			if pts.is_empty(): continue
			aabb = AABB(pts[0], Vector3.ZERO)
			for pt in pts: aabb = aabb.expand(pt)
		else:
			continue
		# buildings and big props only (not the plot's ground slab or its boundary hills)
		if maxf(aabb.size.x, aabb.size.z) < min_size or aabb.size.y < 1.5 or maxf(aabb.size.x, aabb.size.z) > 24.0: continue
		var ax := g.basis.x.normalized()
		ax.y = 0.0
		ax = ax.normalized()
		var cen := g * aabb.get_center()
		var sc := g.basis.get_scale()
		out.append({"c": Vector3(cen.x, 0, cen.z), "ax": ax, "hw": aabb.size.x * sc.x * 0.5, "hd": aabb.size.z * sc.z * 0.5})
	return out

func _finish() -> void:
	print("[wallslide] %d checks, %d failures  RESULT: %s" % [checks, fails, "PASS" if fails == 0 else "FAIL"])
	DirAccess.remove_absolute("user://characters/WallTester.json")
	DirAccess.remove_absolute("user://worlds/WallSlideTest.json")
	get_tree().quit(1 if fails else 0)
