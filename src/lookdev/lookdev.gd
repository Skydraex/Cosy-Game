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
const MIRROR_SHADER := preload("res://src/lookdev/shaders/mirror.gdshader")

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

## Texture library root (Materials team): res://assets/textures/<set>/<set>_albedo|normal|roughness|ao.png (+ <set>.json {"tile_m": 2.0})
const TEX_ROOT := "res://assets/textures/"
## Material name (as authored in our GLBs / KayKit) -> texture-set candidates (first that exists wins) and whether the
## material's own colour tints the texture (true for near-neutral sets like plaster/roof/fabric; false for full-colour
## sets; a float = tint by the colour lerped that far towards white, for full-colour sets that still need variety).
const MAT_TEXTURES := [
	# merged building groups (tools/envart/envlib.py merge_parts): colour lives in the vertex colour, the texture is
	# normalised to a neutral mean (GROUP_NORM) so it only adds detail
	["m_plaster", ["plaster_wash", "plaster_clean"], true],     # AD r100: soft lime wash + grain, not flat white
	["m_roof", ["roof_shingle_clay"], true],
	["m_thatch", ["thatch"], true],
	["m_wood", ["wood_planks_tint"], true],
	["m_stone", ["fieldstone"], 0.0],
	["m_palette", [], false],
	["plaster", ["plaster_wash", "plaster_clean", "plaster"], true],
	["roof_slate", ["roof_shingle_slate", "roof_slate"], true],
	["roof_moss", ["roof_mossy", "roof_shingle_wood", "roof_shingle_clay"], false],
	["roof_terracotta", ["roof_terracotta", "roof_shingle_clay"], false],
	["roof", ["roof_shingle_clay", "roof_shingles", "roof_shingle_wood"], true],
	["thatch", ["thatch", "thatch_straw"], false],
	["hay", ["thatch_straw", "thatch"], false],
	["timber", ["wood_beam", "wood_planks"], false],
	["wood_dark", ["wood_beam", "wood_planks"], false],
	["wood_honey", ["wood_beam_honey", "wood_planks"], false],
	["wood_light", ["wood_beam_honey", "wood_planks"], 0.5],
	["log_end", ["wood_endgrain", "log_end"], false],
	["door_green", ["wood_planks_sage", "wood_planks_painted", "wood_planks"], 0.6],
	["door_teal", ["wood_planks_teal", "wood_planks_painted", "wood_planks"], 0.6],
	["door_red", ["wood_planks_rose", "wood_planks_painted", "wood_planks"], 0.6],
	["door", ["wood_planks_painted", "wood_planks"], 0.15],
	["shutter", ["wood_planks_painted", "wood_planks"], 0.15],
	["plank", ["wood_planks"], false],
	["wood", ["wood_planks"], 0.55],
	["bark_birch_mark", ["bark_birch"], 0.0],      # the dark lenticel strips: a float tint is honoured for full-colour sets, so they stay near-black
	["bark_birch", ["bark_birch"], false],            # v0.2.1: the set is painted full colour now (cream/grey, lenticels, knots, peeling)
	["bark_maple", ["bark_maple", "bark_oak"], false],
	["bark_elder", ["bark_elder", "bark_oak"], false],
	["bark_star", ["bark_starwood", "bark_birch"], true],
	["bark_dark", ["bark_cherry", "bark_oak"], false],   # blossom boughs (AD r90: soft bark, no ink lines)
	["bark_pine", ["bark_pine", "bark_oak"], false],   # firs (AD: north-cliff pine bark without ink lines)
	["bark", ["bark_oak"], false],
	["brick", ["brick"], false],
	["chimney_pot", ["terracotta", "brick"], true],
	["cobble", ["cobble", "fieldstone"], false],
	["stone_path", ["cobble", "fieldstone"], false],
	["rock_starstone", ["rock_cool", "rock"], true],
	["rock", ["rock", "fieldstone"], true],
	["stone_path", ["flagstone", "cobble"], false],
	["stone_block", ["rock", "stone_foundation", "flagstone"], true],
	["stone_warm", ["fieldstone"], 0.45],
	["stone_cool", ["fieldstone"], 0.45],
	["fieldstone", ["fieldstone"], 0.55],
	["stone_cream", ["plaster_clean", "plaster"], true],     # carved cream stone (fountain bowls): smooth, no grass joints
	["stone", ["fieldstone", "cobble", "rock"], true],
	["ore_copper", ["metal_copper"], false],
	["ore_iron", ["metal_iron"], 0.4],
	["ore_gold", ["metal_gold", "metal_brass"], false],
	["iron", ["metal_iron"], true],
	["brass", ["metal_brass", "metal_iron"], true],
	["gold_paint", ["metal_brass"], true],
	["copper_metal", ["metal_copper", "metal_iron"], true],
	["burlap", ["fabric_burlap", "fabric_canvas"], true],
	["rope", ["rope"], true],
	["cloth_red", ["fabric_awning_red", "fabric_canvas"], true],
	["cloth_teal", ["fabric_awning_teal", "fabric_canvas"], true],
	["cloth", ["fabric_canvas", "fabric_cotton"], true],
	["paper", ["paper", "fabric_canvas"], true],
	["leather", ["leather"], true],
	["soil", ["dirt", "ground_dirt"], true],
]

