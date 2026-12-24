class_name WildlifeManager
extends Node3D
## Wildlife entry point (node "Wildlife" under WorldRoot, group "wildlife").
## Ambient, purely cosmetic animal life simulated locally on every client (no networking). Homes,
## flocks and pads are seeded from Layout.SEED (+ the game day), so co-op friends see the same kinds
## of animals in the same places doing similar things.
##
##   ground critters  rabbits, squirrels, hedgehogs, foxes (dusk), deer (morning/evening) — pooled,
##                    spawned around the local player within SPAWN_R, capped at CAP, LOD-animated.
##   birds            songbird flocks over the village/plots/meadow, magpies on the farm plots,
##                    owls at night, high V-formations crossing the sky by day.
##   water            duck families on the lake and river (ripple wakes), frogs on lily pads.
##
## Public helpers used by the critters (and handy for other teams):
##   ground(x, z) -> float, walkable(x, z, ref_y) -> bool, swimmable(x, z, margin) -> bool,
##   nearest_threat(pos) -> {dist, pos, speed}, hour() -> float, raining() -> bool,
##   ripple(pos, size, life), sfx(name, pos, vol_db), in_view(pos) -> bool, player_center() -> Vector3
##   counts() -> Dictionary (debug/test), scare_all_near(pos, radius) (e.g. for Events: a loud firework)

const SPAWN_R := 50.0
const DESPAWN_R := 66.0
const CAP := 22
const FULL_ANIM_R := 40.0
const FLOCK_LOD_R := 120.0
const RUN_SPEED := 4.2

var world: Node
var ripples: WildRipples
var sfxn: WildSfx
var homes: Array = []                 # [{kind, pos, seed, nodes: Array}]
var pools := {}                       # kind -> Array[WildCritter] (inactive)
var active: Array[WildCritter] = []
var flocks: Array[WildFlock] = []
var owls: Array[WildFlock] = []
var passage: WildFlock
var ducks: Array[WildDuck] = []
var frogs: Array[WildFrog] = []
var perch_groups: Array = []          # elevated + ground groups for songbirds
var high_perches: Array = []          # groups for owls
var ready_done := false

var _threats: Array = []              # [{pos, speed}]
var _prev := {}                       # instance_id -> Vector3
var _blocked := {}                    # Vector2i (1 m cells) -> bool
var _rain := false
var _rain_poll := 0.0
var _spawn_t := 0.0
var _passage_t := 40.0
var _frame := 0
var _center := Vector3.ZERO
var _cam: Camera3D
var _day := -1
var _fake_threats: Array = []

func _ready() -> void:
	name = "Wildlife"
	add_to_group("wildlife")
	world = get_node_or_null("../World")
	if world == null:
		world = get_tree().get_first_node_in_group("world")
	ripples = WildRipples.new()
	add_child(ripples)
	sfxn = WildSfx.new()
	add_child(sfxn)
	if world == null:
		push_warning("Wildlife: no World node; wildlife disabled")
		return
	var t0 := Time.get_ticks_msec()
	_build_homes()
	var t1 := Time.get_ticks_msec()
	_build_water_life()
	var t2 := Time.get_ticks_msec()
	# perches need the physics world populated (scenery bodies) — wait a couple of physics frames
	await get_tree().physics_frame
	await get_tree().physics_frame
	var t3 := Time.get_ticks_msec()
	_build_perches()
	var t4 := Time.get_ticks_msec()
	_build_flocks()
	var t5 := Time.get_ticks_msec()
	ready_done = true
	if OS.get_cmdline_user_args().has("--wl-timing"):
		print("[wildlife] homes %d ms, water %d ms, perches %d ms, flocks %d ms" % [t1 - t0, t2 - t1, t4 - t3, t5 - t4])

# ============================================================================================ API
func ground(x: float, z: float) -> float:
	return world.height_at(x, z)

func is_water(x: float, z: float) -> bool:
	return world.is_water(x, z)

func water_y() -> float:
	return Layout.WATER_Y

func hour() -> float:
	if world and world.get("sky") and world.sky.has_method("current_hour"):
		return world.sky.current_hour()
	return GameState.hour_float()

func raining() -> bool:
	return _rain

