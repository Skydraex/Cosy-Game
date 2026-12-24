extends Node3D
## The Great Hearth's fire (Lookdev, SPEC v35 gate): layered additive flame cards with their own flicker, rising flame
## licks, two sizes of embers, a soft heat shimmer and a small smoke wisp that shrinks and darkens at night.
## Built by world_village.gd inside the bowl's `Flames` node (whose scale follows the quest's hearth level).
## Local origin = the top of the ash bed; +Y up. Nothing here collides or casts shadows.

const FLAME_SHADER := preload("res://src/world/shaders/hearth_flame.gdshader")

## [offset, width, height, speed, layer]  layer 0 = outer glow, 1 = body flame, 2 = hot core
const CARDS := [
	# two wide glows behind/around the fire: volume, and warm air round the flames
	[Vector3(0.0, -0.05, 0.05), 2.3, 2.3, 0.6, 0],
	[Vector3(0.15, -0.05, -0.2), 1.8, 1.7, 0.75, 0],
	# body flames (the r87 seven, then two more at the back for depth)
	[Vector3(0, 0, 0), 1.2, 1.9, 1.0, 1], [Vector3(0.3, 0, 0.15), 0.8, 1.4, 1.3, 1], [Vector3(-0.32, 0, -0.1), 0.85, 1.5, 1.15, 1],
	[Vector3(0.1, 0, -0.35), 0.7, 1.1, 1.5, 1], [Vector3(-0.15, 0, 0.36), 0.7, 1.2, 1.4, 1], [Vector3(0.45, 0, -0.3), 0.5, 0.8, 1.8, 1],
	[Vector3(-0.5, 0, 0.25), 0.5, 0.85, 1.7, 1], [Vector3(-0.2, 0, -0.45), 0.9, 1.6, 0.95, 1], [Vector3(0.38, 0, 0.42), 0.6, 1.0, 1.6, 1],
	# hot cores low in the fire, over the coals
	[Vector3(0.0, 0.02, 0.05), 0.6, 0.9, 1.9, 2], [Vector3(0.22, 0.02, -0.12), 0.4, 0.6, 2.3, 2], [Vector3(-0.24, 0.02, 0.1), 0.42, 0.65, 2.1, 2],
]

var flame_mats: Array = []
var _smoke: CPUParticles3D
var _embers: GPUParticles3D
var _night := -1.0

func _init() -> void:
	name = "HearthFire"
	for i in CARDS.size():
		var cd: Array = CARDS[i]
		var q := QuadMesh.new()
		q.size = Vector2(cd[1], cd[2])
		var m := ShaderMaterial.new()
		m.shader = FLAME_SHADER
		m.set_shader_parameter("seed", float(i) * 0.37 + 0.11)
		m.set_shader_parameter("speed", cd[3])
		m.set_shader_parameter("layer", int(cd[4]))
		m.set_shader_parameter("intensity", [0.7, 1.3, 1.35][int(cd[4])])
		m.render_priority = i
		var mi := MeshInstance3D.new()
		mi.name = "Flame%d" % i
		mi.mesh = q
		mi.material_override = m
		mi.position = (cd[0] as Vector3) + Vector3(0, float(cd[2]) * 0.5, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 0.6        # the tips stretch past the quad in the vertex flicker
		add_child(mi)
		flame_mats.append(m)
	_add_licks()
	_add_embers()
	_add_haze()
	_add_smoke()

static func _puff_tex(hard: float) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(hard, Color(1, 1, 1, 0.55))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t

static func _ramp(cols: Array) -> GradientTexture1D:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cs := PackedColorArray()
	for i in cols.size():
		offs.append(float(i) / maxf(cols.size() - 1, 1))
		cs.append(cols[i])
	g.offsets = offs
	g.colors = cs
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

static func _add_mat(tex: Texture2D, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	m.albedo_color = tint
	m.disable_receive_shadows = true
	m.disable_fog = true
	return m

## Flame licks: little tongues that break off the top of the fire, rise half a metre and fade (the "living" read).
func _add_licks() -> void:
	var p := GPUParticles3D.new()
	p.name = "FlameLicks"
	p.amount = 14
	p.lifetime = 0.7
	p.randomness = 0.5
	p.position = Vector3(0, 0.9, 0)
	p.visibility_aabb = AABB(Vector3(-1.5, -1, -1.5), Vector3(3, 3.5, 3))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.35
	pm.direction = Vector3.UP
	pm.spread = 12.0
	pm.initial_velocity_min = 0.9
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.7
	pm.scale_max = 1.2
	var sc := Curve.new()
	sc.add_point(Vector2(0, 1.0))
	sc.add_point(Vector2(1, 0.15))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	pm.color_ramp = _ramp([Color(1, 0.8, 0.4, 0.0), Color(1, 0.62, 0.2, 0.85), Color(0.95, 0.3, 0.06, 0.4), Color(0.6, 0.12, 0.02, 0.0)])
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.42)       # tall soft tongue
	q.material = _add_mat(_puff_tex(0.35), Color(1.5, 1.1, 0.8))
	p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)

