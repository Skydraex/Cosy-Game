extends RefCounted
## Visual + audio toolkit shared by every world event (Events team).
## Everything is procedural (no files) or loads existing models with graceful fallbacks, so an
## event never breaks because another team's asset or script is missing.
## Usage: const EvFx = preload("res://src/events/event_fx.gd")  then  EvFx.glow_mat(...)

const WORLD_PATH := "/root/Main/WorldRoot/World"
const LOOKDEV_PATH := "res://src/lookdev/lookdev.gd"
const SFX_PATH := "res://src/gameplay/sfx.gd"
const RATE := 22050

static var _cache := {}
static var _scenes := {}
static var _streams := {}

# ============================================================== world helpers
static func tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

static func world() -> Node:
	var t := tree()
	return t.root.get_node_or_null(WORLD_PATH) if t else null

static func ground(x: float, z: float, fallback := 0.0) -> float:
	var w := world()
	if w and w.has_method("height_at"):
		return float(w.height_at(x, z))
	return fallback

static func grounded(p: Vector3) -> Vector3:
	return Vector3(p.x, ground(p.x, p.z, p.y), p.z)

static func is_water(x: float, z: float) -> bool:
	var w := world()
	if w and w.has_method("is_water"):
		return bool(w.is_water(x, z))
	return false

static func is_night() -> bool:
	var w := world()
	if w and w.has_method("is_night"):
		return bool(w.is_night())
	var h := GameState.hour_float()
	return h >= 20.5 or h < 5.5

## Named place from World's marker table (team/MARKERS.md) or a fallback position.
static func marker(marker_name: String, fallback: Vector3) -> Vector3:
	var w := world()
	if w and w.has_method("get_marker"):
		var p = w.get_marker(marker_name)
		if p is Vector3 and p != Vector3.ZERO:
			return p
	return fallback

static func has_marker(marker_name: String) -> bool:
	var w := world()
	if w and w.has_method("markers"):
		var m = w.markers()
		return m is Dictionary and m.has(marker_name)
	return false

# ============================================================== walkable dry ground (playtest P24)
## Every event spot, pickup and path point must be somewhere a player can WALK to and back from: never in or beyond
## water, with a dry margin to the shore, not on a cliff face, not inside a building / tree / rock.
const SHORE_MARGIN := 3.0      # metres of dry ground required all round
const DRY_ABOVE_WATER := 0.3   # ground must be at least this far above the water surface
const MAX_STEP := 1.1          # height change allowed across 1.5 m (steeper = cliff)

## Uses the Water team's API when World has it (is_walkable / is_dry), else samples height + is_water.
static func is_dry(x: float, z: float, margin := SHORE_MARGIN) -> bool:
	var w := world()
	if w == null: return true
	if w.has_method("is_dry"): return bool(w.is_dry(x, z, margin))
	if is_water(x, z): return false
	if w.has_method("height_at") and float(w.height_at(x, z)) < Layout.WATER_Y + DRY_ABOVE_WATER: return false
	if margin > 0.0:
		for k in 8:
			var a := k * TAU / 8.0
			var sx := x + cos(a) * margin
			var sz := z + sin(a) * margin
			if is_water(sx, sz): return false
			if w.has_method("height_at") and float(w.height_at(sx, sz)) < Layout.WATER_Y + 0.05: return false
	return true

static func is_steep(x: float, z: float) -> bool:
	var w := world()
	if w == null or not w.has_method("height_at"): return false
	var h := float(w.height_at(x, z))
	for k in 4:
		var a := k * TAU / 4.0
		if absf(float(w.height_at(x + cos(a) * 1.5, z + sin(a) * 1.5)) - h) > MAX_STEP: return true
	return false

## Inside a building, tree, rock or other registered scenery?
static func is_blocked(x: float, z: float, r := 0.8) -> bool:
	var w := world()
	if w == null: return false
	if w.has_method("is_walkable"): return not bool(w.is_walkable(x, z))
	var sp = w.get("spawns")
	return sp != null and sp.has_method("is_occupied") and bool(sp.is_occupied(x, z, r))

## Dry, flat enough, unobstructed ground a player can stand on.
static func is_walkable(x: float, z: float, margin := SHORE_MARGIN) -> bool:
	if absf(x) > Layout.WORLD_HALF - 12.0 or absf(z) > Layout.WORLD_HALF - 12.0: return false
	return is_dry(x, z, margin) and not is_steep(x, z) and not is_blocked(x, z)