func is_storm() -> bool:
	var w := get_node_or_null("../Weather")
	if w and w.has_method("current"):
		return str(w.current()) == "storm"
	if w and w.has_method("current_state"):
		return str(w.current_state()) == "storm"
	if w and "state" in w:
		return str(w.state) == "storm"
	return false

func songbird_sleep() -> bool:
	var h := hour()
	return h >= 20.75 or h < 5.25 or is_storm()

func owl_time() -> bool:
	var h := hour()
	return h >= 20.5 or h < 5.0

## Land a critter may stand on: not water, not too steep vs its home, nothing built there.
func walkable(x: float, z: float, ref_y: float) -> bool:
	if absf(x) > 190.0 or absf(z) > 190.0:
		return false
	if world.is_water(x, z) or world.is_water(x + 0.8, z) or world.is_water(x - 0.8, z) \
			or world.is_water(x, z + 0.8) or world.is_water(x, z - 0.8):
		return false
	var h: float = world.height_at(x, z)
	if absf(h - ref_y) > 3.5:
		return false
	return not _is_blocked(x, z, h) and _clear(x, z, h)

## QA S1 (Content, 24 Dec): the rabbit in the village retaining wall. Wall/prop colliders are boxes shrunk to 90% of the
## model, so a critter could stand against the collider with its body inside the visible wall. A critter-sized capsule
## (r 0.45 m: body + the 10% the collider is shrunk by) must be clear, and nothing may be overhead. Cached per 0.5 m cell,
## only once colliders exist there; terrain is ignored. spawn_check.gd is shared with Gameplay's bugs and Content's rares.
const SpawnCheck = preload("res://src/gameplay/spawn_check.gd")
var _clear_cache := {}

func _clear(x: float, z: float, h: float) -> bool:
	if not is_inside_tree():
		return true
	var key := Vector2i(floori(x * 2.0), floori(z * 2.0))
	if _clear_cache.has(key):
		return _clear_cache[key]
	var ok := SpawnCheck.clear_at(get_world_3d(), Vector3(x, h, z), 0.45, 0.7)
	var space := get_world_3d().direct_space_state
	var probe := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, h + 4.0, z), Vector3(x, h - 1.0, z)))
	if not probe.is_empty():
		_clear_cache[key] = ok         # remember only where colliders (at least the ground) exist
	return ok

## Open water at least `margin` metres from shore.
func swimmable(x: float, z: float, margin: float) -> bool:
	if not world.is_water(x, z):
		return false
	for d in [Vector2(margin, 0), Vector2(-margin, 0), Vector2(0, margin), Vector2(0, -margin)]:
		if not world.is_water(x + d.x, z + d.y):
			return false
	return true

func nearest_threat(pos: Vector3) -> Dictionary:
	var best := {"dist": INF, "pos": pos + Vector3(999, 0, 999), "speed": 0.0}
	for th in _threats:
		var d := Vector2(th.pos.x - pos.x, th.pos.z - pos.z).length()
		if d < best.dist:
			best = {"dist": d, "pos": th.pos, "speed": th.speed}
	return best

func player_center() -> Vector3:
	return _center

func in_view(p: Vector3) -> bool:
	if _cam == null or not is_instance_valid(_cam):
		return false
	return _cam.is_position_in_frustum(p) and _cam.global_position.distance_to(p) < 90.0

func ripple(p: Vector3, size: float, life := 1.6) -> void:
	if p.distance_to(_center) < 70.0:
		ripples.emit(Vector3(p.x, Layout.WATER_Y, p.z), size, life)

func sfx(nm: String, p: Vector3, vol_db := 0.0) -> void:
	if nm != "" and p.distance_to(_center) < 40.0:
		sfxn.play(nm, p, vol_db)

## Make everything near `pos` bolt (e.g. a firework or event). Lasts ~3 s.
func scare_all_near(pos: Vector3, radius := 15.0) -> void:
	_fake_threats.append({"pos": pos, "speed": 9.0, "until": Time.get_ticks_msec() + 3000, "r": radius})

func counts() -> Dictionary:
	var c := {"ground": active.size(), "ducks": ducks.size(), "frogs_out": 0, "birds_visible": 0, "owls_visible": 0}
	for a in active:
		c[a.species] = c.get(a.species, 0) + 1
	for f in frogs:
		if f.frog.visible and f.state in ["sit", "croak"]:
			c.frogs_out += 1
	for fl in flocks:
		for b in fl.birds:
			if b.visible:
				c.birds_visible += 1
	for fl in owls:
		if fl.birds[0].visible:
			c.owls_visible += 1
	return c

