class_name Lookdev
extends RefCounted
## Hearthvale look-dev helpers: one-call conversion of any imported model (KayKit or ours) to the
## shared storybook look, ready-made stylised materials, and a tuned Environment / sun preset.
##
##   Lookdev.apply(node)                 # every MeshInstance3D under node -> stylised materials
##   Lookdev.apply(node, "kaykit")       # stronger softening for flat KayKit pieces
##   Lookdev.apply(tree, "foliage")      # force foliage shader on every surface
##   world_env.environment = Lookdev.environment()
##   Lookdev.setup_sun($Sun)
## See src/lookdev/README.md.

const TOON_SHADER := preload("res://src/lookdev/shaders/toon.gdshader")
const FOLIAGE_SHADER := preload("res://src/lookdev/shaders/foliage.gdshader")
const STONE_SHADER := preload("res://src/lookdev/shaders/stone_moss.gdshader")
const WATER_SHADER := preload("res://src/lookdev/shaders/water_accent.gdshader")

## Uniform overrides per preset. Keys starting with "_" are options, not uniforms.
const PRESETS := {
	"default": {},
	# KayKit pieces are flat-coloured and hard-edged: more gradient, rim and paint to soften them.
	"kaykit": {"grad_strength": 0.9, "noise_strength": 0.08, "ld_rim_strength": 0.42, "ld_ramp_soft": 0.16,
		"_foliage_proxy_blend": 0.55},
	# gentle: barely-there stylisation (props held in hand, UI previews)
	"soft": {"noise_strength": 0.03, "ld_rim_strength": 0.2, "grad_strength": 0.4},
	# buildings: warm plaster/timber, more painted variation
	"building": {"noise_strength": 0.07, "grad_strength": 0.85, "noise_scale": 0.9},
	# nature: foliage/stone detection plus stronger moss
	"nature": {"_moss_amount": 0.75},
	# force a specific shader on every surface
	"toon": {"_kind": "toon"},
	"foliage": {"_kind": "foliage"},
	"stone": {"_kind": "stone"},
	"water": {"_kind": "water"},
}

static var _cache := {}
static var _wind_mult := 1.0
static var _wind_speed := 1.0

# ================================================================== public API

## Walks every MeshInstance3D under `node` (including node itself) and swaps each surface's
## material for a stylised ShaderMaterial, keeping albedo colour/texture, vertex colour, UV scale,
## emission, roughness and alpha scissor. Surface kinds are detected automatically:
##   foliage  - mesh named Canopy/Leaves/Foliage/Bush/Hedge, or material named leaf/foliage/canopy/blossom
##   stone    - material named stone/rock/cobble/moss/boulder (stone with moss on upward faces)
##   water    - material named water
##   toon     - everything else
## Alpha-blended materials and existing ShaderMaterials are left untouched.
## Materials are cached and shared, so calling this on many instances is cheap.
static func apply(node: Node, preset := "default") -> void:
	if node == null:
		return
	var opts: Dictionary = PRESETS.get(preset, {})
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			_apply_mesh_instance(n as MeshInstance3D, preset, opts)
		for c in n.get_children():
			stack.push_back(c)

