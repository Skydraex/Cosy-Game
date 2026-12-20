class_name WeatherFx
extends Node3D
## All weather visuals that follow the camera: GPU rain streaks, ground splashes, water ripples, drifting
## fog banks, wind-gust leaves, the rainbow arc, sunbeams and distant lightning bolts. Driven by
## WeatherManager every frame. (World owns the player's night light; the manager boosts it.)

const RAIN_PROCESS := preload("res://src/weather/shaders/rain_process.gdshader")
const RAIN_DRAW := preload("res://src/weather/shaders/rain_draw.gdshader")
const SPLASH_PROCESS := preload("res://src/weather/shaders/splash_process.gdshader")
const SPLASH_DRAW := preload("res://src/weather/shaders/splash_draw.gdshader")
const RIPPLE_DRAW := preload("res://src/weather/shaders/ripple_draw.gdshader")
const FOG_PROCESS := preload("res://src/weather/shaders/fog_process.gdshader")
const FOG_DRAW := preload("res://src/weather/shaders/fog_draw.gdshader")
const BEAM := preload("res://src/weather/shaders/beam.gdshader")
const RAINBOW := preload("res://src/weather/shaders/rainbow.gdshader")

const RAIN_MAX := 8000
const BEAM_COUNT := 9

var world: Node
var _hm: ImageTexture
var _rain: GPUParticles3D
var _splash: GPUParticles3D
var _ripple: GPUParticles3D
var _fog: GPUParticles3D
var _leaves: GPUParticles3D
var _rainbow: MeshInstance3D
var _rainbow_mat: ShaderMaterial
var _beams: MultiMeshInstance3D
var _beam_mat: ShaderMaterial
var _beam_seed: Array = []        # per beam [angle, dist, width, length, phase]
var _bolt: MeshInstance3D
var _bolt_mat: StandardMaterial3D
var _bolt_t := 9.0
var _collider: Node3D
var _shelter := 0.0               # 0 out in the open .. 1 under a roof
var _shelter_accum := 0.0
var _rng := RandomNumberGenerator.new()

func setup(w: Node) -> void:
	name = "WeatherFx"
	world = w
	_rng.seed = 4242
	_hm = _bake_heightmap()
	_build_rain()
	_build_fog()
	_build_leaves()
	_build_rainbow()
	_build_beams()
	_build_bolt()

# ================================================================================ build
func _bake_heightmap() -> ImageTexture:
	var gen = world.get("gen") if world else null
	var img: Image
	if gen and gen.get("heights") is PackedFloat32Array and int(gen.N) * int(gen.N) == (gen.heights as PackedFloat32Array).size():
		var n := int(gen.N)
		img = Image.create_from_data(n, n, false, Image.FORMAT_RF, (gen.heights as PackedFloat32Array).to_byte_array())
		_hm_origin = Vector2(-float(gen.EXTENT) - 0.5 * float(gen.CELL), -float(gen.EXTENT) - 0.5 * float(gen.CELL))
		_hm_size = float(n) * float(gen.CELL)
	else:
		# generic fallback: sample World.height_at on a 2 m grid
		var n2 := 225
		img = Image.create(n2, n2, false, Image.FORMAT_RF)
		for z in n2:
			for x in n2:
				var wx := -225.0 + x * 2.0 + 1.0
				var wz := -225.0 + z * 2.0 + 1.0
				var h := 0.0
				if world and world.has_method("height_at"):
					h = world.height_at(wx, wz)
				img.set_pixel(x, z, Color(h, 0, 0))
		_hm_origin = Vector2(-225, -225)
		_hm_size = 450.0
	return ImageTexture.create_from_image(img)

var _hm_origin := Vector2(-224.5, -224.5)
var _hm_size := 449.0

func _hm_params(m: ShaderMaterial) -> void:
	m.set_shader_parameter("height_map", _hm)
	m.set_shader_parameter("hm_origin", _hm_origin)
	m.set_shader_parameter("hm_size", _hm_size)
	m.set_shader_parameter("water_y", Layout.WATER_Y)

