class_name WildFlock
extends Node3D
## Groups WildBirds and gives them somewhere to be.
##  mode "local":   a songbird/magpie flock that loops over its patch of the valley, lands on perch
##                  groups (plaza ground, fences, rooftops, plot grass), pecks around and scatters
##                  when a player comes close or runs by. Sleeps at night, perches longer in rain.
##  mode "owl":     a single owl at night on a high perch near the player; swivels its head, hoots,
##                  glides off to another perch if approached.
##  mode "passage": a V of birds crossing high over the valley, then gone.

var mgr: Node
var mode := "local"
var birds: Array[WildBird] = []
var rng := RandomNumberGenerator.new()
var center := Vector3.ZERO
var radius := 30.0
var altitude := 9.0
var groups: Array = []             # [{pts: Array[Vector3], ground: bool, center: Vector3}]
var state := "perched"
var timer := 10.0
var fly_t := 0.0
var cur_group := -1
var loop_phase := 0.0
var loop_dir := 1.0
var offsets: Array[Vector3] = []
var asleep := false
var passage_dir := Vector3.ZERO
var passage_alive := false
var active_lod := true

func setup(m: Node, md: String, kind: String, count: int, c: Vector3, r: float, seed_val: int, perch_groups: Array) -> void:
	mgr = m
	mode = md
	rng.seed = seed_val
	center = c
	radius = r
	groups = perch_groups
	altitude = {"local": 9.0, "owl": 7.0, "passage": 42.0}[md] + rng.randf_range(-1.5, 2.5)
	loop_phase = rng.randf() * TAU
	loop_dir = 1.0 if rng.randf() < 0.5 else -1.0
	var sp: Dictionary = WildSpecies.BIRDS[kind]
	var models: Array = sp.models
	for i in count:
		var b := WildBird.new()
		var mn: String = models[(i + rng.randi()) % models.size()]
		var scl: float = sp.scale * (2.6 if md == "passage" else 1.0)
		b.setup(self, kind, mn, scl, seed_val * 31 + i)
		add_child(b)
		birds.append(b)
		offsets.append(Vector3(rng.randf_range(-2.5, 2.5), rng.randf_range(-1.0, 1.0), rng.randf_range(-2.5, 2.5)))
	if md == "passage":
		for i in count:   # V formation
			var side := -1.0 if i % 2 == 0 else 1.0
			var rank := float((i + 1) / 2)
			offsets[i] = Vector3(side * rank * 2.6, rank * 0.2, rank * 2.4)

func tick(dt: float, full_anim: bool) -> void:
	match mode:
		"local":
			_tick_local(dt)
		"owl":
			_tick_owl(dt)
		"passage":
			_tick_passage(dt)
	for b in birds:
		b.tick(dt, full_anim)

# ------------------------------------------------------------------------------------------ local
func _tick_local(dt: float) -> void:
	var night: bool = mgr.songbird_sleep()
	if night and not asleep:
		if state == "perched" and not _any_visible():
			_hide_all()
			asleep = true
			return
		if state == "perched":
			_take_off_all()
		fly_t = 0.0
		state = "roost"
	if state == "roost":
		var pcen: Vector3 = mgr.player_center()
		var far := center + (center - pcen).normalized() * 90.0
		far.y = mgr.ground(far.x, far.z) + 30.0
		for i in birds.size():
			birds[i].goal = far + offsets[i]
			birds[i].perch = Vector3(0, -999, 0)
		fly_t += dt
		if fly_t > 12.0 or not _any_visible():
			_hide_all()
			asleep = true
			state = "perched"
		return
	if asleep:
		if night:
			return
		# morning: wake up on a perch group, out of view
		asleep = false
		_place_all(_pick_group())
		return
	if groups.is_empty():
		return
	match state:
		"perched":
			timer -= dt
			var g: Dictionary = groups[cur_group] if cur_group >= 0 else {}
			var th: Dictionary = mgr.nearest_threat(g.get("center", center))
			var scare := 9.5 if th.speed > 4.2 else 5.0
			if th.dist < scare or timer <= 0.0:
				_take_off_all()
				state = "flying"
				fly_t = 0.0
				timer = rng.randf_range(10.0, 22.0) * (0.6 if mgr.raining() else 1.0)
		"flying":
			fly_t += dt
			loop_phase += dt * loop_dir * 7.5 / radius
			var lead := _loop_point(loop_phase)
			for i in birds.size():
				var o: Vector3 = offsets[i].rotated(Vector3.UP, loop_phase)
				birds[i].goal = lead + o
			if fly_t > timer:
				var gi := _pick_group()
				if gi >= 0:
					_assign_landing(gi)
					state = "landing"
		"landing":
			var done := true
			for b in birds:
				if not b.is_perched():
					done = false
					if b.state == "fly":
						b.goal = b.perch
			if done:
				state = "perched"
				timer = rng.randf_range(18.0, 40.0) * (2.0 if mgr.raining() else 1.0)

func _loop_point(ph: float) -> Vector3:
	var p := center + Vector3(cos(ph) * radius, 0, sin(ph * 1.3) * radius * 0.65)
	p.y = maxf(mgr.ground(p.x, p.z), center.y) + altitude + sin(ph * 2.1) * 2.0
	return p

