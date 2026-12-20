class_name WildBird
extends Node3D
## One bird (songbird, magpie or owl). The WildFlock tells it where to go; the bird handles its own
## flight steering, flapping (finch-style bounding flight, owl glides), landing flare and the cute
## perched life: hop, peck, look around, preen, tail bob.
## States: perch, takeoff, fly, land, hidden.

var flock: Node
var kind := "songbird"        # songbird | magpie | owl
var rig: WildRig
var model: Node3D
var rng := RandomNumberGenerator.new()
var base_scale := 1.0

var state := "hidden"
var state_t := 0.0
var vel := Vector3.ZERO
var goal := Vector3.ZERO           # flight goal (set by the flock each frame while flying)
var perch := Vector3.ZERO          # landing spot
var perch_ground := true           # true: may hop around on the ground
var cruise := 7.0
var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var t := 0.0

# perched life
var act := "look"
var act_t := 0.0
var act_len := 1.0
var hop_t := -1.0
var hop_from := Vector3.ZERO
var hop_to := Vector3.ZERO
var look := Vector2.ZERO
var look_goal := Vector2.ZERO
var blink_t := 2.0
var blink_a := 0.0
var flap_phase := 0.0
var wing_spread := 0.0
var flap_amp := 0.0
var land_from := Vector3.ZERO
var land_len := 1.0
var tail_bob := 0.0
var puff := 0.0

func setup(f: Node, k: String, model_name: String, scl: float, seed_val: int) -> void:
	flock = f
	kind = k
	rng.seed = seed_val
	model = WildAssets.instance(model_name)
	add_child(model)
	rig = WildRig.new(model)
	base_scale = scl * rng.randf_range(0.92, 1.08)
	scale = Vector3.ONE * base_scale
	cruise = {"songbird": 7.5, "magpie": 6.5, "owl": 6.0}[k] * rng.randf_range(0.9, 1.1)
	t = rng.randf() * 10.0
	visible = false

func is_perched() -> bool:
	return state == "perch"

func is_flying() -> bool:
	return state in ["takeoff", "fly", "land"]

## Appear sitting on a perch (no animation; used when the flock first spawns out of view).
func place(at: Vector3, ground: bool) -> void:
	position = at
	perch = at
	perch_ground = ground
	yaw = rng.randf() * TAU
	vel = Vector3.ZERO
	visible = true
	_go("perch")

## Appear already flying at a point (used for sky passages).
func place_flying(at: Vector3, v: Vector3) -> void:
	position = at
	vel = v
	visible = true
	wing_spread = 1.0
	_go("fly")

func hide_bird() -> void:
	visible = false
	_go("hidden")

func take_off(delay := 0.0) -> void:
	if state == "perch" or state == "hidden":
		state_t = -delay
		state = "takeoff"
		var up := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
		vel = up * 2.0 + Vector3.UP * 4.0

func land_on(p: Vector3, ground: bool) -> void:
	perch = p
	perch_ground = ground
	if state != "land":
		_go("fly")

func _go(s: String) -> void:
	state = s
	state_t = 0.0
	if s == "perch":
		act = "look"
		act_t = 0.0
		act_len = rng.randf_range(0.5, 1.5)
		hop_t = -1.0

func tick(dt: float, full_anim: bool) -> void:
	if state == "hidden":
		return
	t += dt
	state_t += dt
	match state:
		"perch":
			_tick_perch(dt)
		"takeoff":
			if state_t < 0.0:
				_tick_perch(dt)
			else:
				vel += Vector3.UP * 6.0 * dt
				position += vel * dt
				wing_spread = minf(1.0, wing_spread + dt * 8.0)
				if state_t > 0.45:
					_go("fly")
		"fly":
			_tick_fly(dt)
		"land":
			_tick_land(dt)
	if full_anim:
		_animate(dt)
	rotation = Vector3(pitch, yaw, roll)

func _tick_fly(dt: float) -> void:
	var to := goal - position
	var dist := to.length()
	var spd := cruise
	var desired := to.normalized() * spd if dist > 0.01 else vel
	vel = vel.lerp(desired, 1.0 - exp(-2.2 * dt))
	# bounding flight: songbirds dip while gliding
	if kind == "songbird":
		vel.y += sin(t * 5.0) * 1.2 * dt * 4.0
	position += vel * dt
	# keep above terrain
	var g: float = flock.mgr.ground(position.x, position.z)
	if position.y < g + 1.2 and perch.distance_to(position) > 4.0:
		position.y = lerpf(position.y, g + 1.2, 1.0 - exp(-6.0 * dt))
		vel.y = maxf(vel.y, 0.5)
	_orient_to_velocity(dt)
	wing_spread = minf(1.0, wing_spread + dt * 5.0)
	# start landing approach when close to the perch target (flock set goal == perch)
	if goal.distance_to(perch) < 0.05 and dist < 4.0 + spd * 0.25:
		land_from = position
		land_len = clampf(dist / (spd * 0.55), 0.5, 1.4)
		_go("land")

