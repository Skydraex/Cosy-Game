class_name WildCritter
extends Node3D
## A ground critter (rabbit, squirrel, hedgehog, fox, deer) with a tiny state machine and fully
## procedural, cartoon-y animation of its parts (see WildRig). Driven by WildlifeManager.tick().
## States: idle, graze/nibble, situp, sniff, groom, sit, headtilt, pounce, wander, alert, flee,
##         curl (hedgehog), calm (look back after fleeing), leave (hop off + shrink), appear (pop in).

signal finished(critter: WildCritter)   # left the scene (manager returns it to the pool)

var mgr: Node                 # WildlifeManager
var species := ""
var sp: Dictionary
var rig: WildRig
var model: Node3D
var home := Vector3.ZERO
var home_r := 8.0
var rng := RandomNumberGenerator.new()

var state := "idle"
var state_t := 0.0
var state_len := 2.0
var yaw := 0.0
var target := Vector3.ZERO
var flee_dir := Vector3.ZERO
var threat_pos := Vector3.ZERO
var running := false

# gait
var hop_t := -1.0            # -1 = on ground; 0..1 during a hop
var hop_from := Vector3.ZERO
var hop_to := Vector3.ZERO
var hop_len := 0.4
var hop_time := 0.3
var hop_h := 0.12
var pause_t := 0.0
var land_t := 9.0            # seconds since last landing (squash)
var walk_phase := 0.0
var moving := false
var speed_now := 0.0

# secondary motion
var t := 0.0
var blink_t := 2.0
var blink_a := 0.0
var ear_t := 1.0
var ear_kick := 0.0
var ear_side := 1.0
var look := Vector2.ZERO          # head yaw, pitch (current)
var look_goal := Vector2.ZERO
var look_t := 0.0
var tail_kick := 0.0
var body_pitch := 0.0
var curl := 0.0
var grow := 1.0
var base_scale := 1.0
var lean := 0.0

func setup(m: Node, kind: String, home_pos: Vector3, seed_val: int) -> void:
	mgr = m
	species = kind
	sp = WildSpecies.GROUND[kind]
	rng.seed = seed_val
	home = home_pos
	home_r = sp.home_r
	var models: Array = sp.models
	if model == null:
		model = WildAssets.instance(models[rng.randi() % models.size()])
		add_child(model)
		rig = WildRig.new(model)
	base_scale = sp.scale * rng.randf_range(0.92, 1.06)
	t = rng.randf() * 10.0

## Place at a spot and start living. pop = scale-in "appear" (only when the player can see it).
func activate(pos: Vector3, pop: bool) -> void:
	visible = true
	position = pos
	yaw = rng.randf() * TAU
	hop_t = -1.0
	curl = 0.0
	_set_state("appear" if pop else "idle", 0.45 if pop else rng.randf_range(0.5, 2.0))
	grow = 0.0 if pop else 1.0
	_apply_scale()

func leave() -> void:
	if state != "leave":
		_set_state("leave", 1.6)
		var pc: Vector3 = mgr.player_center()
		var away := (position - pc).normalized()
		target = position + Vector3(away.x, 0, away.z) * 5.0

func is_leaving() -> bool:
	return state == "leave"

func _set_state(s: String, length: float) -> void:
	state = s
	state_t = 0.0
	state_len = length

# ============================================================================================ tick
func tick(dt: float, full_anim: bool) -> void:
	t += dt
	state_t += dt
	land_t += dt
	_think(dt)
	_move(dt)
	if full_anim:
		_animate(dt)
	_apply_scale()
	rotation.y = yaw