# ============================================================================================ frame
var _perf_us := 0
var _trace := 0
var _perf_n := 0
var _perf_t := 0.0

func _process(delta: float) -> void:
	if world == null:
		return
	var t_start := Time.get_ticks_usec()
	_process_inner(delta)
	if OS.get_cmdline_user_args().has("--wl-timing"):
		_perf_us += Time.get_ticks_usec() - t_start
		_perf_n += 1
		_perf_t += delta
		if _perf_t > 3.0:
			printerr("[wildlife] fps %d, wildlife %.2f ms/frame, active %s" % [Engine.get_frames_per_second(), _perf_us / 1000.0 / _perf_n, counts()])
			_perf_us = 0
			_perf_n = 0
			_perf_t = 0.0

func _process_inner(delta: float) -> void:
	_frame += 1
	_update_center()
	_update_threats(delta)
	_rain_poll -= delta
	if _rain_poll <= 0.0:
		_rain_poll = 2.0
		_rain = _poll_rain()
	if not ready_done:
		return
	var trc := _trace < 4 and OS.get_cmdline_user_args().has("--wl-timing")
	var ts := Time.get_ticks_usec()
	if trc:
		_trace += 1
		printerr("[wildlife] trace frame ", _frame, " start")
	var day := GameState.day()
	if day != _day:
		_day = day
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 0.5
		_update_spawns()
	if trc: printerr("[wildlife]  spawns ", Time.get_ticks_usec() - ts, " us, active ", active.size())
	# ground critters: full animation near, 1/3 rate far
	for i in range(active.size() - 1, -1, -1):
		var c: WildCritter = active[i]
		var d := c.position.distance_to(_center)
		if d < FULL_ANIM_R:
			c.tick(delta, true)
		elif (_frame + i) % 3 == 0:
			c.tick(delta * 3.0, true)
	if trc: printerr("[wildlife]  critters ", Time.get_ticks_usec() - ts)
	for i in flocks.size():
		var f := flocks[i]
		var d := f.center.distance_to(_center)
		if d < FLOCK_LOD_R or (_frame + i) % 4 == 0:
			f.tick(delta if d < FLOCK_LOD_R else delta * 4.0, d < FLOCK_LOD_R)
	for f in owls:
		f.tick(delta, true)
	_tick_passage(delta)
	if trc: printerr("[wildlife]  birds ", Time.get_ticks_usec() - ts)
	for i in ducks.size():
		var dk := ducks[i]
		var d := dk.position.distance_to(_center)
		dk.visible = d < 110.0
		if d < 80.0:
			dk.tick(delta, true)
		elif (_frame + i) % 6 == 0:
			dk.tick(delta * 6.0, false)
	for i in frogs.size():
		var fr := frogs[i]
		var d := fr.pad_pos.distance_to(_center)
		fr.visible = d < 90.0
		if d < 60.0:
			fr.tick(delta, d < 35.0)
	if trc: printerr("[wildlife]  water ", Time.get_ticks_usec() - ts)

func _update_center() -> void:
	_cam = get_viewport().get_camera_3d()
	var me: Node3D = Net.local_player()
	if me == null:
		me = get_tree().get_first_node_in_group("player") as Node3D
	if me and is_instance_valid(me):
		_center = me.global_position
	elif _cam:
		_center = _cam.global_position
		_center.y = world.height_at(_center.x, _center.z)

func _update_threats(delta: float) -> void:
	_threats.clear()
	for p in get_tree().get_nodes_in_group("player"):
		if not (p is Node3D):
			continue
		var id := p.get_instance_id()
		var pos: Vector3 = p.global_position
		var spd := 0.0
		if _prev.has(id) and delta > 0.0:
			spd = Vector2(pos.x - _prev[id].x, pos.z - _prev[id].z).length() / delta
		_prev[id] = pos
		if "velocity" in p and (p.velocity as Vector3).length() > 0.01:
			var v: Vector3 = p.velocity
			spd = Vector2(v.x, v.z).length()
		_threats.append({"pos": pos, "speed": spd})
	# villagers spook animals a little too (walking pace)
	for n in get_tree().get_nodes_in_group("npc"):
		if n is Node3D and n.global_position.distance_to(_center) < 60.0:
			_threats.append({"pos": n.global_position, "speed": 1.5})
	var now := Time.get_ticks_msec()
	for i in range(_fake_threats.size() - 1, -1, -1):
		if now > _fake_threats[i].until:
			_fake_threats.remove_at(i)
		else:
			_threats.append({"pos": _fake_threats[i].pos, "speed": 9.0})