## Tint-ready roof sets: softer dusty tints than the raw palette (review v2.2: royal blue / violet were too loud in shade).
const ROOF_TINTS := {"roof_blue": "#8C9DB8", "roof_plum": "#9C7488", "roof_slate": "#7E8696", "roof_moss": "#8B9A6C",
	"roof": "#B98A78"}

## 1 / linear mean albedo of each group's texture set: texture x this = detail around 1.0, the vertex colour supplies the hue.
const GROUP_NORM := {"m_plaster": Color(1.567, 1.658, 1.842), "m_roof": Color(1.724, 1.739, 1.730),
	"m_thatch": Color(1.582, 1.658, 1.808), "m_wood": Color(1.876, 1.876, 1.876), "m_stone": Color(2.388, 2.741, 3.193),
	"rock_cliff": Color(3.557, 3.788, 4.232)}

static var _cache := {}
static var _tex_sets := {}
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

## Stylised mirror glass (fake reflection gradient + sliding glints; no real-time reflection). Also applied
## automatically by `apply()` to any material named `mirror*`.
static func mirror_material() -> ShaderMaterial:
	return material("mirror")

static func water_material(radius := 1.0) -> ShaderMaterial:
	return material("water", {"radius": radius})

## A stylised-PBR material from the texture library: `Lookdev.textured("plaster", 1.0, Color("#f6d6c8"))`.
## uv_scale multiplies the set's natural repeat (UVs in metres -> 1 repeat per tile_m metres). triplanar = world-space
## projection (terrain, rocks, anything without good UVs). Missing sets fall back to a flat-colour toon material.
static func textured(set_name: String, uv_scale := 1.0, tint := Color.WHITE, triplanar := false, kind := "toon") -> ShaderMaterial:
	var m := material(kind, {"albedo": tint})
	_apply_set(m, set_name, uv_scale, triplanar)
	return m

## True if the texture set exists in the library.
static func has_texture_set(set_name: String) -> bool:
	return not _load_set(set_name).is_empty()

## Tuned WorldEnvironment preset: AgX tonemap, soft bloom, SSAO, light aerial fog, warm grade.
## `sky` = true gives a warm procedural sky; pass false to keep your own background/sky.
static func environment(sky := true) -> Environment:
	var e := Environment.new()
	if sky:
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color("#4F9BE0")
		sm.sky_horizon_color = Color("#EADFC2")
		sm.sky_curve = 0.12
		sm.ground_bottom_color = Color("#5E7C46")
		sm.ground_horizon_color = Color("#D9D2B4")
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
	e.ambient_light_color = Color(0.6, 0.58, 0.9)    # cool fill -> soft, cool shadows
	e.ambient_light_energy = 0.5
	# AgX: gentle highlight roll-off, keeps saturated colours from clipping
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.0
	_try_set(e, "tonemap_agx_contrast", 1.15)
	# soft bloom on emissive things (lanterns, crystals, starwood, windows at night)
	e.glow_enabled = true
	e.glow_normalized = true
	e.glow_intensity = 0.55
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
	e.fog_light_color = Color(0.55, 0.72, 0.92)
	e.fog_light_energy = 1.0
	e.fog_sun_scatter = 0.18
	e.fog_density = 0.0006
	e.fog_aerial_perspective = 0.6
	e.fog_sky_affect = 0.1
	# warm, slightly saturated grade
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.02
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 1.12
	return e

