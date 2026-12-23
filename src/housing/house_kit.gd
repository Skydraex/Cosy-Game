class_name HouseKit
extends RefCounted
## Housing kit: shared dimensions (keep in sync with tools/housing/hkit.py), blueprint catalogue,
## room styles and the GLB piece loader (materials swapped for house.gdshader on first load).

const DIR := "res://assets/custom/housing/"
const U := 1.5                 # house grid unit (m)
const T := 0.30                # wall thickness, inward from the room boundary
const FLOOR_Y := 0.20          # walking surface inside
const STONE_TOP := 0.85
const WALL_H := 3.60
const OPEN_HALF := 0.64        # half width of a doorway / arch opening
const ARCH_SPRING := 2.50
const CUT_KEEP := 0.95         # cut-away keeps walls below this height (the stone base) when you're inside
const SIDES := ["N", "E", "S", "W"]
const SIDE_YAW := {"N": 0.0, "E": -PI / 2.0, "S": PI, "W": PI / 2.0}
const RIDGE := {3: 2.4, 5: 3.3, 10: 5.0}

## Blueprints (item id == blueprint id). cost = materials consumed on construction (plus the blueprint).
const BLUEPRINTS := [
	{"id": "blueprint_room_3x3", "name": "Cosy Nook Blueprint", "size": 3, "price": 400,
		"cost": {"plank": 20, "stone": 15}, "xp": 60, "note": "Cosy! Perfect for a reading nook or a very small party. - R :)",
		"desc": "A snug 3×3 room (4.5 m). Attach it to a doorway of your house."},
	{"id": "blueprint_room_5x5", "name": "Family Room Blueprint", "size": 5, "price": 1200,
		"cost": {"plank": 40, "stone": 30, "oak_log": 10}, "xp": 150, "note": "Room for a table AND friends! - R",
		"desc": "A roomy 5×5 room (7.5 m) with space for a proper kitchen or bedroom."},
	{"id": "blueprint_room_10x10", "name": "Great Hall Blueprint", "size": 10, "price": 4000,
		"cost": {"plank": 80, "stone": 60, "oak_log": 25, "iron_bar": 8}, "xp": 400, "note": "A GRAND HALL. You could fit a dance in here. Marigold already asked. - R",
		"desc": "A grand 10×10 hall (15 m) under a sweeping roof."},
]

## Room styles: roof colour / plaster tint / roof kind / chimney. Tints are sRGB.
const STYLES := [
	{"name": "Teal Shingle", "roof": Color("#4ea6a3"), "plaster": Color("#fff6e4"), "kind": "shingle", "chimney": true},
	{"name": "Dusty Rose", "roof": Color("#d48c8c"), "plaster": Color("#fffaf2"), "kind": "shingle", "chimney": false},
	{"name": "Honey Thatch", "roof": Color("#8fae74"), "plaster": Color("#fff0de"), "kind": "thatch", "chimney": true},
]

static var _scenes: Dictionary = {}
static var _prepared: Dictionary = {}
static var mat_glass: ShaderMaterial = null

static func blueprint(id: String) -> Dictionary:
	for b in BLUEPRINTS:
		if b.id == id: return b
	return {}

static func blueprint_for_size(n: int) -> Dictionary:
	for b in BLUEPRINTS:
		if int(b.size) == n: return b
	return {}

static func is_blueprint(id: String) -> bool:
	return not blueprint(id).is_empty()

static func style(i: int) -> Dictionary:
	return STYLES[posmod(i, STYLES.size())]

static func half(n: int) -> float:
	return n * U * 0.5

## Items the shop/inventory need (registered by HousingManager only if Gameplay hasn't already).
static func item_defs() -> Array:
	var out := []
	for b in BLUEPRINTS:
		out.append({"id": b.id, "name": b.name, "category": "building", "desc": b.desc, "stack": 10,
			"buy": int(b.price), "sell": int(b.price) / 4, "icon": icon_path(b.id),
			"model": DIR + "room_%d_preview.glb" % int(b.size) if ResourceLoader.exists(DIR + "room_%d_preview.glb" % int(b.size)) else ""})
	return out

