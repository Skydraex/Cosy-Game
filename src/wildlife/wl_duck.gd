class_name WildDuck
extends Node3D
## A duck (or duckling) paddling on the lake/river. Adults potter between spots, rest and preen,
## tip up to dabble (tail in the air!) and flap their wings; ducklings follow their mum in a line.
## Leaves a trail of ripples while moving and paddles away from players on the shore.

var mgr: Node
var rig: WildRig
var model: Node3D
var rng := RandomNumberGenerator.new()
var leader: WildDuck = null       # ducklings follow this
var follow_gap := 0.55
var is_baby := false
var home := Vector3.ZERO
var home_r := 14.0
var base_scale := 1.0

var state := "rest"
var state_t := 0.0
var state_len := 3.0
var target := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var t := 0.0
var wake_t := 0.0
var dabble := 0.0
var flap := 0.0
var look := Vector2.ZERO
var look_goal := Vector2.ZERO
var blink_t := 2.0
var blink_a := 0.0
var paddle_phase := 0.0
var quack_t := 8.0

func setup(m: Node, model_name: String, scl: float, home_pos: Vector3, seed_val: int, baby: bool) -> void:
	mgr = m
	rng.seed = seed_val
	is_baby = baby
	home = home_pos
	model = WildAssets.instance(model_name)
	add_child(model)
	rig = WildRig.new(model)
	base_scale = scl * rng.randf_range(0.94, 1.06)
	scale = Vector3.ONE * base_scale
	position = home_pos
	yaw = rng.randf() * TAU
	t = rng.randf() * 10.0
	quack_t = rng.randf_range(6.0, 20.0)

func _set_state(s: String, l: float) -> void:
	state = s
	state_t = 0.0
	state_len = l

func tick(dt: float, full_anim: bool) -> void:
	t += dt
	state_t += dt
	var speed := 0.0
	var th: Dictionary = mgr.nearest_threat(position)
	var scared: bool = th.dist < (7.0 if th.speed > 4.2 else 3.5)
	if leader != null:
		# duckling: stay behind mum (or the duckling ahead)
		var behind := leader.position + leader.basis.z.normalized() * follow_gap * leader.base_scale / 1.35
		var to := behind - position
		to.y = 0
		var want := to.length()
		var spd := clampf(want * 1.8, 0.0, 2.4)
		vel = vel.lerp(to.normalized() * spd if want > 0.05 else Vector3.ZERO, 1.0 - exp(-4.0 * dt))
		if leader.state == "dabble" and want < 0.3 and rng.randf() < dt * 0.3:
			_set_state("dabble", 1.2)
		if state == "dabble" and state_t > state_len:
			_set_state("rest", 1.0)
	else:
		if scared and state != "flee":
			_set_state("flee", rng.randf_range(3.0, 5.0))
			mgr.sfx("quack", position)
			var tp: Vector3 = th.pos
			var away := position - tp
			away.y = 0
			target = _water_point_toward(away.normalized(), 6.0)
		match state:
			"flee":
				speed = 1.4
				if state_t > state_len:
					_set_state("rest", rng.randf_range(2.0, 4.0))
			"paddle":
				speed = 0.45
				if position.distance_to(target) < 0.6 or state_t > 20.0:
					_next()
			_:
				if state_t > state_len:
					_next()
		var to := target - position
		to.y = 0
		var want_v := to.normalized() * speed if (speed > 0.0 and to.length() > 0.2) else Vector3.ZERO
		vel = vel.lerp(want_v, 1.0 - exp(-1.6 * dt))
	var np := position + vel * dt
	if mgr.swimmable(np.x, np.z, 0.9):
		position = np
	else:
		vel *= 0.5
		if leader == null and state in ["paddle", "flee"]:
			target = _water_point_toward((home - position).normalized(), 4.0)
	var flat := Vector2(vel.x, vel.z)
	if flat.length() > 0.05:
		yaw = lerp_angle(yaw, atan2(-vel.x, -vel.z), 1.0 - exp(-4.0 * dt))
	position.y = mgr.water_y() - 0.035 * base_scale + sin(t * 1.9) * 0.012
	rotation = Vector3(sin(t * 1.3) * 0.03, yaw, sin(t * 1.7) * 0.03)
	# wake
	wake_t -= dt
	if flat.length() > 0.12 and wake_t <= 0.0:
		wake_t = 0.32 if flat.length() > 0.6 else 0.5
		mgr.ripple(position + basis.z.normalized() * 0.12 * base_scale, 0.85 * base_scale, 1.8)
	# chatter
	quack_t -= dt
	if quack_t <= 0.0:
		quack_t = rng.randf_range(10.0, 30.0)
		mgr.sfx("quack_small" if is_baby else "quack", position)
	if full_anim:
		_animate(dt, flat.length())