## Golden-hour key light with soft shadows. Works on any DirectionalLight3D.
static func setup_sun(light: DirectionalLight3D) -> void:
	if light == null:
		return
	light.light_color = Color("#FFE7C2")
	light.light_energy = 1.7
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

static func _load_set(set_name: String) -> Dictionary:
	if _tex_sets.has(set_name):
		return _tex_sets[set_name]
	var d := {}
	var base := TEX_ROOT + set_name + "/" + set_name
	var slots := {"albedo": ["albedo", "basecolor", "diffuse", "color"], "normal": ["normal", "nrm", "normal_gl"],
		"roughness": ["roughness", "rough"], "ao": ["ao", "occlusion"], "orm": ["orm"]}
	for slot in slots:
		for suf in slots[slot]:
			var path := "%s_%s.png" % [base, suf]
			if ResourceLoader.exists(path):
				# a texture mid-reimport exists but fails to load: skip it rather than bind a null sampler (renders white)
				var tex = load(path)
				if tex != null:
					d[slot] = tex
					break
	if not d.is_empty():
		d["tile_m"] = Vector2(2.0, 2.0)
		var jp := base + ".json"
		if FileAccess.file_exists(jp):
			var j = JSON.parse_string(FileAccess.get_file_as_string(jp))
			if j is Dictionary and j.has("tint_ready"):
				d["tint_ready"] = bool(j["tint_ready"])
			if j is Dictionary and j.has("tile_m"):
				var t = j["tile_m"]
				d["tile_m"] = Vector2(float(t[0]), float(t[1])) if t is Array else Vector2(float(t), float(t))
	_tex_sets[set_name] = d
	return d

static func _apply_set(m: ShaderMaterial, set_name: String, uv_scale: float, triplanar: bool) -> bool:
	var d := _load_set(set_name)
	if d.is_empty():
		return false
	if d.has("albedo"):
		m.set_shader_parameter("albedo_tex", d["albedo"])
		m.set_shader_parameter("use_albedo_tex", true)
	if d.has("normal"):
		m.set_shader_parameter("normal_tex", d["normal"])
		m.set_shader_parameter("use_normal_tex", true)
	if d.has("roughness"):
		m.set_shader_parameter("roughness_tex", d["roughness"])
		m.set_shader_parameter("use_roughness_tex", true)
	if d.has("ao"):
		m.set_shader_parameter("ao_tex", d["ao"])
		m.set_shader_parameter("use_ao_tex", true)
	elif d.has("orm"):
		m.set_shader_parameter("ao_tex", d["orm"])
		m.set_shader_parameter("use_ao_tex", true)
		m.set_shader_parameter("roughness_tex", d["orm"])
		m.set_shader_parameter("use_roughness_tex", true)
	var tile: Vector2 = d["tile_m"]
	m.set_shader_parameter("uv1_scale", Vector3(uv_scale / tile.x, uv_scale / tile.y, 1.0))
	m.set_shader_parameter("use_triplanar", triplanar)
	m.set_shader_parameter("triplanar_scale", uv_scale / tile.x)
	m.set_meta("texture_set", set_name)
	return true

## Looks up the texture set for a material name. Returns [set_name, tint_with_colour] or [] if none applies.
static func _texture_for_material(mname: String) -> Array:
	# a library set with exactly the material's name wins (roof_rose, roof_teal, brick, fieldstone, rope, ...)
	var base := mname.get_slice(".", 0)
	if has_texture_set(base) and not base in ["roof_slate", "fieldstone"]:
		var tr := bool(_load_set(base).get("tint_ready", false))
		# coloured plaster variants have exposed-patch blotches: plaster goes through the table (clean + tint)
		if not base.begins_with("plaster"):
			return [base, tr]
	for row in MAT_TEXTURES:
		if String(row[0]) in mname:
			for cand in row[1]:
				if has_texture_set(cand):
					# the library says whether a set is neutral (tint with our colour) or full-colour
					var d := _load_set(cand)
					if d.has("tint_ready"):
						return [cand, true if d["tint_ready"] else (row[2] if row[2] is float else false)]
					return [cand, row[2]]
			return []
	return []

