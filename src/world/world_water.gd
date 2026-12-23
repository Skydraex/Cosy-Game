class_name WorldWater
extends Node3D
## Lake, river and pond water (Water specialist). One flat surface at Layout.WATER_Y.
##
## LOOK: the surface mesh carries no per-vertex data and never moves, so no tessellation can show.
## Depth and river flow come from a world-space "water map" texture (1 m texels, read with a smooth
## bicubic filter), ripples from two seamless noise textures. See shaders/water.gdshader.
##
## GAMEPLAY API (also forwarded by World): is_in_water, depth_at, surface_height_at, is_deep,
## nearest_standable_shore_point, set_disturbance / clear_disturbance (swimmer ripples), set_rain.
## SWIM VFX: attach_swim_fx(character) -> WaterSwimFx (wake rings + splash), splash_at(parent, pos, strength).
## FOUNTAIN: dress_fountain(water_node) swaps a fountain's water meshes to shaders/fountain_water.gdshader.
## Find this node with  get_tree().get_first_node_in_group("water").

const WATER_SHADER := preload("res://src/world/shaders/water.gdshader")
const SwimFx := preload("res://src/world/water_swim_fx.gd")      # class WaterSwimFx (preloaded so it works before a re-import)
const STEP := 4.0
## Deeper than this (metres of water over the bed) a standing player's chest is under: swim, do not wade.
const WADE_DEPTH := 0.9
## Ground counts as a standable shore when it is this far above the surface and no steeper than SHORE_MAX_SLOPE.
const SHORE_CLEARANCE := 0.12
const SHORE_MAX_SLOPE_Y := 0.80        # terrain normal.y (about 37 degrees)
const MAX_DISTURB := 4

var material: ShaderMaterial
var gen: TerrainGen
var _disturb := PackedVector4Array()
var _rain := 0.0

func build(p_gen: TerrainGen) -> void:
	name = "Water"
	gen = p_gen
	add_to_group("water")
	material = ShaderMaterial.new()
	material.shader = WATER_SHADER
	material.render_priority = -20          # before other transparent things (pool rings, rain rings, particles)
	material.set_shader_parameter("water_map", _bake_water_map())
	material.set_shader_parameter("map_origin", Vector2(-TerrainGen.EXTENT - TerrainGen.CELL * 0.5, -TerrainGen.EXTENT - TerrainGen.CELL * 0.5))
	material.set_shader_parameter("map_size", TerrainGen.N * TerrainGen.CELL)
	material.set_shader_parameter("map_texel", 1.0 / TerrainGen.N)
	material.set_shader_parameter("ripple_normal", _ripple_normal_tex())
	material.set_shader_parameter("pattern_tex", _pattern_tex())
	material.set_shader_parameter("falls_pos", Vector2(WorldFeatures.FALLS.x + 1.4, WorldFeatures.FALLS.z))
	# Depth-buffer extras (foam hugging posts and rocks, refraction masking) on every renderer that has them.
	material.set_shader_parameter("use_depth", not OS.get_cmdline_user_args().has("--water-no-depth"))
	_disturb.resize(MAX_DISTURB)
	material.set_shader_parameter("disturb", _disturb)
	# bounds: lake + river corridor, then each pond
	_build_area(Vector2(-400, 120), Vector2(448, 448))     # SPEC v31 (World): lake + river on the 800 m map
	# SPEC v33 (World): stream channels get water too (one box per stream)
	for st in WorldFeatures.STREAMS:
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for q in st:
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
			hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
		_build_area((lo - Vector2(8, 8)).snapped(Vector2(STEP, STEP)), (hi + Vector2(8, 8)).snapped(Vector2(STEP, STEP)))
	for pd in WorldFeatures.all_ponds():
		var c: Vector2 = pd[0]
		var r: float = pd[1] * 1.4 + 4.0
		_build_area((c - Vector2(r, r)).snapped(Vector2(STEP, STEP)), (c + Vector2(r, r)).snapped(Vector2(STEP, STEP)))
	_build_falls_mist()