static func icon_path(id: String) -> String:
	var shared := "res://assets/icons/%s.png" % id
	return shared if ResourceLoader.exists(shared) else DIR + "icons/%s.png" % id

# ------------------------------------------------------------------ materials
## Surface table: glTF material name (from tools/housing) -> texture-set candidates (first one present wins),
## tint (0 none, 1 plaster, 2 roof), base colour (fallback, or multiplier for tint-ready sets) and extras.
const TEX_DIR := "res://assets/textures/"
const SURFACES := {
	"hs_plaster": {"sets": ["plaster_clean", "plaster"], "tint": 1, "color": Color(1, 1, 1), "fallback": Color("#f2e7d3"), "base_dirt": 1.0, "normal": 0.7},
	"hs_timber": {"sets": ["wood_beam_walnut", "wood_beam"], "color": Color(0.92, 0.9, 0.9), "fallback": Color("#5e3a24"), "soften": 0.05},
	# three wood values (AD r23): dark walnut beams, mid floor/trim, light pine furniture
	"hs_wood": {"sets": ["wood_beam_honey", "wood_beam"], "color": Color(0.84, 0.8, 0.78), "fallback": Color("#8c5a36"), "soften": 0.14, "sat": 0.85, "normal": 0.6},
	"hs_pine": {"sets": ["wood_beam_honey", "wood_beam"], "color": Color(1.1, 1.08, 1.02), "fallback": Color("#c9a070"), "soften": 0.17, "sat": 0.78, "normal": 0.5},
	"hs_door": {"sets": ["wood_planks_honey", "wood_beam_honey", "wood_beam"], "color": Color(1.05, 0.97, 0.9), "fallback": Color("#a5683a"), "soften": 0.14},
	"hs_floor": {"sets": ["wood_planks"], "color": Color(0.7, 0.61, 0.56), "fallback": Color("#8f6a48"), "soften": 0.13, "sat": 0.85},
	"hs_stone": {"sets": ["fieldstone", "stone_foundation", "cobble"], "color": Color(1, 1, 1), "fallback": Color("#c2b4a0")},
	"hs_roof": {"sets": ["roof_shingle_slate", "roof_shingle_clay", "roof_slate"], "tint": 2, "color": Color(1, 1, 1), "fallback": Color(1, 1, 1), "moss": 0.5},
	"hs_thatch": {"sets": ["thatch", "thatch_straw"], "color": Color("#e8c27c"), "fallback": Color("#d9b062"), "normal": 1.2},
	"hs_paint": {"sets": ["wood_planks_painted"], "tint": 2, "color": Color(1.1, 1.1, 1.1), "fallback": Color(1, 1, 1), "soften": 0.2, "sat": 0.7, "tint_gamma": 0.6},
	"hs_metal": {"sets": ["metal_iron"], "color": Color(1, 1, 1), "fallback": Color("#4b4450"), "metallic": 0.5, "rough": 0.45},
	"hs_brass": {"sets": ["metal_brass"], "color": Color(1, 1, 1), "fallback": Color("#e0b550"), "metallic": 0.7, "rough": 0.35},
	"hs_cloth": {"sets": ["fabric_cotton", "fabric_linen", "fabric_canvas"], "color": Color(1, 1, 1), "fallback": Color(1, 1, 1), "sat": 1.0, "vcol_gamma": 0.86},
	"hs_rope": {"sets": ["rope"], "color": Color(1, 1, 1), "fallback": Color("#c9a46a")},
	"hs_copper": {"sets": ["metal_copper"], "color": Color(1, 1, 1), "fallback": Color("#c87a4a"), "metallic": 0.6, "rough": 0.4},
	"hs_main": {"sets": [], "color": Color(1, 1, 1), "sat": 0.95, "vcol_gamma": 0.9},
}

static var _mats: Dictionary = {}
static var mat_fire: ShaderMaterial = null
static var mat_glass_in: ShaderMaterial = null
static var _shader: Shader = null

