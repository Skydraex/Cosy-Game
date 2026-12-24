extends Node
## RenderDirector (autoload, Rendering & Lighting, SPEC v26). Owns the lighting/shading stack on top of World's SkyCycle:
##  - applies the graphics quality preset (RenderQuality: Low / Medium / High / Ultra) to the RenderingServer, the root
##    viewport (AA, upscaling, LOD, occlusion culling) and the world Environment (SDFGI, SSAO, SSIL, volumetric fog, SSR)
##  - per frame, AFTER SkyCycle (process_priority 50): exposure per time of day and indoors, LUT blend for the grade pass,
##    valley mist, volumetric fog density, sun penumbra size, shader globals (hv_*)
##  - dresses walk-in rooms (RenderInteriors: reflection probes, VoxelGI, dust motes, beam fog), building occluders
##    (RenderOccluders) and the underwater view (RenderUnderwater)
##  - measures GPU frame time (viewport render-time measurement) for the perf log, and runs the per-effect benchmark
## Off switch for before/after frames: `-- --render-legacy` leaves the v0.2.1 look untouched (no preset, no globals).
## Preset override for tests: `-- --render-preset=0..3`. Benchmark: F10 in game, or `-- --render-bench`.
##
## Fields of SkyCycle.env this node owns (World's SkyCycle does not write them after _ready): tonemap_exposure,
## ssao_*, ssil_*, sdfgi_*, volumetric_fog_*, ssr_*, fog_height*. Sun: light_angular_distance, directional_shadow_max_distance,
## light_volumetric_fog_energy. It never writes ambient_light_* (Interiors owns the indoor ambient dip).

signal preset_changed(preset: int)

const RQ := preload("res://src/render/render_quality.gd")
const Grades := preload("res://src/render/render_grades.gd")
const Interiors := preload("res://src/render/render_interiors.gd")
const Occluders := preload("res://src/render/render_occluders.gd")
const Underwater := preload("res://src/render/render_underwater.gd")
const MIST_SHADER := preload("res://src/render/shaders/valley_mist.gdshader")

const LUT_AMOUNT := 0.8
## Exposure per time of day (tonemap_exposure). AgX; 1.05 was the single v0.2.1 value.
const EXPOSURE_KEYS := [[0.0, 1.06], [4.8, 1.06], [5.8, 1.10], [7.5, 1.03], [16.0, 1.02], [18.0, 1.04], [19.3, 1.08], [20.4, 1.06], [24.0, 1.06]]
## Valley mist (0..1) per time of day: morning mist burns off by mid-morning, a faint evening veil over the water.
const MIST_KEYS := [[0.0, 0.25], [4.5, 0.55], [6.0, 1.0], [7.6, 0.75], [9.5, 0.0], [18.5, 0.0], [20.0, 0.2], [24.0, 0.25]]
## Volumetric fog density per time of day (High+): light shafts strongest in the low morning and golden-hour sun.
const VFOG_KEYS := [[0.0, 0.0030], [5.6, 0.0075], [7.5, 0.0060], [10.0, 0.0035], [16.0, 0.0035], [18.0, 0.0060], [19.5, 0.0050], [21.0, 0.0030], [24.0, 0.0030]]

var preset := RQ.HIGH
var legacy := false
var sky: Node = null                 # World's SkyCycle
var env: Environment = null
var sun: DirectionalLight3D = null
var grade_mat: ShaderMaterial = null
var underwater: Node = null
var occluders: Node = null
var interiors: Node = null
var mist: FogVolume = null
var indoors := 0.0                   # 0 outdoors .. 1 inside a room (smoothed)
var exposure := 1.05
var indoor_night_exposure := 0.92   # P71: indoor exposure multiplier at full night (Housing can tune via set_indoor_night_bias)
var bench_running := false
var bench_results: Dictionary = {}
var _gpu_hist := PackedFloat32Array()
var _gpu_avg := 0.0
var _measuring := false
var _last_out_h := 0
var _inside_view: Node = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 50
	var args := OS.get_cmdline_user_args()
	preset = _preset_from_settings()
	# Ship switch (producer): project setting hearthvale/render_legacy=true runs the v0.2.1 look, like `-- --render-legacy`.
	# A preset the player picks by hand in Settings > Video still turns the v26 stack on (Auto stays on the old look).
	var picked := int(UiSettings.cfg().get_value("video", "quality", -1)) >= 0
	legacy = args.has("--render-legacy") or (bool(ProjectSettings.get_setting("hearthvale/render_legacy", false)) and not picked)
	for a in args:
		if a.begins_with("--render-preset="):
			preset = clampi(int(a.substr(16)), 0, 3)
	get_tree().node_added.connect(_on_node_added)
	_attach_existing.call_deferred()
	if legacy:
		set_process(false)
		return
	_apply_globals()
	_measure_gpu(true)
	if args.has("--render-bench"):
		get_tree().create_timer(20.0).timeout.connect(run_benchmark)