func _particles(amount: int, life: float, process: Shader, draw_mesh: Mesh, draw_shader: Shader) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.fixed_fps = 0
	p.interpolate = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-70, -50, -70), Vector3(140, 100, 140))
	p.amount_ratio = 0.0
	var pm := ShaderMaterial.new()
	pm.shader = process
	_hm_params(pm)
	p.process_material = pm
	var dm := ShaderMaterial.new()
	dm.shader = draw_shader
	(draw_mesh as PrimitiveMesh).material = dm
	p.draw_pass_1 = draw_mesh
	add_child(p)
	return p

func _build_rain() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_rain = _particles(RAIN_MAX, 1.45, RAIN_PROCESS, q, RAIN_DRAW)
	_rain.name = "Rain"
	_rain.preprocess = 1.5
	_rain.collision_base_size = 0.02
	var s := QuadMesh.new()
	s.size = Vector2(1, 1)
	_splash = _particles(900, 0.32, SPLASH_PROCESS, s, SPLASH_DRAW)
	_splash.name = "Splashes"
	(_splash.process_material as ShaderMaterial).set_shader_parameter("mode", 0)
	(_splash.process_material as ShaderMaterial).set_shader_parameter("radius", 15.0)
	(_splash.process_material as ShaderMaterial).set_shader_parameter("size", 0.32)
	var r := PlaneMesh.new()
	r.size = Vector2(1, 1)
	_ripple = _particles(700, 0.9, SPLASH_PROCESS, r, RIPPLE_DRAW)
	_ripple.name = "Ripples"
	(_ripple.process_material as ShaderMaterial).set_shader_parameter("mode", 1)
	(_ripple.process_material as ShaderMaterial).set_shader_parameter("radius", 26.0)
	(_ripple.process_material as ShaderMaterial).set_shader_parameter("size", 0.75)
	# Roofs and canopies stop the rain (Forward+; harmless where unsupported).
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		var hf := GPUParticlesCollisionHeightField3D.new()
		hf.name = "RainRoofs"
		hf.size = Vector3(56, 60, 56)
		hf.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_256
		hf.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
		hf.follow_camera_enabled = true
		add_child(hf)
		_collider = hf

func _build_fog() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_fog = _particles(70, 26.0, FOG_PROCESS, q, FOG_DRAW)
	_fog.name = "FogBanks"
	_fog.preprocess = 26.0
	_fog.visibility_aabb = AABB(Vector3(-90, -40, -90), Vector3(180, 80, 180))
	_fog.sorting_offset = -10.0

func _build_leaves() -> void:
	_leaves = GPUParticles3D.new()
	_leaves.name = "WindLeaves"
	_leaves.amount = 110
	_leaves.lifetime = 5.5
	_leaves.local_coords = false
	_leaves.amount_ratio = 0.0
	_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_leaves.visibility_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 4, 22)
	pm.spread = 25.0
	pm.initial_velocity_min = 3.5
	pm.initial_velocity_max = 7.0
	pm.gravity = Vector3(0, -0.7, 0)
	pm.angular_velocity_min = -260.0
	pm.angular_velocity_max = 260.0
	pm.damping_min = 0.2
	pm.damping_max = 0.6
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	pm.color_initial_ramp = _ramp([Color(0.98, 0.66, 0.25), Color(0.62, 0.8, 0.32), Color(0.95, 0.45, 0.25), Color(0.86, 0.78, 0.3)])
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	_leaves.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.26, 0.26)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _leaf_texture()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.backlight_enabled = true
	m.backlight = Color(0.5, 0.4, 0.2)
	q.material = m
	_leaves.draw_pass_1 = q
	add_child(_leaves)