# ------------------------------------------------------------------------------------------ mesh
func _build_area(lo: Vector2, hi: Vector2) -> void:
	var nx := int((hi.x - lo.x) / STEP)
	var nz := int((hi.y - lo.y) / STEP)
	var cs := 24
	for cz in range(0, nz, cs):
		for cx in range(0, nx, cs):
			_build_chunk(lo, cx, cz, mini(cs, nx - cx), mini(cs, nz - cz))

func _cell_wet(x0: float, z0: float) -> bool:
	# include the cell if any sample inside it is under (or within a hand of) the surface
	var y := Layout.WATER_Y + 0.08
	var n := int(STEP)
	for j in n + 1:
		for i in n + 1:
			if gen.height_at(x0 + i, z0 + j) < y:
				return true
	return false

func _build_chunk(lo: Vector2, cx: int, cz: int, w: int, d: int) -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var vmap := {}
	var y := Layout.WATER_Y
	for z in d:
		for x in w:
			if not _cell_wet(lo.x + (cx + x) * STEP, lo.y + (cz + z) * STEP):
				continue
			var ids := []
			for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var key := Vector2i(cx + x + o.x, cz + z + o.y)
				if not vmap.has(key):
					vmap[key] = verts.size()
					verts.append(Vector3(lo.x + key.x * STEP, y, lo.y + key.y * STEP))
					norms.append(Vector3.UP)
				ids.append(vmap[key])
			idx.append_array([ids[0], ids[1], ids[2], ids[0], ids[2], ids[3]])
	if idx.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# ------------------------------------------------------------------------------------------ textures
## R = water depth over the bed in metres (negative on dry land, clamped), G/B = river flow direction * strength.
func _bake_water_map() -> ImageTexture:
	var n := TerrainGen.N
	var data := PackedFloat32Array()
	data.resize(n * n * 4)
	var lake_c := Vector2(Layout.LAKE.center.x, Layout.LAKE.center.z)
	var lake_r: float = Layout.LAKE.radius
	var i := 0
	for iz in n:
		var pz := -TerrainGen.EXTENT + iz * TerrainGen.CELL
		for ix in n:
			var depth := clampf(Layout.WATER_Y - gen.heights[iz * n + ix], -1.5, 6.0)
			data[i] = depth
			if depth > -0.6:
				var px := -TerrainGen.EXTENT + ix * TerrainGen.CELL
				if Vector2(px, pz).distance_to(lake_c) > lake_r * 0.75 and gen.water_sd_at(px, pz) < 3.0:
					var fl := gen.flow_at(px, pz)
					data[i + 1] = fl.x
					data[i + 2] = fl.y
			data[i + 3] = 1.0
			i += 4
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RGBAF, data.to_byte_array())
	img.convert(Image.FORMAT_RGBAH)
	return ImageTexture.create_from_image(img)

static func _ripple_normal_tex() -> NoiseTexture2D:
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.seed = 4107
	nz.frequency = 0.012
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = 2
	nz.fractal_gain = 0.35
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.seamless_blend_skirt = 0.25
	t.as_normal_map = true
	t.bump_strength = 5.0
	t.generate_mipmaps = true
	t.noise = nz
	return t

## R = soft cell pattern (caustic web and foam lace), seamless.
static func _pattern_tex() -> NoiseTexture2D:
	var nz := FastNoiseLite.new()
	nz.noise_type = FastNoiseLite.TYPE_CELLULAR
	nz.seed = 911
	nz.frequency = 0.03
	nz.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	nz.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	nz.cellular_jitter = 0.9
	nz.fractal_type = FastNoiseLite.FRACTAL_NONE
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.seamless_blend_skirt = 0.2
	t.generate_mipmaps = true
	t.normalize = true
	t.noise = nz
	return t

