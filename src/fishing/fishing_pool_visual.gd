class_name FishingPoolVisual
extends Node3D
const FishingPoolTypes := preload("res://src/fishing/fishing_pool_types.gd")
## Look of one rare bubbling pool: glowing swirl ring on the water, rising bubbles that pop into
## ripples, drifting sparkle motes, fish shadows circling below, and a soft light at night.
## Pure cosmetics; position is driven by FishingManager from the shared pool state.

const SHADER := preload("res://src/fishing/shaders/pool.gdshader")
const KIND_COLORS := {"shimmer": Color("62e6ff"), "golden": Color("ffc94a"), "moon": Color("b9a8ff")}

var pool_id := ""
var kind := "shimmer"
var radius := 1.8
var tint := Color("62e6ff")
var _mat: ShaderMaterial
var _light: OmniLight3D
var _shadows: Array = []
var _pop_t := 0.0
var _t := 0.0
var _fade := 0.0
var _dying := false
var _exhausted := false
## SPEC v23 pool type (FishingPoolTypes): the bubbles hint at the fish. "" = the old look.
var ptype := ""
var _bub := {}
var _rim_mat: StandardMaterial3D

func setup(id: String, k: String, r: float, pool_type := "") -> void:
	pool_id = id
	kind = k
	radius = r
	tint = KIND_COLORS.get(k, KIND_COLORS.shimmer)
	ptype = pool_type
	if ptype != "" and FishingPoolTypes.has(ptype):
		tint = FishingPoolTypes.tint(ptype)
		_bub = FishingPoolTypes.bubbles(ptype)

func _ready() -> void:
	_t = randf() * 10.0
	# glowing disc
	var disc := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * radius * 2.6
	disc.mesh = pm
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("tint", tint)
	_mat.set_shader_parameter("fade", 0.0)
	disc.material_override = _mat
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position.y = 0.04
	add_child(disc)
	# SPEC v23: a crisp ring exactly at the fishing edge, so you can see where the pool ends when you aim
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius - 0.06
	tm.outer_radius = radius + 0.02
	tm.rings = 64
	tm.ring_segments = 4
	rim.mesh = tm
	rim.scale = Vector3(1, 0.25, 1)
	_rim_mat = StandardMaterial3D.new()
	_rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rim_mat.albedo_color = Color(tint.lightened(0.35), 0.0)
	rim.material_override = _rim_mat
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.position.y = 0.05
	add_child(rim)
	# fish shadows
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_color = Color(0.05, 0.12, 0.18, 0.32)
	sm.albedo_texture = GameplayFx.soft_texture()
	# shadow size + speed hint at the fish too: darting = small and quick, heavy = big and slow
	var sh_size: float = {"darting": 0.7, "heavy": 1.6, "glimmer": 1.0, "rare": 1.2}.get(ptype, 1.0)
	var sh_speed: float = {"darting": 2.2, "heavy": 0.45, "glimmer": 0.9, "rare": 0.8}.get(ptype, 1.0)
	for i in (3 if kind == "golden" or ptype == "darting" else 2):
		var s := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(0.32, 0.9) * (1.0 + i * 0.15) * sh_size
		s.mesh = q
		s.material_override = sm
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.position.y = 0.02
		add_child(s)
		_shadows.append({"n": s, "phase": i * TAU / 3.0 + randf(), "r": radius * randf_range(0.35, 0.6), "speed": randf_range(0.35, 0.6) * sh_speed * (1 if i % 2 == 0 else -1)})
	# bubbles
	var bub := CPUParticles3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.03
	bm.height = 0.06
	bm.radial_segments = 8
	bm.rings = 4
	bub.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# AD round 79: small, clear bubbles (a bright rim, a see-through middle), not white balls
	bmat.albedo_color = Color(0.9, 1.0, 1.0, 0.22)
	bmat.emission_enabled = true
	bmat.emission = tint
	bmat.emission_energy_multiplier = 0.25
	bmat.rim_enabled = true
	bmat.rim = 1.0
	bmat.roughness = 0.1
	bub.material_override = bmat
	bub.amount = 26
	bub.lifetime = 1.1
	bub.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bub.emission_box_extents = Vector3(radius * 0.6, 0.02, radius * 0.6)
	bub.direction = Vector3.UP
	bub.spread = 12.0
	bub.initial_velocity_min = 0.25
	bub.initial_velocity_max = 0.6
	bub.gravity = Vector3(0, -0.25, 0)
	bub.scale_amount_min = 0.5
	bub.scale_amount_max = 1.5
	var c := Curve.new()
	c.add_point(Vector2(0, 0.2)); c.add_point(Vector2(0.7, 1.0)); c.add_point(Vector2(1, 0.0))
	bub.scale_amount_curve = c
	bub.position.y = 0.0
	if not _bub.is_empty():
		bm.radius = float(_bub.size)
		bm.height = float(_bub.size) * 2.0
		bub.amount = int(_bub.rate)
		var rise := float(_bub.rise)
		bub.initial_velocity_min = 0.35 * rise
		bub.initial_velocity_max = 0.7 * rise
		bub.lifetime = clampf(0.9 / maxf(0.3, rise), 0.4, 2.2)
		bub.spread = 8.0 + 40.0 * float(_bub.jitter)
		bub.explosiveness = float(_bub.get("burst", 0.0))
		bub.emission_box_extents = Vector3(radius * float(_bub.spread), 0.02, radius * float(_bub.spread))
		if float(_bub.get("spiral", 0.0)) > 0.0:
			bub.tangential_accel_min = 0.6 * float(_bub.spiral)
			bub.tangential_accel_max = 1.2 * float(_bub.spiral)
		if float(_bub.jitter) > 0.6:
			bub.linear_accel_min = -0.6
			bub.linear_accel_max = 0.6
	add_child(bub)
	# sparkle motes
	var mo := CPUParticles3D.new()
	# AD round 76: round sparkles, never flat squares. Tiny unshaded spheres read as round glints from every angle.
	var qm := SphereMesh.new()
	qm.radius = 0.022
	qm.height = 0.044
	qm.radial_segments = 8
	qm.rings = 4
	mo.mesh = qm
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mm.vertex_color_use_as_albedo = true
	mo.material_override = mm
	mo.amount = 18 if kind != "golden" else 34
	mo.lifetime = 2.4
	mo.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mo.emission_box_extents = Vector3(radius * 0.8, 0.05, radius * 0.8)
	mo.direction = Vector3.UP
	mo.spread = 25.0
	mo.initial_velocity_min = 0.25
	mo.initial_velocity_max = 0.6
	mo.gravity = Vector3.ZERO
	mo.scale_amount_min = 0.6
	mo.scale_amount_max = 1.6
	var tw_c := Curve.new()      # twinkle: pop in, glint, fade
	tw_c.add_point(Vector2(0, 0.0)); tw_c.add_point(Vector2(0.15, 1.0)); tw_c.add_point(Vector2(0.3, 0.55))
	tw_c.add_point(Vector2(0.45, 1.0)); tw_c.add_point(Vector2(1, 0.0))
	mo.scale_amount_curve = tw_c
	var g := Gradient.new()
	g.set_color(0, Color(tint, 0.0))
	g.add_point(0.2, Color(tint.lightened(0.4), 1.0))
	g.set_color(g.get_point_count() - 1, Color(tint, 0.0))
	mo.color_ramp = g
	add_child(mo)
	# light
	_light = OmniLight3D.new()
	_light.light_color = tint
	_light.omni_range = radius * 3.2
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.position.y = 0.6
	add_child(_light)
	scale = Vector3.ONE * 0.2
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_fade", 1.0, 0.8)

