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
	_lookout("escarpment_lookout", Vector2(356, 60), Vector2(0, 0), true)
	_lookout("bluff_bench", Vector2(-347, 40), Vector2(-240, 60), false)
	_lookout("crags_perch", Vector2(230, -290), Vector2(212, -183), false)
	_mill()
	_shrine()
	_stables_pad()
	_home_garden_gate()
	_door_step("library", 0.3)
	_observatory_stair()

# ------------------------------------------------------------------ helpers
func _y(x: float, z: float) -> float:
	return gen.height_at(x, z)

## Place a decor item at local (lx, lz) of an anchor (centre c, facing yaw; local -Z = facing direction).
func _put(item: String, c: Vector2, yaw: float, lx: float, lz: float, item_yaw := 0.0, collide := true, s := 1.0) -> Node3D:
	var b := Basis(Vector3.UP, yaw)
	var off: Vector3 = b * Vector3(lx, 0, lz)
	var p := Vector3(c.x + off.x, 0, c.y + off.z)
	p.y = _y(p.x, p.z)
	var n := v.decor(item, p, yaw + item_yaw, collide, null, s)
	if n and item in LANDMARK_ITEMS:
		_landmark(n)
	return n

## AD r102: skyline landmarks (folly arches, waystones, shrines) must read solid from afar: WorldPerf's prop distance
## fade (a dither band) left them as pale see-through ghosts at ~90 m. A range set here = "budgeted by its owner".
const LANDMARK_ITEMS := ["ruin_arch", "waystone", "hearth_shrine", "signpost"]

func _landmark(n: Node) -> void:
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = 700.0
		(g as GeometryInstance3D).visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

func _yaw_toward(from: Vector2, to: Vector2) -> float:
	var d := (to - from).normalized()
	return atan2(-d.x, -d.y)                 # local -Z points at `to`

func _mark(name: String, c: Vector2, yaw: float) -> void:
	v._mark("poi_" + name, Vector3(c.x, _y(c.x, c.y), c.y), yaw, true)
	built.append(name)

static var _mas := {}
## AD r103: dressed fieldstone (Lookdev's texture set, world triplanar) so the stair and walls read as built stone, not
## flat blocks; mossy pieces a little greener.
func _masonry(moss: float) -> Material:
	var k := snappedf(moss, 0.1)
	if not _mas.has(k):
		var tint := Color(1.0, 0.93, 0.84).lerp(Color(0.86, 0.92, 0.78), clampf(moss, 0.0, 1.0) * 0.6)
		_mas[k] = Lookdev.textured("fieldstone", 0.5, tint, true, "stone") if Lookdev.has_texture_set("fieldstone") else v._toon(Color(0.66, 0.55, 0.46))
	return _mas[k]

func _stone_box(parent: Node3D, size: Vector3, pos: Vector3, yaw: float, moss: float, visible := true, collide := true) -> void:
	if visible:
		var mi := MeshInstance3D.new()
		# AD r103: sc._stone_mat rendered as flat untextured white; warm toon stone like the cliff kit, darker where mossy
		mi.mesh = WorldMeshes.box(size, _masonry(moss))
		mi.position = pos
		mi.rotation.y = yaw
		parent.add_child(mi)
	if not collide:
		return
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
	var c := Vector2(40, -327)
	var yaw := _yaw_toward(c, Vector2.ZERO)
	for k in 4:
		var a := k * PI * 0.5
		_put("ruin_arch", c, yaw + a, 0.0, -3.4, 0.0, true, 0.9)
	_put("bench", c, yaw, 0.0, -6.2, PI, true)
	_put("lantern_post", c, yaw, 2.2, -6.0, 0.0, false)
	_put("waystone", c, yaw, -4.4, 4.4, 0.4, true, 0.7)      # QA v5 (S1): at (-3.6, 1.8) it stood 0.73 m inside the west arch; now in the open corner between two arches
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
	# the tower crowns the outcrop (reached by climbing); its marker is at the outcrop's foot on the village side (QA v3)
	var foot := c + (Vector2.ZERO - c).normalized() * 18.0
	_put("signpost", foot, yaw, 1.2, 0.0, 0.4, true)
	_mark("watchtower", foot, yaw)
	v._mark("perch_watchtower", Vector3(c.x, g + 0.1, c.y), yaw, true)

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
	_put("bench", c, yaw, 0.0, 0.42, PI, true)          # QA v3: the seat marker sits 0.42 m in front of the bench
	_put("lantern_post", c, yaw, 1.9, 0.7, 0.0, false)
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