func _poll_rain() -> bool:
	var w := get_node_or_null("../Weather")
	if w == null:
		return false
	if w.has_method("is_raining"):
		return bool(w.is_raining())
	for prop in ["state", "current"]:
		if prop in w:
			var s := str(w.get(prop))
			return s == "rain" or s == "storm"
	return false

func _is_blocked(x: float, z: float, h: float) -> bool:
	var key := Vector2i(floori(x), floori(z))
	if _blocked.has(key):
		return _blocked[key]
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, h + 6.0, z), Vector3(x, h - 1.0, z))
	var r := space.intersect_ray(q)
	var blocked := false
	if not r.is_empty():
		blocked = r.position.y > h + 0.35 and not (r.collider is Node and (r.collider as Node).is_in_group("player"))
	if r.is_empty(): return false      # colliders not built yet here: don't remember a guess
	_blocked[key] = blocked
	return blocked

# ============================================================================================ ground critters
func _build_homes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Layout.SEED + 4242
	var add := func(kind: String, p: Vector3) -> void:
		p.y = world.height_at(p.x, p.z)
		if world.is_water(p.x, p.z):
			return
		homes.append({"kind": kind, "pos": p, "seed": rng.randi(), "nodes": []})
	var M: Dictionary = Layout.MEADOW
	var F: Dictionary = Layout.FOREST
	# rabbits: meadow warren, around the farm plots, village outskirts, forest edge
	for i in 9:
		add.call("rabbit", _ring(rng, M.center, 0.0, M.radius * 0.85))
	for i in Layout.PLOTS.size():
		var c: Vector3 = Layout.PLOTS[i]
		for k in 2:
			add.call("rabbit", _ring(rng, c, Layout.PLOT_SIZE * 0.62, Layout.PLOT_SIZE * 0.85))
	for i in 5:
		add.call("rabbit", _ring(rng, Layout.VILLAGE, Layout.VILLAGE_RADIUS + 8.0, Layout.VILLAGE_RADIUS + 26.0))
	for i in 3:
		add.call("rabbit", _ring(rng, F.center, F.radius * 0.9, F.radius * 1.15))
	# squirrels: by trees nearest the village/plots, plus forest
	var trees: Array = []
	for k in ["tree_birch", "tree_oak", "tree_maple"]:
		trees.append_array(world.get_spawn_points(k))
	trees.sort_custom(func(a, b): return a.length() < b.length())
	for i in mini(8, trees.size()):
		add.call("squirrel", trees[i] + Vector3(1.5, 0, 1.0))
	for i in 4:
		add.call("squirrel", _ring(rng, F.center, F.radius * 0.3, F.radius * 0.9))
	# hedgehogs: gardens and hedges
	for i in Layout.PLOTS.size():
		add.call("hedgehog", _ring(rng, Layout.PLOTS[i], Layout.PLOT_SIZE * 0.6, Layout.PLOT_SIZE * 0.75))
	for i in 3:
		add.call("hedgehog", _ring(rng, Layout.VILLAGE, Layout.VILLAGE_RADIUS + 4.0, Layout.VILLAGE_RADIUS + 14.0))
	for i in 2:
		add.call("hedgehog", _ring(rng, F.center, F.radius * 0.85, F.radius * 1.05))
	# foxes at the forest/meadow edges, deer in the meadow and forest clearings
	for i in 2:
		add.call("fox", _ring(rng, F.center, F.radius * 0.85, F.radius * 1.1))
	add.call("fox", _ring(rng, M.center, M.radius * 0.7, M.radius * 0.95))
	add.call("fox", _ring(rng, Layout.VILLAGE, 45.0, 60.0))
	for i in 2:
		add.call("deer", _ring(rng, M.center, M.radius * 0.2, M.radius * 0.7))
	add.call("deer", _ring(rng, F.center, F.radius * 0.6, F.radius * 0.95))