func _tick_land(dt: float) -> void:
	var k := clampf(state_t / land_len, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 2.2)
	var p := land_from.lerp(perch, e)
	p.y += sin(k * PI) * 0.6 * (1.0 - k)
	var prev := position
	position = p
	if dt > 0.0:
		vel = (position - prev) / dt
	var flat := Vector2(vel.x, vel.z)
	if flat.length() > 0.2:
		yaw = lerp_angle(yaw, atan2(-vel.x, -vel.z), 1.0 - exp(-8.0 * dt))
	pitch = lerpf(pitch, 0.45 * sin(k * PI), 1.0 - exp(-10.0 * dt))   # flare: nose up
	roll = lerpf(roll, 0.0, 1.0 - exp(-8.0 * dt))
	if k >= 1.0:
		position = perch
		vel = Vector3.ZERO
		pitch = 0.0
		hop_t = 0.0
		hop_from = perch
		hop_to = perch
		_go("perch")
		land_bounce()

func land_bounce() -> void:
	tail_bob = 1.0

func _orient_to_velocity(dt: float) -> void:
	var flat := Vector2(vel.x, vel.z)
	var want_yaw := atan2(-vel.x, -vel.z) if flat.length() > 0.1 else yaw
	var dyaw := wrapf(want_yaw - yaw, -PI, PI)
	yaw = lerp_angle(yaw, want_yaw, 1.0 - exp(-5.0 * dt))
	pitch = lerpf(pitch, clampf(atan2(vel.y, flat.length()) * 0.7, -0.6, 0.6), 1.0 - exp(-5.0 * dt))
	roll = lerpf(roll, clampf(dyaw * 1.6, -0.8, 0.8), 1.0 - exp(-4.0 * dt))

func _tick_perch(dt: float) -> void:
	pitch = lerpf(pitch, 0.0, 1.0 - exp(-10.0 * dt))
	roll = lerpf(roll, 0.0, 1.0 - exp(-10.0 * dt))
	wing_spread = maxf(0.0, wing_spread - dt * 4.0)
	act_t += dt
	if hop_t >= 0.0:
		hop_t += dt / 0.16
		var k := minf(hop_t, 1.0)
		position = hop_from.lerp(hop_to, k) + Vector3.UP * sin(k * PI) * 0.07 * base_scale
		if hop_t >= 1.0:
			hop_t = -1.0
			tail_bob = 1.0
	if act_t >= act_len and hop_t < 0.0:
		act_t = 0.0
		var r := rng.randf()
		if kind == "owl":
			act = "look" if r < 0.6 else ("hoot" if r < 0.8 else "preen")
			act_len = rng.randf_range(2.0, 4.5)
			if act == "hoot":
				flock.mgr.sfx("hoot", position)
		elif perch_ground and r < 0.35:
			act = "hop"
			act_len = rng.randf_range(0.2, 0.5)
			var a := rng.randf() * TAU
			var step := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.12, 0.3) * base_scale
			var dest := position + step
			if dest.distance_to(perch) > 1.6:
				dest = position + (perch - position).normalized() * 0.2
			dest.y = flock.mgr.ground(dest.x, dest.z) if perch_ground else perch.y
			hop_from = position
			hop_to = dest
			hop_t = 0.0
			var d := hop_to - hop_from
			yaw = atan2(-d.x, -d.z)
		elif perch_ground and r < 0.65:
			act = "peck"
			act_len = rng.randf_range(0.8, 1.8)
		elif r < 0.8:
			act = "preen"
			act_len = rng.randf_range(0.8, 1.6)
		else:
			act = "look"
			act_len = rng.randf_range(0.6, 2.0)
			if rng.randf() < 0.3:
				flock.mgr.sfx("caw" if kind == "magpie" else "chirp", position)
		look_goal = Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-0.2, 0.3))
		if kind == "owl":
			look_goal = Vector2(rng.randf_range(-2.4, 2.4), rng.randf_range(-0.3, 0.2))
	if not perch_ground or kind == "owl":
		position = perch

