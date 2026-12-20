class_name WildFrog
extends Node3D
## A frog that lives on a lily pad. Sits and breathes, croaks with a ballooning throat at dusk/night
## (and in the rain), and plops into the water when someone comes close — climbing back on later.
## The pad itself bobs gently and always stays (it is scenery the frog belongs to).

var mgr: Node
var pad: Node3D
var frog: Node3D
var rig: WildRig
var rng := RandomNumberGenerator.new()
var pad_pos := Vector3.ZERO
var seat := Vector3.ZERO
var base_scale := 1.7
var state := "sit"          # sit | croak | jump_in | under | climb | away
var state_t := 0.0
var state_len := 3.0
var t := 0.0
var jump_from := Vector3.ZERO
var jump_to := Vector3.ZERO
var croak_n := 0
var throat := 0.0
var blink_t := 2.0
var blink_a := 0.0
var look := 0.0
var look_goal := 0.0
var present := true

func setup(m: Node, at: Vector3, seed_val: int) -> void:
	mgr = m
	rng.seed = seed_val
	pad_pos = at
	pad = WildAssets.instance("lily_pad")
	add_child(pad)
	pad.position = at
	pad.rotation.y = rng.randf() * TAU
	pad.scale = Vector3.ONE * rng.randf_range(1.6, 2.1)
	frog = WildAssets.instance("frog")
	add_child(frog)
	rig = WildRig.new(frog)
	base_scale = WildSpecies.WATER.frog.scale * rng.randf_range(0.9, 1.1)
	frog.scale = Vector3.ONE * base_scale
	seat = at + Vector3(rng.randf_range(-0.05, 0.05), 0.02, rng.randf_range(-0.05, 0.05))
	frog.position = seat
	frog.rotation.y = rng.randf() * TAU
	t = rng.randf() * 10.0
	if pad.has_node("Flower") or WildAssets.find(pad, "Flower"):
		var f := WildAssets.find(pad, "Flower")
		if f and rng.randf() < 0.45:
			f.visible = false

func _set_state(s: String, l: float) -> void:
	state = s
	state_t = 0.0
	state_len = l

## Should the frog be out right now? (dusk/night or rain; a few sit out in the day too)
func _wants_out() -> bool:
	var h: float = mgr.hour()
	if mgr.raining() or WildSpecies.hour_in(h, [17.0, 9.0]):
		return true
	return (int(pad_pos.x * 7.0 + pad_pos.z * 3.0) % 3) == 0

func tick(dt: float, full_anim: bool) -> void:
	t += dt
	state_t += dt
	var wy: float = mgr.water_y()
	pad.position.y = wy + 0.01 + sin(t * 1.1 + pad_pos.x) * 0.008
	pad.rotation.y += dt * 0.01
	var th: Dictionary = mgr.nearest_threat(seat)
	var scared: bool = th.dist < (6.5 if th.speed > 4.2 else 3.0)
	match state:
		"sit", "croak":
			frog.position = Vector3(seat.x, pad.position.y + 0.025, seat.z)
			if scared or not _wants_out():
				_jump_in(th.pos)
			elif state == "sit" and state_t > state_len:
				var h: float = mgr.hour()
				var croaky: bool = mgr.raining() or WildSpecies.hour_in(h, [17.5, 6.0])
				if croaky and rng.randf() < 0.6:
					_set_state("croak", 0.0)
					croak_n = rng.randi_range(2, 4)
				else:
					look_goal = rng.randf_range(-0.8, 0.8)
					_set_state("sit", rng.randf_range(2.0, 6.0))
			elif state == "croak":
				var k := state_t / 0.55
				throat = maxf(0.0, sin(minf(k, 1.0) * PI))
				if state_t >= 0.55:
					croak_n -= 1
					state_t = 0.0
					if croak_n <= 0:
						throat = 0.0
						_set_state("sit", rng.randf_range(3.0, 8.0))
				elif state_t < dt * 1.5:
					mgr.sfx("croak", frog.global_position)
		"jump_in":
			var k := clampf(state_t / 0.45, 0.0, 1.0)
			var p := jump_from.lerp(jump_to, k)
			p.y = lerpf(jump_from.y, wy - 0.05, k) + sin(k * PI) * 0.35
			frog.position = p
			frog.rotation.x = -0.6 * k
			if k >= 1.0:
				mgr.ripple(jump_to + Vector3(0, wy - jump_to.y, 0), 1.0, 1.6)
				mgr.ripple(jump_to + Vector3(0, wy - jump_to.y, 0), 0.6, 1.1)
				mgr.sfx("water_plop", jump_to)
				frog.visible = false
				frog.rotation.x = 0.0
				_set_state("under", rng.randf_range(8.0, 16.0))
		"under":
			if state_t > state_len and not scared and _wants_out():
				frog.visible = true
				jump_from = Vector3(jump_to.x, wy - 0.04, jump_to.z)
				var d := seat - jump_from
				frog.rotation.y = atan2(-d.x, -d.z)
				_set_state("climb", 0.5)
				mgr.ripple(jump_from, 0.7, 1.2)
			elif state_t > state_len:
				state_t = state_len * 0.5
		"climb":
			var k := clampf(state_t / state_len, 0.0, 1.0)
			var p := jump_from.lerp(Vector3(seat.x, pad.position.y + 0.025, seat.z), k)
			p.y += sin(k * PI) * 0.2
			frog.position = p
			if k >= 1.0:
				_set_state("sit", rng.randf_range(2.0, 5.0))
	if full_anim and frog.visible:
		_animate(dt)

func _jump_in(from_pos: Vector3) -> void:
	var away := seat - from_pos
	away.y = 0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	jump_from = frog.position
	jump_to = seat + away * 1.3
	if not mgr.is_water(jump_to.x, jump_to.z):
		jump_to = seat - away * 1.3
	frog.rotation.y = atan2(-away.x, -away.z)
	throat = 0.0
	_set_state("jump_in", 0.45)

func _animate(dt: float) -> void:
	blink_t -= dt
	if blink_t <= 0.0:
		blink_a = 1.0
		blink_t = rng.randf_range(1.5, 5.0)
	blink_a = maxf(0.0, blink_a - dt * 6.0)
	rig.blink(sin(blink_a * PI))
	look = lerpf(look, look_goal, 1.0 - exp(-5.0 * dt))
	var breathe := 0.5 + 0.5 * sin(t * 5.0)
	var air := 0.0
	if state == "jump_in" or state == "climb":
		air = sin(clampf(state_t / maxf(0.01, state_len), 0.0, 1.0) * PI)
	var th := 1.0 + breathe * 0.12 + throat * 1.0
	rig.pose("Throat", Vector3.ZERO, Vector3(0, 0, -0.01 * throat), Vector3(th, th * 0.95, th))
	rig.pose("Head", Vector3(0.12 * throat, look, 0))
	rig.pose("Body", Vector3(0.1 * throat - 0.2 * air, 0, 0), Vector3.ZERO, Vector3(1, 1.0 + throat * 0.04 + breathe * 0.01, 1))
	rig.pose("LegBL", Vector3(-1.3 * air, 0, 0), Vector3.ZERO, Vector3(1, 1, 1.0 + air * 0.6))
	rig.pose("LegBR", Vector3(-1.3 * air, 0, 0), Vector3.ZERO, Vector3(1, 1, 1.0 + air * 0.6))
	rig.pose("LegFL", Vector3(0.6 * air, 0, 0))
	rig.pose("LegFR", Vector3(0.6 * air, 0, 0))