# ------------------------------------------------------------------------------------------ waterfall mist
## Soft drifting mist and a ring of spray where the falls meet the lake (GPU particles, no script work per frame).
func _build_falls_mist() -> void:
	var base := Vector3(WorldFeatures.FALLS.x + 1.3, Layout.WATER_Y + 0.1, WorldFeatures.FALLS.z)
	var puff := _soft_puff_tex()
	# slow rolling mist
	var mist := GPUParticles3D.new()
	mist.name = "FallsMist"
	mist.amount = 26
	mist.lifetime = 4.5
	mist.preprocess = 4.0
	mist.position = base
	mist.visibility_aabb = AABB(Vector3(-12, -2, -12), Vector3(26, 14, 24))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.8, 0.15, 3.2)
	pm.direction = Vector3(0.7, 1.0, 0.0)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 1.0
	pm.gravity = Vector3(0.12, 0.1, 0.0)
	pm.damping_min = 0.2
	pm.damping_max = 0.5
	pm.scale_min = 2.6
	pm.scale_max = 5.0
	pm.angle_min = 0.0
	pm.angle_max = 360.0
	pm.scale_curve = _curve_tex([0.45, 1.0, 1.35])
	pm.color_ramp = _ramp([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.0)])
	mist.process_material = pm
	mist.draw_pass_1 = _puff_quad(puff, 1.0)
	add_child(mist)
	# lively spray thrown up at the foot
	var spray := GPUParticles3D.new()
	spray.name = "FallsSpray"
	spray.amount = 46
	spray.lifetime = 1.1
	spray.preprocess = 1.0
	spray.position = base + Vector3(-0.2, 0.0, 0.0)
	spray.visibility_aabb = AABB(Vector3(-6, -1, -8), Vector3(12, 6, 16))
	var sm := ParticleProcessMaterial.new()
	sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sm.emission_box_extents = Vector3(0.5, 0.05, 3.0)
	sm.direction = Vector3(0.5, 1.0, 0.0)
	sm.spread = 50.0
	sm.initial_velocity_min = 1.2
	sm.initial_velocity_max = 2.8
	sm.gravity = Vector3(0, -4.2, 0)
	sm.scale_min = 0.5
	sm.scale_max = 1.1
	sm.angle_min = 0.0
	sm.angle_max = 360.0
	sm.color_ramp = _ramp([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.0)])
	spray.process_material = sm
	spray.draw_pass_1 = _puff_quad(puff, 0.7)
	add_child(spray)
	# falling spray down both sides of the sheet: hides the straight ribbon edge behind loose drifting water
	var top_y := WorldFeatures.CLIFF_TOP + 0.3
	var h := top_y - Layout.WATER_Y
	for sgn: float in [-1.0, 1.0]:
		var side := GPUParticles3D.new()
		side.name = "FallsSideSpray"
		side.amount = 48
		side.lifetime = 1.5
		side.preprocess = 1.5
		side.position = Vector3(WorldFeatures.FALLS.x + 0.25, Layout.WATER_Y + h * 0.56, WorldFeatures.FALLS.z + sgn * 3.25)
		side.visibility_aabb = AABB(Vector3(-5, -h, -4), Vector3(10, h * 2.0, 8))
		var dm := ParticleProcessMaterial.new()
		dm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		dm.emission_box_extents = Vector3(0.7, h * 0.44, 0.45)
		dm.direction = Vector3(0.25, -1.0, sgn * 0.12)
		dm.spread = 10.0
		dm.initial_velocity_min = 2.2
		dm.initial_velocity_max = 4.4
		dm.gravity = Vector3(0, -3.0, 0)
		dm.scale_min = 0.9
		dm.scale_max = 2.2
		dm.angle_min = 0.0
		dm.angle_max = 360.0
		dm.scale_curve = _curve_tex([0.6, 1.0, 1.3])
		dm.color_ramp = _ramp([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.20), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.0)])
		side.process_material = dm
		side.draw_pass_1 = _puff_quad(puff, 0.9)
		add_child(side)

static func _puff_quad(tex: Texture2D, size: float) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.93, 0.98, 0.98)
	m.albedo_texture = tex
	m.proximity_fade_enabled = false
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	return q

static func _soft_puff_tex() -> ImageTexture:
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var d := Vector2(x + 0.5 - s * 0.5, y + 0.5 - s * 0.5).length() / (s * 0.5)
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 1.8)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