func _think(dt: float) -> void:
	var th: Dictionary = mgr.nearest_threat(position)
	var d: float = th.dist
	running = th.speed > 4.2
	threat_pos = th.pos
	var scare: float = sp.flee_run if running else sp.flee
	match state:
		"appear":
			grow = minf(1.0, grow + dt / 0.45)
			if state_t >= state_len:
				_set_state("idle", rng.randf_range(0.6, 1.6))
			return
		"leave":
			grow = maxf(0.0, 1.0 - maxf(0.0, state_t - 0.9) / 0.6)
			if state_t >= state_len:
				visible = false
				finished.emit(self)
			return
		"flee":
			if state_t >= state_len and d > scare * 1.3:
				_set_state("calm", rng.randf_range(1.2, 2.2))
				look_goal = Vector2(PI * 0.6 * (1.0 if rng.randf() < 0.5 else -1.0), 0.15)
			elif state_t >= state_len:
				state_t = state_len * 0.6
				_pick_flee_dir()
			return
		"curl":
			if d < scare * 1.2:
				state_t = minf(state_t, 0.5)
			if state_t >= state_len:
				_set_state("idle", rng.randf_range(1.5, 3.0))
			return
	# reactions (any calm state)
	if d < scare:
		_startle()
		return
	if d < sp.alert and state != "alert" and state != "calm":
		_set_state("alert", rng.randf_range(0.9, 1.8))
		return
	if state == "alert":
		_face_towards(threat_pos, dt, 2.0)
		if state_t >= state_len:
			if d < sp.alert:
				state_t = state_len * 0.5   # keep watching while the player lingers close
				if rng.randf() < 0.25:
					_set_state(_pick_action(), rng.randf_range(1.5, 3.0))
			else:
				_set_state("idle", rng.randf_range(0.6, 1.5))
		return
	if state == "wander":
		var to := target - position
		to.y = 0
		if to.length() < 0.35 or state_t > 12.0:
			_set_state("idle", rng.randf_range(0.8, 2.5))
		return
	if state_t >= state_len:
		_next_action()

func _startle() -> void:
	if sp.get("curls", false):
		if state != "curl":
			mgr.sfx(sp.sound_flee, position)
		_set_state("curl", rng.randf_range(sp.flee_secs[0], sp.flee_secs[1]))
		return
	if state != "flee":
		mgr.sfx(sp.sound_flee, position)
	_set_state("flee", rng.randf_range(sp.flee_secs[0], sp.flee_secs[1]))
	tail_kick = 1.0
	ear_kick = 1.0
	_pick_flee_dir()

func _pick_flee_dir() -> void:
	var away := position - threat_pos
	away.y = 0
	if away.length() < 0.01:
		away = Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5)
	away = away.normalized()
	var best := away
	for i in 7:
		var a := (rng.randf() - 0.5) * PI * (0.4 + i * 0.15)
		var d := away.rotated(Vector3.UP, a)
		var p := position + d * 3.0
		if mgr.walkable(p.x, p.z, home.y):
			best = d
			break
	flee_dir = best

func _next_action() -> void:
	# wander more when far from home, otherwise pick an idle action
	var from_home := Vector2(position.x - home.x, position.z - home.z).length()
	if from_home > home_r or rng.randf() < 0.38:
		_pick_wander_target(from_home > home_r)
		_set_state("wander", 0.0)
		return
	var a := _pick_action()
	_set_state(a, rng.randf_range(1.6, 4.2))
	if a == "idle":
		look_goal = Vector2(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.1, 0.25))

func _pick_action() -> String:
	var acts: Dictionary = sp.actions
	var total := 2.0
	for k in acts:
		total += acts[k]
	var r := rng.randf() * total
	for k in acts:
		r -= acts[k]
		if r <= 0.0:
			return k
	return "idle"

func _pick_wander_target(go_home: bool) -> void:
	for i in 8:
		var c := home if go_home else position
		var rr := home_r * (0.5 if go_home else 0.6)
		var a := rng.randf() * TAU
		var p := c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(rr * 0.3, rr)
		if Vector2(p.x - home.x, p.z - home.z).length() > home_r * 1.2:
			continue
		if mgr.walkable(p.x, p.z, home.y):
			target = p
			return
	target = home