## A fresh stylised material. kind: "toon" | "foliage" | "stone" | "water".
## params: any shader uniform, e.g. {"albedo": Color.RED, "emission": Color.ORANGE, "emission_energy": 2.0}.
static func material(kind := "toon", params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _shader_for(kind)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

static func toon_material(color: Color, emission := Color.BLACK, emission_energy := 0.0) -> ShaderMaterial:
	return material("toon", {"albedo": color, "emission": emission, "emission_energy": emission_energy})

static func foliage_material(color: Color, canopy_aabb := AABB(Vector3(-2.5, 2, -2.5), Vector3(5, 4, 5))) -> ShaderMaterial:
	var m := material("foliage", {"albedo": color})
	_set_canopy_params(m, canopy_aabb, 0.0)
	return m

static func water_material(radius := 1.0) -> ShaderMaterial:
	return material("water", {"radius": radius})

## Tuned WorldEnvironment preset: AgX tonemap, soft bloom, SSAO, light aerial fog, warm grade.
## `sky` = true gives a warm procedural sky; pass false to keep your own background/sky.
static func environment(sky := true) -> Environment:
	var e := Environment.new()
	if sky:
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color(0.38, 0.62, 0.92)
		sm.sky_horizon_color = Color(0.93, 0.86, 0.78)
		sm.sky_curve = 0.12
		sm.ground_bottom_color = Color(0.35, 0.42, 0.33)
		sm.ground_horizon_color = Color(0.88, 0.84, 0.76)
		sm.sun_angle_max = 22.0
		sm.sun_curve = 0.08
		var s := Sky.new()
		s.sky_material = sm
		e.background_mode = Environment.BG_SKY
		e.sky = s
		e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		e.ambient_light_sky_contribution = 0.7
		e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	else:
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.70, 0.88)    # cool fill -> soft, cool shadows
	e.ambient_light_energy = 0.9
	# AgX: gentle highlight roll-off, keeps saturated colours from clipping
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.1
	_try_set(e, "tonemap_agx_contrast", 1.15)
	# soft bloom on emissive things (lanterns, crystals, starwood, windows at night)
	e.glow_enabled = true
	e.glow_normalized = true
	e.glow_intensity = 0.75
	e.glow_strength = 1.0
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 0.95
	e.glow_hdr_scale = 2.0
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var levels := [0.0, 0.6, 1.0, 1.0, 0.6, 0.0, 0.0]
	for lvl in 7:
		e.set_glow_level(lvl, levels[lvl])
	# SSAO (Forward+/Mobile only; Compatibility ignores it)
	e.ssao_enabled = true
	e.ssao_radius = 1.4
	e.ssao_intensity = 1.6
	e.ssao_power = 1.4
	e.ssao_detail = 0.6
	e.ssao_light_affect = 0.15
	# light depth fog with aerial perspective (distant hills go soft and blue)
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	e.fog_light_color = Color(0.74, 0.82, 0.93)
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.18
	e.fog_density = 0.0011
	e.fog_aerial_perspective = 0.3
	e.fog_sky_affect = 0.1
	# warm, slightly saturated grade
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.02
	e.adjustment_contrast = 1.04
	e.adjustment_saturation = 1.12
	return e

## Golden-hour key light with soft shadows. Works on any DirectionalLight3D.
static func setup_sun(light: DirectionalLight3D) -> void:
	if light == null:
		return
	light.light_color = Color(1.0, 0.89, 0.74)
	light.light_energy = 1.25
	light.shadow_enabled = true
	light.shadow_blur = 2.0
	light.shadow_bias = 0.04
	light.shadow_normal_bias = 1.2
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	light.directional_shadow_max_distance = 90.0
	light.directional_shadow_blend_splits = true
	light.light_angular_distance = 1.5     # softer shadow edges in Forward+

## Scales wind on every foliage material Lookdev has made (1.0 = calm default, ~3 = stormy).
## Weather/World can call this whenever the wind changes; new conversions pick it up too.
static func set_wind(multiplier: float, speed := 1.0) -> void:
	_wind_mult = multiplier
	_wind_speed = speed
	for m in _cache.values():
		var sm := m as ShaderMaterial
		if sm and sm.shader == FOLIAGE_SHADER:
			sm.set_shader_parameter("wind_strength", float(sm.get_meta("base_wind", 0.06)) * multiplier)
			sm.set_shader_parameter("wind_speed", speed)

## Clears the material cache (e.g. after changing PRESETS at runtime).
static func clear_cache() -> void:
	_cache.clear()

# ================================================================== internals

static func _shader_for(kind: String) -> Shader:
	match kind:
		"foliage": return FOLIAGE_SHADER
		"stone": return STONE_SHADER
		"water": return WATER_SHADER
	return TOON_SHADER

static func _try_set(obj: Object, prop: String, value: Variant) -> void:
	for p in obj.get_property_list():
		if p.name == prop:
			obj.set(prop, value)
			return

static func _apply_mesh_instance(mi: MeshInstance3D, preset: String, opts: Dictionary) -> void:
	var mesh := mi.mesh
	if mesh == null:
		return
	if mi.material_override != null:
		var conv := _convert(mi.material_override, mi, mesh, -1, preset, opts)
		if conv:
			mi.material_override = conv
		return
	for s in mesh.get_surface_count():
		var src: Material = mi.get_surface_override_material(s)
		if src == null:
			src = mesh.surface_get_material(s)
		var conv := _convert(src, mi, mesh, s, preset, opts)
		if conv:
			mi.set_surface_override_material(s, conv)