func _build_rainbow() -> void:
	# unit arc in the local XY plane: angle 0..PI, band radius 0.86..1.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 96
	var r_in := 0.86
	for i in seg:
		var a0 := PI * float(i) / seg
		var a1 := PI * float(i + 1) / seg
		var u0 := float(i) / seg
		var u1 := float(i + 1) / seg
		var p00 := Vector3(cos(a0) * r_in, sin(a0) * r_in, 0)
		var p01 := Vector3(cos(a0), sin(a0), 0)
		var p10 := Vector3(cos(a1) * r_in, sin(a1) * r_in, 0)
		var p11 := Vector3(cos(a1), sin(a1), 0)
		for v in [[p00, Vector2(u0, 0)], [p01, Vector2(u0, 1)], [p11, Vector2(u1, 1)], [p00, Vector2(u0, 0)], [p11, Vector2(u1, 1)], [p10, Vector2(u1, 0)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	_rainbow = MeshInstance3D.new()
	_rainbow.name = "Rainbow"
	_rainbow.mesh = st.commit()
	_rainbow_mat = ShaderMaterial.new()
	_rainbow_mat.shader = RAINBOW
	_rainbow.material_override = _rainbow_mat
	_rainbow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rainbow.extra_cull_margin = 50.0
	_rainbow.visible = false
	add_child(_rainbow)

func _build_beams() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = BEAM_COUNT
	_beams = MultiMeshInstance3D.new()
	_beams.name = "Sunbeams"
	_beams.multimesh = mm
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = BEAM
	_beams.material_override = _beam_mat
	_beams.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beams.extra_cull_margin = 200.0
	_beams.visible = false
	for i in BEAM_COUNT:
		_beam_seed.append([_rng.randf() * TAU, _rng.randf_range(8.0, 34.0), _rng.randf_range(2.0, 5.5), _rng.randf_range(45.0, 80.0), _rng.randf()])
		mm.set_instance_custom_data(i, Color(_beam_seed[i][4], 0, 0, 0))
	add_child(_beams)

func _build_bolt() -> void:
	_bolt = MeshInstance3D.new()
	_bolt.name = "Lightning"
	_bolt_mat = StandardMaterial3D.new()
	_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bolt_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bolt_mat.disable_fog = true
	_bolt_mat.albedo_color = Color(0.85, 0.82, 1.0)
	_bolt.material_override = _bolt_mat
	_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bolt.extra_cull_margin = 200.0
	_bolt.visible = false
	add_child(_bolt)

## Called by the manager on a strong strike: a soft violet bolt far away on the horizon.
func bolt(strength: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var fwd := -cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var ang := _rng.randf_range(-0.7, 0.7)
	var dir := fwd.rotated(Vector3.UP, ang)
	var dist := _rng.randf_range(240.0, 320.0)
	var base := cam.global_position + dir * dist
	base.y = 0.0
	var side := dir.cross(Vector3.UP).normalized()
	var top_y := _rng.randf_range(110.0, 150.0)
	# jagged main channel + one branch, as ribbons facing the camera
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	var x := 0.0
	var steps := 11
	for i in steps + 1:
		var t := float(i) / steps
		pts.append(Vector3(0, top_y * (1.0 - t), 0) + side * x)
		x += _rng.randf_range(-9.0, 9.0)
	_ribbon(st, pts, 2.2, side)
	var bi := _rng.randi_range(3, 6)
	var bpts: Array = [pts[bi]]
	var bx := 0.0
	for i in 5:
		bx += _rng.randf_range(4.0, 10.0) * (1 if ang > 0 else -1)
		bpts.append(pts[bi] + Vector3(0, -(i + 1) * top_y / steps * 0.9, 0) + side * bx)
	_ribbon(st, bpts, 1.2, side)
	_bolt.mesh = st.commit()
	_bolt.global_position = base
	_bolt.visible = true
	_bolt_t = 0.0
	_bolt_mat.albedo_color = Color(0.82, 0.8, 1.0, 0.9 * strength)

func _ribbon(st: SurfaceTool, pts: Array, w: float, side: Vector3) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var d := (b - a).normalized()
		var n := d.cross(side.cross(Vector3.UP).normalized()).normalized() * w
		if n.length() < 0.01:
			n = side * w
		st.add_vertex(a - n); st.add_vertex(a + n); st.add_vertex(b + n)
		st.add_vertex(a - n); st.add_vertex(b + n); st.add_vertex(b - n)

# ================================================================================ update
func snap() -> void:
	for p in [_rain, _splash, _ripple, _fog]:
		if p:
			p.restart()

func update(p: Dictionary, wet: float, flash: float, wind_dir: Vector2, wind: Vector3, night: float, sky: Node, delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cpos := cam.global_position
	var me: Node3D = Net.local_player()
	var focus := me.global_position if me else cpos + (-cam.global_basis.z) * 8.0
	var rain := float(p.rain)
	var storm := float(p.storm)
	var cloud := clampf((float(p.cloud) - 0.4) / 0.6, 0.0, 1.0)

	# overall scene brightness, so particles never glow at night
	var bright := lerpf(1.0, 0.42, night) * (1.0 - 0.2 * cloud) + flash * 0.6
	var amb := Color(0.82, 0.87, 0.96)
	if sky and sky.get("env"):
		amb = (sky.env as Environment).ambient_light_color
	var tint := Color(0.9, 0.94, 1.0).lerp(amb, 0.2) * clampf(bright * 1.15, 0.45, 1.05)

	# shelter test (4x a second): something solid overhead?
	_shelter_accum -= delta
	if _shelter_accum <= 0.0 and me:
		_shelter_accum = 0.25
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(focus + Vector3(0, 2.2, 0), focus + Vector3(0, 30, 0))
		if me is CollisionObject3D:
			q.exclude = [(me as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		_shelter = 1.0 if not hit.is_empty() else 0.0
	var open_sky := 1.0 - 0.75 * _shelter

	# --- rain
	var mid := cpos.lerp(focus, 0.6)
	_rain.global_position = mid + Vector3(0, 2.0, 0)
	_rain.amount_ratio = clampf(rain * open_sky, 0.0, 1.0)
	_rain.emitting = rain > 0.01
	var rpm := _rain.process_material as ShaderMaterial
	rpm.set_shader_parameter("wind", wind * (0.5 + 0.4 * storm))
	rpm.set_shader_parameter("fall_speed", lerpf(15.0, 21.0, storm))
	rpm.set_shader_parameter("drop_len", lerpf(1.0, 1.35, storm))
	var rdm := (_rain.draw_pass_1 as QuadMesh).material as ShaderMaterial
	rdm.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	rdm.set_shader_parameter("opacity", lerpf(0.6, 0.8, storm))
	_splash.global_position = focus
	_splash.amount_ratio = clampf(rain * (1.0 - _shelter), 0.0, 1.0)
	_splash.emitting = rain > 0.02
	var sdm := (_splash.draw_pass_1 as QuadMesh).material as ShaderMaterial
	sdm.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	_ripple.global_position = focus
	_ripple.amount_ratio = clampf(rain, 0.0, 1.0)
	_ripple.emitting = rain > 0.02
	var ripm := (_ripple.draw_pass_1 as PlaneMesh).material as ShaderMaterial
	ripm.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b) * 1.1)

	# --- fog banks
	var fog := float(p.fog)
	_fog.global_position = focus
	_fog.amount_ratio = clampf(fog, 0.0, 1.0)
	_fog.emitting = fog > 0.02
	var fpm := _fog.process_material as ShaderMaterial
	fpm.set_shader_parameter("wind", Vector3(wind.x, 0, wind.z) * 0.35 + Vector3(0.15, 0, 0.05))
	var fdm := (_fog.draw_pass_1 as QuadMesh).material as ShaderMaterial
	var fog_col := Color(0.92, 0.93, 0.95)
	if sky and sky.get("env"):
		var fl: Color = (sky.env as Environment).fog_light_color
		fog_col = fog_col.lerp(fl, 0.5)
	fog_col = fog_col * lerpf(1.0, 0.38, night)
	fdm.set_shader_parameter("tint", Vector3(fog_col.r, fog_col.g, fog_col.b))
	fdm.set_shader_parameter("opacity", lerpf(0.22, 0.4, fog))

	# --- wind leaves (upwind of the player so they blow through the view)
	var wn := float(p.wind)
	var gust := smoothstep(0.35, 1.0, wn)
	var wd3 := Vector3(wind_dir.x, 0, wind_dir.y)
	_leaves.global_position = focus - wd3 * 14.0 + Vector3(0, 3.0, 0)
	_leaves.amount_ratio = gust
	_leaves.emitting = gust > 0.02 and night < 0.7
	var lpm := _leaves.process_material as ParticleProcessMaterial
	lpm.direction = (wd3 + Vector3(0, 0.12, 0)).normalized()
	lpm.initial_velocity_min = lerpf(2.5, 4.5, wn)
	lpm.initial_velocity_max = lerpf(5.0, 8.0, wn)

	# --- rainbow: opposite the sun, low over the horizon
	var rb := float(p.rainbow) * (1.0 - night)
	_rainbow.visible = rb > 0.01
	if _rainbow.visible:
		var anti := Vector3(0, 0, 1)
		if sky and sky.get("sun"):
			anti = -(sky.sun as DirectionalLight3D).global_basis.z   # light travel direction
		anti.y = 0.0
		anti = anti.normalized() if anti.length() > 0.01 else Vector3(0, 0, 1)
		var dist := 330.0
		var radius := dist * tan(deg_to_rad(26.0))
		var centre := cpos + anti * dist
		centre.y = cpos.y - dist * tan(deg_to_rad(7.0))
		_rainbow.global_transform = Transform3D(Basis.looking_at(-anti, Vector3.UP).scaled(Vector3(radius, radius, radius)), centre)
		_rainbow_mat.set_shader_parameter("intensity", rb)

	# --- sunbeams (only while the sun is up)
	var sun_up := 0.0
	var sun_dir := Vector3.UP
	if sky and sky.get("sun"):
		sun_dir = (sky.sun as DirectionalLight3D).global_basis.z
		sun_up = smoothstep(0.05, 0.25, sun_dir.y)
	var beams := float(p.beams) * sun_up * (1.0 - night) * (1.0 - 0.8 * float(p.rain))
	_beams.visible = beams > 0.01
	if _beams.visible:
		var mm := _beams.multimesh
		var sd := sun_dir.normalized()
		var side := sd.cross(Vector3.UP).normalized()
		if side.length() < 0.01:
			side = Vector3.RIGHT
		var low_sun := 1.0 - smoothstep(0.35, 0.85, sd.y)   # beams read best with a lower sun
		for i in BEAM_COUNT:
			var s: Array = _beam_seed[i]
			var off: Vector3 = Vector3(cos(s[0]), 0, sin(s[0])) * float(s[1])
			var ground: Vector3 = focus + off
			ground.y = focus.y - 1.0
			var length: float = s[3]
			var origin: Vector3 = ground + sd * length * 0.5
			var b := Basis(side * float(s[2]), sd * length, sd.cross(side))
			mm.set_instance_transform(i, Transform3D(b, origin))
		var sc: Color = (sky.sun as DirectionalLight3D).light_color if sky and sky.get("sun") else Color(1, 0.92, 0.7)
		_beam_mat.set_shader_parameter("tint", Vector3(sc.r, sc.g * 0.96, sc.b * 0.85))
		_beam_mat.set_shader_parameter("intensity", beams * (0.55 + 0.45 * low_sun))

	# --- lightning bolt fade
	if _bolt.visible:
		_bolt_t += delta
		var a := 0.0
		if _bolt_t < 0.07: a = 1.0
		elif _bolt_t < 0.12: a = 0.2
		elif _bolt_t < 0.22: a = 0.85
		elif _bolt_t < 0.6: a = 0.85 * (1.0 - (_bolt_t - 0.22) / 0.38)
		var c := _bolt_mat.albedo_color
		_bolt_mat.albedo_color = Color(c.r, c.g, c.b, a)
		if _bolt_t > 0.6:
			_bolt.visible = false


func _ramp(cols: Array) -> GradientTexture1D:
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

static func _leaf_texture() -> ImageTexture:
	var s := 32
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	for y in s:
		for x in s:
			var u := (x - s * 0.5 + 0.5) / (s * 0.5)
			var v := (y - s * 0.5 + 0.5) / (s * 0.5)
			# teardrop leaf, tilted
			var ru := u * 0.8 + v * 0.6
			var rv := -u * 0.6 + v * 0.8
			var w := 0.42 * (1.0 - rv * rv) * (1.0 + rv * 0.3)
			var inside := absf(ru) < w and absf(rv) < 0.95
			var c := Color(1, 1, 1, 0)
			if inside:
				var shade := 0.85 + 0.15 * (1.0 - absf(ru) / maxf(w, 0.01))
				c = Color(shade, shade, shade, 1)
				if absf(ru) < 0.05:
					c = Color(0.75, 0.75, 0.65, 1)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