func _preset_from_settings() -> int:
	var v = UiSettings.cfg().get_value("video", "quality", -1)
	var p := int(v) if v != null else -1
	return RQ.detect_default() if p < 0 else clampi(p, 0, 3)

# ------------------------------------------------------------------ public API
## Settings > Video > Graphics quality calls this (through UiSettings "video/quality"; -1 = auto-detect).
func set_preset(p: int) -> void:
	if legacy:
		if OS.get_cmdline_user_args().has("--render-legacy") or p < 0: return
		legacy = false                       # the player chose a preset: switch the v26 stack on now
		set_process(true)
		_measure_gpu(true)
		_attach_existing()
	preset = RQ.detect_default() if p < 0 else clampi(p, 0, 3)
	_apply_globals()
	_apply_env()
	if interiors: interiors.call("set_preset", RQ.get_preset(preset))
	if occluders: occluders.call("set_enabled", bool(RQ.get_preset(preset).occlusion_culling))
	preset_changed.emit(preset)
	_log_render("preset")

## P71 hook (Housing): indoor exposure multiplier at full night, clamped 0.8..1.0 (0.92 default).
func set_indoor_night_bias(x: float) -> void:
	indoor_night_exposure = clampf(x, 0.8, 1.0)

func preset_name() -> String:
	return "legacy" if legacy else RQ.preset_name(preset)

## Average GPU frame time (ms) over the last ~60 frames, 0 when the driver does not report it.
func gpu_ms() -> float:
	return _gpu_avg

func effects() -> Dictionary:
	if legacy: return {"preset": "legacy"}
	return RQ.effects(preset, _out_h())

## Re-applies resolution scaling (Settings > Render scale, window size changes).
func refresh_scaling() -> void:
	if legacy: return
	_apply_viewport()

# ------------------------------------------------------------------ attach to the world
func _attach_existing() -> void:
	for n in get_tree().root.find_children("*", "", true, false):
		_on_node_added(n)

func _on_node_added(n: Node) -> void:
	if n is SkyCycle:
		_attach_sky.call_deferred(n)
	elif n is CanvasLayer and n.name == "WorldGrade":
		_attach_grade.call_deferred(n)
	elif n is HouseView and not legacy:
		_attach_interiors()
		interiors.call_deferred("register", n)
	elif n is WorldWater and not legacy:
		_attach_underwater.call_deferred(n)

func _attach_sky(s: Node) -> void:
	if not is_instance_valid(s) or s.get("env") == null: return
	sky = s
	env = s.env
	sun = s.sun
	if legacy: return
	_apply_env()
	_attach_mist()
	_attach_interiors()
	if occluders == null:
		occluders = Occluders.new()
		occluders.name = "RenderOccluders"
		add_child(occluders)
		occluders.call("set_enabled", bool(RQ.get_preset(preset).occlusion_culling))
	_log_render("attach")

func _attach_grade(layer: CanvasLayer) -> void:
	if not is_instance_valid(layer): return
	for c in layer.get_children():
		if c is ColorRect and c.material is ShaderMaterial:
			grade_mat = c.material
	if grade_mat and not legacy:
		grade_mat.set_shader_parameter("lut_rain", Grades.lut("rain"))

func _attach_interiors() -> void:
	if interiors == null:
		interiors = Interiors.new()
		interiors.name = "RenderInteriors"
		add_child(interiors)
		interiors.call("set_preset", RQ.get_preset(preset))

func _attach_underwater(w: Node) -> void:
	if underwater != null or not is_instance_valid(w): return
	underwater = Underwater.new()
	underwater.name = "RenderUnderwater"
	add_child(underwater)
	underwater.call("setup", w)

func _attach_mist() -> void:
	if mist != null or sky == null: return
	mist = FogVolume.new()
	mist.name = "ValleyMist"
	mist.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	mist.size = Vector3(360.0, 14.0, 360.0)
	var m := ShaderMaterial.new()
	m.shader = MIST_SHADER
	mist.material = m
	sky.add_child(mist)

