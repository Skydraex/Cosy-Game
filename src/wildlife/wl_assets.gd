class_name WildAssets
extends RefCounted
## Loads critter models (assets/custom/wildlife/<name>.glb) and dresses them in the shared
## Look-dev toon material driven by the models' vertex colours. Models are cached per name.

const DIR := "res://assets/custom/wildlife/"
const TOON := "res://src/lookdev/shaders/toon.gdshader"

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
	var m: Material
	if ResourceLoader.exists(TOON):
		var sm := ShaderMaterial.new()
		sm.shader = load(TOON)
		sm.set_shader_parameter("use_vertex_color", true)
		sm.set_shader_parameter("albedo", Color(1, 1, 1))
		sm.set_shader_parameter("grad_bottom", 0.0)
		sm.set_shader_parameter("grad_top", 0.45)
		sm.set_shader_parameter("grad_strength", 0.35)
		sm.set_shader_parameter("noise_strength", 0.03 if kind == "fur" else 0.0)
		sm.set_shader_parameter("saturation", 1.08)
		match kind:
			"gloss":
				sm.set_shader_parameter("roughness", 0.18)
			"soft":
				sm.set_shader_parameter("roughness", 0.6)
				sm.set_shader_parameter("emission", Color(1.0, 0.75, 0.8))
				sm.set_shader_parameter("emission_energy", 0.06)
			_:
				sm.set_shader_parameter("roughness", 0.9)
		m = sm
	else:
		var st := StandardMaterial3D.new()
		st.vertex_color_use_as_albedo = true
		st.roughness = 0.2 if kind == "gloss" else 0.9
		m = st
	_mats[kind] = m
	return m

## Recursively find a node by name under root (first match).
static func find(root: Node, nm: String) -> Node3D:
	if root.name == nm and root is Node3D:
		return root
	for c in root.get_children():
		var r := find(c, nm)
		if r:
			return r
	return null