## Producer/owner: the observatory deck is a scenic lookout. A stone switchback stair behind the library climbs to an
## 8.5 m deck beside its tower, with railings. Walkable for players and villagers: two ~29 deg flights (smooth ramp
## colliders under 0.18 m treads), a half-way landing, no step over 0.6 m. Markers observatory_stair_foot/_landing/_top
## and observatory_lookout give villagers an ordered route up. Building-local axes: s = along the back wall (toward the tower = -s),
## b = away from the back wall.
const OBS_H := 8.5
const OBS_RUN := 7.5
const OBS_W := 1.7

func _observatory_stair() -> void:
	var lib: Dictionary = v._b("library")
	if lib.is_empty():
		return
	var f: Vector3 = (lib.facing as Vector3).normalized()
	var door: Vector3 = lib.get("door", (lib.pos as Vector3) + f * (float(lib.depth) * 0.5))
	var back: Vector3 = door - f * (float(lib.depth) + 0.4)
	var sv := Vector3(f.z, 0, -f.x)            # side3 in world_village: the tower is at -4.5 along this
	var bv := -f
	var g := _y(back.x, back.z)
	var root := Node3D.new()
	root.name = "ObservatoryStair"
	sc.add_child(root)
	var yaw := atan2(sv.x, sv.z)               # box local +Z along s
	var at := func(s_: float, b_: float, h_: float) -> Vector3:
		return back + sv * s_ + bv * b_ + Vector3(0, g + h_, 0)
	var half := OBS_H * 0.5
	var lane1 := 0.2 + OBS_W * 0.5              # inner lane (next to the wall)
	var lane2 := 0.2 + OBS_W * 1.5 + 0.2        # outer lane
	var s0 := -3.0                              # flight 1 foot
	var s1 := s0 + OBS_RUN                      # flight 1 top / landing
	# flights: visual treads + one smooth ramp collider each
	for fl in 2:
		var lane := lane1 if fl == 0 else lane2
		var h0 := 0.0 if fl == 0 else half
		var dirs := 1.0 if fl == 0 else -1.0
		var sa := s0 if fl == 0 else s1
		var n := int(ceil(half / 0.18))
		for k in n:
			var t0 := float(k) / n
			var t1 := float(k + 1) / n
			var sm := sa + dirs * OBS_RUN * (t0 + t1) * 0.5
			var top := h0 + half * t1
			_stone_box(root, Vector3(OBS_W, 0.3, OBS_RUN / n + 0.02), at.call(sm, lane, top - 0.15), yaw, 0.2, true, false)
			# masonry under each tread down to the ground (a built stair, not floating slabs)
			_stone_box(root, Vector3(OBS_W, top - 0.3, OBS_RUN / n + 0.02), at.call(sm, lane, (top - 0.3) * 0.5), yaw, 0.35, true, false)
		var mid: Vector3 = at.call(sa + dirs * OBS_RUN * 0.5, lane, h0 + half * 0.5 - 0.12)
		var ramp := _box_body(root, Vector3(OBS_W, 0.25, Vector2(OBS_RUN, half).length()), mid, yaw)
		ramp.rotate_object_local(Vector3.RIGHT, atan2(half, OBS_RUN) * (-1.0 if fl == 0 else 1.0))
	# half-way landing at s1 across both lanes, and the top deck at the tower end across both lanes
	var lw := OBS_W * 2.0 + 0.4
	_stone_box(root, Vector3(lw, half + 0.0, 2.2), at.call(s1 + 1.1, (lane1 + lane2) * 0.5, half * 0.5), yaw, 0.3, true, true)
	var deck_s := s0 - 2.0
	_stone_box(root, Vector3(lw, 0.4, 4.0), at.call(deck_s, (lane1 + lane2) * 0.5, OBS_H - 0.2), yaw, 0.2, true, true)
	# deck pillars (the inner lane passes under the deck at ground level)
	for ps in [[deck_s - 1.8, lane2 + OBS_W * 0.5], [deck_s - 1.8, lane1 - OBS_W * 0.5 + 0.2], [deck_s + 1.8, lane2 + OBS_W * 0.5]]:
		_stone_box(root, Vector3(0.5, OBS_H - 0.4, 0.5), at.call(float(ps[0]), float(ps[1]), (OBS_H - 0.4) * 0.5), yaw, 0.3, true, true)
	# railings: deck outer edges + along both flights' open sides + the landing
	var rails := [[deck_s, lane2 + OBS_W * 0.5 + 0.15, 0.0, 4.0], [deck_s - 2.0, (lane1 + lane2) * 0.5, PI * 0.5, lw],
		[s1 + 2.2, (lane1 + lane2) * 0.5, PI * 0.5, lw], [s1 + 1.1, lane2 + OBS_W * 0.5 + 0.15, 0.0, 2.2]]
	for r in rails:
		_rail(root, at.call(float(r[0]), float(r[1]), 0.0), yaw + float(r[2]), float(r[3]), (OBS_H if absf(float(r[0]) - deck_s) < 2.5 else half))
	for fl in 2:
		var lane := lane1 if fl == 0 else lane2
		var h0 := 0.0 if fl == 0 else half
		var sa := s0 if fl == 0 else s1
		var dirs := 1.0 if fl == 0 else -1.0
		var side_b := lane + (OBS_W * 0.5 + 0.1) * (1.0 if fl == 1 else -1.0)
		if fl == 0:
			side_b = lane + OBS_W * 0.5 + 0.1          # inner flight: rail on its open (outer) side, toward the gap
		for k in 3:
			var sm := sa + dirs * OBS_RUN * (k + 0.5) / 3.0
			var hh := h0 + half * (k + 0.5) / 3.0
			_rail(root, at.call(sm, side_b, 0.0), yaw, OBS_RUN / 3.0, hh)
	var deck_p: Vector3 = at.call(deck_s, (lane1 + lane2) * 0.5, OBS_H)
	# QA v3 / Interiors: observatory, observatory_deck and work_orrin all resolve to this deck (WorldBuilder copies them)
	v.markers["observatory_deck"] = deck_p + Vector3(0, 0.05, 0)
	v.yaws["observatory_deck"] = atan2(f.x, f.z)
	v._mark("observatory_lookout", deck_p + Vector3(0, 0.05, 0), atan2(f.x, f.z), true)
	v._mark("perch_observatory", deck_p + Vector3(0, 0.05, 0), atan2(f.x, f.z), true)
	# villager route markers in walking order: foot -> flight 1 top (landing) -> flight 2 top -> deck
	v._mark("observatory_stair_foot", at.call(s0 - 0.6, lane1, 0.0), yaw, true)
	v._mark("observatory_stair_landing", at.call(s1 + 1.1, (lane1 + lane2) * 0.5, half), yaw, true)
	v._mark("observatory_stair_top", at.call(s0 - 0.3, lane2, OBS_H), yaw, true)
	_mark("observatory", Vector2(deck_p.x, deck_p.z), atan2(f.x, f.z))

func _box_body(parent: Node3D, size: Vector3, pos: Vector3, yaw: float) -> StaticBody3D:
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
	return body

## A 1 m iron rail of `len` metres (decor iron_railing pieces, 1.95 m each) at ground point p raised to height h,
## plus a thin collider so nobody walks off.
func _rail(parent: Node3D, p: Vector3, yaw: float, len_: float, h: float) -> void:
	var n := maxi(1, int(round(len_ / 1.95)))
	var b := Basis(Vector3.UP, yaw)
	for k in n:
		var off: Vector3 = b * Vector3(0, 0, -len_ * 0.5 + len_ * (k + 0.5) / n)
		var q := p + off + Vector3(0, h, 0)
		v.decor("iron_railing", q, yaw + PI * 0.5, false, parent)
	_box_body(parent, Vector3(0.12, 1.1, len_), p + Vector3(0, h + 0.55, 0), yaw)
