extends RefCounted
## Wardrobe v3 runtime (no class_name on purpose - preload it:  const Wardrobe := preload("res://assets/custom/characters/v2/wardrobe.gd"))
## Wardrobe v3 runtime (Wardrobe & clothing specialist). Data: wardrobe.json next to this file, written by
## tools/charart/wardrobe_index.py from the builders' metadata.
##
## What it does for a v2 humanoid character:
##  * creator_list(): which parts the creator offers, in order (the first one is the default outfit piece).
##  * path_for(): the part file for a body build. A rebuilt part has one file per build; it is NEVER loaded on another
##    build's skeleton (that is what warped the Sturdy dress in v0.1).
##  * apply(): one-piece outfits remove the bottoms, legacy parts hide whole body meshes, and rebuilt parts carry
##    BODY MASK zones: the skin triangles under the cloth are removed from the body meshes, so skin cannot poke through.
##  * apply_fabric(): Materials-library fabric (fabric_knit / linen / cotton / denim...) albedo + normal on the part's
##    role materials; the role colour still tints it. Part UVs are in fabric tiles (1 tile = 0.2 m).

const DIR := "res://assets/custom/characters/v2/"
const SLOT_OF := {"legs": "bottom"}                  # CharacterModel category -> folder
const MASKED_BODY := ["Body_Torso", "Body_Arms", "Body_Legs", "Body_Feet", "Body"]   # never the head or hands