static func _ramp(cols: Array) -> GradientTexture1D:
	var g := Gradient.new()
	var offs := PackedFloat32Array()
	var cs := PackedColorArray()
	for i in cols.size():
		offs.append(float(i) / (cols.size() - 1))
		cs.append(cols[i])
	g.offsets = offs
	g.colors = cs
	var t := GradientTexture1D.new()
	t.gradient = g
	return t

static func _curve_tex(vals: Array) -> CurveTexture:
	var c := Curve.new()
	c.max_value = 2.0
	for i in vals.size():
		c.add_point(Vector2(float(i) / (vals.size() - 1), vals[i]))
	var t := CurveTexture.new()
	t.curve = c
	return t

# ------------------------------------------------------------------------------------------ look hooks
func set_look(sky_tint: Color, night: float) -> void:
	material.set_shader_parameter("sky_tint", Vector3(sky_tint.r, sky_tint.g, sky_tint.b))
	material.set_shader_parameter("night", night)
	for fm: ShaderMaterial in _fountain_mats:
		fm.set_shader_parameter("night", night)
		fm.set_shader_parameter("sky_color", Color(sky_tint.r, sky_tint.g, sky_tint.b, 1.0))

## Weather hook: 0 (dry) .. 1 (downpour). Adds rain rings and a slightly livelier surface. Call when the weather changes.
func set_rain(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if absf(amount - _rain) < 0.01:
		return
	_rain = amount
	material.set_shader_parameter("rain", amount)

## Soft ripple rings around something in the water (a swimmer, a wading player, a boat). slot 0..3.
## strength 0..1 (0.4 wading, 1.0 swimming fast). Call only while it moves; clear_disturbance when it leaves.
func set_disturbance(slot: int, pos: Vector3, strength: float) -> void:
	if slot < 0 or slot >= MAX_DISTURB:
		return
	_disturb[slot] = Vector4(pos.x, pos.z, clampf(strength, 0.0, 1.0), 0.0)
	material.set_shader_parameter("disturb", _disturb)

func clear_disturbance(slot: int) -> void:
	set_disturbance(slot, Vector3.ZERO, 0.0)

# ------------------------------------------------------------------------------------------ gameplay queries
## Height of the water surface at (x, z). All lake/river/pond water shares one level today; use this, not the constant,
## so swimming keeps working if a water body ever gets its own level.
func surface_height_at(_x: float, _z: float) -> float:
	return Layout.WATER_Y

## Metres of water above the bed at (x, z); 0 on dry land.
func depth_at(x: float, z: float) -> float:
	if absf(x) >= TerrainGen.EXTENT or absf(z) >= TerrainGen.EXTENT:
		return 0.0
	return maxf(Layout.WATER_Y - gen.height_at(x, z), 0.0)

## True when the point is over water and at or below the surface (feet wet). margin lifts the test a little above the surface.
func is_in_water(pos: Vector3, margin: float = 0.05) -> bool:
	return depth_at(pos.x, pos.z) > 0.0 and pos.y < Layout.WATER_Y + margin

## True where the water is too deep to stand in (swim, or rescue while swimming is not in).
func is_deep(x: float, z: float, limit: float = WADE_DEPTH) -> bool:
	return depth_at(x, z) > limit

## How far under the surface a point is (0 when above it or over dry land). For "head under water" checks pass the head position.
func submersion(pos: Vector3) -> float:
	if depth_at(pos.x, pos.z) <= 0.0:
		return 0.0
	return maxf(Layout.WATER_Y - pos.y, 0.0)

## True if a character can stand at (x, z): dry (max_depth = 0) or at most max_depth of water, inside the play area, not too steep.
func is_standable(x: float, z: float, max_depth: float = 0.0) -> bool:
	if absf(x) > Layout.WORLD_HALF - 6.0 or absf(z) > Layout.WORLD_HALF - 6.0:
		return false
	var h := gen.height_at(x, z)
	if max_depth <= 0.0:
		if h < Layout.WATER_Y + SHORE_CLEARANCE:
			return false
	elif h < Layout.WATER_Y - max_depth:
		return false
	return gen.normal_at(x, z).y >= SHORE_MAX_SLOPE_Y

## Nearest place a character can stand, searching outwards from pos (rings, 0.5 m apart, up to max_radius).
## max_depth = 0 gives dry ground a short step inland from the waterline; pass e.g. 0.4 to accept wading-depth shallows.
## The y of the result is the ground height. If nothing is found (should not happen) returns Layout.SPAWN on the ground.
## `ok` (optional Callable(Vector3) -> bool) lets the caller reject points, e.g. a physics overlap test for rocks or the pier.
func nearest_standable_shore_point(pos: Vector3, max_depth: float = 0.0, max_radius: float = 120.0, ok: Callable = Callable()) -> Vector3:
	if is_standable(pos.x, pos.z, max_depth):
		var here := Vector3(pos.x, gen.height_at(pos.x, pos.z), pos.z)
		if not ok.is_valid() or ok.call(here):
			return here
	var r := 0.5
	while r <= max_radius:
		var steps := clampi(int(TAU * r / 0.6), 12, 96)
		var a0 := r * 0.37                                   # stagger the rings so no direction is favoured
		for s in steps:
			var a := a0 + TAU * s / steps
			var dir := Vector2(cos(a), sin(a))
			var q := Vector2(pos.x, pos.z) + dir * r
			if not is_standable(q.x, q.y, max_depth):
				continue
			# step a little further from the water so the player does not land on the very edge
			var best := q
			if max_depth <= 0.0:
				for k in [1.2, 0.6]:
					var q2: Vector2 = q + dir * k
					if is_standable(q2.x, q2.y, 0.0) and gen.height_at(q2.x, q2.y) < Layout.WATER_Y + 2.5:
						best = q2
						break
			var out := Vector3(best.x, gen.height_at(best.x, best.y), best.y)
			if ok.is_valid() and not ok.call(out):
				continue
			return out
		r += 0.5
	return Vector3(Layout.SPAWN.x, gen.height_at(Layout.SPAWN.x, Layout.SPAWN.z), Layout.SPAWN.z)

## Alias kept for older notes.
func nearest_shore_point(pos: Vector3) -> Vector3:
	return nearest_standable_shore_point(pos)

# ------------------------------------------------------------------------------------------ swim VFX
## Give a character its water VFX (wake rings, idle rings, splash). Returns the node; see water_swim_fx.gd for the calls.
static func attach_swim_fx(character: Node3D) -> Node3D:
	var old := character.get_node_or_null("WaterSwimFx") as Node3D
	if old:
		return old
	var fx: Node3D = SwimFx.new()
	fx.name = "WaterSwimFx"
	character.add_child(fx)
	return fx

## One-shot splash: droplets thrown up plus two widening rings on the surface. Frees itself. strength 0..1.
static func splash_at(parent: Node, pos: Vector3, strength: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	strength = clampf(strength, 0.1, 1.0)
	var root := Node3D.new()
	root.name = "WaterSplash"
	root.top_level = true
	parent.add_child(root)
	root.global_position = pos
	var drops := GPUParticles3D.new()
	drops.amount = int(10 + 22 * strength)
	drops.lifetime = 0.75
	drops.one_shot = true
	drops.explosiveness = 0.92
	drops.local_coords = false
	drops.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	pm.direction = Vector3.UP
	pm.spread = 42.0
	pm.initial_velocity_min = 1.6 + 1.4 * strength
	pm.initial_velocity_max = 2.6 + 2.8 * strength
	pm.gravity = Vector3(0, -9.0, 0)
	pm.scale_min = 0.16
	pm.scale_max = 0.42
	pm.color_ramp = _ramp([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.0)])
	drops.process_material = pm
	drops.draw_pass_1 = _puff_quad(_soft_puff_tex(), 0.5)
	root.add_child(drops)
	var rings := GPUParticles3D.new()
	rings.amount = 2
	rings.lifetime = 1.3
	rings.one_shot = true
	rings.explosiveness = 0.55
	rings.local_coords = false
	rings.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 4, 12))
	var rp := ShaderMaterial.new()
	rp.shader = SwimFx.RING_PROCESS
	rp.set_shader_parameter("water_y", pos.y)
	rp.set_shader_parameter("start_size", 0.5)
	rp.set_shader_parameter("end_size", 2.2 + 2.2 * strength)
	rings.process_material = rp
	var q := PlaneMesh.new()
	q.size = Vector2(1, 1)
	var dm := ShaderMaterial.new()
	dm.shader = SwimFx.RING_SHADER
	dm.set_shader_parameter("strength", 0.9)
	dm.render_priority = -10
	q.material = dm
	rings.draw_pass_1 = q
	root.add_child(rings)
	drops.emitting = true
	rings.emitting = true
	parent.get_tree().create_timer(2.2).timeout.connect(root.queue_free)

