class_name WildAssets
extends RefCounted
## Loads critter models (assets/custom/wildlife/<name>.glb) and dresses them in the critter material
## (Look-dev light ramp on vertex colours, src/wildlife/wl_critter.gdshader). Models are cached per name.

const DIR := "res://assets/custom/wildlife/"
const SHADER := "res://src/wildlife/wl_critter.gdshader"

static var _scenes := {}
static var _mats := {}

static func instance(model: String) -> Node3D:
	var ps: PackedScene = _scenes.get(model)
	if ps == null:
		var path := DIR + model + ".glb"
		if not ResourceLoader.exists(path):
			push_warning("Wildlife: missing model %s" % path)
			return Node3D.new()
		ps = load(path)
		_scenes[model] = ps
	var n: Node3D = ps.instantiate()
	_dress(n)
	return n

static func _dress(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				var src := mi.mesh.surface_get_material(s)
				var kind := "fur"
				if src and src.resource_name.contains("gloss"):
					kind = "gloss"
				elif src and src.resource_name.contains("soft"):
					kind = "soft"
				mi.set_surface_override_material(s, material(kind))
	for c in n.get_children():
		_dress(c)

## Shared materials: "fur" (matte painterly), "gloss" (eyes, beaks, noses), "soft" (inner ears, blush, petals).
static func material(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var sm := ShaderMaterial.new()
	sm.shader = load(SHADER)
	match kind:
		"gloss":
			sm.set_shader_parameter("roughness", 0.15)
			sm.set_shader_parameter("noise_strength", 0.0)
		"soft":
			sm.set_shader_parameter("roughness", 0.6)
			sm.set_shader_parameter("noise_strength", 0.0)
			sm.set_shader_parameter("emission", Color(1.0, 0.72, 0.78))
			sm.set_shader_parameter("emission_energy", 0.08)
		_:
			sm.set_shader_parameter("roughness", 0.9)
	_mats[kind] = sm
	return sm

## Recursively find a node by name under root (first match).
static func find(root: Node, nm: String) -> Node3D:
	if root.name == nm and root is Node3D:
		return root
	for c in root.get_children():
		var r := find(c, nm)
		if r:
			return r
	return null
