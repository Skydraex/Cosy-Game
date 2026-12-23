class_name WorldFx
extends Node3D
## Ambient particles: daytime pollen drifting around the camera, falling leaves in the forest,
## fireflies at night over the meadow, lake shore and forest edge.

var sky: SkyCycle
var gen: TerrainGen
var _pollen: GPUParticles3D
var _leaves: GPUParticles3D
var _fireflies: Array[GPUParticles3D] = []

func setup(g: TerrainGen, s: SkyCycle) -> void:
	name = "AmbientFx"
	gen = g
	sky = s
	_pollen = _make(160, 7.0, Vector3(26, 6, 26), _billboard_mat(Color(1.0, 0.97, 0.8), 0.6, false), 0.07, Color(1, 1, 1, 0.8))
	var pm := _pollen.process_material as ParticleProcessMaterial
	pm.gravity = Vector3(0.15, 0.02, 0.08)
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.3
	pm.direction = Vector3(1, 0.2, 0.4)
	pm.spread = 180.0
	add_child(_pollen)

	_leaves = _make(90, 9.0, Vector3(55, 6, 55), _leaf_mat(), 0.22, Color(1, 1, 1, 1))
	var lm := _leaves.process_material as ParticleProcessMaterial
	lm.gravity = Vector3(0.35, -0.55, 0.15)
	lm.angular_velocity_min = -120.0
	lm.angular_velocity_max = 120.0
	lm.initial_velocity_min = 0.1
	lm.initial_velocity_max = 0.5
	lm.color_initial_ramp = _ramp([Color(0.95, 0.62, 0.2), Color(0.72, 0.82, 0.3), Color(0.9, 0.42, 0.18)])
	var g0: Vector2 = WorldPlacement.static_groves()[0][0]      # v33: leaves drift over a grove, not a forest zone
	var fc := Vector3(g0.x, 0, g0.y)
	_leaves.position = Vector3(fc.x, gen.height_at(fc.x, fc.z) + 14.0, fc.z)
	add_child(_leaves)

	# v33: no meadow/forest zones; fireflies over a few of the flower patches, the lake shore and the village
	var spots := [
		[Layout.LAKE.center + Vector3(25, 0, -28), 30.0, 60],
		[Vector3(0, 0, 0), 30.0, 30],
	]
	var pats: Array = WorldPlacement.static_patches()
	for k in 4:
		var pc: Vector2 = pats[k * 7 % pats.size()][0]
		spots.append([Vector3(pc.x, 0, pc.y), 26.0, 45])
	for sp in spots:
		var c: Vector3 = sp[0]
		var f := _make(sp[2], 6.0, Vector3(sp[1], 1.6, sp[1]), _billboard_mat(Color(0.85, 1.0, 0.45), 4.5, true), 0.16, Color(1, 1, 1, 1))
		var fm := f.process_material as ParticleProcessMaterial
		fm.gravity = Vector3.ZERO
		fm.initial_velocity_min = 0.2
		fm.initial_velocity_max = 0.6
		fm.spread = 180.0
		fm.color_ramp = _ramp([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.2), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
		f.position = Vector3(c.x, gen.height_at(c.x, c.z) + 1.6, c.z)
		f.emitting = false
		add_child(f)
		_fireflies.append(f)

func _process(_delta: float) -> void:
	if sky == null:
		return
	var nf := sky.night_factor
	var cam := get_viewport().get_camera_3d()
	if cam:
		_pollen.global_position = cam.global_position + Vector3(0, -1.0, 0)
	_pollen.emitting = nf < 0.5
	_leaves.emitting = nf < 0.6
	for f in _fireflies:
		f.emitting = nf > 0.55

func _make(amount: int, life: float, extents: Vector3, mat: Material, size: float, col: Color) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.visibility_aabb = AABB(-extents - Vector3(10, 10, 10), (extents + Vector3(10, 10, 10)) * 2.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.color = col
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	pm.damping_min = 0.0
	pm.damping_max = 0.2
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = mat
	p.draw_pass_1 = q
	return p

func _billboard_mat(col: Color, emission: float, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col * Color(emission, emission, emission, 1.0) if emission > 1.0 else col
	m.albedo_texture = _dot_texture()
	return m

func _leaf_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.albedo_texture = _leaf_texture()
	return m

func _ramp(cols: Array) -> GradientTexture1D:
	return _ramp_tex(cols)

static func _ramp_tex(cols: Array) -> GradientTexture1D:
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

static var _dot: ImageTexture
static func _dot_texture() -> ImageTexture:
	if _dot:
		return _dot
	var s := 32
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x - s * 0.5 + 0.5, y - s * 0.5 + 0.5).length() / (s * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	_dot = ImageTexture.create_from_image(img)
	return _dot

static var _leaf: ImageTexture
static func _leaf_texture() -> ImageTexture:
	if _leaf:
		return _leaf
	var s := 32
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var u := (x - s * 0.5 + 0.5) / (s * 0.5)
			var v := (y - s * 0.5 + 0.5) / (s * 0.5)
			var inside := u * u / 0.35 + v * v < 1.0
			var vein := absf(u) < 0.07
			var c := Color(1, 1, 1, 1) if inside else Color(1, 1, 1, 0)
			if inside and vein:
				c = Color(0.8, 0.8, 0.7, 1)
			img.set_pixel(x, y, c)
	_leaf = ImageTexture.create_from_image(img)
	return _leaf
