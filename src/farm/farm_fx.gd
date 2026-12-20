class_name FarmFx
extends RefCounted
## One-shot particle effects for farming and building (CPUParticles3D so they work on every renderer).

static var _mats: Dictionary = {}

static func _mat(key: String, col: Color, emissive := false) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if emissive else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.roughness = 1.0
	m.vertex_color_use_as_albedo = true
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emissive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mats[key] = m
	return m

static func _sphere_mesh(r: float, m: Material) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 6
	s.rings = 3
	s.material = m
	return s

static func _fade_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 0.6))
	c.add_point(Vector2(0.25, 1.0))
	c.add_point(Vector2(1, 0.0))
	return c

static func _spawn(parent: Node, p: CPUParticles3D, pos: Vector3, life_extra := 0.5) -> CPUParticles3D:
	if parent == null or not parent.is_inside_tree(): return p
	p.one_shot = true
	p.emitting = false
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	var t := parent.get_tree().create_timer(p.lifetime + life_extra)
	t.timeout.connect(func(): if is_instance_valid(p): p.queue_free())
	return p

## Brown dirt clods + dust when tilling.
static func dirt_puff(parent: Node, pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 22
	p.lifetime = 0.8
	p.explosiveness = 0.95
	p.mesh = _sphere_mesh(0.07, _mat("dirt", Color(0.45, 0.3, 0.18)))
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.2
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.scale_amount_curve = _fade_curve()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.4
	_spawn(parent, p, pos + Vector3(0, 0.15, 0))
	dust(parent, pos, 0.7, Color(0.75, 0.62, 0.45, 0.55))

## Soft dust ring (placing buildings, tilling).
static func dust(parent: Node, pos: Vector3, radius := 1.2, col := Color(0.92, 0.86, 0.74, 0.6)) -> void:
	var p := CPUParticles3D.new()
	p.amount = int(clamp(radius * 14.0, 12, 80))
	p.lifetime = 1.1
	p.explosiveness = 0.9
	p.mesh = _sphere_mesh(0.22, _mat("dust_%s" % col.to_html(), col))
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = radius
	p.emission_ring_inner_radius = radius * 0.6
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, 0.4, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 2.2
	p.scale_amount_curve = _fade_curve()
	_spawn(parent, p, pos + Vector3(0, 0.1, 0))

## Water arcing from the can's spout down onto the tile.
static func water_arc(parent: Node, from: Vector3, to: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.55
	p.explosiveness = 0.0
	p.one_shot = true
	p.mesh = _sphere_mesh(0.05, _mat("water", Color(0.45, 0.72, 1.0, 0.85)))
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var t := 0.45
	var g := -9.8
	var v := flat / t
	v.y = ((to.y - from.y) - 0.5 * g * t * t) / t
	p.direction = v.normalized()
	p.spread = 6.0
	p.initial_velocity_min = v.length() * 0.92
	p.initial_velocity_max = v.length() * 1.05
	p.gravity = Vector3(0, g, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	_spawn(parent, p, from, 1.0)
	# splash on the soil a little later
	if parent and parent.is_inside_tree():
		parent.get_tree().create_timer(0.35).timeout.connect(func(): splash(parent, to))

static func splash(parent: Node, pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 16
	p.lifetime = 0.5
	p.explosiveness = 0.8
	p.mesh = _sphere_mesh(0.045, _mat("water", Color(0.45, 0.72, 1.0, 0.85)))
	p.direction = Vector3.UP
	p.spread = 60.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, -9.8, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5
	_spawn(parent, p, pos + Vector3(0, 0.15, 0))

## Little green/gold pop when planting or harvesting.
static func pop(parent: Node, pos: Vector3, col := Color(0.6, 0.9, 0.35)) -> void:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 0.6
	p.explosiveness = 1.0
	p.mesh = _sphere_mesh(0.06, _mat("pop_%s" % col.to_html(), col, true))
	p.direction = Vector3.UP
	p.spread = 40.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0, -5, 0)
	p.scale_amount_curve = _fade_curve()
	_spawn(parent, p, pos + Vector3(0, 0.3, 0))

## Looping sparkle for ripe crops (returned so the caller owns it).
static func sparkle() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Sparkle"
	p.amount = 5
	p.lifetime = 1.6
	p.mesh = _star_mesh()
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.45, 0.35, 0.45)
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.35
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var c := Curve.new()
	c.add_point(Vector2(0, 0))
	c.add_point(Vector2(0.3, 1))
	c.add_point(Vector2(0.6, 0.4))
	c.add_point(Vector2(0.8, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.position = Vector3(0, 0.6, 0)
	return p

static var _star: Mesh = null
static func _star_mesh() -> Mesh:
	if _star: return _star
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _star_texture()
	m.albedo_color = Color(1.0, 0.9, 0.5)
	q.material = m
	_star = q
	return q

static func _star_texture() -> Texture2D:
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			var u := (x + 0.5) / sz * 2.0 - 1.0
			var v := (y + 0.5) / sz * 2.0 - 1.0
			var d := sqrt(u * u + v * v)
			var cross := maxf(0.0, 1.0 - abs(u) * 8.0) * maxf(0.0, 1.0 - abs(v)) + maxf(0.0, 1.0 - abs(v) * 8.0) * maxf(0.0, 1.0 - abs(u))
			var a := clampf(cross + maxf(0.0, 1.0 - d * 2.2), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)