## Can you walk straight from a to b? Sampled every 1.5 m (shore margin 1.5 m along the way).
static func segment_walkable(a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var n := maxi(1, int(ceil(d.length() / 1.5)))
	var w := world()
	var prev := ground(a.x, a.z)
	for i in range(1, n + 1):
		var k := float(i) / n
		var x := lerpf(a.x, b.x, k)
		var z := lerpf(a.z, b.z, k)
		if not is_dry(x, z, 1.5): return false
		if w and w.has_method("height_at"):
			var h := float(w.height_at(x, z))
			if absf(h - prev) > MAX_STEP: return false
			prev = h
	return true

## True if (x,z) is walkable dry land that isn't a farm plot or the inner village plaza.
static func is_open_land(x: float, z: float, avoid_village := true) -> bool:
	if Layout.plot_at(Vector3(x, 0, z)) >= 0: return false
	if avoid_village and Vector2(x, z).length() < Layout.VILLAGE_RADIUS - 2.0: return false
	return is_walkable(x, z)

## Finds a random open-land spot within radius of centre. NEVER returns water: widens the search, then walks towards the
## village until the ground is walkable.
static func find_land(rng: RandomNumberGenerator, centre: Vector3, radius: float, avoid_village := true, tries := 40) -> Vector3:
	for widen in [1.0, 2.0, 4.0]:
		for i in tries:
			var a := rng.randf() * TAU
			var r: float = sqrt(rng.randf()) * radius * float(widen)
			var x: float = centre.x + cos(a) * r
			var z: float = centre.z + sin(a) * r
			if is_open_land(x, z, avoid_village):
				return Vector3(x, ground(x, z), z)
		if tries < 20: break      # cheap callers retry themselves; don't triple their cost
	return safe_point(centre, avoid_village)

## The nearest walkable point to p: p itself, else a spiral search (≤ 30 m), else back along the line to the village.
static func safe_point(p: Vector3, avoid_village := false) -> Vector3:
	if is_open_land(p.x, p.z, avoid_village): return grounded(p)
	for ring in range(1, 16):
		var r := ring * 2.0
		var n := 6 + ring * 2
		for k in n:
			var a := k * TAU / n + ring * 0.37
			var x := p.x + cos(a) * r
			var z := p.z + sin(a) * r
			if is_open_land(x, z, avoid_village): return Vector3(x, ground(x, z), z)
	var edge := Layout.VILLAGE_RADIUS + 2.0
	var q := Vector3(p.x, 0, p.z)
	var steps := int(q.length() / 2.0)
	for i in steps:
		q = q.move_toward(Vector3.ZERO, 2.0)
		if q.length() < edge and avoid_village: break
		if is_open_land(q.x, q.z, avoid_village): return Vector3(q.x, ground(q.x, q.z), q.z)
	var dir := Vector3(p.x, 0, p.z).normalized() if Vector2(p.x, p.z).length() > 0.5 else Vector3(0, 0, 1)
	return grounded(dir * edge)

## A chain of `hops` points from start towards dest where every leg can be walked (no water, no cliffs). The chain may
## stop short of dest when the way is blocked: the LAST point is the real destination.
static func walk_path(rng: RandomNumberGenerator, start: Vector3, dest: Vector3, hops: int, wobble := 9.0) -> Array:
	var pts: Array = [safe_point(start)]
	var goal := safe_point(dest)
	for i in range(1, hops):
		var prev: Vector3 = pts[-1]
		var left := hops - i
		var to := Vector3(goal.x - prev.x, 0, goal.z - prev.z)
		var step := to.length() / float(left)
		if step < 0.5:
			pts.append(prev)
			continue
		var fwd := to.normalized()
		var side := Vector3(-fwd.z, 0, fwd.x)
		var found := false
		# try the wobbly line first, then fan out wider and shorter until a walkable leg is found
		for attempt in 28:
			var spread := wobble if attempt < 6 else wobble * (1.0 + attempt * 0.25)
			var seg := step * (1.0 if attempt < 12 else lerpf(1.0, 0.4, (attempt - 12) / 16.0))
			var lateral := 0.0 if left == 1 and attempt == 0 else rng.randf_range(-spread, spread)
			var c := (goal if left == 1 and attempt == 0 else prev + fwd * seg) + side * lateral
			if not is_walkable(c.x, c.z): continue
			c.y = ground(c.x, c.z)
			if not segment_walkable(prev, c): continue
			pts.append(c)
			found = true
			break
		if not found:
			pts.append(prev)      # blocked: the chase ends here, on dry ground
	return pts

static func find_water(rng: RandomNumberGenerator, centre: Vector3, radius: float, tries := 60) -> Vector3:
	var w := world()
	if w == null or not w.has_method("is_water"):
		return Vector3(centre.x, Layout.WATER_Y, centre.z)
	for i in tries:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * radius
		var x := centre.x + cos(a) * r
		var z := centre.z + sin(a) * r
		# keep a margin of water all round so the shoal sits in open water
		var ok := true
		for k in 6:
			var aa := k * TAU / 6.0
			if not is_water(x + cos(aa) * 4.5, z + sin(aa) * 4.5):
				ok = false
				break
		if ok:
			return Vector3(x, Layout.WATER_Y, z)
	return Vector3(centre.x, Layout.WATER_Y, centre.z)

# ============================================================== textures
static func soft_tex() -> Texture2D:
	if _cache.has("soft"): return _cache.soft
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.add_point(0.35, Color(1, 1, 1, 0.55))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	_cache.soft = t
	return t

## Four-point twinkle star sprite.
static func star_tex() -> Texture2D:
	if _cache.has("star"): return _cache.star
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var u := (x + 0.5) / n * 2.0 - 1.0
			var v := (y + 0.5) / n * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var core := clampf(1.0 - r * 2.2, 0.0, 1.0)
			var rays := clampf(1.0 - absf(u) * 14.0, 0.0, 1.0) * clampf(1.0 - absf(v) * 1.05, 0.0, 1.0)
			rays = maxf(rays, clampf(1.0 - absf(v) * 14.0, 0.0, 1.0) * clampf(1.0 - absf(u) * 1.05, 0.0, 1.0))
			var halo := clampf(1.0 - r, 0.0, 1.0)
			var a := clampf(core + rays * 0.9 + halo * halo * 0.25, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	_cache.star = t
	return t

## Soft ring (for ground glows / ripples).
static func ring_tex() -> Texture2D:
	if _cache.has("ring"): return _cache.ring
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 0.78, 0.9, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.18), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	_cache.ring = t
	return t

## Horizontal rainbow band (u = 0 inner edge .. 1 outer edge) with soft edges.
static func rainbow_tex() -> Texture2D:
	if _cache.has("rainbow"): return _cache.rainbow
	var g := Gradient.new()
	var cols := [Color(0.55, 0.35, 0.95, 0.0), Color(0.55, 0.4, 0.95, 0.55), Color(0.35, 0.6, 1.0, 0.65),
		Color(0.4, 0.85, 0.6, 0.65), Color(1.0, 0.92, 0.4, 0.7), Color(1.0, 0.65, 0.3, 0.65), Color(1.0, 0.4, 0.45, 0.6), Color(1.0, 0.4, 0.45, 0.0)]
	var offs := PackedFloat32Array()
	for i in cols.size():
		offs.append(float(i) / (cols.size() - 1))
	g.offsets = offs
	g.colors = PackedColorArray(cols)
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 128
	_cache.rainbow = t
	return t

# ============================================================== materials
## Stylised opaque surface (Look-dev toon shader when available).
static func toon(color: Color, emission := Color.BLACK, energy := 0.0) -> Material:
	var key := "toon_%s_%s_%.2f" % [color.to_html(), emission.to_html(), energy]
	if _cache.has(key): return _cache[key]
	var m: Material = null
	if ResourceLoader.exists(LOOKDEV_PATH):
		var ld = load(LOOKDEV_PATH)
		if ld and ld.has_method("toon_material"):
			m = ld.toon_material(color, emission, energy)
	if m == null:
		var s := StandardMaterial3D.new()
		s.albedo_color = color
		s.roughness = 0.85
		s.rim_enabled = true
		s.rim = 0.35
		s.rim_tint = 0.6
		if energy > 0.0:
			s.emission_enabled = true
			s.emission = emission
			s.emission_energy_multiplier = energy
		m = s
	_cache[key] = m
	return m

## Self-lit glowing surface (crystals, wisp cores, lantern paper). Blooms with the world's glow.
static func glow(color: Color, energy := 2.0, alpha := 1.0) -> StandardMaterial3D:
	var key := "glow_%s_%.2f_%.2f" % [color.to_html(), energy, alpha]
	if _cache.has(key): return _cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cache[key] = m
	return m

## Shaded but glowing (crystal facets that still catch the light).
static func gem(color: Color, energy := 1.2) -> StandardMaterial3D:
	var key := "gem_%s_%.2f" % [color.to_html(), energy]
	if _cache.has(key): return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color.lightened(0.15)
	m.roughness = 0.25
	m.metallic_specular = 0.9
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.rim_enabled = true
	m.rim = 0.8
	m.rim_tint = 0.2
	_cache[key] = m
	return m

## Additive camera-facing sprite material (halos, sparkles, beams).
static func additive(color: Color, tex: Texture2D = null, billboard := true, energy := 1.0) -> StandardMaterial3D:
	var key := "add_%s_%s_%s_%.2f" % [color.to_html(), str(tex.get_instance_id()) if tex else "soft", billboard, energy]
	if _cache.has(key): return _cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex if tex else soft_tex()
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, color.a)
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.disable_receive_shadows = true
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_cache[key] = m
	return m

