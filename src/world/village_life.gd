class_name VillageLife
extends Node3D
## SPEC v35 / AD r87 "nobody is there": small ambient life in the village square (World's WorldFx and Wildlife do the
## wider valley: songbird flocks that land on the roofs, owls, valley fireflies).
##  - butterflies by day (07:00-18:30) at real scale (7-9 cm wingspan), fluttering between the square's flower beds and
##    settling on blooms for a few seconds, wings opening and closing while they rest
##  - fireflies at dusk and night (from ~18:15) low over the planting at the square's edge
## Cosmetic only, nothing collides; each client runs its own.

const WING_COLS := [Color("f2a65a"), Color("fff3c4"), Color("8fb8ff"), Color("f7c6de"), Color("ffd84a")]

var _flowers: Array[Vector3] = []          # spots a butterfly may settle on (bloom tops)
var _flies: Array = []                     # [{node, wl, wr, pos, target, rest, phase, speed, col}]
var _fireflies: GPUParticles3D
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _day := true

func setup(flower_spots: Array, firefly_centres: Array, seed_v: int) -> void:
	name = "VillageLife"
	_rng.seed = seed_v
	for f in flower_spots:
		_flowers.append(f)
	if _flowers.is_empty():
		_flowers.append(Vector3(0, 0.6, 8))
	for i in 9:
		_add_butterfly(i)
	for c in firefly_centres:
		_add_fireflies(c)

func _wing_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.albedo_texture = _wing_tex()
	return m

static var _wtex: ImageTexture
## A rounded fore+hind wing silhouette with a darker edge (one wing; mirrored by the other quad).
static func _wing_tex() -> Texture2D:
	if _wtex: return _wtex
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var u := x / 31.0
			var v := y / 31.0
			var fore := Vector2((u - 0.55) / 0.5, (v - 0.33) / 0.33).length()
			var hind := Vector2((u - 0.45) / 0.38, (v - 0.75) / 0.25).length()
			var d := minf(fore, hind)
			if d < 1.0:
				var k := 1.0 if d < 0.72 else 0.45
				img.set_pixel(x, y, Color(k, k, k, 1.0))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	_wtex = ImageTexture.create_from_image(img)
	return _wtex

func _add_butterfly(i: int) -> void:
	var n := Node3D.new()
	n.name = "Butterfly%d" % i
	add_child(n)
	var col: Color = WING_COLS[i % WING_COLS.size()]
	var span := _rng.randf_range(0.07, 0.09)         # real scale
	var mat := _wing_mat(col)
	var wings: Array = []
	for s: float in [-1.0, 1.0]:
		var hinge := Node3D.new()
		n.add_child(hinge)
		var w := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(span * 0.5, span * 0.5)
		w.mesh = q
		w.material_override = mat
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.rotation.x = -PI * 0.5                      # lie flat, then the hinge folds it up
		w.position = Vector3(s * span * 0.25, 0, 0)
		w.scale = Vector3(s, 1, 1)
		hinge.add_child(w)
		wings.append(hinge)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.004
	cap.height = span * 0.4
	cap.radial_segments = 4
	cap.rings = 1
	body.mesh = cap
	body.rotation.x = PI * 0.5
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.15, 0.12, 0.1)
	body.material_override = bm
	n.add_child(body)
	var start: Vector3 = _flowers[_rng.randi() % _flowers.size()] + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.4, 1.2), _rng.randf_range(-1, 1))
	n.position = start
	_flies.append({"node": n, "wl": wings[0], "wr": wings[1], "pos": start, "target": _pick_target(start),
		"rest": 0.0, "phase": _rng.randf() * TAU, "speed": _rng.randf_range(0.7, 1.1)})

func _pick_target(from: Vector3) -> Vector3:
	var f: Vector3 = _flowers[_rng.randi() % _flowers.size()]
	if from.distance_to(f) > 14.0:          # prefer a nearby bed: butterflies potter, they don't commute
		f = _flowers[_rng.randi() % _flowers.size()]
	return f

func _add_fireflies(c: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.name = "SquareFireflies"
	p.amount = 18
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-8, -2, -8), Vector3(16, 6, 16))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3.5, 0.5, 3.5)
	pm.gravity = Vector3.ZERO
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.25
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_scale = 2.0
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 1))
	g.add_point(0.5, Color(1, 1, 1, 0.15))
	g.add_point(0.75, Color(1, 1, 1, 1))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.6, 2.0, 0.7)
	m.albedo_texture = WorldVillage._soft_puff()
	q.material = m
	p.draw_pass_1 = q
	p.position = c + Vector3(0, 0.9, 0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	add_child(p)
	if _fireflies == null: _fireflies = p

## hour: 0-24, nf: night factor (0 day, 1 night), wind 0-1.
func tick(delta: float, hour: float, nf: float, wind: float) -> void:
	_t += delta
	var day := hour >= 7.0 and hour < 18.5 and nf < 0.35
	if day != _day:
		_day = day
		for f in _flies:
			(f.node as Node3D).visible = day
	for c in get_children():
		if c is GPUParticles3D:
			(c as GPUParticles3D).emitting = (hour >= 18.25 or hour < 5.0) and nf > 0.15
	if not day:
		return
	for f in _flies:
		var n: Node3D = f.node
		var rest: float = f.rest
		if rest > 0.0:
			f.rest = rest - delta
			# settled: wings open and close slowly
			var a := 0.25 + 0.55 * (0.5 + 0.5 * sin(_t * 2.2 + float(f.phase)))
			(f.wl as Node3D).rotation.z = a
			(f.wr as Node3D).rotation.z = -a
			if f.rest <= 0.0:
				f.target = _pick_target(n.position)
			continue
		var tgt: Vector3 = f.target
		var to := tgt - n.position
		var d := to.length()
		if d < 0.06:
			f.rest = _rng.randf_range(2.0, 6.0)
			continue
		# fluttery: forward toward the bloom plus bobbing and side-slips, a little pushed by the breeze
		var ph: float = f.phase
		var wob := Vector3(sin(_t * 3.1 + ph) * 0.35, sin(_t * 5.3 + ph * 2.0) * 0.45 + 0.08, cos(_t * 2.7 + ph) * 0.35)
		var v := to.normalized() * float(f.speed) + wob + Vector3(wind * 0.25, 0, wind * 0.1)
		if d < 0.6:
			v = to.normalized() * clampf(d * 1.8, 0.15, 0.6)
		n.position += v * delta
		n.position.y = maxf(n.position.y, tgt.y - 0.02 if d < 0.6 else tgt.y + 0.15)
		var flat := Vector2(v.x, v.z)
		if flat.length() > 0.05:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(flat.x, flat.y), clampf(delta * 6.0, 0.0, 1.0))
		var flap := 0.15 + 1.1 * (0.5 + 0.5 * sin(_t * 26.0 + ph))
		(f.wl as Node3D).rotation.z = flap
		(f.wr as Node3D).rotation.z = -flap