static func _detect_kind(mi: MeshInstance3D, src: Material, opts: Dictionary) -> String:
	if opts.has("_kind"):
		return opts["_kind"]
	var nm := String(mi.name).to_lower()
	var mn := (src.resource_name if src else "").to_lower()
	for k in ["canopy", "leaves", "foliage", "bush", "hedge"]:
		if k in nm:
			return "foliage"
	for k in ["leaf", "foliage", "canopy", "blossom"]:
		if k in mn:
			return "foliage"
	if "water" in mn:
		return "water"
	for k in ["stone", "rock", "cobble", "moss", "boulder"]:
		if k in mn and not ("glow" in mn):
			return "stone"
	return "toon"

static func _convert(src: Material, mi: MeshInstance3D, mesh: Mesh, surface: int, preset: String, opts: Dictionary) -> Material:
	if src is ShaderMaterial:
		return null
	var std := src as BaseMaterial3D
	if std and std.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
			and std.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		return null
	var kind := _detect_kind(mi, src, opts)
	var has_vc := false
	if surface >= 0 and mesh is ArrayMesh:
		has_vc = (mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR) != 0
	var key := "%d|%d|%s|%s|%s" % [src.get_instance_id() if src else 0, mesh.get_instance_id(), kind, preset, has_vc]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.shader = _shader_for(kind)
	m.resource_name = "lookdev_%s_%s" % [kind, src.resource_name if src else "default"]
	var aabb := mesh.get_aabb()
	var mname := (src.resource_name if src else "").to_lower()
	if std:
		m.set_shader_parameter("albedo", std.albedo_color)
		if std.albedo_texture:
			m.set_shader_parameter("albedo_tex", std.albedo_texture)
			m.set_shader_parameter("use_albedo_tex", true)
		if kind == "toon":
			m.set_shader_parameter("uv1_scale", std.uv1_scale)
			m.set_shader_parameter("uv1_offset", std.uv1_offset)
			m.set_shader_parameter("roughness", std.roughness)
			m.set_shader_parameter("metallic", std.metallic)
		if std.vertex_color_use_as_albedo or has_vc:
			m.set_shader_parameter("use_vertex_color", true)
		if std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
			m.set_shader_parameter("alpha_scissor", std.alpha_scissor_threshold)
		if std.emission_enabled:
			m.set_shader_parameter("emission", std.emission)
			m.set_shader_parameter("emission_energy", std.emission_energy_multiplier)
			if kind == "toon" and std.emission_texture:
				m.set_shader_parameter("emission_tex", std.emission_texture)
				m.set_shader_parameter("use_emission_tex", true)
			if "glow" in mname or "star" in mname or "crystal" in mname or "magic" in mname:
				m.set_shader_parameter("emission_pulse", 0.25)
	elif has_vc:
		m.set_shader_parameter("use_vertex_color", true)
	match kind:
		"toon":
			# per-mesh painterly gradient over the mesh height
			m.set_shader_parameter("grad_bottom", aabb.position.y)
			m.set_shader_parameter("grad_top", aabb.end.y)
		"foliage":
			_set_canopy_params(m, aabb, float(opts.get("_foliage_proxy_blend", 0.0)))
		"stone":
			if opts.has("_moss_amount"):
				m.set_shader_parameter("moss_amount", opts["_moss_amount"])
			if "nomoss" in mname or "ore" in mname or "vein" in mname or "crystal" in mname:
				m.set_shader_parameter("moss_amount", 0.0)
		"water":
			m.set_shader_parameter("radius", maxf(aabb.size.x, aabb.size.z) * 0.5)
	for k in opts:
		if not String(k).begins_with("_"):
			m.set_shader_parameter(k, opts[k])
	_cache[key] = m
	return m

static func _set_canopy_params(m: ShaderMaterial, aabb: AABB, proxy_blend: float) -> void:
	m.set_shader_parameter("proxy_center", aabb.get_center())
	m.set_shader_parameter("proxy_radii", aabb.size * 0.5)
	m.set_shader_parameter("proxy_blend", proxy_blend)
	var base := 0.0 if aabb.position.y > 0.3 else aabb.position.y
	m.set_shader_parameter("sway_base", base)
	m.set_shader_parameter("sway_height", maxf(aabb.end.y - base, 0.5))
	# bigger trees sway a little more, small bushes barely move
	var w := clampf(aabb.end.y * 0.012, 0.015, 0.12)
	m.set_meta("base_wind", w)
	m.set_shader_parameter("wind_strength", w * _wind_mult)
	m.set_shader_parameter("wind_speed", _wind_speed)
