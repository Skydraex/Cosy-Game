extends RefCounted
## World team, SPEC v33/v35: the map-1 points of interest outside the village, built from the decor/ruin kits on the real
## terrain, plus the stables pad (placeholder) and the v34 garden Home Gate. Every POI registers a marker `poi_<name>`
## (perches also `perch_<name>`), so Quests, Glider and NPCs can use them. Hero pieces (folly tower, watchtower, watermill,
## shrine) are requested from Props; these compositions are the placeholders that read right from the gameplay camera.
## Layout: team/review/world_800m_layout_v33.png (POIs 1-13).

var sc: WorldScenery
var v: WorldVillage
var gen: TerrainGen
var built: Array = []

func build(scenery: WorldScenery) -> void:
	sc = scenery
	v = sc.village
	gen = sc.gen
	_folly()
	_watchtower()
	_river_overlook()
	_falls_top_lookout()
	_lookout("escarpment_lookout", Vector2(350, 60), Vector2(0, 0), true)
	_lookout("bluff_bench", Vector2(-343, 40), Vector2(-240, 60), false)
	_lookout("crags_perch", Vector2(230, -285), Vector2(212, -183), false)
	_mill()
	_shrine()
	_stables_pad()
	_home_garden_gate()
	_door_step("library", 0.3)

# ------------------------------------------------------------------ helpers
func _y(x: float, z: float) -> float:
	return gen.height_at(x, z)

## Place a decor item at local (lx, lz) of an anchor (centre c, facing yaw; local -Z = facing direction).
func _put(item: String, c: Vector2, yaw: float, lx: float, lz: float, item_yaw := 0.0, collide := true, s := 1.0) -> Node3D:
	var b := Basis(Vector3.UP, yaw)
	var off: Vector3 = b * Vector3(lx, 0, lz)
	var p := Vector3(c.x + off.x, 0, c.y + off.z)
	p.y = _y(p.x, p.z)
	return v.decor(item, p, yaw + item_yaw, collide, null, s)

func _yaw_toward(from: Vector2, to: Vector2) -> float:
	var d := (to - from).normalized()
	return atan2(-d.x, -d.y)                 # local -Z points at `to`

func _mark(name: String, c: Vector2, yaw: float) -> void:
	v._mark("poi_" + name, Vector3(c.x, _y(c.x, c.y), c.y), yaw, true)
	built.append(name)

func _stone_box(parent: Node3D, size: Vector3, pos: Vector3, yaw: float, moss: float, visible := true) -> void:
	if visible:
		var mi := MeshInstance3D.new()
		mi.mesh = WorldMeshes.box(size, sc._stone_mat(moss))
		mi.position = pos
		mi.rotation.y = yaw
		parent.add_child(mi)
	var body := StaticBody3D.new()
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)

# ------------------------------------------------------------------ POIs
## 5: hilltop folly on the north ridge crest: an open pavilion of four ruined arches, a bench looking back over the village.
func _folly() -> void:
	var c := Vector2(40, -322)
	var yaw := _yaw_toward(c, Vector2.ZERO)
	for k in 4:
		var a := k * PI * 0.5
		_put("ruin_arch", c, yaw + a, 0.0, -3.4, 0.0, true, 0.9)
	_put("bench", c, yaw, 0.0, -6.2, PI, true)
	_put("lantern_post", c, yaw, 2.2, -6.0, 0.0, false)
	_put("waystone", c, yaw, -3.6, 1.8, 0.4, true, 0.7)
	_put("flowers_wild", c, yaw, 1.6, 2.4, 0.0, false)
	_mark("folly", c, yaw)
	v._mark("perch_folly", Vector3(c.x, _y(c.x, c.y), c.y) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -7.5), yaw, true)

## 11: ruined watchtower on the east outcrop: a broken square tower of cliff-kit stone (landmark; Props' hero piece to follow).
func _watchtower() -> void:
	var c := Vector2(265, -125)
	var yaw := _yaw_toward(c, Vector2.ZERO)
	var g := _y(c.x, c.y)
	var root := Node3D.new()
	root.name = "Watchtower"
	sc.add_child(root)
	var b := Basis(Vector3.UP, yaw)
	# walls (3 full, the village-facing one broken to a low wall), and the platform
	# AD r95: built from the cliff kit (same stone as the cliffs), not plain code boxes: four walls of stacked 4 m
	# courses facing out (8 m, 8 m, 4+... broken to 4 m on the village side), invisible box colliders behind them
	var kit := WorldCliffs.DIR
	for side in 4:
		var sy := yaw + side * PI * 0.5
		var sb := Basis(Vector3.UP, sy)
		var courses := 1 if side == 0 else 2
		for k in courses:
			var piece := "cliff_wall_4"
			var parts: Array = sc._scene_parts(kit + piece + ".glb", "nature")
			var o := Vector3(c.x, g - 0.5 + k * 4.0, c.y) + sb * Vector3(0, 0, -1.9 + k * 0.5)     # back plane 1.9 m out, front faces out
			for pi in parts.size():
				sc._add_inst("poi:%s:%d" % [piece, pi], parts[pi][0], null, Transform3D(sb, o) * (parts[pi][1] as Transform3D), Color(1, 1, 1, 1), 0.0, true, 64.0)
		var hh := 4.0 * courses
		_stone_box(root, Vector3(5.6, hh, 0.9), Vector3(c.x, g - 0.5 + hh * 0.5, c.y) + sb * Vector3(0, 0, -2.6), sy, 0.5, false)
	# (landmark ruin: no stair/platform; the walls are kit, the inside is open ground)
	_put("lantern_post", c, yaw, 3.0, -6.4, 0.0, false)
	_mark("watchtower", c, yaw)