func _face_towards(p: Vector3, dt: float, rate: float) -> void:
	var d := p - position
	if Vector2(d.x, d.z).length() < 0.01:
		return
	var want := atan2(-d.x, -d.z)
	yaw = lerp_angle(yaw, want, 1.0 - exp(-rate * dt))

# ============================================================================================ move
func _move(dt: float) -> void:
	var dir := Vector3.ZERO
	var fast := false
	match state:
		"wander":
			dir = target - position
			dir.y = 0
			if dir.length() > 0.05:
				dir = dir.normalized()
		"flee":
			dir = flee_dir
			fast = true
		"leave":
			if state_t < 1.3:
				dir = (target - position)
				dir.y = 0
				dir = dir.normalized() if dir.length() > 0.1 else Vector3.ZERO
	var gait: String = sp.run_gait if fast else sp.walk_gait
	moving = dir != Vector3.ZERO or hop_t >= 0.0
	if dir != Vector3.ZERO:
		var want := atan2(-dir.x, -dir.z)
		yaw = lerp_angle(yaw, want, 1.0 - exp(-(14.0 if fast else 7.0) * dt))
	if gait == "hop":
		_move_hop(dt, dir, fast)
	else:
		_move_trot(dt, dir, fast)

func _move_hop(dt: float, dir: Vector3, fast: bool) -> void:
	if hop_t < 0.0:
		pause_t -= dt
		if dir == Vector3.ZERO or pause_t > 0.0:
			position.y = mgr.ground(position.x, position.z)
			speed_now = 0.0
			return
		hop_len = (sp.run_len if fast else sp.hop_len) * rng.randf_range(0.85, 1.15)
		hop_time = sp.run_time if fast else sp.hop_time
		hop_h = sp.run_h if fast else sp.hop_h
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw)).lerp(dir, 0.6).normalized()
		hop_from = position
		hop_to = position + fwd * hop_len * base_scale / 1.3
		if not mgr.walkable(hop_to.x, hop_to.z, home.y) and state != "leave":
			if state == "flee":
				_pick_flee_dir()
			elif state == "wander":
				_set_state("idle", 0.6)
			pause_t = 0.15
			return
		hop_t = 0.0
	hop_t += dt / hop_time
	var k := minf(hop_t, 1.0)
	var p := hop_from.lerp(hop_to, k)
	p.y = mgr.ground(p.x, p.z) + 4.0 * hop_h * k * (1.0 - k)
	position = p
	speed_now = hop_len / hop_time
	if hop_t >= 1.0:
		hop_t = -1.0
		land_t = 0.0
		var pr: Array = sp.pause
		pause_t = 0.0 if fast else rng.randf_range(pr[0], pr[1])

func _move_trot(dt: float, dir: Vector3, fast: bool) -> void:
	var spd: float = (sp.run_speed if fast else sp.walk_speed) * base_scale / sp.scale
	if dir == Vector3.ZERO:
		speed_now = move_toward(speed_now, 0.0, dt * 4.0)
	else:
		speed_now = move_toward(speed_now, spd, dt * (8.0 if fast else 2.5))
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var np := position + fwd * speed_now * dt
	if speed_now > 0.01 and not mgr.walkable(np.x, np.z, home.y) and state != "leave":
		if state == "flee":
			_pick_flee_dir()
		elif state == "wander":
			_set_state("idle", 0.8)
		speed_now = 0.0
		np = position
	position = np
	position.y = mgr.ground(position.x, position.z)
	walk_phase += speed_now * dt / maxf(0.01, sp.stride * base_scale) * PI

