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
		"cost": {"plank": 20, "stone": 15}, "xp": 60,
		"desc": "A snug 3×3 room (4.5 m). Attach it to a doorway of your house."},
	{"id": "blueprint_room_5x5", "name": "Family Room Blueprint", "size": 5, "price": 1200,
		"cost": {"plank": 40, "stone": 30, "oak_log": 10}, "xp": 150,
		"desc": "A roomy 5×5 room (7.5 m) with space for a proper kitchen or bedroom."},
	{"id": "blueprint_room_10x10", "name": "Great Hall Blueprint", "size": 10, "price": 4000,
		"cost": {"plank": 80, "stone": 60, "oak_log": 25, "iron_bar": 8}, "xp": 400,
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
static var mat_main: ShaderMaterial = null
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
static func _ensure_mats() -> void:
	if mat_main: return
	var sh: Shader = load("res://src/housing/house.gdshader")
	mat_main = ShaderMaterial.new()
	mat_main.shader = sh
	mat_glass = ShaderMaterial.new()
	mat_glass.shader = sh
	mat_glass.set_shader_parameter("is_glass", true)

static func set_night(v: float) -> void:
	_ensure_mats()
	mat_glass.set_shader_parameter("night", v)

# ------------------------------------------------------------------ pieces
## Instantiate a kit piece (e.g. "wall_window", "roof_5_thatch"). Returns null if missing.
static func piece(name: String) -> Node3D:
	_ensure_mats()
	var path := DIR + name + ".glb"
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
				var m := mesh.surface_get_material(s)
				var nm := String(m.resource_name) if m else ""
				mesh.surface_set_material(s, mat_glass if nm.begins_with("hs_glass") else mat_main)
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