## 3: river overlook by the south road's bridge: railing along the bank, a bench and a lamp.
func _river_overlook() -> void:
	var best := Vector2(-22, 272)
	for t in 40:
		var q := Vector2(-22, 262.0 + t * 0.5)
		if gen.water_sd_at(q.x, q.y) < 3.0:
			best = Vector2(-22, q.y - 3.5)
			break
	var yaw := _yaw_toward(best, best + Vector2(0, 10))           # faces the river (south)
	for k in 3:
		_put("iron_railing", best, yaw, -2.0 + k * 1.95, -1.4, 0.0, true)
	_put("bench", best, yaw, 0.0, 0.2, PI, true)
	_put("lantern_post", best, yaw, 3.4, 0.0, 0.0, false)
	_put("flowers_blue", best, yaw, -3.4, 0.6, 0.0, false)
	_mark("river_overlook", best, yaw)

## 4: lookout on top of the waterfall: bench + railing on the crest, looking out over the lake.
func _falls_top_lookout() -> void:
	var c := Vector2(WorldFeatures.FALLS.x - 6.0, WorldFeatures.FALLS.z + 7.5)
	var yaw := _yaw_toward(c, Vector2(Layout.LAKE.center.x, Layout.LAKE.center.z))
	for k in 2:
		_put("iron_railing", c, yaw, -1.0 + k * 1.95, -2.2, 0.0, true)
	_put("bench", c, yaw, 0.0, 0.0, PI, true)
	_mark("falls_top", c, yaw)
	v._mark("perch_falls_top", Vector3(c.x, _y(c.x, c.y), c.y), yaw, true)

## 6/7/13: crest lookouts (bench, lamp, optional railing) facing what they overlook.
func _lookout(name: String, c: Vector2, toward: Vector2, railing: bool) -> void:
	var yaw := _yaw_toward(c, toward)
	_put("bench", c, yaw, 0.0, 0.0, PI, true)
	_put("lantern_post", c, yaw, 1.9, 0.3, 0.0, false)
	if railing:
		for k in 3:
			_put("iron_railing", c, yaw, -2.0 + k * 1.95, -2.4, 0.0, true)
		_put("signpost", c, yaw, -3.2, 1.0, 0.5, true)
	_mark(name, c, yaw)
	v._mark("perch_" + name, Vector3(c.x, _y(c.x, c.y), c.y), yaw, true)

## 6: old mill on the north stream: a stone cottage with a turning water wheel in the stream.
func _mill() -> void:
	var st: Array = WorldFeatures.STREAMS[0]
	var a: Vector2 = st[1]
	var b2: Vector2 = st[2]
	var mid := a.lerp(b2, 0.5)
	var dir := (b2 - a).normalized()
	var side := Vector2(-dir.y, dir.x)
	var house := mid + side * 7.5
	var yaw := _yaw_toward(house, mid)
	var path := v._env("cottage_stone")
	if path != "":
		var n: Node3D = (load(path) as PackedScene).instantiate()
		n.position = Vector3(house.x, _y(house.x, house.y), house.y)
		n.rotation.y = yaw
		sc.add_child(n)
		Lookdev.apply(n, "building")
		var body := StaticBody3D.new()
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(7.0, 6.0, 6.0)
		cs.shape = sh
		cs.position = Vector3(0, 3.0, 0)
		body.add_child(cs)
		n.add_child(body)
	# water wheel: rim + 10 paddles, axle toward the house; turns slowly
	var wheel := Node3D.new()
	wheel.name = "MillWheel"
	var wp := mid + side * 2.2
	wheel.position = Vector3(wp.x, Layout.WATER_Y + 1.2, wp.y)
	wheel.rotation.y = atan2(side.x, side.y)
	sc.add_child(wheel)
	var wood := StandardMaterial3D.new()
	wood.resource_name = "wood"
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	for k in 10:
		var paddle := MeshInstance3D.new()
		paddle.mesh = WorldMeshes.box(Vector3(0.12, 1.0, 0.9), wood)
		var ang := TAU * k / 10.0
		paddle.position = Vector3(0, sin(ang) * 1.6, cos(ang) * 1.6)
		paddle.rotation.x = -ang
		wheel.add_child(paddle)
	var axle := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.18
	cm.bottom_radius = 0.18
	cm.height = 3.2
	cm.material = wood
	axle.mesh = cm
	axle.rotation.z = PI * 0.5
	wheel.add_child(axle)
	Lookdev.apply(wheel, "building")
	var tw := wheel.create_tween().set_loops()
	tw.tween_property(wheel, "rotation:x", TAU, 9.0).from(0.0)
	_put("log_pile", house, yaw, 4.2, 1.0, 0.3, true)
	_put("sack_pile", house, yaw, -3.8, -2.6, 1.0, true)
	_mark("old_mill", house, yaw)

