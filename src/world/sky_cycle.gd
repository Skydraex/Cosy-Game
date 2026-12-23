class_name SkyCycle
extends Node3D
## Day/night: WorldEnvironment (custom sky shader, fog, glow, SSAO, tonemap) + one DirectionalLight3D
## that is the sun by day and the moon by night. Driven by GameState.hour_float().

const SKY_SHADER := preload("res://src/world/shaders/sky.gdshader")

## Keyframes: hour -> look. Interpolated linearly (wrapping at 24).
const KEYS := [
	{"h": 0.0,  "top": Color(0.02, 0.04, 0.13), "hor": Color(0.07, 0.11, 0.25), "light": Color(0.62, 0.72, 1.0),  "amb": Color(0.30, 0.38, 0.62), "amb_e": 0.44, "fog": Color(0.07, 0.10, 0.22), "cloud": Color(0.16, 0.2, 0.32)},
	{"h": 4.6,  "top": Color(0.03, 0.05, 0.15), "hor": Color(0.09, 0.12, 0.27), "light": Color(0.62, 0.72, 1.0),  "amb": Color(0.30, 0.38, 0.62), "amb_e": 0.44, "fog": Color(0.08, 0.11, 0.24), "cloud": Color(0.17, 0.2, 0.33)},
	{"h": 5.6,  "top": Color(0.22, 0.26, 0.52), "hor": Color(0.96, 0.58, 0.55), "light": Color(1.0, 0.62, 0.52),  "amb": Color(0.62, 0.52, 0.62), "amb_e": 0.55, "fog": Color(0.78, 0.60, 0.62), "cloud": Color(1.0, 0.72, 0.70)},
	{"h": 7.0,  "top": Color(0.22, 0.50, 0.92), "hor": Color(0.96, 0.82, 0.74), "light": Color(1.0, 0.86, 0.68),  "amb": Color(0.56, 0.60, 0.88), "amb_e": 0.55, "fog": Color(0.78, 0.76, 0.90), "cloud": Color(1.0, 0.94, 0.86)},
	{"h": 10.0, "top": Color(0.12, 0.44, 0.92), "hor": Color(0.62, 0.80, 0.97), "light": Color(1.0, 0.906, 0.76), "amb": Color(0.55, 0.62, 0.92), "amb_e": 0.55, "fog": Color(0.62, 0.72, 0.95), "cloud": Color(1.0, 1.0, 1.0)},
	{"h": 15.5, "top": Color(0.13, 0.44, 0.90), "hor": Color(0.70, 0.80, 0.95), "light": Color(1.0, 0.88, 0.70),  "amb": Color(0.58, 0.60, 0.90), "amb_e": 0.55, "fog": Color(0.70, 0.72, 0.94), "cloud": Color(1.0, 0.99, 0.96)},
	{"h": 18.0, "top": Color(0.26, 0.34, 0.65), "hor": Color(1.0, 0.62, 0.36),  "light": Color(1.0, 0.62, 0.36),  "amb": Color(0.78, 0.60, 0.58), "amb_e": 0.58, "fog": Color(0.92, 0.66, 0.50), "cloud": Color(1.0, 0.74, 0.58)},
	{"h": 19.0, "top": Color(0.16, 0.16, 0.42), "hor": Color(0.86, 0.42, 0.40), "light": Color(1.0, 0.50, 0.38),  "amb": Color(0.52, 0.44, 0.60), "amb_e": 0.55, "fog": Color(0.55, 0.38, 0.45), "cloud": Color(0.78, 0.50, 0.55)},
	{"h": 20.2, "top": Color(0.04, 0.06, 0.20), "hor": Color(0.14, 0.15, 0.34), "light": Color(0.62, 0.72, 1.0),  "amb": Color(0.32, 0.38, 0.62), "amb_e": 0.44, "fog": Color(0.10, 0.12, 0.26), "cloud": Color(0.2, 0.22, 0.36)},
	{"h": 24.0, "top": Color(0.02, 0.04, 0.13), "hor": Color(0.07, 0.11, 0.25), "light": Color(0.62, 0.72, 1.0),  "amb": Color(0.30, 0.38, 0.62), "amb_e": 0.44, "fog": Color(0.07, 0.10, 0.22), "cloud": Color(0.16, 0.2, 0.32)},
]

const SUNRISE := 5.6
const SUNSET := 19.4

var env: Environment
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var night_factor := 0.0          # 0 day .. 1 full night (smooth)
var cloud_tint := Color.WHITE
var horizon := Color.WHITE
var _forced_hour := -1.0
## Weather inputs (Weather team drives these through World.set_weather). All 0..1.
var weather := {"cloudiness": 0.35, "wetness": 0.0, "fog": 0.0, "wind": 0.35, "rain": 0.0, "storm": 0.0}
var lightning := 0.0             # set >0 briefly for a flash (decays automatically)