static var _data: Dictionary = {}
static var _mask_cache: Dictionary = {}              # "meshid|zones-hash" -> ArrayMesh (or null = fully hidden)
static var _tex: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(DIR + "wardrobe.json", FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary: _data = d
		if _data.is_empty(): _data = {"parts": {}, "creator": {}, "fabrics": {}}
	return _data

static func slot(category: String) -> String:
	return String(SLOT_OF.get(category, category))

## "ca_apron_dress" -> "apron_dress"
static func key(id: String) -> String:
	return id.trim_prefix("ca2_").trim_prefix("ca_")

static func entry(category: String, id: String) -> Dictionary:
	return data().get("parts", {}).get(slot(category) + "/" + key(display_id(category, id)), {})

## Pieces under redesign (wardrobe.json "hidden": "slot/id" -> fallback id) are not offered, but a saved look that
## uses one still loads: it is DRAWN as the fallback piece and the save keeps the original id. Tests that review the
## redesign set show_hidden = true.
static var show_hidden := false

static func is_hidden(category: String, id: String) -> bool:
	return not show_hidden and data().get("hidden", {}).has(slot(category) + "/" + key(id))

## True when the look wears a skirt-type piece (hanging cloth below the hips) on this build: the floor sit then uses
## the side-saddle pose the skirts drape over (Producer r96), never the knees-apart floor sit.
static func drapes(appearance: Dictionary, build: String) -> bool:
	for cat in ["top", "legs"]:
		var id := String(appearance.get(cat, "none"))
		if id in ["", "none"]: continue
		if build in (entry(cat, display_id_on(cat, id, build)).get("drapes", []) as Array): return true
	return false

## Producer r98 flag (wardrobe.json "skirt_side_sit_enabled", default false): skirt outfits may floor-sit side-saddle.
static func skirt_side_sit_enabled() -> bool:
	return bool(data().get("skirt_side_sit_enabled", false))

static func display_id(category: String, id: String) -> String:
	if not is_hidden(category, id): return id
	return "ca_" + String(data().get("hidden", {})[slot(category) + "/" + key(id)])

## Same, for a piece hidden on masculine bodies only (wardrobe.json "hidden_masc"; v0.3: the kilt).
static func is_hidden_on(category: String, id: String, build: String) -> bool:
	if is_hidden(category, id): return true
	return not show_hidden and build.ends_with("_m") and data().get("hidden_masc", {}).has(slot(category) + "/" + key(id))

static func display_id_on(category: String, id: String, build: String) -> String:
	if not show_hidden and build.ends_with("_m") and data().get("hidden_masc", {}).has(slot(category) + "/" + key(id)):
		return "ca_" + String(data().get("hidden_masc", {})[slot(category) + "/" + key(id)])
	return display_id(category, id)

## Filter + order the parts found on disk for the creator. list = [{id, label, path}]. Unknown categories pass through.
static func creator_list(category: String, list: Array) -> Array:
	var want: Array = data().get("creator", {}).get(slot(category), [])
	if want.is_empty(): return list
	var out: Array = []
	for k in want:
		if is_hidden(category, String(k)): continue
		for e in list:
			if key(String(e.id)) == String(k):
				var e2: Dictionary = e.duplicate()
				var lab := String(entry(category, String(e.id)).get("label", ""))
				if lab != "": e2["label"] = lab
				out.append(e2)
	return out if not out.is_empty() else list

## Part file for a build. "" when the part has no fit for that build (the caller then shows nothing rather than a
## mesh made for another skeleton).
static func path_for(category: String, id: String, build: String) -> String:
	var s := slot(category)
	var k := key(display_id_on(category, id, build))
	var p := DIR + s + "/" + (k + ".glb" if build == "slim" else build + "/" + k + ".glb")
	if ResourceLoader.exists(p): return p
	var e := entry(category, id)
	if e.is_empty() and build != "slim":       # unknown part (not in wardrobe.json): old behaviour, slim file
		p = DIR + s + "/" + k + ".glb"
		return p if ResourceLoader.exists(p) else ""
	return ""

## Apply hides / replaces / body masks. part_nodes: category -> Array of nodes (CharacterModel._part_nodes; body meshes
## under "body"). appearance: category -> id.
static func apply(part_nodes: Dictionary, appearance: Dictionary, build: String) -> void:
	var hidden := {}
	var zones: Array = []
	for cat in ["top", "legs", "shoes", "hat", "acc"]:
		var id := String(appearance.get(cat, "none"))
		if id in ["", "none"]: continue
		var e := entry(cat, display_id_on(cat, id, build))
		if e.is_empty(): continue
		if cat == "legs" and hidden.has("slot:bottom"): continue
		for h in e.get("hides", []): hidden[String(h)] = true
		for r in e.get("replaces", []): hidden["slot:" + String(r)] = true
		var m: Dictionary = e.get("mask", {})
		if m.has(build): zones.append_array(m[build])
	# a one-piece (dress, overalls) replaces the bottoms: their mask must not count either
	if hidden.has("slot:bottom"):
		zones.clear()
		for cat in ["top", "shoes", "hat", "acc"]:
			var e := entry(cat, display_id_on(cat, String(appearance.get(cat, "none")), build))
			var m: Dictionary = e.get("mask", {})
			if m.has(build): zones.append_array(m[build])
	# cover zones: a top worn over the bottoms (work apron) hides the bottoms' cloth behind it, like the body mask
	var cover: Array = []
	var te := entry("top", display_id_on("top", String(appearance.get("top", "none")), build))
	var cv: Dictionary = te.get("cover", {})
	if cv.has(build): cover = cv[build]
	for n in part_nodes.get("legs", []):
		if n is Node3D: (n as Node3D).visible = not hidden.has("slot:bottom")
		if n is MeshInstance3D and (n as MeshInstance3D).visible: mask_body_mesh(n, cover)
	for n in part_nodes.get("body", []):
		var mi := n as MeshInstance3D
		if mi == null: continue
		var nm := String(mi.name)
		if hidden.has(nm):
			mi.visible = false
			continue
		if nm in MASKED_BODY:
			mask_body_mesh(mi, zones)

## Replace mi.mesh with a copy that has no triangles inside the zones (cached). zones = [[ [nx,ny,nz,d], ... ], ...],
## a vertex is inside a zone when n.p + d < 0 for all of its planes; a triangle goes when all three vertices are inside.
static func mask_body_mesh(mi: MeshInstance3D, zones: Array) -> void:
	var src: Mesh = mi.get_meta("wr_src_mesh") if mi.has_meta("wr_src_mesh") else mi.mesh
	if src == null: return
	if zones.is_empty():
		if mi.has_meta("wr_src_mesh"):
			mi.mesh = src
			mi.visible = true
		return
	if src is ArrayMesh and (src as ArrayMesh).get_blend_shape_count() > 0: return    # not handled: leave untouched
	var ck := "%d|%d" % [src.get_rid().get_id(), JSON.stringify(zones).hash()]
	if not _mask_cache.has(ck): _mask_cache[ck] = _masked(src, zones)
	var out: ArrayMesh = _mask_cache[ck]
	mi.set_meta("wr_src_mesh", src)
	if out == null:
		mi.visible = false
		return
	var overrides: Array = []
	for si in src.get_surface_count(): overrides.append(mi.get_surface_override_material(si))
	mi.mesh = out
	for si in mini(out.get_surface_count(), overrides.size()):
		if overrides[si] != null: mi.set_surface_override_material(si, overrides[si])
	mi.visible = true

static func _masked(src: Mesh, zones: Array) -> ArrayMesh:
	var planes: Array = []          # per zone: Array[Plane-like [Vector3, float]]
	for z in zones:
		var zp: Array = []
		for p in z: zp.append([Vector3(p[0], p[1], p[2]), float(p[3])])
		planes.append(zp)
	var out := ArrayMesh.new()
	var kept_any := false
	if src is ArrayMesh:                # keep the morph targets (the skirt "sit" drape) on the masked copy
		var am := src as ArrayMesh
		out.blend_shape_mode = am.blend_shape_mode
		for bi in am.get_blend_shape_count(): out.add_blend_shape(am.get_blend_shape_name(bi))
	for si in src.get_surface_count():
		var arr := src.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if verts.is_empty(): continue
		var inside := PackedByteArray()
		inside.resize(verts.size())
		for i in verts.size():
			var v := verts[i]
			var hit := false
			for zp in planes:
				var all_in := true
				for pl in zp:
					if (pl[0] as Vector3).dot(v) + float(pl[1]) >= 0.0:
						all_in = false
						break
				if all_in:
					hit = true
					break
			inside[i] = 1 if hit else 0
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(verts.size())
			for i in verts.size(): idx[i] = i
		var keep := PackedInt32Array()
		var t := 0
		while t + 2 < idx.size():
			if not (inside[idx[t]] == 1 and inside[idx[t + 1]] == 1 and inside[idx[t + 2]] == 1):
				keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
			t += 3
		if keep.is_empty():
			# keep the surface slot (materials are addressed by index) as one degenerate triangle
			keep = PackedInt32Array([idx[0], idx[0], idx[0]])
		else:
			kept_any = true
		arr[Mesh.ARRAY_INDEX] = keep
		var flags: int = src.surface_get_format(si) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS   # typed: ":=" cannot infer here and broke CharacterModel for everyone
		var bsa: Array = (src as ArrayMesh).surface_get_blend_shape_arrays(si) if src is ArrayMesh else []
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, bsa, {}, flags)
		var s2 := out.get_surface_count() - 1
		out.surface_set_material(s2, src.surface_get_material(si))
		if src is ArrayMesh: out.surface_set_name(s2, (src as ArrayMesh).surface_get_name(si))
	return out if kept_any else null