# ============================================================== meshes
static func mi(mesh: Mesh, mat: Material, pos := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

static func sphere(r: float, mat: Material, pos := Vector3.ZERO, squash := Vector3.ONE) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	var m := mi(s, mat, pos)
	m.scale = squash
	return m

static func capsule(r: float, h: float, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 16
	c.rings = 6
	return mi(c, mat, pos)

static func cylinder(r_top: float, r_bot: float, h: float, mat: Material, pos := Vector3.ZERO, segs := 16) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return mi(c, mat, pos)

static func torus(r_in: float, r_out: float, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = r_in
	t.outer_radius = r_out
	t.rings = 28
	t.ring_segments = 10
	return mi(t, mat, pos)

## Flat ground decal-like quad (lies on XZ), additive glow.
## Mix-blended by default so the tint reads on bright daytime grass; add=true for night glows.
static func ground_glow(radius: float, color: Color, tex: Texture2D = null, energy := 1.0, add := false) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	var mat: Material
	if add:
		mat = additive(color, tex if tex else soft_tex(), false, energy)
	else:
		var key := "gg_%s_%s" % [color.to_html(), str(tex.get_instance_id()) if tex else "soft"]
		if not _cache.has(key):
			var m2 := StandardMaterial3D.new()
			m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m2.albedo_texture = tex if tex else soft_tex()
			m2.albedo_color = color
			m2.disable_receive_shadows = true
			m2.render_priority = -1
			_cache[key] = m2
		mat = _cache[key]
	var m := mi(q, mat, Vector3(0, 0.06, 0), false)
	return m

## A faceted crystal: a hexagonal prism with a pointed tip. Returns Node3D pivoted at the base.
static func crystal(height: float, radius: float, mat: Material) -> Node3D:
	var root := Node3D.new()
	var body := cylinder(radius, radius * 0.82, height * 0.72, mat, Vector3(0, height * 0.36, 0), 6)
	root.add_child(body)
	var tip := cylinder(0.0, radius, height * 0.28, mat, Vector3(0, height * 0.72 + height * 0.14, 0), 6)
	root.add_child(tip)
	return root

## A camera-facing glowing sprite.
static func halo(size: float, color: Color, tex: Texture2D = null, energy := 1.0) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := mi(q, additive(color, tex, true, energy), Vector3.ZERO, false)
	return m

static func omni(color: Color, energy := 1.5, rng := 8.0, pos := Vector3.ZERO) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.position = pos
	l.shadow_enabled = false
	return l

# ============================================================== particles
static func _particle_quad(size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	return q

static func _fade_ramp(color: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	g.colors = PackedColorArray([Color(color, 0.0), color, color, Color(color, 0.0)])
	return g

## Continuous twinkling sparkles in a box/sphere around the parent.
static func sparkles(color: Color, amount := 24, extents := Vector3(2, 1.5, 2), size := 0.22, rise := 0.4, tex: Texture2D = null) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 2.2
	p.randomness = 0.6
	p.preprocess = 2.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3.UP
	p.spread = 40.0
	p.gravity = Vector3(0, rise, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.35
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.mesh = _particle_quad(size)
	p.material_override = additive(Color.WHITE, tex if tex else star_tex(), true, 1.0)
	p.color_ramp = _fade_ramp(color)
	p.angle_min = -30.0
	p.angle_max = 30.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Slow rising soft motes (fireflies / magic dust).
static func motes(color: Color, amount := 18, radius := 3.0, height := 1.0, size := 0.18) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 4.0
	p.preprocess = 4.0
	p.randomness = 0.5
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, 0.12, 0)
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.45
	p.damping_min = 0.05
	p.damping_max = 0.2
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.mesh = _particle_quad(size)
	p.material_override = additive(Color.WHITE, soft_tex(), true, 1.0)
	p.color_ramp = _fade_ramp(color)
	p.position = Vector3(0, height, 0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Trail of glowing particles left behind a moving node (local_coords = false).
static func trail(color: Color, amount := 40, size := 0.25, life := 0.9) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, -0.3, 0)
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.4
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = c
	p.mesh = _particle_quad(size)
	p.material_override = additive(Color.WHITE, soft_tex(), true, 1.0)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([color, Color(color, 0.0)])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Rising bubbles (water).
static func bubbles(color: Color, amount := 30, radius := 3.0, size := 0.18) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.2
	p.preprocess = 1.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = radius
	p.emission_ring_inner_radius = 0.0
	p.emission_ring_height = 0.05
	p.direction = Vector3.UP
	p.spread = 20.0
	p.gravity = Vector3(0, -1.5, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	p.mesh = _particle_quad(size)
	p.material_override = additive(Color.WHITE, ring_tex(), true, 1.0)
	p.color_ramp = _fade_ramp(color)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## Gently falling things (leaves, petals) from a canopy-sized box.
static func falling(color: Color, amount := 20, extents := Vector3(4, 0.5, 4), size := 0.22) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3(1, -0.4, 0.3)
	p.spread = 60.0
	p.gravity = Vector3(0.2, -0.6, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.6
	p.angular_velocity_min = -160.0
	p.angular_velocity_max = 160.0
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	p.mesh = _particle_quad(size)
	var m := StandardMaterial3D.new()
	m.albedo_texture = soft_tex()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	p.material_override = m
	p.color_ramp = _fade_ramp(color)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## One-shot magical burst at a world position (frees itself). parent: any node in the world.
static func burst(parent: Node, pos: Vector3, color: Color, amount := 40, speed := 4.0, size := 0.3) -> void:
	if parent == null or not parent.is_inside_tree(): return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = 1.3
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, -1.5, 0)
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.mesh = _particle_quad(size)
	p.material_override = additive(Color.WHITE, star_tex(), true, 1.0)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	g.colors = PackedColorArray([Color.WHITE, color, Color(color, 0.0)])
	p.color_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	# brief flash of light
	var l := omni(color, 3.0, 7.0)
	parent.add_child(l)
	l.global_position = pos + Vector3(0, 0.8, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)
	parent.get_tree().create_timer(p.lifetime + 0.3).timeout.connect(p.queue_free)

## Tall soft column of light that marks an event from far away.
static func beacon(color: Color, height := 26.0, width := 2.2) -> Node3D:
	var root := Node3D.new()
	root.name = "Beacon"
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	# vertical fade multiplies in via a second gradient baked into an image
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		var fy := 1.0 - float(y) / 63.0      # 1 at bottom, 0 at top
		var vy := pow(fy, 1.6)
		for x in 64:
			var fx := float(x) / 63.0
			var hx := 1.0 - absf(fx - 0.5) * 2.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(hx * hx * vy, 0.0, 1.0)))
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color(color.r, color.g, color.b, 0.55)
	var q := QuadMesh.new()
	q.size = Vector2(width, height)
	var col := mi(q, m, Vector3(0, height * 0.5, 0), false)
	col.name = "Column"
	root.add_child(col)
	var sp := sparkles(color, 26, Vector3(width * 0.35, height * 0.35, width * 0.35), 0.35, 1.2)
	sp.position = Vector3(0, height * 0.35, 0)
	root.add_child(sp)
	return root

# ============================================================== models
static func model(path: String) -> Node3D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = _scenes.get(path)
	if ps == null:
		ps = load(path) as PackedScene
		if ps == null: return null
		_scenes[path] = ps
	var n := ps.instantiate()
	if n is Node3D:
		return n
	n.free()
	return null

## First model that loads from a list of paths, styled with Look-dev if available.
static func model_any(paths: Array, preset := "default") -> Node3D:
	for p in paths:
		var n := model(p)
		if n:
			stylise(n, preset)
			return n
	return null

static func stylise(n: Node, preset := "default") -> void:
	if ResourceLoader.exists(LOOKDEV_PATH):
		var ld = load(LOOKDEV_PATH)
		if ld and ld.has_method("apply"):
			ld.apply(n, preset)

## Adds an emissive overlay to every mesh under n (tint/glow an existing model).
static func overlay(n: Node, color: Color, energy := 0.6, alpha := 0.35) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, alpha)
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is MeshInstance3D:
			(c as MeshInstance3D).material_overlay = m
		for k in c.get_children():
			stack.push_back(k)

## Combined local AABB of every mesh under n (n's own transform excluded).
static func aabb_of(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var stack: Array = [[n, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var node: Node = e[0]
		var xf: Transform3D = e[1]
		if node is MeshInstance3D and (node as MeshInstance3D).mesh:
			var b: AABB = xf * (node as MeshInstance3D).mesh.get_aabb()
			if first:
				out = b
				first = false
			else:
				out = out.merge(b)
		for c in node.get_children():
			if c is Node3D:
				stack.push_back([c, xf * (c as Node3D).transform])
	return out

## Scale a model so its height is h metres; returns the applied scale factor.
static func fit_height(n: Node3D, h: float) -> float:
	var b := aabb_of(n)
	if b.size.y <= 0.001: return 1.0
	var k := h / b.size.y
	n.scale = Vector3.ONE * k
	return k

## Glowing (unshaded) bits shouldn't cast shadows: a lantern or wisp casting a dark blob looks wrong.
static func unshadow_glow(n: Node) -> void:
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is GeometryInstance3D:
			var g := c as GeometryInstance3D
			var m := g.material_override
			if c is CPUParticles3D or c is Label3D or (m is StandardMaterial3D and (m as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED):
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in c.get_children():
			stack.push_back(k)

static func set_shadows(n: Node, on: bool) -> void:
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is GeometryInstance3D:
			(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in c.get_children():
			stack.push_back(k)

## World-space Label3D title that floats above an event.
static func title_label(text: String, color := Color("fff3c9"), size := 46) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.pixel_size = 0.011
	l.font_size = size
	l.outline_size = 12
	l.modulate = color
	l.outline_modulate = Color(0.3, 0.17, 0.08, 0.85)
	l.no_depth_test = false
	l.double_sided = true
	var fp := "res://src/ui/fonts/fredoka-latin-600-normal.woff2"
	if ResourceLoader.exists(fp):
		l.font = load(fp)
	return l

# ============================================================== other teams (all optional)
const STORY_PATH := "res://src/story/story.gd"
const AUDIO_PATH := "res://src/audio/audio.gd"

static func part(part_name: String) -> Node:
	var t := tree()
	return t.root.get_node_or_null("/root/Main/WorldRoot/" + part_name) if t else null

## Narrative's flavour for an event: {name, announce, description, end, tips, npc_lines...} or {}.
static func flavour(event_id: String) -> Dictionary:
	if not ResourceLoader.exists(STORY_PATH): return {}
	var s = load(STORY_PATH)
	if s and s.has_method("event_flavour"):
		var d = s.event_flavour(event_id)
		if d is Dictionary: return d
	return {}

## Audio team sound by name; returns false if unavailable (caller falls back to our synth).
static func audio(sound: String, pos = null, volume_db := 0.0, pitch := 1.0) -> bool:
	if not ResourceLoader.exists(AUDIO_PATH): return false
	var a = load(AUDIO_PATH)
	if a == null or not a.has_method("play"): return false
	if a.has_method("has_sound") and not a.has_sound(sound): return false
	a.play(sound, pos, volume_db, pitch)
	return true

static func stinger(sound: String, volume_db := 0.0) -> bool:
	if not ResourceLoader.exists(AUDIO_PATH): return false
	var a = load(AUDIO_PATH)
	if a == null or not a.has_method("stinger"): return false
	if a.has_method("has_sound") and not a.has_sound(sound): return false
	a.stinger(sound, volume_db)
	return true

static func music(track: String) -> void:
	if not ResourceLoader.exists(AUDIO_PATH): return
	var a = load(AUDIO_PATH)
	if a and a.has_method("music"):
		var bank_path := "res://src/audio/sound_bank.gd"
		if ResourceLoader.exists(bank_path):
			var bank = load(bank_path)
			var tracks = bank.get("MUSIC") if bank else null
			if tracks is Dictionary and not tracks.has(track): return
		a.music(track)

static func music_auto() -> void:
	if not ResourceLoader.exists(AUDIO_PATH): return
	var a = load(AUDIO_PATH)
	if a and a.has_method("music_auto"): a.music_auto()

## NPC team: send villagers to an event (host only; no-op without NPCs).
static func gather_villagers(place, ids: Array, hours: float, activity := "cheer") -> void:
	var n := part("NPCs")
	if n and n.has_method("gather") and Net.is_host():
		n.gather(place, ids, hours, activity)

static func release_villagers(ids: Array) -> void:
	var n := part("NPCs")
	if n and n.has_method("release") and Net.is_host():
		n.release(ids)

static func villager_say(npc_id: String, text: String) -> void:
	var n := part("NPCs")
	if n and n.has_method("say"):
		n.say(npc_id, text)

static func villager(npc_id: String) -> Node3D:
	var n := part("NPCs")
	if n and n.has_method("get_npc"):
		return n.get_npc(npc_id)
	return null

# ============================================================== audio
static func sfx(sound: String, pos = null, volume_db := 0.0, pitch := 1.0) -> void:
	if not ResourceLoader.exists(SFX_PATH): return
	var s = load(SFX_PATH)
	if s and s.has_method("play"):
		s.play(sound, pos, volume_db, pitch)

static func _bus() -> String:
	for b in ["SFX", "Sfx", "Effects"]:
		if AudioServer.get_bus_index(b) >= 0:
			return b
	return "Master"

## Plays one of our own synthesised streams ("chime", "chime_end", "meow", "whoosh", "twinkle",
## "thud", "pop", "purr"). Positional when pos is a Vector3.
static func play(stream_name: String, pos = null, volume_db := 0.0, pitch := 1.0) -> void:
	var t := tree()
	if t == null: return
	var st := stream(stream_name)
	if st == null: return
	var host: Node = t.root.get_node_or_null("/root/Main/WorldRoot/Events")
	if host == null: host = t.root
	if pos is Vector3:
		var p := AudioStreamPlayer3D.new()
		p.stream = st
		p.bus = _bus()
		p.unit_size = 8.0
		p.max_distance = 70.0
		p.volume_db = volume_db
		p.pitch_scale = pitch
		host.add_child(p)
		p.global_position = pos
		p.play()
		p.finished.connect(p.queue_free)
	else:
		var p2 := AudioStreamPlayer.new()
		p2.stream = st
		p2.bus = _bus()
		p2.volume_db = volume_db
		p2.pitch_scale = pitch
		host.add_child(p2)
		p2.play()
		p2.finished.connect(p2.queue_free)

static func stream(stream_name: String) -> AudioStreamWAV:
	if _streams.has(stream_name): return _streams[stream_name]
	var data := PackedFloat32Array()
	match stream_name:
		"chime": data = _chime([0, 4, 7, 12], 0.11, 1.6)          # bright major arpeggio
		"chime_end": data = _chime([12, 7, 4, 0], 0.13, 1.4)
		"twinkle": data = _chime([19, 24, 28], 0.05, 0.8, 0.35)
		"meow": data = _meow()
		"bark": data = _bark()
		"purr": data = _purr()
		"whoosh": data = _whoosh(0.9, false)
		"fall": data = _whoosh(1.4, true)
		"thud": data = _thud()
		"pop": data = _pop()
		_: return null
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	st.data = bytes
	_streams[stream_name] = st
	return st

## Soft bell arpeggio: each note = fundamental + inharmonic partials, exponential decay.
static func _chime(semis: Array, gap: float, tail: float, gain := 0.5) -> PackedFloat32Array:
	var base := 659.25   # E5
	var total := int((gap * semis.size() + tail) * RATE)
	var out := PackedFloat32Array()
	out.resize(total)
	for n in semis.size():
		var f := base * pow(2.0, float(semis[n]) / 12.0)
		var start := int(n * gap * RATE)
		var length := int(tail * RATE)
		for i in length:
			var idx := start + i
			if idx >= total: break
			var t := float(i) / RATE
			var env := exp(-t * 3.2) * minf(1.0, t * 400.0)
			var s := sin(TAU * f * t) * 0.6 + sin(TAU * f * 2.0 * t) * 0.22 * exp(-t * 6.0) + sin(TAU * f * 2.76 * t) * 0.12 * exp(-t * 9.0)
			out[idx] += s * env * gain * 0.55
	return out

static func _meow() -> PackedFloat32Array:
	var dur := 0.55
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		# rising then falling pitch "mi-aow"
		var f := 520.0 + 380.0 * sin(PI * minf(t * 1.4, 1.0)) - 140.0 * t
		ph += TAU * f / RATE
		var env := sin(PI * t) * (0.6 + 0.4 * sin(PI * t))
		# vowel-ish formant: mix harmonics weighted by a moving formant
		var form := 0.5 + 0.5 * sin(PI * t)
		var s := sin(ph) * 0.55 + sin(ph * 2.0) * (0.35 * form) + sin(ph * 3.0) * 0.18 * (1.0 - form)
		out[i] = s * env * 0.42
	return out

## Two soft, friendly "boof"s (pitched up a little so it reads as a small happy dog).
static func _bark() -> PackedFloat32Array:
	var one := 0.16
	var gap := 0.11
	var n := int((one * 2.0 + gap) * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for b in 2:
		var start := int(b * (one + gap) * RATE)
		var ph := 0.0
		for i in int(one * RATE):
			var t := float(i) / (one * RATE)
			var f := lerpf(720.0, 380.0, t) * (1.0 if b == 0 else 0.92)
			ph += TAU * f / RATE
			var env := minf(1.0, t * 25.0) * pow(1.0 - t, 1.6)
			var s := sin(ph) * 0.5 + sin(ph * 2.0) * 0.3 + sin(ph * 3.0) * 0.12 + rng.randf_range(-1, 1) * 0.12
			out[start + i] = s * env * 0.55
	return out

static func _purr() -> PackedFloat32Array:
	var dur := 1.2
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		lp = lerpf(lp, rng.randf_range(-1, 1), 0.08)
		var am := 0.5 + 0.5 * sin(TAU * 24.0 * t)
		var env := minf(1.0, t * 6.0) * minf(1.0, (dur - t) * 4.0)
		out[i] = (lp * 0.8 + sin(TAU * 60.0 * t) * 0.3) * am * env * 0.35
	return out

static func _whoosh(dur: float, falling: bool) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		var cut := lerpf(0.02, 0.3, t) if not falling else lerpf(0.35, 0.04, t)
		lp = lerpf(lp, rng.randf_range(-1, 1), cut)
		var f := lerpf(1800.0, 500.0, t) if falling else 900.0
		ph += TAU * f / RATE
		var env := sin(PI * t) * (1.0 - t * 0.3)
		out[i] = (lp * 0.7 + (sin(ph) * 0.15 if falling else 0.0)) * env * 0.5
	return out

static func _thud() -> PackedFloat32Array:
	var dur := 0.7
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 90.0 * exp(-t * 4.0) + 40.0
		ph += TAU * f / RATE
		out[i] = (sin(ph) * 0.8 + rng.randf_range(-1, 1) * 0.25 * exp(-t * 30.0)) * exp(-t * 6.0) * 0.7
	# shimmering tail (the star's sparkle)
	var tw := _chime([24, 31], 0.04, 0.6, 0.18)
	for i in mini(tw.size(), n):
		out[i] += tw[i]
	return out

static func _pop() -> PackedFloat32Array:
	var dur := 0.25
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 400.0 + 900.0 * exp(-t * 30.0)
		ph += TAU * f / RATE
		out[i] = sin(ph) * exp(-t * 18.0) * 0.5
	return out