static func _ensure_mats() -> void:
	if _shader: return
	_shader = load("res://src/housing/house.gdshader")
	mat_glass = ShaderMaterial.new()
	mat_glass.shader = _shader
	mat_glass.set_shader_parameter("is_glass", true)
	mat_glass_in = ShaderMaterial.new()
	mat_glass_in.shader = _shader
	mat_glass_in.set_shader_parameter("is_glass", true)
	mat_glass_in.set_shader_parameter("glass_inside", true)
	mat_fire = ShaderMaterial.new()
	var fs := Shader.new()
	fs.code = """shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float f = 0.75 + 0.25 * sin(TIME * 13.0 + wp.x * 9.0) * sin(TIME * 7.3 + wp.z * 5.0);
	vec3 hot = vec3(1.0, 0.86, 0.45);
	vec3 warm = vec3(1.0, 0.45, 0.12);
	ALBEDO = mix(warm, hot, COLOR.g) * 2.2 * f;
}"""
	mat_fire.shader = fs

## The ShaderMaterial for a kit surface (shared by every room).
static func surface_material(mname: String) -> ShaderMaterial:
	_ensure_mats()
	var key := mname
	for k in SURFACES:
		if mname.begins_with(k): key = k
	if mname.begins_with("hs_glassin"): return mat_glass_in
	if mname.begins_with("hs_glass"): return mat_glass
	if mname.begins_with("hs_fire"): return mat_fire
	if _mats.has(key): return _mats[key]
	var d: Dictionary = SURFACES.get(key, SURFACES.hs_main)
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tint_mode", int(d.get("tint", 0)))
	m.set_shader_parameter("base_dirt", float(d.get("base_dirt", 0.0)))
	m.set_shader_parameter("moss_amount", float(d.get("moss", 0.0)))
	m.set_shader_parameter("metallic", float(d.get("metallic", 0.0)))
	m.set_shader_parameter("roughness", float(d.get("rough", 0.85)))
	m.set_shader_parameter("soften", float(d.get("soften", 0.0)))
	m.set_shader_parameter("vcol_gamma", float(d.get("vcol_gamma", 1.0)))
	m.set_shader_parameter("tint_gamma", float(d.get("tint_gamma", 1.0)))
	m.set_shader_parameter("saturation", float(d.get("sat", 0.96)))
	# big flat planes catch Lookdev's grazing rim as a white wash: keep it subtle (roofs almost none)
	m.set_shader_parameter("ld_rim_strength", 0.04 if key in ["hs_roof", "hs_thatch"] else 0.14)
	var got := false
	for set_name in d.get("sets", []):
		var tres := TEX_DIR + "%s/%s.tres" % [set_name, set_name]
		# skip sets the Materials team hasn't finished (preset present but its maps not imported yet)
		if not ResourceLoader.exists(tres) or not ResourceLoader.exists(TEX_DIR + "%s/%s_albedo.png" % [set_name, set_name]): continue
		var sm := load(tres) as StandardMaterial3D
		if sm == null or sm.albedo_texture == null: continue
		m.set_shader_parameter("albedo_tex", sm.albedo_texture)
		m.set_shader_parameter("use_albedo_tex", true)
		if sm.normal_texture:
			m.set_shader_parameter("normal_tex", sm.normal_texture)
			m.set_shader_parameter("use_normal_tex", true)
			m.set_shader_parameter("normal_strength", float(d.get("normal", 0.9)))
		if sm.roughness_texture:
			m.set_shader_parameter("roughness_tex", sm.roughness_texture)
			m.set_shader_parameter("use_roughness_tex", true)
		if sm.ao_texture:
			m.set_shader_parameter("ao_tex", sm.ao_texture)
			m.set_shader_parameter("use_ao_tex", true)
		m.set_shader_parameter("uv1_scale", sm.uv1_scale)
		m.set_shader_parameter("tex_variation", 0.3)
		m.set_shader_parameter("albedo", d.get("color", Color.WHITE))
		got = true
		break
	if not got:
		m.set_shader_parameter("albedo", d.get("fallback", d.get("color", Color.WHITE)))
	_mats[key] = m
	return m