static func _ring(rng: RandomNumberGenerator, c: Vector3, r0: float, r1: float) -> Vector3:
	var a := rng.randf() * TAU
	var r := sqrt(rng.randf_range(r0 * r0, r1 * r1))
	return c + Vector3(cos(a) * r, 0, sin(a) * r)

func _update_spawns() -> void:
	var h := hour()
	for home in homes:
		var sp: Dictionary = WildSpecies.GROUND[home.kind]
		var d: float = Vector2(home.pos.x - _center.x, home.pos.z - _center.z).length()
		var want: bool = d < SPAWN_R and WildSpecies.active(sp, h) and not (_rain and sp.rain == "hide")
		var nodes: Array = home.nodes
		if want and nodes.is_empty() and active.size() < CAP:
			var rng := RandomNumberGenerator.new()
			rng.seed = int(home.seed) + GameState.day() * 7919
			var g: Array = sp.group
			var n := rng.randi_range(g[0], g[1])
			for k in n:
				if active.size() >= CAP:
					break
				var pos := _spawn_spot(home.pos, rng)
				if pos == Vector3.INF:
					continue
				var c := _take(home.kind)
				c.setup(self, home.kind, home.pos, rng.randi())
				c.activate(pos, d < 35.0 and in_view(pos))
				nodes.append(c)
				active.append(c)
		elif not nodes.is_empty() and (not want or d > DESPAWN_R):
			for c in nodes.duplicate():
				var wc: WildCritter = c
				if d > DESPAWN_R or not in_view(wc.position):
					_release(wc)
				elif not wc.is_leaving():
					wc.leave()

func _spawn_spot(c: Vector3, rng: RandomNumberGenerator) -> Vector3:
	for i in 8:
		var a := rng.randf() * TAU
		var p := c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 3.5)
		p.y = world.height_at(p.x, p.z)
		if walkable(p.x, p.z, c.y) and not _inside_solid(p):
			return p
	return Vector3.INF

## QA v2 (Systems): a critter never spawns inside a wall / prop collider (the smithy store wall rabbit). Live check, never
## cached, so colliders built after the homes (walk-in buildings, station props) count too. Terrain doesn't count.
func _inside_solid(p: Vector3) -> bool:
	if not is_inside_tree(): return false
	var space := get_world_3d().direct_space_state
	var sh := SphereShape3D.new()
	sh.radius = 0.22
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), p + Vector3(0, 0.3, 0))
	q.collision_mask = 1
	for h in space.intersect_shape(q, 6):
		var srid: RID = PhysicsServer3D.body_get_shape(h.rid, h.shape)
		if PhysicsServer3D.shape_get_type(srid) == PhysicsServer3D.SHAPE_HEIGHTMAP: continue
		if h.collider is Node and (h.collider as Node).is_in_group("player"): continue
		return true
	return false

func _take(kind: String) -> WildCritter:
	var pool: Array = pools.get(kind, [])
	if not pool.is_empty():
		var c: WildCritter = pool.pop_back()
		c.process_mode = Node.PROCESS_MODE_INHERIT
		return c
	var n := WildCritter.new()
	n.name = "%s_%d" % [kind, get_child_count()]
	add_child(n)
	n.finished.connect(_release)
	return n

func _release(c: WildCritter) -> void:
	if not active.has(c):
		return
	active.erase(c)
	for home in homes:
		home.nodes.erase(c)
	c.visible = false
	if not pools.has(c.species):
		pools[c.species] = []
	# a critter is tied to one model variant: keep it in its species pool
	pools[c.species].append(c)