## DESIGN v5 grace window: the pool is spent but others can still fish it once — dim, flicker, fewer bubbles.
func set_exhausted(on: bool) -> void:
	if on == _exhausted: return
	_exhausted = on
	for c in get_children():
		if c is CPUParticles3D:
			var cp := c as CPUParticles3D
			if not cp.has_meta("base_amount"): cp.set_meta("base_amount", cp.amount)
			cp.amount = maxi(4, int(cp.get_meta("base_amount")) / (3 if on else 1))

## Fade away with a sparkle, then free.
func vanish() -> void:
	if _dying: return
	_dying = true
	FishingFx.sparkle(global_position + Vector3(0, 0.4, 0), tint, 16, 1.2)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "_fade", 0.0, 0.9)
	tw.tween_property(self, "scale", Vector3.ONE * 0.4, 0.9).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)

## Little celebratory burst when someone lands a fish from this pool.
func flash() -> void:
	FishingFx.sparkle(global_position + Vector3(0, 0.3, 0), tint, 14, 1.0)
	var tw := create_tween()
	tw.tween_property(self, "_fade", 1.8, 0.12)
	tw.tween_property(self, "_fade", 1.0, 0.6)

func _process(delta: float) -> void:
	_t += delta
	var f := _fade
	if _exhausted and not _dying: f *= 0.4 + 0.15 * sin(_t * 3.0)
	_mat.set_shader_parameter("fade", f)
	if _rim_mat: _rim_mat.albedo_color.a = 0.55 * clampf(f, 0.0, 1.0)
	var night := 0.0
	var w := GameplayAssets.world()
	if w and w.has_method("night_factor"): night = float(w.night_factor())
	_light.light_energy = (0.35 + night * 1.4) * minf(_fade, 1.0) * (1.0 + 0.15 * sin(_t * 2.0))
	_mat.set_shader_parameter("intensity", 0.6 + night * 0.45)
	for s in _shadows:
		var a: float = s.phase + _t * s.speed
		var n: MeshInstance3D = s.n
		var r: float = s.r * (1.0 + 0.15 * sin(_t * 0.7 + s.phase))
		n.position = Vector3(cos(a) * r, 0.02, sin(a) * r)
		n.rotation.y = -a + (PI if s.speed > 0 else 0.0)
	# bubbles popping into tiny ripples (only when someone's around to see it)
	_pop_t -= delta
	if _pop_t <= 0.0 and not _dying:
		var big := float(_bub.get("size", 0.03)) >= 0.04
		var quick := float(_bub.get("jitter", 0.3)) >= 0.8
		_pop_t = randf_range(1.0, 1.8) if big else (randf_range(0.12, 0.3) if quick else randf_range(0.35, 0.8))
		var me := Net.local_player()
		if me and me.global_position.distance_to(global_position) < 60.0:
			var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * radius * 0.6
			if big:   # a fat slow bubble: a wide, lazy ring
				FishingFx.ripple(global_position + off * 0.6 + Vector3(0, 0.05, 0), randf_range(0.9, 1.3), 1.6, 0.6)
			elif quick:
				FishingFx.ripple(global_position + off + Vector3(0, 0.05, 0), randf_range(0.2, 0.4), 0.5, 0.5)
			else:
				FishingFx.ripple(global_position + off + Vector3(0, 0.05, 0), randf_range(0.4, 0.8), 0.9, 0.55)