## 12: roadside shrine on the quarry road (now the east road): the old hearth shrine, flowers, a bench and a lamp.
func _shrine() -> void:
	var c := Vector2(117, -93)
	var yaw := _yaw_toward(c, Vector2(112, -99.5))
	_put("hearth_shrine", c, yaw, 0.0, 0.0, 0.0, true, 0.55)
	_put("flowers_yellow", c, yaw, -2.0, -1.2, 0.0, false)
	_put("flowers_white", c, yaw, 2.0, -1.2, 0.0, false)
	_put("bench", c, yaw, 3.6, 0.6, PI * 0.5, true)
	_put("lantern_post", c, yaw, -2.8, 0.8, 0.0, false)
	_mark("roadside_shrine", c, yaw)

## Stables pad (MOUNTS_SCALE: 35 x 25 m reserved): fenced paddock placeholder with a gate, trough and hay.
func _stables_pad() -> void:
	# beside the meadow road (long side along it, gate facing it, ~12 m clear of the road edge)
	var c := Vector2(65.4, 58.5)
	var yaw := _yaw_toward(c, c - Vector2(-0.579, 0.815))
	var hx := 17.5
	var hz := 12.5
	var x := -hx
	while x < hx - 0.5:
		var gap := absf(x + 0.8) < 1.0
		if not gap:
			_put("fence", c, yaw, x + 0.81, -hz, 0.0, true)
		_put("fence", c, yaw, x + 0.81, hz, 0.0, true)
		x += 1.62
	var z := -hz
	while z < hz - 0.5:
		_put("fence", c, yaw, -hx, z + 0.81, PI * 0.5, true)
		_put("fence", c, yaw, hx, z + 0.81, PI * 0.5, true)
		z += 1.62
	_put("fence_gate", c, yaw, 0.0, -hz, 0.0, false)
	_put("trough", c, yaw, -12.0, 8.0, 0.0, true)
	_put("hay_bale", c, yaw, 12.0, 8.5, 0.4, true)
	_put("hay_bale", c, yaw, 13.6, 8.0, 1.2, true)
	_mark("stables_pad", c, yaw)

## v34 / P83: the garden Home Gate: a small gate in a hedge with a lantern and a sign, beside the road just outside the
## arch (Systems' position rule: arch + 6 m out + 6.5 m to the side; front -Z faces the road). Marker home_garden_gate.
func _home_garden_gate() -> void:
	if not v.markers.has("home_gate"):
		return
	var arch: Vector3 = v.markers["home_gate"]
	var ayaw: float = v.yaws.get("home_gate", 0.0)
	var out := Vector3(-sin(ayaw), 0, -cos(ayaw))
	var side := Vector3(-out.z, 0, out.x)
	var p3 := arch + out * 6.0 + side * 6.5
	var c := Vector2(p3.x, p3.z)
	var yaw := atan2(side.x, side.z)
	_put("fence_gate", c, yaw, 0.0, 0.0, 0.0, false)
	for sx: float in [-1.0, 1.0]:
		_put("hedge", c, yaw, sx * 2.1, 0.0, 0.0, true)
		_put("hedge", c, yaw, sx * 4.1, 0.0, 0.0, true)
	_put("lantern_post", c, yaw, 1.6, -0.6, 0.0, false)
	_put("station_sign", c, yaw, -1.7, -0.6, 0.0, false)
	_put("flowers_pink", c, yaw, 3.0, -1.0, 0.0, false)
	v._mark("home_garden_gate", Vector3(c.x, _y(c.x, c.y), c.y), yaw, true)
	built.append("home_garden_gate")

## npc_routes_test (v35 gate): the library threshold is a 0.61 m drop onto the plaza (one riser over the 0.6 m rule).
## A half-height stone doorstep (collider + slab) right in front of the door splits it into two easy steps.
func _door_step(role: String, h: float) -> void:
	var b: Dictionary = v._b(role)
	if b.is_empty():
		return
	var f: Vector3 = (b.facing as Vector3).normalized()
	var front: Vector3 = b.get("door", (b.pos as Vector3) + f * (float(b.depth) * 0.5))
	var c := front - f * 0.45          # the raised floor ends ~0.6 m inside the door point: the 1.4 m step bridges that edge
	var g := _y(c.x, c.z)
	var root := Node3D.new()
	root.name = "DoorStep_" + role
	sc.add_child(root)
	_stone_box(root, Vector3(2.4, h, 1.4), Vector3(c.x, g + h * 0.5, c.z), atan2(f.x, f.z), 0.1)