func _ready() -> void:
	name = "SkyCycle"
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# v0.2.1 (AD r65/66): no engine sky reflections. At grazing angles they washed every pale roof to pink-white at
	# golden hour and to white under the moon. Water paints its own sky reflection (water.gdshader sky_tint).
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_strength = 1.0
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# owner P4 ("black lines / sketches around everything" on an RTX 3060 Ti with MSAA 2x): SSAO in Forward+ reads the
	# MSAA-resolved depth/normal buffer and darkens a thin band along every silhouette. It is off whenever MSAA is on.
	var msaa_on := int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0)) > 0
	env.ssao_enabled = RenderingServer.get_current_rendering_method() == "forward_plus" and not msaa_on
	# owner P4 ("sketch lines around everything" in the Forward+ build): AO kept very gentle
	env.ssao_radius = 0.6
	env.ssao_intensity = 0.55
	env.ssao_power = 1.0
	env.ssao_light_affect = 0.15
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0014
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.45
	env.fog_sun_scatter = 0.15
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.1
	# light shafts through volumetric fog (Forward+ only)
	if RenderingServer.get_current_rendering_method() == "forward_plus":
		env.volumetric_fog_enabled = false     # owner P4: shadowed shafts drew dark lines from the sun; off until verified on a GPU
		env.volumetric_fog_density = 0.006
		env.volumetric_fog_anisotropy = 0.65
		env.volumetric_fog_length = 80.0
		env.volumetric_fog_albedo = Color(1.0, 0.95, 0.9)
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	# producer decision (Performance's shadow table): 2 splits to 90 m, about half the shadow primitives of 4 splits to 130 m.
	# The first split ends at 18 m so shadows near the camera keep the same texel density as before (4 splits put ~9 m there).
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_split_1 = 0.2
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.8
	# P4: with a 4096 map over 2 splits / 90 m, each far-split texel is ~4 cm; normal bias 1.6 texels stops acne stripes on
	# terrain and walls at a grazing sun, bias 0.02 keeps contact shadows attached (no peter-panning under props)
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 1.6
	sun.directional_shadow_pancake_size = 30.0
	sun.shadow_blur = 1.4
	sun.light_angular_distance = 0.6
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	add_child(sun)
	update_now()

## Tests can pin the clock; -1 = follow GameState.
func force_hour(h: float) -> void:
	_forced_hour = h
	update_now()

func current_hour() -> float:
	if _forced_hour >= 0.0:
		return _forced_hour
	if GameState.world.has("time"):
		return GameState.hour_float()
	return 10.0

var _upd_t := 0.0
func _process(delta: float) -> void:
	lightning = maxf(lightning - delta * 4.0, 0.0)
	# Performance (P33): the sky, environment and sun only move a fraction of a degree per second, so update them 5x a
	# second instead of every frame (every write re-dirties the sky material and environment). Lightning stays per frame.
	_upd_t -= delta
	if _upd_t > 0.0 and lightning <= 0.0:
		return
	_upd_t = 0.2
	update_now()

func set_weather(params: Dictionary) -> void:
	for k in params:
		if k == "lightning":
			lightning = float(params[k])
		elif weather.has(k):
			weather[k] = clampf(float(params[k]), 0.0, 1.0)
	update_now()

static func _sample(h: float) -> Dictionary:
	h = fposmod(h, 24.0)
	for i in KEYS.size() - 1:
		var a: Dictionary = KEYS[i]
		var b: Dictionary = KEYS[i + 1]
		if h >= a.h and h <= b.h:
			var t: float = (h - float(a.h)) / maxf(float(b.h) - float(a.h), 0.001)
			t = t * t * (3.0 - 2.0 * t)
			var out := {}
			for k in a:
				if k == "h":
					continue
				if a[k] is Color:
					out[k] = (a[k] as Color).lerp(b[k], t)
				else:
					out[k] = lerpf(a[k], b[k], t)
			return out
	return KEYS[0]