func _pick_group() -> int:
	if groups.is_empty():
		return -1
	var pc: Vector3 = mgr.player_center()
	for tries in 6:
		var gi := rng.randi() % groups.size()
		if gi == cur_group and groups.size() > 1:
			continue
		var gc: Vector3 = groups[gi].center
		if gc.distance_to(pc) < 7.0:
			continue
		if mgr.raining() and groups[gi].ground and tries < 4:
			continue      # prefer roofs/fences in rain
		return gi
	return rng.randi() % groups.size()

func _assign_landing(gi: int) -> void:
	cur_group = gi
	var g: Dictionary = groups[gi]
	var pts: Array = g.pts
	var used := {}
	for i in birds.size():
		var p: Vector3
		var k := rng.randi() % pts.size()
		for tries in 4:
			if not used.has(k):
				break
			k = rng.randi() % pts.size()
		used[k] = true
		p = pts[k]
		if g.ground:
			p += Vector3(rng.randf_range(-0.8, 0.8), 0, rng.randf_range(-0.8, 0.8))
			p.y = mgr.ground(p.x, p.z)
		birds[i].land_on(p, g.ground)
		birds[i].goal = p

func _place_all(gi: int) -> void:
	if gi < 0:
		return
	_assign_landing(gi)
	for i in birds.size():
		birds[i].place(birds[i].perch, groups[gi].ground)
	state = "perched"
	timer = rng.randf_range(10.0, 30.0)

func _take_off_all() -> void:
	var any := false
	for b in birds:
		if b.is_perched():
			b.take_off(rng.randf_range(0.0, 0.3))
			any = true
	if any:
		mgr.sfx("wing_flap", birds[0].position)

func _hide_all() -> void:
	for b in birds:
		b.hide_bird()

func _any_visible() -> bool:
	for b in birds:
		if b.visible and mgr.in_view(b.position):
			return true
	return false

# ------------------------------------------------------------------------------------------ owl
func _tick_owl(dt: float) -> void:
	var b: WildBird = birds[0]
	var night: bool = mgr.owl_time()
	if not night:
		if b.visible and (not mgr.in_view(b.position) or b.state == "hidden"):
			b.hide_bird()
		elif b.visible and b.is_perched():
			b.take_off()
			state = "leaving"
		if state == "leaving":
			b.goal = b.position + Vector3(30, 25, 30)
			b.perch = Vector3(0, -999, 0)
		return
	if b.state == "hidden":
		var gi := _pick_owl_perch()
		if gi >= 0:
			cur_group = gi
			b.place(groups[gi].pts[0], false)
			state = "perched"
			timer = rng.randf_range(50.0, 110.0)
		return
	match state:
		"perched", "leaving":
			if state == "leaving":
				state = "perched"
			timer -= dt
			var th: Dictionary = mgr.nearest_threat(b.position)
			var flat := Vector2(th.pos.x - b.position.x, th.pos.z - b.position.z).length()
			if b.is_perched() and (flat < (8.0 if th.speed > 4.2 else 4.5) or timer <= 0.0):
				b.take_off()
				mgr.sfx("wing_flap", b.position, -6.0)
				state = "flying"
				fly_t = 0.0
				timer = rng.randf_range(6.0, 10.0)
		"flying":
			fly_t += dt
			loop_phase += dt * 0.45 * loop_dir
			var pc: Vector3 = mgr.player_center()
			b.goal = pc + Vector3(cos(loop_phase) * 16.0, 10.0, sin(loop_phase) * 16.0)
			if fly_t > timer:
				var gi := _pick_owl_perch()
				if gi >= 0:
					cur_group = gi
					b.land_on(groups[gi].pts[0], false)
					b.goal = b.perch
					state = "landing"
		"landing":
			if b.state == "fly":
				b.goal = b.perch
			if b.is_perched():
				state = "perched"
				timer = rng.randf_range(50.0, 110.0)

func _pick_owl_perch() -> int:
	var pc: Vector3 = mgr.player_center()
	var best := -1
	var best_s := INF
	for i in groups.size():
		var d: float = groups[i].center.distance_to(pc)
		if d < 9.0 or d > 38.0 or i == cur_group:
			continue
		var s := absf(d - 20.0) + rng.randf() * 10.0
		if s < best_s:
			best_s = s
			best = i
	return best

# ------------------------------------------------------------------------------------------ passage
func start_passage(from_pt: Vector3, dir: Vector3) -> void:
	passage_dir = dir.normalized()
	passage_alive = true
	var yaw := atan2(-passage_dir.x, -passage_dir.z)
	for i in birds.size():
		var o: Vector3 = offsets[i].rotated(Vector3.UP, yaw)
		birds[i].place_flying(from_pt + o, passage_dir * 9.0)
		birds[i].perch = Vector3(0, -999, 0)
		birds[i].yaw = yaw
		birds[i].cruise = 10.0
	center = from_pt
	fly_t = 0.0

func _tick_passage(dt: float) -> void:
	if not passage_alive:
		return
	center += passage_dir * 9.0 * dt
	var yaw := atan2(-passage_dir.x, -passage_dir.z)
	for i in birds.size():
		var o: Vector3 = offsets[i].rotated(Vector3.UP, yaw)
		birds[i].goal = center + o + passage_dir * 6.0
	if center.distance_to(mgr.player_center()) > 170.0 and fly_t > 5.0:
		passage_alive = false
		_hide_all()
	fly_t += dt