# ============================================================================================ water life
func _build_water_life() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Layout.SEED + 9191
	var L: Dictionary = Layout.LAKE
	# shoreline samples: walk out from the lake centre to find the edge in many directions
	var edge: Array = []
	for i in 36:
		var a := TAU * i / 36.0
		var dir := Vector3(cos(a), 0, sin(a))
		var last := Vector3.INF
		for s in range(0, 90, 2):
			var p: Vector3 = L.center + dir * float(s)
			if world.is_water(p.x, p.z):
				last = p
			elif last != Vector3.INF:
				break
		if last != Vector3.INF:
			edge.append([last, dir])
	# lily pads + frogs: in the shallows, a couple of metres in from the edge, in little clusters
	var pads := 0
	for i in edge.size():
		if i % 3 != 0:
			continue
		var e: Array = edge[i]
		for k in rng.randi_range(1, 2):
			var p: Vector3 = e[0] - e[1] * rng.randf_range(1.6, 3.5) + Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-1.5, 1.5))
			if not swimmable(p.x, p.z, 0.8):
				continue
			var fr := WildFrog.new()
			add_child(fr)
			fr.setup(self, Vector3(p.x, Layout.WATER_Y, p.z), rng.randi())
			frogs.append(fr)
			pads += 1
	# river pads: along the river polyline, near the banks
	var R: Array = Layout.RIVER
	for i in range(1, R.size() - 1):
		var a: Vector3 = R[i]
		for k in 3:
			var p := a + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8))
			if swimmable(p.x, p.z, 0.8) and not swimmable(p.x, p.z, 3.0):
				var fr := WildFrog.new()
				add_child(fr)
				fr.setup(self, Vector3(p.x, Layout.WATER_Y, p.z), rng.randi())
				frogs.append(fr)
	# ducks: two families + a pair on the lake, a pair on the river
	var spots: Array = []
	for i in 30:
		var p: Vector3 = _ring(rng, L.center, 0.0, L.radius * 0.8)
		if swimmable(p.x, p.z, 3.0):
			spots.append(p)
		if spots.size() >= 3:
			break
	var fam := 0
	for s in spots:
		var mum := _add_duck("duck_female", s, rng.randi(), null)
		if fam < 2:
			var lead := mum
			for k in rng.randi_range(3, 4):
				var baby := _add_duck("duckling", s + Vector3(0.4 * (k + 1), 0, 0.3), rng.randi(), lead)
				lead = baby
		var dad := _add_duck("duck_male", s + Vector3(1.5, 0, 1.0), rng.randi(), null)
		dad.home = s
		fam += 1
	for i in range(1, R.size() - 1):
		var a: Vector3 = R[i]
		for tries in 12:
			var p := a + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
			if swimmable(p.x, p.z, 1.5):
				_add_duck("duck_male", p, rng.randi(), null).home_r = 8.0
				_add_duck("duck_female", p + Vector3(1, 0, 0.5), rng.randi(), null).home_r = 8.0
				break

func _add_duck(model: String, at: Vector3, seed_val: int, leader: WildDuck) -> WildDuck:
	var d := WildDuck.new()
	add_child(d)
	var baby := model == "duckling"
	d.setup(self, model, WildSpecies.WATER["duckling" if baby else "duck"].scale, Vector3(at.x, Layout.WATER_Y, at.z), seed_val, baby)
	d.leader = leader
	ducks.append(d)
	return d

