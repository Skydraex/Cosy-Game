## Hearthvale hair kit helper (no class_name on purpose - preload it):
##   const HairKit = preload("res://assets/custom/characters/v2/kits/hair/hair_kit.gd")
##   HairKit.apply(hair_root_node, Color("#7a4a2c"), Color("#e07a8a"))
## Every MeshInstance3D surface whose source material is named "hair" gets hair_kit.gdshader with the colour;
## "secondary" (hair ties) gets a plain tinted StandardMaterial3D. Vertex COLOR.a is the hair mask, COLOR.rgb the painted value.
extends RefCounted

const SHADER := preload("res://assets/custom/characters/v2/kits/hair/hair_kit.gdshader")
const DIR := "res://assets/custom/characters/v2/kits/hair/"
const INDEX := DIR + "hair_kit.json"
static var _styles: Array = []


static func styles() -> Array:
	if _styles.is_empty():
		var f := FileAccess.open(INDEX, FileAccess.READ)
		if f == null:
			return []
		var d = JSON.parse_string(f.get_as_text())
		_styles = d.get("styles", []) if d is Dictionary else []
	return _styles


static func style(style_id: String) -> Dictionary:
	for s in styles():
		if String(s.get("id", "")) == style_id:
			return s
	return {}


## Path of the GLB for a style id, build ("slim", "sturdy", ...), whether a hat is worn, and whether the swaying
## (spring) file is wanted. Falls back to the rigid file when the style has no spring file; hats are always rigid.
static func path_for(style_id: String, build := "slim", hat := false, spring := false) -> String:
	var s := style(style_id)
	if s.is_empty():
		return ""
	var key := "hat_file" if hat else ("spring_file" if spring and s.has("spring_file") else "file")
	var v: Dictionary = s.get("variants", {}).get(build, {})
	return DIR + String(v.get(key, s.get(key, "")))


static func apply(root: Node, hair_color: Color, tie_color := Color("#e07a8a")) -> void:
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mi in meshes:
		var m := mi as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		# Always draw the full mesh: the importer's automatic LODs tear the thin scalp cap and the lock tips
		# (bald notch at the hairline, shard-like locks) as soon as the camera is a few metres away.
		m.lod_bias = 64.0
		for si in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(si)
			var role := src.resource_name.to_lower() if src else ""
			if role.begins_with("hair"):
				var sm := ShaderMaterial.new()
				sm.shader = SHADER
				sm.set_shader_parameter("albedo", hair_color)
				m.set_surface_override_material(si, sm)
			elif role.begins_with("secondary"):
				var tm := StandardMaterial3D.new()
				tm.albedo_color = tie_color
				tm.roughness = 0.6
				tm.vertex_color_use_as_albedo = true
				m.set_surface_override_material(si, tm)


static func set_color(root: Node, hair_color: Color) -> void:
	var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mi in meshes:
		for si in (mi as MeshInstance3D).get_surface_override_material_count():
			var sm = (mi as MeshInstance3D).get_surface_override_material(si)
			if sm is ShaderMaterial and (sm as ShaderMaterial).shader == SHADER:
				(sm as ShaderMaterial).set_shader_parameter("albedo", hair_color)