# ============================================================================================ animate
func _animate(dt: float) -> void:
	# blink
	blink_t -= dt
	if blink_t <= 0.0:
		blink_a = 1.0
		blink_t = rng.randf_range(1.8, 5.0)
	blink_a = maxf(0.0, blink_a - dt * 7.0)
	rig.blink(sin(blink_a * PI))
	# ear twitch
	ear_t -= dt
	if ear_t <= 0.0:
		ear_kick = 1.0
		ear_side = 1.0 if rng.randf() < 0.5 else -1.0
		ear_t = rng.randf_range(1.0, 4.0)
	ear_kick = maxf(0.0, ear_kick - dt * 5.0)
	tail_kick = maxf(0.0, tail_kick - dt * 3.0)
	look_t -= dt
	if look_t <= 0.0 and state in ["idle", "situp", "calm", "sit"]:
		look_goal = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.15, 0.3))
		look_t = rng.randf_range(0.7, 2.2)

	var breathe := sin(t * 3.2) * 0.5 + 0.5
	var head_pitch := 0.0
	var head_roll := 0.0
	var head_off := Vector3.ZERO
	var pitch_goal := 0.0
	var ears_back := 0.0
	var ears_out := 0.0
	var legs := {"LegFL": 0.0, "LegFR": 0.0, "LegBL": 0.0, "LegBR": 0.0}
	var body_off := Vector3.ZERO
	var tail_rot := Vector3.ZERO
	var sq := 1.0      # body squash (y)
	var throat := 1.0
	var curl_goal := 0.0
	var lean_goal := 0.0

	match state:
		"graze", "nibble":
			pitch_goal = -0.22 if species != "squirrel" else 0.1
			head_pitch = -0.75 + sin(t * 9.0) * 0.07
			look_goal = Vector2(sin(t * 0.7) * 0.25, 0.0)
			ears_back = 0.15
			if species == "squirrel":
				head_pitch = -0.3 + sin(t * 14.0) * 0.06
				legs.LegFL = 0.9 + sin(t * 14.0) * 0.1
				legs.LegFR = 0.9 - sin(t * 14.0) * 0.1
				pitch_goal = 0.45
		"situp":
			pitch_goal = 0.75
			legs.LegFL = 1.1
			legs.LegFR = 1.1
			legs.LegBL = -0.5
			legs.LegBR = -0.5
			ears_back = -0.1
			head_pitch = -0.45
		"sniff":
			head_pitch = -0.3 + sin(t * 18.0) * 0.05
			head_off = Vector3(0, 0, -0.008) * sin(t * 18.0)
			look_goal = Vector2(sin(t * 1.3) * 0.5, 0.0)
		"groom":
			head_pitch = -0.4
			pitch_goal = 0.35
			legs.LegFL = 1.3 + sin(t * 10.0) * 0.35
			legs.LegFR = 1.3 + sin(t * 10.0 + 0.5) * 0.35
			look_goal = Vector2(0, 0)
			head_roll = sin(t * 5.0) * 0.15
		"sit":
			pitch_goal = 0.35
			legs.LegBL = 1.0
			legs.LegBR = 1.0
			legs.LegFL = -0.25
			legs.LegFR = -0.25
			body_off = Vector3(0, -0.06, 0.04)
			tail_rot = Vector3(0, sin(t * 2.0) * 0.4, 0)
		"headtilt":
			head_roll = 0.35 * sin(minf(state_t * 3.0, PI * 0.5))
			look_goal = Vector2(0.0, 0.1)
		"pounce":
			var k := fposmod(state_t, 2.0) / 2.0
			pitch_goal = -0.2 + (0.5 if k > 0.6 and k < 0.8 else 0.0)
			body_off = Vector3(0, maxf(0.0, sin((k - 0.6) / 0.2 * PI)) * 0.35 if k > 0.6 and k < 0.8 else 0.0, 0)
			head_pitch = -0.5
			tail_rot = Vector3(0.0, sin(t * 6.0) * 0.6, 0)
		"tailflick", "earflick":
			tail_kick = maxf(tail_kick, 0.6 if fmod(state_t, 0.8) < 0.05 else 0.0)
			ear_kick = maxf(ear_kick, 0.6 if fmod(state_t, 1.1) < 0.05 else 0.0)
		"alert":
			ears_back = -0.25
			ears_out = -0.1
			var to := threat_pos - position
			var rel := wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI)
			look_goal = Vector2(clampf(rel, -1.2, 1.2), 0.15)
			if species in ["rabbit", "squirrel"]:
				pitch_goal = 0.5
				legs.LegFL = 0.8
				legs.LegFR = 0.8
		"calm":
			ears_back = 0.1
		"curl":
			curl_goal = 1.0
	if moving and state != "curl":
		look_goal = look_goal.lerp(Vector2.ZERO, 0.8)

	# gait overlays
	if hop_t >= 0.0:
		var k := minf(hop_t, 1.0)
		var air := sin(k * PI)
		pitch_goal = 0.38 * cos(k * PI) * (1.3 if state == "flee" else 1.0)
		legs.LegBL = -1.1 * air
		legs.LegBR = -1.1 * air
		legs.LegFL = 0.9 * air - 0.2
		legs.LegFR = 0.9 * air - 0.2
		ears_back = 0.55 * air + (0.3 if state == "flee" else 0.0)
		sq = 1.0 + 0.12 * air
		tail_rot.x = -0.4 * air
	elif speed_now > 0.02:
		var amp: float = sp.get("leg_amp", 0.5) * clampf(speed_now / maxf(0.1, sp.get("walk_speed", 1.0)), 0.4, 1.6)
		var s1 := sin(walk_phase)
		legs.LegFL = s1 * amp
		legs.LegBR = s1 * amp
		legs.LegFR = -s1 * amp
		legs.LegBL = -s1 * amp
		body_off.y += absf(cos(walk_phase)) * 0.012 * base_scale
		lean_goal = sin(walk_phase) * 0.04
		head_pitch += cos(walk_phase * 2.0) * 0.04
		tail_rot.y += sin(walk_phase) * 0.35
		if state == "flee":
			ears_back = 0.6
	# landing squash
	if land_t < 0.22:
		var q := sin(land_t / 0.22 * PI)
		sq = 1.0 - 0.18 * q
		pitch_goal -= 0.15 * q

	body_pitch = lerpf(body_pitch, pitch_goal, 1.0 - exp(-12.0 * dt))
	look = look.lerp(look_goal, 1.0 - exp(-6.0 * dt))
	curl = lerpf(curl, curl_goal, 1.0 - exp(-10.0 * dt))
	lean = lerpf(lean, lean_goal, 1.0 - exp(-10.0 * dt))

	# --- apply
	var wide := 1.0 + (1.0 - sq) * 0.6
	var b_scale := Vector3(wide, sq * (1.0 + breathe * 0.025), wide)
	if curl > 0.01:
		b_scale = b_scale.lerp(Vector3(1.0, 1.1, 0.82), curl)
		body_off.y += 0.0
	rig.pose("Body", Vector3(body_pitch, 0, lean), body_off, b_scale)
	var hide := 1.0 - curl
	rig.pose("Head", Vector3(head_pitch * hide - curl * 0.9 + look.y, look.x * hide, head_roll), head_off + Vector3(0, -0.03, 0.03) * curl,
		Vector3.ONE * maxf(0.01, 1.0 - curl * 0.65))
	var twitch := sin(ear_kick * PI * 3.0) * ear_kick * 0.5
	rig.pose("EarL", Vector3(ears_back + (twitch if ear_side < 0 else 0.0), 0, -ears_out))
	rig.pose("EarR", Vector3(ears_back + (twitch if ear_side > 0 else 0.0), 0, ears_out))
	for nm in legs:
		var lv: float = legs[nm]
		rig.pose(nm, Vector3(lv * hide, 0, 0), Vector3.ZERO, Vector3.ONE * maxf(0.01, 1.0 - curl))
	var flick := sin(tail_kick * PI * 4.0) * tail_kick * 0.6
	var tail_idle := sin(t * 2.3) * 0.06
	rig.pose("Tail", tail_rot + Vector3(flick + tail_idle, tail_idle * 0.5, 0))

func _apply_scale() -> void:
	var g := grow
	if state == "appear":
		g = _ease_back(grow)
	scale = Vector3.ONE * maxf(0.001, base_scale * g)

static func _ease_back(x: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)