# ============================================================================================ birds
func _build_perches() -> void:
	var space := get_world_3d().direct_space_state
	# elevated perches (roofs, walls, fences, stalls) found by raycasting the collision world
	var cand := {}            # collider id -> Array[Vector3]
	var areas: Array = [[Layout.VILLAGE, 46.0]]
	for p in Layout.PLOTS:
		areas.append([p, 26.0])
	for ar in areas:
		var c: Vector3 = ar[0]
		var r: float = ar[1]
		var x := c.x - r
		while x <= c.x + r:
			var z := c.z - r
			while z <= c.z + r:
				var g: float = world.height_at(x, z)
				var q := PhysicsRayQueryParameters3D.create(Vector3(x, g + 40.0, z), Vector3(x, g - 1.0, z))
				var hit := space.intersect_ray(q)
				if not hit.is_empty() and hit.position.y > g + 1.0 and hit.normal.y > 0.7 and hit.position.y < g + 14.0:
					var id: int = hit.collider.get_instance_id()
					if not cand.has(id):
						cand[id] = []
					cand[id].append(hit.position)
				z += 1.5
			x += 1.5
	# collision boxes are only approximate: snap each hit onto the visible roof/fence mesh below it
	var meshes := _visual_meshes()
	for id in cand.keys():
		var refined: Array = []
		var host = instance_from_id(id)
		var host_rid: Array = [(host as CollisionObject3D).get_rid()] if host is CollisionObject3D else []
		for p in cand[id]:
			var rp := _refine_on_mesh(p, meshes)
			# QA (Content): a perch / landing spot must not be inside another collider (chimney, wall above, prop)
			if rp != Vector3.INF and SpawnCheck.clear_at(get_world_3d(), rp, 0.1, 0.25, host_rid):
				refined.append(rp)
		cand[id] = refined
	_tm_cache.clear()          # free the temporary triangle meshes (Performance)
	# split each collider's hits into perch groups by height band + proximity
	for id in cand:
		var pts: Array = cand[id]
		if pts.size() > 3:
			# keep the upper part of each surface (ridges, wall tops) — birds love the highest edge
			pts.sort_custom(func(a, b): return a.y > b.y)
			pts = pts.slice(0, maxi(2, int(pts.size() * 0.4)))
		var bands := {}
		for p in pts:
			var key := Vector3i(int(p.x / 8.0), int(p.y * 2.0), int(p.z / 8.0))
			if not bands.has(key):
				bands[key] = []
			bands[key].append(p)
		for key in bands:
			var bp: Array = bands[key]
			if bp.size() < 2:
				continue
			var cen := Vector3.ZERO
			for p in bp:
				cen += p
			cen /= bp.size()
			var grp := {"pts": bp, "ground": false, "center": cen}
			perch_groups.append(grp)
			if cen.y > world.height_at(cen.x, cen.z) + 3.0:
				# owls like the highest point of a roof
				var top: Vector3 = bp[0]
				for p in bp:
					if p.y > top.y:
						top = p
				high_perches.append({"pts": [top], "ground": false, "center": top})
	# ground groups: plaza, plot lawns, meadow, lake shore
	var rng := RandomNumberGenerator.new()
	rng.seed = Layout.SEED + 3131
	var gcent: Array = []
	for i in 8:
		gcent.append(_ring(rng, Layout.VILLAGE, 7.0, Layout.VILLAGE_RADIUS - 3.0))
	for p in Layout.PLOTS:
		gcent.append(p + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8)))
	for i in 3:
		gcent.append(_ring(rng, Layout.MEADOW.center, 0.0, 30.0))
	for gc in gcent:
		var pts: Array = []
		for k in 10:
			var p: Vector3 = gc + Vector3(rng.randf_range(-2.5, 2.5), 0, rng.randf_range(-2.5, 2.5))
			p.y = world.height_at(p.x, p.z)
			if walkable(p.x, p.z, p.y):
				pts.append(p)
		if pts.size() >= 4:
			var cen: Vector3 = gc
			cen.y = world.height_at(gc.x, gc.z)
			perch_groups.append({"pts": pts, "ground": true, "center": cen})

## Visible meshes big enough to perch on near the village and plots: [{mi, aabb, tm, inv}].
func _visual_meshes() -> Array:
	var out: Array = []
	var root := get_parent()
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n == self:
			continue
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).is_visible_in_tree():
			var mi := n as MeshInstance3D
			if mi.is_in_group("player") or mi.get_parent() is CharacterBody3D:
				continue
			var ab: AABB = mi.global_transform * mi.get_aabb()
			if ab.size.y < 0.6 or ab.size.x > 60.0 or ab.size.z > 60.0:
				continue
			out.append({"mi": mi, "aabb": ab, "tm": null})
	# bucket by 8 m cells so each perch lookup only tests nearby meshes
	var grid := {}
	for m in out:
		var ab: AABB = m.aabb
		for cx in range(floori(ab.position.x / 8.0), floori(ab.end.x / 8.0) + 1):
			for cz in range(floori(ab.position.z / 8.0), floori(ab.end.z / 8.0) + 1):
				var k := Vector2i(cx, cz)
				if not grid.has(k):
					grid[k] = []
				grid[k].append(m)
	return [grid]

const BuildingCollision = preload("res://src/world/building_collision.gd")
var _tm_cache := {}       # Mesh -> TriangleMesh, only during _build_perches()