static func _shader_for(kind: String) -> Shader:
	match kind:
		"foliage": return FOLIAGE_SHADER
		"stone": return STONE_SHADER
		"water": return WATER_SHADER
		"mirror": return MIRROR_SHADER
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
	if mn.begins_with("mirror"):
		return "mirror"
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
		if std.normal_enabled and std.normal_texture:
			m.set_shader_parameter("normal_tex", std.normal_texture)
			m.set_shader_parameter("use_normal_tex", true)
			m.set_shader_parameter("normal_strength", std.normal_scale)
		if std.roughness_texture:
			m.set_shader_parameter("roughness_tex", std.roughness_texture)
			m.set_shader_parameter("use_roughness_tex", true)
		if std.ao_enabled and std.ao_texture:
			m.set_shader_parameter("ao_tex", std.ao_texture)
			m.set_shader_parameter("use_ao_tex", true)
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
	# texture library by material name (only for untextured sources: never override an authored texture)
	if kind in ["toon", "stone"] and not opts.has("_no_textures") and (std == null or std.albedo_texture == null):
		var tm := _texture_for_material(mname)
		if not tm.is_empty():
			_apply_set(m, tm[0], 1.0, kind == "stone" or bool(opts.get("_triplanar", false)))
			if String(tm[0]).begins_with("bark_"):
				m.set_shader_parameter("normal_strength", 0.55)
			if String(tm[0]).begins_with("metal_"):
				m.set_shader_parameter("metallic", 0.85)
			var tint = tm[1]
			if tint is bool and not tint:
				m.set_shader_parameter("albedo", Color(1, 1, 1))
			elif tint is float:
				var c: Color = std.albedo_color if std else Color.WHITE
				m.set_shader_parameter("albedo", c.lerp(Color.WHITE, tint))
			m.set_shader_parameter("noise_strength", 0.03)
			var gk := mname.get_slice(".", 0)
			if GROUP_NORM.has(gk):
				# `albedo` is a source_color uniform (sRGB in, linearised by Godot): pass the sRGB encoding of the linear factor
				m.set_shader_parameter("albedo", (GROUP_NORM[gk] as Color).linear_to_srgb())
				m.set_shader_parameter("use_vertex_color", true)
				if gk == "m_stone":
					m.set_shader_parameter("tex_saturation", 0.6)     # the fieldstone set is orange: keep its detail, not its hue
			# AD colour pass: dusty roofs (the lavender shade pushes saturated blue/plum to royal/violet) and warm wall stone
			if ROOF_TINTS.has(mname.get_slice(".", 0)) and tint is bool and tint:
				m.set_shader_parameter("albedo", Color(ROOF_TINTS[mname.get_slice(".", 0)]))
			elif mname.begins_with("roof") and String(tm[0]) in ["roof_teal", "roof_slate", "roof_rose", "roof_terracotta"]:
				m.set_shader_parameter("tex_saturation", 0.8)
			if String(tm[0]) == "fieldstone":
				var a: Color = m.get_shader_parameter("albedo")
				m.set_shader_parameter("albedo", Color(a.r * 1.10, a.g * 1.0, a.b * 0.84, a.a))
				m.set_shader_parameter("tex_saturation", 0.7)
				m.set_shader_parameter("tex_variation", 0.12)
				m.set_shader_parameter("stone_cool", Vector3(0.97, 0.97, 0.98))
	match kind:
		"toon":
			# per-mesh painterly gradient over the mesh height
			m.set_shader_parameter("grad_bottom", aabb.position.y)
			m.set_shader_parameter("grad_top", aabb.end.y)
		"foliage":
			_set_canopy_params(m, aabb, float(opts.get("_foliage_proxy_blend", 0.0)))
			if "leafcard" in mname:
				# alpha-cut leaf-cluster cards: UVs point straight into the Materials team's leaves_atlas cells
				var d := _load_set("leaves_atlas")
				# never a white quad: without the atlas the cards fall back to painted leaf-mid green
				m.set_shader_parameter("albedo", Color(1, 1, 1) if d.has("albedo") else Color("#5C9C3A"))
				m.set_shader_parameter("alpha_scissor", 0.45)
				m.set_shader_parameter("uv1_scale", Vector3.ONE)
				m.set_shader_parameter("hue_variation", 0.05)
				if d.has("albedo"):
					m.set_shader_parameter("albedo_tex", d["albedo"])
					m.set_shader_parameter("use_albedo_tex", true)
				if d.has("normal"):
					m.set_shader_parameter("normal_tex", d["normal"])
					m.set_shader_parameter("use_normal_tex", true)
					m.set_shader_parameter("normal_strength", 0.5)
				m.set_shader_parameter("inner_strength", 0.25)
				m.set_shader_parameter("noise_strength", 0.04)
			elif "leafcore" in mname:
				# dark inner volume behind the cards: must never out-shine them (no backlight glow, no sunny top, no rim)
				m.set_shader_parameter("translucency", 0.0)
				m.set_shader_parameter("top_tint", Vector3(1.0, 1.0, 1.0))
				m.set_shader_parameter("inner_strength", 0.3)
				m.set_shader_parameter("hue_variation", 0.05)
				m.set_shader_parameter("rim_keep", 0.0)
				m.set_shader_parameter("wrap", 0.25)
				m.set_shader_parameter("noise_strength", 0.04)
				m.set_shader_parameter("core_dim", 1.0)     # leaf-shadow green, never black (AD round 28)
		"stone":
			if opts.has("_moss_amount"):
				m.set_shader_parameter("moss_amount", opts["_moss_amount"])
			if "nomoss" in mname or "ore" in mname or "vein" in mname or "crystal" in mname:
				m.set_shader_parameter("moss_amount", 0.0)
			elif mname.begins_with("rock_cliff"):
				# chunky-slab cliffs (Props' kit) + boulders: one soft painted gradient per slab (slab tone in vertex colour), a soft
				# moss cap only on upward faces, damp-earth blend at the foot so the piece sits in the terrain
				m.set_shader_parameter("moss_amount", 0.55)
				m.set_shader_parameter("moss_threshold", 0.62)
				m.set_shader_parameter("moss_softness", 0.22)
				m.set_shader_parameter("moss_noise_scale", 0.45)
				m.set_shader_parameter("stone_noise_strength", 0.05)
				m.set_shader_parameter("stone_noise_scale", 0.25)
				m.set_shader_parameter("normal_strength", 0.6)
				m.set_shader_parameter("tex_variation", 0.15)
				m.set_shader_parameter("base_blend_h", 0.9)
			elif "stone_block" in mname or "stone_path" in mname or "stone_cream" in mname or "cobble" in mname or mname.begins_with("m_stone"):
				# dressed building stone: moss only in the crevices, not caps
				m.set_shader_parameter("moss_amount", 0.25)
				m.set_shader_parameter("moss_threshold", 0.8)
		"water":
			m.set_shader_parameter("radius", maxf(aabb.size.x, aabb.size.z) * 0.5)
	if kind == "stone" and mname.get_slice(".", 0).ends_with("_cliff"):
		# any cliff-kit rock (Props' stone_cream_cliff, rock_cliff): damp-earth blend at the foot so it sits in the terrain
		m.set_shader_parameter("base_blend_h", 0.9)
		# warm sandstone with grey, never plum/purple (AD since r15; World r86 frame): the lavender shadow bounce times the warm
		# slab tone gave plum-brown, so cliffs bounce a warm grey instead, the noise drift stays warm-neutral, and the value is lifted
		m.set_shader_parameter("ld_shadow_tint", Vector3(0.86, 0.82, 0.78))
		m.set_shader_parameter("ld_shadow_fill", 0.22)
		m.set_shader_parameter("stone_cool", Vector3(0.95, 0.95, 0.94))
		m.set_shader_parameter("stone_warm", Vector3(1.06, 1.01, 0.92))
		var al: Color = m.get_shader_parameter("albedo")
		m.set_shader_parameter("albedo", Color(minf(al.r * 1.12, 1.0), minf(al.g * 1.10, 1.0), minf(al.b * 1.02, 1.0), al.a))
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