# ------------------------------------------------------------------ preset application
func _out_h() -> int:
	var vp := get_viewport()
	if vp == null: return 1080
	var sz: Vector2i = get_tree().root.size if get_tree() and get_tree().root else Vector2i(1600, 900)
	return sz.y

func _apply_globals() -> void:
	var pr := RQ.get_preset(preset)
	_apply_viewport()
	_set_global("hv_fx", 1.0)
	_set_global("hv_quality", float(preset))
	_set_global("hv_water_ssr", float(pr.water_ssr))
	_set_global("hv_caustics", float(pr.caustics))
	_set_global("hv_skin_sss", 1.0 if int(pr.skin_sss) > 0 else 0.0)
	_set_global("hv_leaf", float(pr.leaf_sss))
	_set_global("hv_sheen", float(pr.cloth_sheen))
	if sun:
		sun.light_angular_distance = float(pr.penumbra_deg)
		sun.directional_shadow_max_distance = float(pr.shadow_distance)
	if not _forward_plus(): return       # the engine features below exist only in Forward+
	RenderingServer.gi_set_use_half_resolution(bool(pr.gi_half))
	RenderingServer.environment_set_sdfgi_ray_count([RenderingServer.ENV_SDFGI_RAY_COUNT_16, RenderingServer.ENV_SDFGI_RAY_COUNT_32,
		RenderingServer.ENV_SDFGI_RAY_COUNT_64][clampi(int(pr.sdfgi_rays), 0, 2)])
	RenderingServer.environment_set_sdfgi_frames_to_converge(RenderingServer.ENV_SDFGI_CONVERGE_IN_30_FRAMES)
	RenderingServer.environment_set_sdfgi_frames_to_update_light(RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_8_FRAMES)
	RenderingServer.environment_set_ssao_quality(int(pr.ssao_q) as RenderingServer.EnvironmentSSAOQuality, bool(pr.ssao_half), 0.5, 2, 50.0, 300.0)
	RenderingServer.environment_set_ssil_quality(int(pr.ssil_q) as RenderingServer.EnvironmentSSILQuality, bool(pr.ssil_half), 0.5, 4, 50.0, 300.0)
	RenderingServer.environment_set_volumetric_fog_volume_size(int(pr.vol_size), int(pr.vol_depth))
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
	RenderingServer.environment_glow_set_use_bicubic_upscale(bool(pr.glow_bicubic))
	RenderingServer.sub_surface_scattering_set_quality(int(pr.skin_sss) as RenderingServer.SubSurfaceScatteringQuality)
	RenderingServer.sub_surface_scattering_set_scale(0.012, 0.01)    # small radius: soft skin, painted features stay crisp
	RenderingServer.environment_set_ssr_roughness_quality(RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_LOW if preset < RQ.ULTRA else RenderingServer.ENV_SSR_ROUGHNESS_QUALITY_MEDIUM)

static func _set_global(n: String, v) -> void:
	if ProjectSettings.has_setting("shader_globals/" + n):
		RenderingServer.global_shader_parameter_set(n, v)

static func _forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"

func _apply_viewport() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null: return
	var vp: Viewport = tree.root
	var pr := RQ.get_preset(preset)
	var user_scale := 1.0
	var us = UiSettings.cfg().get_value("video", "render_scale", 1.0)
	if us != null: user_scale = clampf(float(us), 0.5, 1.0)
	var h := _out_h()
	_last_out_h = h
	var s := RQ.render_scale_for(preset, h, user_scale)
	if not _forward_plus():
		return                           # Compatibility / headless test runs keep their own viewport settings
	vp.msaa_3d = int(pr.msaa) as Viewport.MSAA
	vp.use_taa = false
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	match String(pr.aa):
		"fxaa": vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		"smaa": vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
		"taa": vp.use_taa = s >= 0.999
	if s < 0.999:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if String(pr.aa) == "taa" else Viewport.SCALING_3D_MODE_FSR
		vp.fsr_sharpness = 0.35
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = s
	vp.use_debanding = true
	vp.mesh_lod_threshold = float(pr.lod_threshold)
	vp.use_occlusion_culling = bool(pr.occlusion_culling)
	vp.anisotropic_filtering_level = int(pr.aniso) as Viewport.AnisotropicFiltering
	if grade_mat:
		# FSR 2 sharpens by itself; TAA at native and the post AA presets get a light sharpen in the grade pass
		grade_mat.set_shader_parameter("sharpen", 0.0 if vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2 else float(pr.sharpen))