func _refine_on_mesh(p: Vector3, meshes: Array) -> Vector3:
	var best := Vector3.INF
	var g: float = world.height_at(p.x, p.z)
	var grid: Dictionary = meshes[0]
	for m in grid.get(Vector2i(floori(p.x / 8.0), floori(p.z / 8.0)), []):
		var ab: AABB = m.aabb
		if p.x < ab.position.x or p.x > ab.end.x or p.z < ab.position.z or p.z > ab.end.z:
			continue
		if ab.end.y < g + 1.0:
			continue
		if m.tm == null:
			# Performance (memory): Mesh.generate_triangle_mesh() caches a full-detail TriangleMesh on the mesh for the whole
			# session (10-50 MB per building). Build the same TriangleMesh from the surface arrays, shared per mesh only while
			# the perches are being found, then dropped with this lookup.
			m.tm = _tm_cache.get((m.mi as MeshInstance3D).mesh)
			if m.tm == null:
				var tmesh := TriangleMesh.new()
				if tmesh.create_from_faces(BuildingCollision._mesh_faces((m.mi as MeshInstance3D).mesh)):
					m.tm = tmesh
					_tm_cache[(m.mi as MeshInstance3D).mesh] = tmesh
			m.inv = (m.mi as MeshInstance3D).global_transform.affine_inverse()
		if m.tm == null:
			continue
		var inv: Transform3D = m.inv
		var from := inv * Vector3(p.x, ab.end.y + 2.0, p.z)
		var dir := (inv.basis * Vector3.DOWN).normalized()
		var hit: Dictionary = m.tm.intersect_ray(from, dir)
		if hit.is_empty():
			continue
		var wp: Vector3 = (m.mi as MeshInstance3D).global_transform * (hit.position as Vector3)
		var wn: Vector3 = ((m.mi as MeshInstance3D).global_transform.basis * (hit.normal as Vector3)).normalized()
		if absf(wn.y) < 0.35:
			continue
		if best == Vector3.INF or wp.y > best.y:
			best = wp
	if best == Vector3.INF or best.y < g + 1.0:
		return Vector3.INF
	return best

func _groups_near(c: Vector3, r: float) -> Array:
	var out: Array = []
	for g in perch_groups:
		if Vector2(g.center.x - c.x, g.center.z - c.z).length() < r:
			out.append(g)
	return out

func _build_flocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Layout.SEED + 5151
	var defs := [
		["songbird", 6, Layout.VILLAGE, 30.0],
		["songbird", 5, (Layout.LEGACY_PLOTS[0] + Layout.LEGACY_PLOTS[1]) * 0.5, 34.0],
		["songbird", 5, (Layout.LEGACY_PLOTS[2] + Layout.LEGACY_PLOTS[3]) * 0.5, 34.0],
		["magpie", 2, Layout.LEGACY_PLOTS[3], 22.0],
		["magpie", 2, Layout.VILLAGE + Vector3(-12, 0, 14), 20.0],
		["songbird", 5, Layout.MEADOW.center, 40.0],
	]
	for d in defs:
		var groups := _groups_near(d[2], d[3] + 12.0)
		if d[0] == "magpie":
			groups = groups.filter(func(g): return g.ground or rng.randf() < 0.3)
		if groups.is_empty():
			continue
		var f := WildFlock.new()
		add_child(f)
		f.setup(self, "local", d[0], d[1], d[2], d[3], rng.randi(), groups)
		f._place_all(f._pick_group())
		flocks.append(f)
	if not high_perches.is_empty():
		for i in 2:
			var o := WildFlock.new()
			add_child(o)
			o.setup(self, "owl", "owl", 1, Layout.VILLAGE, 30.0, rng.randi(), high_perches)
			owls.append(o)
	passage = WildFlock.new()
	add_child(passage)
	passage.setup(self, "passage", "songbird", 7, Vector3.ZERO, 0.0, rng.randi(), [])

func _tick_passage(delta: float) -> void:
	if passage == null:
		return
	if passage.passage_alive:
		passage.tick(delta, true)
		return
	_passage_t -= delta
	if _passage_t > 0.0:
		return
	_passage_t = randf_range(70.0, 160.0)
	var h := hour()
	if _rain or h < 6.5 or h > 19.5:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = Layout.SEED + GameState.day() * 131 + int(h * 10.0)
	var a := rng.randf() * TAU
	var dir := Vector3(cos(a), 0, sin(a))
	var start := _center - dir * 120.0 + dir.cross(Vector3.UP) * rng.randf_range(-25, 25)
	start.y = maxf(world.height_at(start.x, start.z), 0.0) + 42.0
	passage.start_passage(start, dir)

## Test helper: force a sky passage right now, crossing in front of the camera.
func debug_passage(dir := Vector3(1, 0, 0), offset := 0.0) -> void:
	var start := _center - dir * 60.0 + Vector3(0, 0, offset)
	start.y = 30.0
	passage.start_passage(start, dir)
