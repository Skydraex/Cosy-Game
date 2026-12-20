class_name CharArtV2
extends RefCounted
## Loader for the v2 (Dreamlight-style, humanoid-rig) characters. See v2/catalogue.json and ../MANIFEST.md.
##
##   var model := CharArtV2.instantiate_look(CharArtV2.look("maple"))   # Node3D with Skeleton3D "Skeleton3D" + parts
##   CharArtV2.set_expression(model, "smile", 1.0)                       # (blend shapes, where present)
##
## Every part GLB contains the same humanoid skeleton for its build, so the BODY's scene provides the Skeleton3D and every
## other part's meshes are re-parented onto it (MeshInstance3D.skin binds by bone name).
## look = {"body": "ca2_slim", "hair": "ca2_bob", "top": "ca2_sweater", "bottom": "ca2_trousers", "shoes": "ca2_boots",
##         "hat": "none", "acc": ["ca2_glasses"], "skin": "#f6c8a2", "hair_color": "#7a4a2c", "top_color": ..., ...}

const DIR := "res://assets/custom/characters/v2/"
const SHADER := preload("res://assets/custom/characters/v2/charart_v2.gdshader")
const ORDER := ["hair", "bottom", "top", "shoes", "hat", "acc"]

static var _cat: Dictionary = {}
static var _scenes: Dictionary = {}
static var _tex: Dictionary = {}

static func catalogue() -> Dictionary:
	if _cat.is_empty():
		var f := FileAccess.open(DIR + "catalogue.json", FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary: _cat = d
	return _cat

static func look(id: String) -> Dictionary:
	return catalogue().get("looks", {}).get(id, {})

static func part(slot: String, id: String) -> Dictionary:
	for e in catalogue().get("parts", {}).get(slot, []):
		if e.id == id: return e
	return {}

static func build_of(look_: Dictionary) -> String:
	return String(part("body", String(look_.get("body", "ca2_slim"))).get("build", "slim"))

## Path for a part on a given build ("" if that part has no fit for the build).
static func part_path(slot: String, id: String, build: String) -> String:
	var e := part(slot, id)
	if e.is_empty(): return ""
	if build == "slim": return DIR + String(e.file)
	var v: Dictionary = e.get("variants", {})
	return DIR + String(v[build]) if v.has(build) else ""

static func _scene(path: String) -> PackedScene:
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[path]

## Build a complete character: returns a Node3D whose Skeleton3D comes from the body GLB.
static func instantiate_look(look_: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "CharArtV2"
	var body_e := part("body", String(look_.get("body", "ca2_slim")))
	var ps := _scene(DIR + String(body_e.get("file", "body/slim.glb")))
	if ps == null: return root
	var inst: Node3D = ps.instantiate()
	root.add_child(inst)
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	root.set_meta("skeleton", sk)
	dress(sk, look_)
	var s := float(look_.get("scale", 1.0))
	root.scale = Vector3.ONE * s
	return root

## Attach every part of the look to an existing humanoid Skeleton3D (the body's meshes must already be on it).
static func dress(sk: Skeleton3D, look_: Dictionary) -> Dictionary:
	var build := build_of(look_)
	var nodes := {"body": []}
	var hidden := {}
	for c in sk.get_children():
		if c is MeshInstance3D:
			if c.has_meta("charart_part"): c.queue_free()
			else:
				(nodes.body as Array).append(c)
				_tint(c, "body", look_, part("body", String(look_.get("body", "ca2_slim"))))
	for slot in ORDER:
		nodes[slot] = []
		var ids: Array = look_.get(slot, []) if look_.get(slot) is Array else [look_.get(slot, "none")]
		for id in ids:
			if id == null or String(id) in ["", "none"]: continue
			var e := part(slot, String(id))
			var path := part_path(slot, String(id), build)
			if path == "": continue
			for h in e.get("hides", []): hidden[String(h)] = true
			for r in e.get("replaces", []): hidden["slot:" + String(r)] = true
			var ps := _scene(path)
			if ps == null: continue
			var inst := ps.instantiate()
			for m in inst.find_children("*", "MeshInstance3D", true, false):
				var src := m as MeshInstance3D
				var mi := MeshInstance3D.new()
				mi.name = src.name
				mi.mesh = src.mesh
				mi.skin = src.skin
				sk.add_child(mi)
				mi.skeleton = NodePath("..")
				mi.set_meta("charart_part", slot)
				_tint(mi, slot, look_, e)
				(nodes[slot] as Array).append(mi)
			inst.free()
	for slot in nodes:
		for mi in nodes[slot]:
			var nm := String(mi.name)
			var hide := hidden.has("slot:" + slot)
			for h in hidden:
				if nm == h or nm.begins_with(String(h)): hide = true
			mi.visible = not hide
	return nodes

static func _tint(mi: MeshInstance3D, slot: String, look_: Dictionary, entry: Dictionary) -> void:
	var cat := catalogue()
	var sc: Array = cat.get("slot_colours", {}).get(slot, ["top_color", "top_color2"])
	var fab: Dictionary = entry.get("fabric", {})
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
			col = Color.html(String(look_.get(key, cat.get("defaults", {}).get(key, "#ffffff"))))
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("albedo", col)
		var f := String(fab.get(role, ""))
		if role == "skin": f = "skin"
		if role == "hair" and String(mi.name).begins_with("Hair"): f = "hair"
		if f != "" and cat.get("fabrics", {}).has(f):
			var fd: Dictionary = cat.fabrics[f]
			m.set_shader_parameter("use_detail", true)
			m.set_shader_parameter("detail_albedo", _texture(DIR + String(fd.albedo)))
			m.set_shader_parameter("detail_normal", _texture(DIR + String(fd.normal)))
			m.set_shader_parameter("detail_scale", float(fd.scale))
			m.set_shader_parameter("detail_strength", 0.6 if f == "skin" else 1.0)
		match role:
			"skin":
				m.set_shader_parameter("roughness", 0.6)
				m.set_shader_parameter("subsurface", 0.6)
			"hair":
				m.set_shader_parameter("roughness", 0.55)
				m.set_shader_parameter("sheen", 0.25)
			"fixed_shine":
				m.set_shader_parameter("emission", Color.WHITE)
				m.set_shader_parameter("emission_energy", 0.7)
			"eye", "fixed_white", "fixed_pupil":
				m.set_shader_parameter("roughness", 0.25)
			_:
				m.set_shader_parameter("roughness", 0.85)
				m.set_shader_parameter("sheen", 0.12)
		mi.set_surface_override_material(si, m)

static func _texture(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]

static func set_expression(node: Node, shape: String, value: float) -> void:
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var idx: int = (m as MeshInstance3D).find_blend_shape_by_name(shape)
		if idx >= 0: (m as MeshInstance3D).set_blend_shape_value(idx, value)