## Embers: many fine sparks that drift and wink out, a few bigger ones that climb high and curl in the breeze.
func _add_embers() -> void:
	for spec in [[44, 2.6, 0.035, 0.9, 1.9, 0.55], [10, 4.0, 0.06, 0.6, 1.2, 0.4]]:
		var p := GPUParticles3D.new()
		p.name = "Embers"
		p.amount = spec[0]
		p.lifetime = spec[1]
		p.randomness = 0.6
		p.position = Vector3(0, 0.35, 0)
		p.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 7, 6))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = spec[5]
		pm.direction = Vector3.UP
		pm.spread = 22.0
		pm.initial_velocity_min = spec[3]
		pm.initial_velocity_max = spec[4]
		pm.gravity = Vector3(0.08, 0.2, 0.03)
		pm.damping_min = 0.2
		pm.damping_max = 0.6
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.9
		pm.turbulence_noise_scale = 1.5
		pm.turbulence_noise_speed = Vector3(0.1, 0.3, 0.1)
		pm.scale_min = 0.5
		pm.scale_max = 1.4
		# winking: the ramp dips and recovers twice before the spark dies
		pm.color_ramp = _ramp([Color(1, 0.92, 0.6, 1), Color(1, 0.6, 0.2, 0.95), Color(1, 0.5, 0.15, 0.5), Color(1, 0.55, 0.18, 0.9),
			Color(0.9, 0.3, 0.06, 0.45), Color(0.8, 0.22, 0.05, 0.7), Color(0.5, 0.1, 0.02, 0)])
		p.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(spec[2], spec[2])
		q.material = _add_mat(_puff_tex(0.25), Color(2.4, 1.7, 1.0))
		p.draw_pass_1 = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		if _embers == null:
			_embers = p

## Heat shimmer over the flames (screen-space ripple, World's heat_shimmer shader).
func _add_haze() -> void:
	# GL Compatibility draws the screen-texture card as a flat floating ribbon (AD r95): Forward+ only
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return
	var hz := MeshInstance3D.new()
	hz.name = "HeatHaze"
	var hq := QuadMesh.new()
	hq.size = Vector2(1.6, 2.2)
	hz.mesh = hq
	var hm := ShaderMaterial.new()
	hm.shader = load("res://src/world/shaders/heat_shimmer.gdshader")
	hm.set_shader_parameter("strength", 0.005)
	hz.material_override = hm
	hz.position = Vector3(0, 2.3, 0)
	hz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hz)

## A thin, soft smoke wisp (AD r87/r92: no big white puff ball). Smaller, darker and fainter at night.
func _add_smoke() -> void:
	var p := CPUParticles3D.new()
	p.name = "HearthSmoke"
	p.amount = 6
	p.lifetime = 2.8
	p.preprocess = 3.0
	p.position = Vector3(0, 2.0, 0)
	var q := QuadMesh.new()
	q.size = Vector2(0.4, 0.4)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _puff_tex(0.2)
	m.disable_receive_shadows = true
	p.material_override = m
	p.direction = Vector3.UP
	p.spread = 10.0
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.6
	p.gravity = Vector3(0.12, 0.1, 0.05)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.15
	var g := Gradient.new()
	var col := Color(0.55, 0.53, 0.52)
	g.set_color(0, Color(col, 0.0))
	g.add_point(0.2, Color(col, 0.22))
	g.set_color(g.get_point_count() - 1, Color(col.lightened(0.1), 0.0))
	p.color_ramp = g
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.5))
	sc.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = sc
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	_smoke = p

## nf = night factor (0 day .. 1 night). Night: the wisp is half the size, darker and fainter (it read as a white ball
## in the moonlight); the fire itself stays bright.
func set_night(nf: float) -> void:
	if absf(nf - _night) < 0.05 or _smoke == null:
		return
	_night = nf
	var k := smoothstep(0.15, 0.8, nf)
	_smoke.color = Color(1, 1, 1, 1).lerp(Color(0.4, 0.4, 0.46, 0.55), k)
	_smoke.scale_amount_min = lerpf(1.0, 0.5, k)
	_smoke.scale_amount_max = _smoke.scale_amount_min
	_smoke.lifetime = lerpf(2.8, 1.8, k)