func _apply_env() -> void:
	if env == null or not _forward_plus(): return
	var pr := RQ.get_preset(preset)
	# SSAO: soft creases and contact, never dirty. MSAA is off in every preset, so the P4 silhouette lines cannot return.
	env.ssao_enabled = bool(pr.ssao)
	env.ssao_radius = 0.9
	env.ssao_intensity = 1.1
	env.ssao_power = 1.25
	env.ssao_detail = 0.35
	env.ssao_horizon = 0.08
	env.ssao_sharpness = 0.98
	env.ssao_light_affect = 0.08
	env.ssao_ao_channel_affect = 0.0
	# SSIL: warm bounce from sunlit walls and paving into nearby shade
	env.ssil_enabled = bool(pr.ssil)
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.75
	env.ssil_sharpness = 0.98
	env.ssil_normal_rejection = 1.0
	# SDFGI: real-time bounce light for the open valley (VoxelGI takes over inside the room you are in)
	env.sdfgi_enabled = bool(pr.sdfgi)
	env.sdfgi_cascades = int(pr.sdfgi_cascades)
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_50_PERCENT
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = true
	env.sdfgi_bounce_feedback = 0.4
	env.sdfgi_energy = 0.8
	env.sdfgi_normal_bias = 1.1
	env.sdfgi_probe_bias = 1.1
	# volumetric fog: light shafts through trees and windows (temporal reprojection keeps the froxels from stepping)
	env.volumetric_fog_enabled = bool(pr.volumetric)
	env.volumetric_fog_albedo = Color(1.0, 0.96, 0.9)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 72.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_gi_inject = 0.35
	env.volumetric_fog_ambient_inject = 0.15
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.9
	# SSR: polished metal, glass, glazed pots (Ultra). Water reflects itself (water.gdshader, hv_water_ssr).
	env.ssr_enabled = String(pr.ssr) == "on"
	env.ssr_max_steps = maxi(int(pr.ssr_steps), 16)
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.25
	# glow: restrained; lanterns, windows and magic bloom softly, nothing else
	env.glow_hdr_threshold = 1.0
	env.glow_bloom = 0.04          # v0.2.1 value: warm halos round lamps and windows
	if sun:
		sun.light_angular_distance = float(pr.penumbra_deg)
		sun.directional_shadow_max_distance = float(pr.shadow_distance)
	if mist:
		mist.visible = bool(pr.volumetric) and bool(pr.mist)