func update_now() -> void:
	if sun == null:
		return
	var h := current_hour()
	var k := _sample(h)
	# sun path: rises in the east (+X), arcs over the south (+Z), sets in the west
	var day_t := (h - SUNRISE) / (SUNSET - SUNRISE)
	var sun_elev := sin(clampf(day_t, -0.2, 1.2) * PI) * deg_to_rad(58.0)
	var sun_az := deg_to_rad(lerpf(-15.0, 195.0, clampf(day_t, -0.15, 1.15)))
	# moon: opposite arc through the night
	var night_t := fposmod(h - SUNSET, 24.0) / (24.0 - (SUNSET - SUNRISE))
	var moon_elev := deg_to_rad(18.0) + sin(clampf(night_t, 0.0, 1.0) * PI) * deg_to_rad(42.0)
	var moon_az := deg_to_rad(lerpf(20.0, 160.0, clampf(night_t, 0.0, 1.0)))

	var sun_vis := smoothstep(-0.03, 0.12, sun_elev)          # 0 when sun below horizon
	night_factor = 1.0 - smoothstep(-0.12, 0.10, sun_elev)
	var dir: Vector3
	var energy: float
	var is_moon := sun_elev < -0.02
	if not is_moon:
		dir = _dir(sun_elev, sun_az)
		energy = lerpf(0.0, 1.7, sun_vis) * (0.75 + 0.25 * smoothstep(0.1, 0.6, sun_elev))
	else:
		dir = _dir(moon_elev, moon_az)
		var moon_in := smoothstep(-0.02, -0.16, sun_elev)
		energy = 0.26 * moon_in      # v0.2.1: lower moon so pale roofs do not lift to white (AD r65)
	# DirectionalLight shines along -Z of its basis: point -Z from sky towards ground
	sun.global_basis = Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD)
	var cloud: float = weather.cloudiness
	var gloom: float = clampf(maxf(cloud - 0.35, 0.0) / 0.65 + weather.rain * 0.3 + weather.storm * 0.4, 0.0, 1.0)
	var grey := Color(0.55, 0.6, 0.68).lerp(Color(0.12, 0.14, 0.2), night_factor)
	sun.light_color = (k.light as Color).lerp(Color(0.85, 0.88, 0.95), gloom * 0.6)
	sun.light_energy = energy * lerpf(1.0, 0.35, gloom) + lightning * 3.0
	sun.shadow_opacity = lerpf(0.9, 0.6, night_factor) * lerpf(1.0, 0.4, gloom)
	# owner P4: a low sun threw long near-black stripes from every post across the paving. Soften and blur shadows below ~15 deg.
	var low := 1.0 - smoothstep(0.08, 0.3, sun_elev) if not is_moon else 0.0
	sun.shadow_opacity *= lerpf(1.0, 0.4, low)
	sun.shadow_blur = lerpf(1.4, 3.2, low)

	horizon = (k.hor as Color).lerp(grey, gloom * 0.7)
	env.ambient_light_color = (k.amb as Color).lerp(grey.lightened(0.2), gloom * 0.5)
	env.ambient_light_energy = k.amb_e * lerpf(1.0, 1.1, gloom) + lightning * 0.8
	env.fog_light_color = (k.fog as Color).lerp(grey.lightened(0.15), gloom * 0.7)
	env.fog_light_energy = 1.0
	env.fog_density = 0.0011 + weather.fog * 0.02 + weather.rain * 0.004
	env.fog_sky_affect = weather.fog * 0.8
	env.glow_intensity = lerpf(0.5, 0.9, night_factor)
	env.adjustment_saturation = lerpf(1.1, 0.75, night_factor) * lerpf(1.0, 0.8, gloom)
	cloud_tint = (k.cloud as Color).lerp(grey, gloom * 0.8)
	var top: Color = (k.top as Color).lerp(grey.darkened(0.15), gloom * 0.85)
	sky_mat.set_shader_parameter("top_color", Vector3(top.r, top.g, top.b))
	sky_mat.set_shader_parameter("horizon_color", Vector3(horizon.r, horizon.g, horizon.b))
	var ground: Color = horizon.lerp(Color(0.3, 0.36, 0.3), 0.5)
	sky_mat.set_shader_parameter("ground_color", Vector3(ground.r, ground.g, ground.b))
	sky_mat.set_shader_parameter("is_moon", 1.0 if is_moon else 0.0)
	if is_moon:
		sky_mat.set_shader_parameter("disc_color", Vector3(0.85, 0.9, 1.0) * (1.0 - gloom * 0.8))
		sky_mat.set_shader_parameter("disc_size", 0.045)
	else:
		var lc: Color = k.light
		sky_mat.set_shader_parameter("disc_color", Vector3(lc.r, lc.g, lc.b * 0.9) * (1.0 - gloom * 0.85))
		sky_mat.set_shader_parameter("disc_size", 0.04)
	sky_mat.set_shader_parameter("stars", night_factor * (1.0 - cloud))
	sky_mat.set_shader_parameter("cloud_color", Vector3(cloud_tint.r, cloud_tint.g, cloud_tint.b))
	# AD r87: the lavender floor kept night clouds bright; it fades out with night_factor so clouds sink to the horizon blue-grey
	var cs: Color = (cloud_tint * Color(0.76, 0.76, 0.96)).lerp(Color(0.72, 0.7, 0.92), 0.4 * (1.0 - night_factor)).darkened(gloom * 0.3)
	sky_mat.set_shader_parameter("cloud_shade", Vector3(cs.r, cs.g, cs.b))
	sky_mat.set_shader_parameter("cloud_cover", lerpf(0.42, 0.98, cloud))
	sky_mat.set_shader_parameter("glow_amount", (1.0 - night_factor) * (1.0 - gloom))

static func _dir(elev: float, az: float) -> Vector3:
	# az 0 = east (+X), 90deg = south (+Z)
	return Vector3(cos(elev) * cos(az), sin(elev), cos(elev) * sin(az)).normalized()

func is_night() -> bool:
	var h := fposmod(current_hour(), 24.0)
	return h >= 19.5 or h < 5.5
