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
const Wardrobe := preload("res://assets/custom/characters/v2/wardrobe.gd")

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
	if not Wardrobe.entry(slot, id).is_empty():       # wardrobe: rebuilt parts have one file per build (wardrobe.json)
		return Wardrobe.path_for(slot, id, build)
	if build == "slim": return DIR + String(e.file)
	var v: Dictionary = e.get("variants", {})
	return DIR + String(v[build]) if v.has(build) else ""

# ---------------------------------------------------------------------------------------------- Eye & Face kit
## The Eye & Face kit (kits/face/face_<build>.glb + kits/eyes/eyes_<build>.glb, see kits/README.md) replaces the body GLB's
## head, eyes, brows and liner with the stylised head, eyeballs, lid shells, lashes, brows and lips. Same skeleton bone
## names, so the kit meshes bind to the body's Skeleton3D by name.
const FACE_KIT_REPLACES := ["Body_Head", "EyeLeft", "EyeRight", "Brows", "Liner", "Lashes"]
const FACE_KIT_IDLE := {"smile": 0.5}          # resting gentle smile (Art Director round 22)
static var use_face_kit := true      # ON since AD round 60 (facecustom gate: tests/face_kit_gate.tscn); set false to fall back to the old head

static func face_kit_paths(build: String) -> Array:
	return [DIR + "kits/face/face_%s.glb" % build, DIR + "kits/eyes/eyes_%s.glb" % build]

static func has_face_kit(build: String) -> bool:
	if not use_face_kit: return false
	for p in face_kit_paths(build):
		if not ResourceLoader.exists(p): return false
	return true

static func replaced_by_face_kit(mesh_name: String) -> bool:
	return String(mesh_name) in FACE_KIT_REPLACES

## New (unparented) MeshInstance3Ds for every kit mesh of the build; add them under the body's Skeleton3D and set
## `skeleton = NodePath("..")`. Kit materials (kit_*) keep their imported textured materials; `skin` surfaces take the
## skin role. Render priorities are set here (lips/paint over skin, lashes/liner on top).
static func face_kit_meshes(build: String) -> Array:
	var out: Array = []
	if not has_face_kit(build): return out
	for p in face_kit_paths(build):
		var ps := _scene(p)
		if ps == null: continue
		var inst := ps.instantiate()
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var src := m as MeshInstance3D
			if src.skin == null: continue
			if String(src.name).begins_with("Cornea"): continue      # eyeface: the glossy shell hazes the pupil in engine; catch-light decals carry the glint
			var mi := MeshInstance3D.new()
			mi.name = src.name
			mi.mesh = src.mesh
			mi.skin = _fix_kit_skin(src.skin, inst)
			mi.set_meta("face_kit", true)
			for k in FACE_KIT_IDLE:
				var bi := mi.find_blend_shape_by_name(k)
				if bi >= 0: mi.set_blend_shape_value(bi, FACE_KIT_IDLE[k])
			_face_kit_materials(mi)
			out.append(mi)
		inst.free()
	return out

## facecustom hotfix (19:30): face_<build>.glb has a mesh node AND a bone called "Head", so the importer renames the bone
## bind to "Head_2". The body skeleton has no such bone, and everything skinned to it (Head, Lips, FacePaint, brows) collapsed:
## invisible faces. Map such renamed binds back to the real bone name. Proper fix = rename the mesh node in the kit export.
static func _fix_kit_skin(skin: Skin, scene_root: Node) -> Skin:
	if skin == null or skin.has_meta("kit_binds_fixed"): return skin
	skin.set_meta("kit_binds_fixed", true)
	var re := RegEx.create_from_string("^(.+)_(\\d+)$")
	for i in skin.get_bind_count():
		var m := re.search(String(skin.get_bind_name(i)))
		if m == null: continue
		var base := m.get_string(1)
		if scene_root.find_child(base, true, false) != null:      # a scene node took the plain name -> the bone was renamed
			skin.set_bind_name(i, StringName(base))
	return skin

static func _face_kit_materials(mi: MeshInstance3D) -> void:
	for si in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(si) as BaseMaterial3D
		if src == null: continue
		var role := src.resource_name.to_lower().get_slice(".", 0)
		if not role.begins_with("kit_"): continue
		if src.has_meta("kit_ready"): continue
		src.set_meta("kit_ready", true)
		match role:
			"kit_lash", "kit_lash_lower":
				src.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				src.alpha_scissor_threshold = 0.4
				src.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
				src.cull_mode = BaseMaterial3D.CULL_DISABLED
				src.render_priority = 2
			"kit_liner":
				src.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				src.cull_mode = BaseMaterial3D.CULL_DISABLED
				src.render_priority = 2
			"kit_lidshadow":
				src.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				src.render_priority = 1
			"kit_lips", "kit_facepaint", "kit_brow":
				src.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				src.render_priority = 1
			"kit_cornea":
				src.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				src.albedo_color = Color(1, 1, 1, 0.05)
				src.roughness = 0.03
				src.render_priority = 1
			"kit_catchlight", "kit_catchlight_small":
				src.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				src.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				src.render_priority = 3
			"kit_sclera", "kit_iris":
				src.roughness = 0.25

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
	var kit := has_face_kit(build)
	for c in sk.get_children():
		if c is MeshInstance3D:
			if c.has_meta("charart_part") or c.has_meta("face_kit"): c.queue_free()
			elif kit and replaced_by_face_kit(c.name): c.visible = false
			else:
				(nodes.body as Array).append(c)
				_tint(c, "body", look_, part("body", String(look_.get("body", "ca2_slim"))))
	if kit:
		for mi in face_kit_meshes(build):
			sk.add_child(mi)
			mi.skeleton = NodePath("..")
			_tint(mi, "body", look_, part("body", String(look_.get("body", "ca2_slim"))))
			(nodes.body as Array).append(mi)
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
	if kit:
		for c in sk.get_children():
			if c is MeshInstance3D and not c.has_meta("face_kit") and not c.has_meta("charart_part") and replaced_by_face_kit(c.name):
				c.visible = false
	# wardrobe: body mask (skin under rebuilt clothing removed) + one-piece outfits drop the bottoms
	var acc_one := ""
	if look_.get("acc") is Array and not (look_.acc as Array).is_empty(): acc_one = String(look_.acc[0])
	Wardrobe.apply({"body": nodes.body, "legs": nodes.get("bottom", [])}, {"top": look_.get("top", "none"),
		"legs": look_.get("bottom", "none"), "shoes": look_.get("shoes", "none"), "hat": look_.get("hat", "none"), "acc": acc_one}, build)
	return nodes

static func _tint(mi: MeshInstance3D, slot: String, look_: Dictionary, entry: Dictionary) -> void:
	var cat := catalogue()
	var sc: Array = cat.get("slot_colours", {}).get(slot, ["top_color", "top_color2"])
	var fab: Dictionary = entry.get("fabric", {})
	for si in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(si)
		var role := src.resource_name.to_lower().get_slice(".", 0) if src else ""
		if role.begins_with("kit_"):
			if role == "kit_brow" and src is BaseMaterial3D:      # brows = hair colour darkened
				var bm := (src as BaseMaterial3D).duplicate() as BaseMaterial3D
				bm.albedo_color = Color.html(String(look_.get("hair_color", cat.get("defaults", {}).get("hair_color", "#7a4a2c")))) * 0.7
				bm.albedo_color.a = 1.0
				mi.set_surface_override_material(si, bm)
			continue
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