# ------------------------------------------------------------------ per frame
func _process(delta: float) -> void:
	if _measuring: _sample_gpu()
	if get_tree().root.size.y != _last_out_h: _apply_viewport()
	if env == null or not is_instance_valid(sky): return
	var pr := RQ.get_preset(preset)
	var h: float = sky.current_hour()
	var w: Dictionary = sky.weather
	var night: float = sky.night_factor
	var rain: float = maxf(float(w.get("rain", 0.0)), float(w.get("storm", 0.0)))
	# indoors (any registered room the camera's player stands in), smoothed for the exposure and fog fades
	var inside := 0.0
	if interiors: inside = 1.0 if interiors.call("player_inside") else 0.0
	indoors = move_toward(indoors, inside, delta * 1.5)
	# exposure: art-directed per time of day; indoors +6 % by day but -8 % at night (P71: a room with the lamps off at night
	# is dim and moody, lit by the lamps you switch on and the moonlight through the windows), clamped
	var target := _key(EXPOSURE_KEYS, h) * lerpf(1.0, lerpf(1.06, indoor_night_exposure, night), indoors) * lerpf(1.0, 1.04, rain)
	if bool(pr.adaptive_exposure):
		exposure = lerpf(exposure, target, clampf(delta * 1.2, 0.0, 1.0))
	else:
		exposure = _key(EXPOSURE_KEYS, h)
	env.tonemap_exposure = clampf(exposure, 0.9, 1.3)
	# valley mist: dawn mist over the water and low meadows; height fog on Low/Medium, a volumetric layer on High+
	var mist_amt := clampf(_key(MIST_KEYS, h) + float(w.get("fog", 0.0)) * 0.6, 0.0, 1.0) * (1.0 - indoors)
	if bool(pr.mist) and not bool(pr.volumetric):
		env.fog_height = Layout.WATER_Y + 2.2
		env.fog_height_density = 0.05 * mist_amt
	else:
		env.fog_height_density = 0.0
	if mist and mist.visible:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var cp := cam.global_position
			mist.global_position = Vector3(snappedf(cp.x, 8.0), Layout.WATER_Y + 5.0, snappedf(cp.z, 8.0))
		var mm := mist.material as ShaderMaterial
		mm.set_shader_parameter("amount", mist_amt)
		mm.set_shader_parameter("base_y", Layout.WATER_Y)
		mm.set_shader_parameter("tint", Color(sky.horizon).lerp(Color(0.92, 0.9, 0.95), 0.55))
	# volumetric fog density (shafts), lifted in fog and rain; denser in rooms so window beams read
	if env.volumetric_fog_enabled:
		var dens := _key(VFOG_KEYS, h) * (1.0 + float(w.get("fog", 0.0)) * 2.5 + rain * 0.8)
		env.volumetric_fog_density = lerpf(dens, lerpf(0.006, 0.002, night), indoors * 0.5)   # no lamp-lit haze lifting rooms at night
		env.volumetric_fog_emission = Color(0.0, 0.0, 0.0)
		if sun:
			sun.light_volumetric_fog_energy = lerpf(1.0, 0.5, night)
	# GI energy: a touch less at night so moonlit bounce never lifts the roofs (AD r65)
	if env.sdfgi_enabled:
		env.sdfgi_energy = lerpf(0.8, 0.55, night)
	if env.ssil_enabled:
		env.ssil_intensity = lerpf(0.75, 0.5, night)
	# soft penumbra: wider at low sun and on overcast days (PCSS through light_angular_distance)
	if sun and float(pr.penumbra_deg) > 0.0:
		var gloom: float = clampf(float(w.get("cloudiness", 0.0)) - 0.4, 0.0, 0.6) + rain * 0.5
		sun.light_angular_distance = float(pr.penumbra_deg) * (1.0 + gloom * 1.5)
	# colour grade: two time-of-day LUTs blended, rain LUT over them
	if grade_mat and bool(pr.lut):
		var mo: Array = Grades.moods_at(h)
		grade_mat.set_shader_parameter("lut_a", Grades.lut(mo[0]))
		grade_mat.set_shader_parameter("lut_b", Grades.lut(mo[1]))
		grade_mat.set_shader_parameter("lut_mix", float(mo[2]))
		grade_mat.set_shader_parameter("lut_rain_mix", clampf(rain * 0.9 + float(w.get("cloudiness", 0.0)) * 0.15 - 0.05, 0.0, 0.9))
		grade_mat.set_shader_parameter("lut_amount", LUT_AMOUNT)
	elif grade_mat:
		grade_mat.set_shader_parameter("lut_amount", 0.0)
	if interiors: interiors.call("set_night", night)
	_night_sky(night, float(w.get("cloudiness", 0.0)))
	_set_global("hv_wet", clampf(float(w.get("wetness", 0.0)), 0.0, 1.0))

## AD r90/r92 + Housing: the night sky read as dusk (clouds ~165/255 at 21:30). SkyCycle hands its colours to the sky shader as
## plain vectors (linear values), so the night keys come out several times brighter than they look in its table, and AgX lifts
## them further. The sky's own energy steps down at night (clouds dim moonlit blue-grey, zenith deep blue; stars and moon stay
## readable points), which also stops SDFGI reading a bright night sky. Geometry and lamps are untouched.
## Unshaded chimney smoke (group "hv_night_smoke") darkens toward the night sky and thins, so it never draws a white ribbon.
const NIGHT_SKY_ENERGY := 0.38
var _smoke_nf := -1.0
var _scenery: Node = null
func _night_sky(night: float, cloudiness: float) -> void:
	var e := lerpf(1.0, NIGHT_SKY_ENERGY, smoothstep(0.05, 0.9, night))
	env.background_energy_multiplier = e
	# AD r94: World's drifting 3D cloud meshes are geometry, not sky, so they kept day-bright emission and drew a white ribbon
	# across the night sky. WorldScenery re-tints them every frame before this runs; dim that tint by the same night factor.
	if _scenery == null or not is_instance_valid(_scenery):
		_scenery = sky.get_parent().get("scenery") if sky.get_parent() else null
	var cm = _scenery.get("_cloud_mat") if _scenery else null
	if cm is ShaderMaterial:
		# same colours WorldScenery writes, times the night factor (computed, never compounded frame to frame)
		var c: Color = sky.cloud_tint
		var sh: Color = c.lerp(sky.horizon, 0.4).darkened(0.15)
		cm.set_shader_parameter("tint", Vector3(c.r, c.g, c.b) * e)
		cm.set_shader_parameter("shade", Vector3(sh.r, sh.g, sh.b) * e)
	if absf(night - _smoke_nf) < 0.04: return
	_smoke_nf = night
	var k := smoothstep(0.15, 0.8, night)
	for p in get_tree().get_nodes_in_group("hv_night_smoke"):
		if p is CPUParticles3D or p is GPUParticles3D:
			if not p.has_meta("hv_day_color"): p.set_meta("hv_day_color", p.get("color") if p is CPUParticles3D else Color.WHITE)
			if p is CPUParticles3D:
				(p as CPUParticles3D).color = (p.get_meta("hv_day_color") as Color).lerp(Color(0.30, 0.32, 0.40, 0.35), k)
			p.visible = night < 0.85                         # gone in full night: no ribbon across the stars