## Materials-library fabric on a role material of a part ("primary"/"secondary"). No-op for parts without a fabric entry.
static func apply_fabric(mat: BaseMaterial3D, category: String, id: String, role: String) -> void:
	if mat == null: return
	var fab := String(entry(category, id).get("fabric", {}).get(role, ""))
	var fd: Dictionary = data().get("fabrics", {}).get(fab, {})
	if fd.is_empty(): return
	if fd.has("color"):
		mat.albedo_color = Color.html(String(fd.color))      # colour baked into the texture (straw)
	elif bool(fd.get("raw_trim", false)):
		# CharacterModel tints hat/shoe trims as slot colour.lerp(cream, 0.62); a ribbon wants the slot colour itself
		var cream := Color("f6ecd6")
		var a := mat.albedo_color
		mat.albedo_color = Color(clampf((a.r - 0.62 * cream.r) / 0.38, 0, 1), clampf((a.g - 0.62 * cream.g) / 0.38, 0, 1),
			clampf((a.b - 0.62 * cream.b) / 0.38, 0, 1))
	mat.albedo_texture = _texture(String(fd.get("albedo", "")))
	mat.normal_enabled = true
	mat.normal_texture = _texture(String(fd.get("normal", "")))
	mat.normal_scale = float(fd.get("normal_scale", 0.7))
	mat.roughness = float(fd.get("roughness", 0.9))
	mat.metallic_specular = 0.25
	mat.vertex_color_use_as_albedo = true
	var sc := float(fd.get("uv_scale", 1.0))
	mat.uv1_scale = Vector3(sc, sc, sc)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# macro layer on UV2 (rebuilt parts carry it; 1 tile = 0.8 m): soft colour patches + broad drape relief, so the cloth
	# does not read as one flat colour at 3 m where the weave itself is below a pixel
	var mc: Dictionary = data().get("macro", {})
	if not mc.is_empty() and int(entry(category, id).get("v", 0)) >= 3:
		mat.detail_enabled = true
		mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
		mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		mat.detail_albedo = _texture(String(mc.get("albedo", "")))
		mat.detail_normal = _texture(String(mc.get("normal", "")))