func _animate(dt: float) -> void:
	blink_t -= dt
	if blink_t <= 0.0:
		blink_a = 1.0
		blink_t = rng.randf_range(1.5, 4.5) * (2.0 if kind == "owl" else 1.0)
	blink_a = maxf(0.0, blink_a - dt * (3.0 if kind == "owl" else 8.0))
	rig.blink(sin(blink_a * PI))
	tail_bob = maxf(0.0, tail_bob - dt * 3.0)
	var head_rot := Vector3.ZERO
	var body_rot := Vector3.ZERO
	var body_off := Vector3.ZERO
	var tail_rot := Vector3.ZERO
	var flap := 0.0
	var feet := 0.0
	puff = maxf(0.0, puff - dt * 1.5)
	var flying := state in ["takeoff", "fly", "land"] and state_t >= 0.0
	if flying:
		var freq := 11.0 if kind == "songbird" else (8.0 if kind == "magpie" else 3.2)
		var flapping := true
		if state == "fly":
			if kind == "songbird":
				flapping = fmod(t, 0.9) < 0.55          # bounding: burst then folded glide
			elif kind == "owl":
				flapping = fmod(t, 3.0) < 1.4 or vel.y > 0.5
			else:
				flapping = fmod(t, 1.6) < 1.1
		if state == "takeoff" or state == "land":
			flapping = true
			freq *= 1.25
		flap_amp = lerpf(flap_amp, 1.0 if flapping else 0.0, 1.0 - exp(-14.0 * dt))
		flap_phase += dt * freq * TAU
		flap = sin(flap_phase) * 1.0 * flap_amp + (0.15 if not flapping else 0.0)
		var spread := wing_spread
		if kind == "songbird" and state == "fly" and not flapping:
			spread = lerpf(spread, 0.15, 0.85)             # wings tucked while gliding
		elif kind == "owl" and not flapping:
			flap = 0.05
		rig.wing("WingL", -1.0, spread, flap)
		rig.wing("WingR", 1.0, spread, flap)
		body_off.y = -sin(flap_phase) * 0.012 * flap_amp
		tail_rot.x = -0.25 + (0.5 if state == "land" else 0.0)
		feet = 1.0 if state != "land" else maxf(0.0, 1.0 - state_t * 2.0)
		look = look.lerp(Vector2.ZERO, 1.0 - exp(-6.0 * dt))
		head_rot = Vector3(-pitch * 0.6 + look.y, look.x, -roll * 0.4)
	else:
		rig.wing("WingL", -1.0, 0.0, 0.0)
		rig.wing("WingR", 1.0, 0.0, 0.0)
		look = look.lerp(look_goal, 1.0 - exp(-(4.0 if kind == "owl" else 14.0) * dt))
		head_rot = Vector3(look.y, look.x, 0)
		match act:
			"peck":
				var p := maxf(0.0, sin(act_t * 13.0))
				body_rot.x = -0.55 * p
				head_rot = Vector3(-0.6 * p, look.x * 0.2, 0)
			"preen":
				head_rot = Vector3(-0.4, 2.0 * signf(look.x + 0.001), 0.3 + sin(act_t * 16.0) * 0.12)
				rig.wing("WingL" if look.x < 0 else "WingR", -1.0 if look.x < 0 else 1.0, 0.25, 0.2 + sin(act_t * 10.0) * 0.1)
			"hoot":
				puff = maxf(puff, 0.6 * maxf(0.0, sin(act_t * 4.0)))
		tail_rot.x = sin(tail_bob * PI * 3.0) * tail_bob * 0.5 + sin(t * 1.7) * 0.03
		body_rot.x += sin(tail_bob * PI * 2.0) * tail_bob * 0.08
	if kind == "owl":
		head_rot.y = look.x if not flying else head_rot.y
		head_rot.z += sin(t * 0.6) * 0.12 * (0.0 if flying else 1.0)
	var breathe := 1.0 + sin(t * 4.0) * 0.02 + puff * 0.18
	rig.pose("Body", body_rot, body_off, Vector3(breathe, 1.0 + puff * 0.08, breathe))
	rig.pose("Head", head_rot)
	rig.pose("Tail", tail_rot)
	rig.pose("FootL", Vector3(-1.2 * feet, 0, 0), Vector3(0, 0.0, 0), Vector3.ONE * (1.0 - feet * 0.3))
	rig.pose("FootR", Vector3(-1.2 * feet, 0, 0), Vector3(0, 0.0, 0), Vector3.ONE * (1.0 - feet * 0.3))
	rig.pose("EarL", Vector3(puff * -0.3, 0, 0))
	rig.pose("EarR", Vector3(puff * -0.3, 0, 0))