static var night_level := 0.0   # last night factor set (0 day .. 1 night), for Housing's room mood

static func set_night(v: float) -> void:
	night_level = v
	_ensure_mats()
	mat_glass.set_shader_parameter("night", v)
	mat_glass_in.set_shader_parameter("night", v)

# ------------------------------------------------------------------ pieces
## Instantiate a kit piece (e.g. "wall_window", "roof_5_thatch"). Returns null if missing.
static func has_piece(name: String) -> bool:
	return ResourceLoader.exists(DIR + name + ".glb")

## Kit furniture/decor for other systems (Farm build mode, shop previews, icons): textured like the house,
## painted parts in the default teal. Accepts a kit name or a res:// path into the housing folder. null if missing.
static func furniture(name_or_path: String, paint := Color(0.243, 0.494, 0.525), plaster := Color(0.96, 0.92, 0.84)) -> Node3D:
	var n := piece(name_or_path if name_or_path.begins_with(KIT_DIRS[1]) else name_or_path.get_file().get_basename())
	if n:
		set_tints(n, paint, plaster)
		if not _is_light_piece(name_or_path):
			_prop_glass(n)
	return n

## AD r90: hs_glass is the window pane material and glows warm at night (lit-window look). On furniture (the
## dresser mirror, cabinet doors, showcase fronts) that read as a lamp in a dark room, so non-light furniture
## gets a plain glass that never glows. Lamps, lanterns and candles keep the glowing glass (FarmBuilding._show_glow).
static var mat_glass_prop: ShaderMaterial = null

static func _is_light_piece(name: String) -> bool:
	var f := name.get_file().to_lower()
	for k in ["lamp", "lantern", "candle", "sconce", "chandelier", "light"]:
		if k in f: return true
	return false

static func _prop_glass(n: Node) -> void:
	if mat_glass_prop == null:
		mat_glass_prop = ShaderMaterial.new()
		mat_glass_prop.shader = _shader
		mat_glass_prop.set_shader_parameter("is_glass", true)   # "night" stays 0: reflective glass, no glow
	for g in geoms(n):
		var mi := g as MeshInstance3D
		if mi == null or mi.mesh == null: continue
		for s in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_material(s) == mat_glass:
				mi.mesh.surface_set_material(s, mat_glass_prop)

## Folders whose GLBs use the kit's hs_* materials (housing kit + the Interiors team's fixtures).
const KIT_DIRS := ["res://assets/custom/housing/", "res://assets/custom/interiors/"]

static func is_kit_path(path: String) -> bool:
	return path.begins_with(KIT_DIRS[0]) or path.begins_with(KIT_DIRS[1])

static func piece(name: String) -> Node3D:
	_ensure_mats()
	var path := name if name.begins_with("res://") else DIR + name + ".glb"
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _scenes[path]
	if ps == null:
		return null
	var n: Node3D = ps.instantiate()
	if not _prepared.has(path):
		_prepared[path] = true
		_swap_materials(n)
	return n

static func _swap_materials(n: Node) -> void:
	if n is MeshInstance3D:
		var mesh: Mesh = (n as MeshInstance3D).mesh
		if mesh:
			for s in mesh.get_surface_count():
				var m: Material = mesh.surface_get_material(s)
				var nm := String(m.resource_name) if m else "hs_main"
				mesh.surface_set_material(s, surface_material(nm))
	for c in n.get_children():
		_swap_materials(c)

## All GeometryInstance3D under a node.
static func geoms(n: Node, out: Array = []) -> Array:
	if n is GeometryInstance3D:
		out.append(n)
	for c in n.get_children():
		geoms(c, out)
	return out

static func set_tints(n: Node, roof: Color, plaster: Color) -> void:
	for g in geoms(n):
		g.set_instance_shader_parameter("roof_tint", roof.srgb_to_linear())
		g.set_instance_shader_parameter("plaster_tint", plaster.srgb_to_linear())