# ------------------------------------------------------------------------------------------ fountain
const FOUNTAIN_SHADER := preload("res://src/world/shaders/fountain_water.gdshader")
static var _fountain_mats: Array[ShaderMaterial] = []

## Swap every water surface under a fountain's "Water" node to the fountain shader: clear basin water you can see the floor
## through, rings where the streams land, translucent falling sheets. Foam meshes (material name with "foam") are left alone.
## Safe to call with null. Returns how many surfaces were dressed.
static func dress_fountain(water_node: Node3D, basin_cover: bool = true) -> int:
	if water_node == null:
		return 0
	var n := 0
	_fountain_mats = _fountain_mats.filter(func(x): return x != null)
	var nrm := _ripple_normal_tex()
	var pat := _pattern_tex()
	var todo: Array = [water_node]
	todo.append_array(water_node.find_children("*", "MeshInstance3D", true, false))
	for node in todo:
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var src := mi.get_active_material(si)
			var base := mi.mesh.surface_get_material(si)
			var mname := (String(base.resource_name) if base else "").to_lower()
			if src is ShaderMaterial and (src as ShaderMaterial).shader == FOUNTAIN_SHADER:
				continue
			var is_water := "water" in mname
			if not is_water and src is ShaderMaterial and (src as ShaderMaterial).shader and "water" in (src as ShaderMaterial).shader.resource_path:
				is_water = true
			if not is_water or "foam" in mname:
				continue
			var m := ShaderMaterial.new()
			m.shader = FOUNTAIN_SHADER
			var aabb := mi.mesh.get_aabb()
			m.set_shader_parameter("radius", maxf(aabb.size.x, aabb.size.z) * 0.5)
			m.set_shader_parameter("ripple_normal", nrm)
			m.set_shader_parameter("pattern_tex", pat)
			m.render_priority = -5
			mi.set_surface_override_material(si, m)
			_fountain_mats.append(m)
			n += 1
			# The grand fountain's basin wall is a solid cylinder whose top cap (y 0.5) sits ABOVE the basin water disc
			# (y 0.44), so the basin read as dry stone. Until the model is fixed, lay a water surface just over that cap.
			if basin_cover and mi.get_node_or_null("BasinSurface") == null and ("water" in mname and not "fall" in mname or si == 0):
				var sa := _surface_aabb(mi.mesh, si)
				if sa.size.x > 3.0:
					var disc := MeshInstance3D.new()
					disc.name = "BasinSurface"
					var cm := CylinderMesh.new()
					cm.top_radius = sa.size.x * 0.5 - 0.02
					cm.bottom_radius = cm.top_radius
					cm.height = 0.004
					cm.radial_segments = 56
					cm.rings = 1
					cm.cap_bottom = false
					disc.mesh = cm
					disc.position = Vector3(sa.get_center().x, sa.position.y + 0.078, sa.get_center().z)
					disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					var bm := m.duplicate() as ShaderMaterial
					bm.set_shader_parameter("radius", cm.top_radius)
					disc.material_override = bm
					mi.add_child(disc)
					_fountain_mats.append(bm)
	if OS.get_cmdline_user_args().has("--water-debug"):
		print("[water] dress_fountain: ", n, " surfaces on ", water_node.get_path())
	return n

static func _surface_aabb(mesh: Mesh, si: int) -> AABB:
	var arr := mesh.surface_get_arrays(si)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if verts.is_empty():
		return AABB()
	var bb := AABB(verts[0], Vector3.ZERO)
	for v in verts:
		bb = bb.expand(v)
	return bb