func _next() -> void:
	var r := rng.randf()
	if r < 0.45:
		target = _random_water_target()
		_set_state("paddle", 0.0)
	elif r < 0.65:
		_set_state("dabble", rng.randf_range(1.6, 2.8))
	elif r < 0.75:
		_set_state("flap", 1.3)
	else:
		_set_state("rest", rng.randf_range(2.0, 5.0))
		look_goal = Vector2(rng.randf_range(-1.0, 1.0), 0.1)

func _random_water_target() -> Vector3:
	for i in 10:
		var a := rng.randf() * TAU
		var p := home + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.0, home_r)
		if mgr.swimmable(p.x, p.z, 1.4):
			return p
	return home

func _water_point_toward(d: Vector3, dist: float) -> Vector3:
	for i in 8:
		var a := (rng.randf() - 0.5) * PI * (0.3 + 0.2 * i)
		var p := position + d.rotated(Vector3.UP, a) * dist
		if mgr.swimmable(p.x, p.z, 1.2):
			return p
	return home

func _animate(dt: float, spd: float) -> void:
	blink_t -= dt
	if blink_t <= 0.0:
		blink_a = 1.0
		blink_t = rng.randf_range(2.0, 5.0)
	blink_a = maxf(0.0, blink_a - dt * 7.0)
	rig.blink(sin(blink_a * PI))
	var dab_goal := 1.0 if state == "dabble" and state_t > 0.2 and state_t < state_len - 0.3 else 0.0
	dabble = lerpf(dabble, dab_goal, 1.0 - exp(-9.0 * dt))
	look_goal = look_goal if state == "rest" else Vector2(sin(t * 0.5) * 0.3, 0.0)
	look = look.lerp(look_goal, 1.0 - exp(-4.0 * dt))
	paddle_phase += dt * (4.0 + spd * 10.0)
	# tip-up: rotate body around a point near the waterline so the tail pops up
	var tip := dabble * 1.75
	var wiggle := sin(t * 14.0) * 0.12 * dabble
	var pivot := Vector3(0, 0.1, 0)
	var b := Basis(Vector3.RIGHT, -tip) * Basis(Vector3.BACK, wiggle)
	var off := pivot - b * pivot
	rig.pose_basis("Body", b, off)
	rig.pose("Head", Vector3(-0.2 * dabble + look.y + sin(t * 2.2) * 0.04 * (1.0 - dabble), look.x * (1.0 - dabble), 0))
	rig.pose("Tail", Vector3(sin(t * 9.0) * 0.25 * (dabble + 0.2), sin(t * 3.0) * 0.3, 0))
	rig.pose("FootL", Vector3(sin(paddle_phase) * 0.8, 0, 0))
	rig.pose("FootR", Vector3(-sin(paddle_phase) * 0.8, 0, 0))
	if state == "flap":
		var k := clampf(state_t / state_len, 0.0, 1.0)
		var spread := sin(k * PI)
		flap = sin(state_t * 22.0)
		rig.wing("WingL", -1.0, spread * 0.8, flap * 0.7)
		rig.wing("WingR", 1.0, spread * 0.8, flap * 0.7)
		rig.pose("Body", Vector3(0.25 * spread, 0, 0), Vector3(0, 0.04 * spread, 0))
	else:
		rig.wing("WingL", -1.0, 0.0, 0.0)
		rig.wing("WingR", 1.0, 0.0, 0.0)