static func _key(keys: Array, h: float) -> float:
	h = fposmod(h, 24.0)
	for i in keys.size() - 1:
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if h >= float(a[0]) and h <= float(b[0]):
			var t := (h - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			return lerpf(float(a[1]), float(b[1]), t * t * (3.0 - 2.0 * t))
	return float(keys[0][1])

# ------------------------------------------------------------------ GPU timing + benchmark
func _measure_gpu(on: bool) -> void:
	var vp := get_viewport()
	if vp == null or DisplayServer.get_name() == "headless": return
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), on)
	_measuring = on

func _sample_gpu() -> void:
	var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if ms <= 0.0: return
	_gpu_hist.append(ms)
	if _gpu_hist.size() > 60: _gpu_hist = _gpu_hist.slice(_gpu_hist.size() - 60)
	var s := 0.0
	for v in _gpu_hist: s += v
	_gpu_avg = s / _gpu_hist.size()

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F10 and not legacy:
		run_benchmark()

## Per-effect GPU cost on THIS machine: stand still, toggle each effect off and on, average the GPU frame time.
## Results go to the perf log (render_<stamp>.json beside the CSV, kind "render_bench") and to bench_results.
func run_benchmark() -> void:
	if bench_running or env == null or legacy: return
	bench_running = true
	_measure_gpu(true)
	var res := {"preset": preset_name(), "out_h": _out_h(), "scale": get_tree().root.scaling_3d_scale}
	res["all_on_ms"] = await _avg_gpu(90)
	var toggles := {
		"ssao": [env, "ssao_enabled"], "ssil": [env, "ssil_enabled"], "sdfgi": [env, "sdfgi_enabled"],
		"volumetric": [env, "volumetric_fog_enabled"], "ssr": [env, "ssr_enabled"], "glow": [env, "glow_enabled"],
		"shadows": [sun, "shadow_enabled"],
	}
	var costs := {}
	for k in toggles:
		var o: Object = toggles[k][0]
		var prop: String = toggles[k][1]
		if o == null or not bool(o.get(prop)): continue
		o.set(prop, false)
		var off_ms: float = await _avg_gpu(60)
		o.set(prop, true)
		var on_ms: float = await _avg_gpu(60)
		costs[k] = snappedf(on_ms - off_ms, 0.01)
	if grade_mat:
		var amt = grade_mat.get_shader_parameter("lut_amount")
		var sh = grade_mat.get_shader_parameter("sharpen")
		grade_mat.set_shader_parameter("lut_amount", 0.0)
		grade_mat.set_shader_parameter("sharpen", 0.0)
		var off2: float = await _avg_gpu(60)
		grade_mat.set_shader_parameter("lut_amount", amt)
		grade_mat.set_shader_parameter("sharpen", sh)
		costs["lut_sharpen"] = snappedf(await _avg_gpu(60) - off2, 0.01)
	res["effect_ms"] = costs
	bench_results = res
	bench_running = false
	_log_render("render_bench", res)
	print("[render] benchmark ", JSON.stringify(res))

func _avg_gpu(frames: int) -> float:
	for i in 20: await get_tree().process_frame      # settle (temporal effects, SDFGI)
	var s := 0.0
	var n := 0
	for i in frames:
		await get_tree().process_frame
		var ms := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		if ms > 0.0:
			s += ms
			n += 1
	return s / maxf(n, 1.0)

func _log_render(kind: String, data: Dictionary = {}) -> void:
	var pt := get_tree().root.get_node_or_null("PerfTelemetry") if get_tree() else null
	if pt and pt.has_method("log_render"):
		var d := data.duplicate()
		if d.is_empty(): d = effects()
		pt.call("log_render", kind, d)