static func _texture(path: String) -> Texture2D:
	if path == "": return null
	if not _tex.has(path): _tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]


# ---------------------------------------------------------------------------------------------- cloth sway
const ClothSpringScript := preload("res://assets/custom/characters/v2/cloth_spring.gd")

## Copies a garment's Cloth_* chain bones (see cloth_spring.gd) from its GLB instance onto the character skeleton, or
## updates their rests. Call BEFORE binding the garment mesh. Returns the bone names.
static func add_cloth_bones(skeleton: Skeleton3D, inst: Node) -> PackedStringArray:
	var names := PackedStringArray()
	var src: Skeleton3D = null
	for n in inst.find_children("*", "Skeleton3D", true, false):
		src = n
		break
	if src == null: return names
	for i in src.get_bone_count():
		var nm := src.get_bone_name(i)
		if not nm.begins_with("Cloth_"): continue
		var p := src.get_bone_parent(i)
		var pidx := skeleton.find_bone(src.get_bone_name(p)) if p >= 0 else -1
		if pidx < 0: continue
		var idx := skeleton.find_bone(nm)
		if idx < 0:
			idx = skeleton.get_bone_count()
			skeleton.add_bone(nm)
		if skeleton.get_bone_parent(idx) != pidx: skeleton.set_bone_parent(idx, pidx)
		skeleton.set_bone_rest(idx, src.get_bone_rest(i))
		skeleton.reset_bone_pose(idx)
		names.append(nm)
	return names

## One ClothSpring per skeleton, simulating the chains of the VISIBLE garments (meta "cloth_bones" on their meshes).
static func update_cloth_spring(skeleton: Skeleton3D, part_nodes: Dictionary, enabled := true) -> void:
	var bones := PackedStringArray()
	var sits: Array = []
	for cat in part_nodes:
		for n in part_nodes[cat]:
			if n is MeshInstance3D and (n as MeshInstance3D).visible and ((n as MeshInstance3D).find_blend_shape_by_name("sit_side") >= 0 or (n as MeshInstance3D).find_blend_shape_by_name("sit_cross") >= 0):
				sits.append(n)
	for cat in part_nodes:
		for n in part_nodes[cat]:
			if n is MeshInstance3D and (n as MeshInstance3D).visible and n.has_meta("cloth_bones"):
				for b in (n.get_meta("cloth_bones") as PackedStringArray):
					if not bones.has(b): bones.append(b)
	var old = skeleton.get_node_or_null("ClothSpring")      # untyped: chain_bones is a script property
	if old and (bones.is_empty() or old.chain_bones != bones):
		skeleton.remove_child(old)
		old.queue_free()
		old = null
		for i in skeleton.get_bone_count():
			if skeleton.get_bone_name(i).begins_with("Cloth_"): skeleton.reset_bone_pose(i)
	if old != null:
		old.sit_meshes = sits
		return
	if bones.is_empty(): return
	var s = ClothSpringScript.new()
	s.name = "ClothSpring"
	s.chain_bones = bones
	s.sit_meshes = sits
	s.active = enabled
	skeleton.add_child(s)

