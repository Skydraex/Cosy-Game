class_name CharArtParts
extends RefCounted
## Reference loader for the Character-Art team's stylised parts (see MANIFEST.md / catalogue.json).
## Every part GLB is skinned to the KayKit Rig, so its meshes can be dropped onto ANY Skeleton3D that
## uses the KayKit bone names (CharacterModel.skeleton, a KayKit .glb instance, an NPC...).
##
##   var nodes := CharArtParts.dress(model.skeleton, look)     # look = catalogue look dict (see below)
##   CharArtParts.set_expression(nodes, "blink", 1.0)          # blend shapes on Eyes/Brows/Mouth
##
## look = {"body": "ca_slim", "face": "ca_round", "hair": "ca_bob", "top": "ca_sweater", "bottom": "ca_trousers",
##         "shoes": "ca_boots", "hat": "none", "acc": ["ca_scarf"],
##         "skin": "#f6c8a2", "hair_color": "#7a4a2c", "eye_color": "#3f7fbf", "top_color": "#8fb07a", ...}
## Colour keys per slot come from catalogue.json "slot_colours"; material names on surfaces are the slot roles
## (skin, hair, eye, primary, secondary, fixed_*). final colour = role colour x vertex colour.

const DIR := "res://assets/custom/characters/"
const CATALOGUE := DIR + "catalogue.json"
const ORDER := ["body", "face", "hair", "bottom", "top", "shoes", "hat", "acc"]

static var _cat: Dictionary = {}
static var _scenes: Dictionary = {}
static var _shader: Shader

static func catalogue() -> Dictionary:
	if _cat.is_empty():
		var f := FileAccess.open(CATALOGUE, FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary: _cat = d
	return _cat

## Part entry {id, file, label, hides, replaces, variants, colours} or {}.
static func part(slot: String, id: String) -> Dictionary:
	for e in catalogue().get("parts", {}).get(slot, []):
		if e.id == id: return e
	return {}

## File for a part, honouring per-build variants (e.g. sturdy clothing).
static func part_path(slot: String, id: String, build := "slim") -> String:
	var e := part(slot, id)
	if e.is_empty(): return ""
	var v: Dictionary = e.get("variants", {})
	var b := build.trim_prefix("ca_")
	if v.has(b): return DIR + String(v[b])
	return DIR + String(e.file)

## Instance a part's meshes onto `skeleton`. Returns the new MeshInstance3D nodes.
static func attach(skeleton: Skeleton3D, path: String) -> Array:
	var out: Array = []
	if path == "" or not ResourceLoader.exists(path): return out
	var ps: PackedScene = _scenes.get(path)
	if ps == null:
		ps = load(path)
		_scenes[path] = ps
	if ps == null: return out
	var inst := ps.instantiate()
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var src := m as MeshInstance3D
		var mi := MeshInstance3D.new()
		mi.name = src.name
		mi.mesh = src.mesh
		mi.skin = src.skin
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.set_meta("charart", true)
		out.append(mi)
	inst.free()
	return out

## Build a whole character from a look. Returns {slot: [MeshInstance3D]}; removes earlier CharArt nodes.
static func dress(skeleton: Skeleton3D, look: Dictionary) -> Dictionary:
	for c in skeleton.get_children():
		if c.has_meta("charart"): c.queue_free()
	var nodes := {}
	var build := String(look.get("body", "ca_slim"))
	var hidden := {}
	for slot in ORDER:
		var ids: Array = look.get(slot, []) if look.get(slot) is Array else [look.get(slot, "none")]
		nodes[slot] = []
		for id in ids:
			if id == null or String(id) in ["", "none"]: continue
			var e := part(slot, String(id))
			if e.is_empty(): continue
			for h in e.get("hides", []): hidden[h] = true
			for r in e.get("replaces", []): hidden["slot:" + String(r)] = true
			var ns := attach(skeleton, part_path(slot, String(id), build))
			for mi in ns: tint(mi, slot, look)
			(nodes[slot] as Array).append_array(ns)
	for slot in nodes:
		for mi in nodes[slot]:
			if hidden.has("slot:" + slot) or _is_hidden(String(mi.name), hidden):
				mi.visible = false
	return nodes

## A hides entry hides meshes with that exact name or that name as prefix ("HairTop" -> HairTop, HairTopCap).
static func _is_hidden(mesh_name: String, hidden: Dictionary) -> bool:
	for h in hidden:
		if mesh_name == h or mesh_name.begins_with(String(h)): return true
	return false

## Recolour one part instance (per-instance override materials on the shared mesh).
static func tint(mi: MeshInstance3D, slot: String, look: Dictionary) -> void:
	var cat := catalogue()
	var sc: Array = cat.get("slot_colours", {}).get(slot, ["top_color", "top_color2"])
	for si in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(si)
		var role := src.resource_name.to_lower() if src else ""
		var key := ""
		match role:
			"skin": key = "skin"
			"hair": key = "hair_color"
			"eye": key = "eye_color"
			"primary": key = sc[0]
			"secondary": key = sc[1]
		var col := Color.WHITE
		if key != "":
			col = Color.html(String(look.get(key, cat.get("defaults", {}).get(key, "#ffffff"))))
		mi.set_surface_override_material(si, material(col, role))

static func material(col: Color, role := "") -> Material:
	if _shader == null and ResourceLoader.exists("res://src/lookdev/shaders/toon.gdshader"):
		_shader = load("res://src/lookdev/shaders/toon.gdshader")
	if _shader == null:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = col
		sm.vertex_color_use_as_albedo = true
		sm.roughness = 0.85
		return sm
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("albedo", col)
	m.set_shader_parameter("use_vertex_color", true)
	m.set_shader_parameter("grad_strength", 0.0)
	m.set_shader_parameter("noise_strength", 0.015)
	if role == "fixed_shine":
		m.set_shader_parameter("emission", Color.WHITE)
		m.set_shader_parameter("emission_energy", 0.6)
	return m

## Drive face blend shapes: Eyes (blink, happy), Brows (raise, frown), Mouth (smile, open).
static func set_expression(nodes, shape: String, value: float) -> void:
	var list: Array = []
	if nodes is Dictionary:
		for k in nodes: list.append_array(nodes[k])
	else:
		list = nodes
	for mi in list:
		if not (mi is MeshInstance3D) or mi.mesh == null: continue
		var idx: int = (mi as MeshInstance3D).find_blend_shape_by_name(shape)
		if idx >= 0: (mi as MeshInstance3D).set_blend_shape_value(idx, value)

## Ready-made looks (villagers etc.) from the catalogue.
static func look(id: String) -> Dictionary:
	return catalogue().get("looks", {}).get(id, {})
