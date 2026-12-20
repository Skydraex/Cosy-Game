class_name CharacterModel
extends Node3D
## Mix-and-match KayKit character on ONE skeleton, with palette recolouring and an AnimationTree.
## Usable standalone (UI previews in a SubViewport) and as the visual of a Player.
##
##   var m := CharacterModel.new()
##   add_child(m)
##   m.set_appearance(CharacterModel.random_appearance())
##   m.play("Cheer", false)
##   m.set_held("res://assets/custom/tools/axe.glb")
##
## The model faces +Z (towards a camera placed in front of it at +Z). Player rotates it to face -Z.
## Appearance dictionary (JSON-safe, see OPTIONS):
##   hair, hat, top, arms, legs, cape            -> option ids
##   skin, hair_color, top_color, legs_color, cape_color, hat_color -> "#rrggbb" colours

const CHAR_DIR := "res://assets/kaykit/characters/"
const BASE_MODEL := "Knight"
const RECOLOR_SHADER := preload("res://src/player/recolor.gdshader")
const RECOLOR_SHADER_2SIDED := preload("res://src/player/recolor_2sided.gdshader")

# ------------------------------------------------------------------ palettes
const SKIN_PALETTE := ["#ffe0c6", "#f6c8a2", "#eab48c", "#d89c6e", "#bf8258", "#9c6440", "#7a4a2e", "#55331f"]
const HAIR_PALETTE := ["#2a2321", "#4b3024", "#7a4a2c", "#a0472a", "#d0702e", "#e8c473", "#f3e8c8",
	"#9a9a9e", "#f0f0f0", "#f08cb4", "#5a8ee0", "#5fb06a", "#8a5ac8"]
const CLOTH_PALETTE := ["#f2e6c8", "#e2c17a", "#d9a42b", "#c4622d", "#a83a32", "#e07a8a", "#8e2f5a",
	"#a48ad6", "#5f3c7a", "#2f4170", "#6fa8dc", "#2e8b8b", "#8fb07a", "#4f9a48", "#2f5e3a", "#6b7a3a",
	"#6b4632", "#3d3d44", "#6f7b8a", "#f4f4f0"]

## Describes everything the UI needs to build a generic editor.
## categories: ordered list of {id, label, options: [{id, label}]}
## colors:     ordered list of {id, label, palette: ["#hex", ...]}
const OPTIONS := {
	"categories": [
		{"id": "hair", "label": "Hair", "options": [
			{"id": "short", "label": "Short & Tidy"},
			{"id": "long", "label": "Long Locks"},
			{"id": "neat", "label": "Bun"},
			{"id": "beard", "label": "Bushy Beard"},
			{"id": "hood", "label": "Hooded"},
		]},
		{"id": "hat", "label": "Hat", "options": [
			{"id": "none", "label": "None"},
			{"id": "wizard", "label": "Pointed Hat"},
			{"id": "bear", "label": "Bear Hood"},
			{"id": "helmet", "label": "Iron Helm"},
		]},
		{"id": "top", "label": "Top", "options": [
			{"id": "rogue", "label": "Ranger Tunic"},
			{"id": "mage", "label": "Buttoned Coat"},
			{"id": "barbarian", "label": "Fur-Trim Shirt"},
			{"id": "knight", "label": "Plated Jerkin"},
		]},
		{"id": "arms", "label": "Sleeves", "options": [
			{"id": "rogue", "label": "Gloved Sleeves"},
			{"id": "mage", "label": "Cuffed Sleeves"},
			{"id": "barbarian", "label": "Wrapped Sleeves"},
			{"id": "knight", "label": "Plated Sleeves"},
		]},
		{"id": "legs", "label": "Trousers", "options": [
			{"id": "rogue", "label": "Trousers & Boots"},
			{"id": "mage", "label": "Slacks & Boots"},
			{"id": "barbarian", "label": "Fur Boots"},
			{"id": "knight", "label": "Plated Greaves"},
		]},
		{"id": "cape", "label": "Cape", "options": [
			{"id": "none", "label": "None"},
			{"id": "rogue", "label": "Ranger Cloak"},
			{"id": "mage", "label": "Long Mantle"},
			{"id": "knight", "label": "Short Cape"},
			{"id": "barbarian", "label": "Fur Cloak"},
		]},
	],
	"colors": [
		{"id": "skin", "label": "Skin Tone", "palette": SKIN_PALETTE},
		{"id": "hair_color", "label": "Hair Colour", "palette": HAIR_PALETTE},
		{"id": "top_color", "label": "Top Colour", "palette": CLOTH_PALETTE},
		{"id": "legs_color", "label": "Trousers Colour", "palette": CLOTH_PALETTE},
		{"id": "cape_color", "label": "Cape Colour", "palette": CLOTH_PALETTE},
		{"id": "hat_color", "label": "Hat & Hood Colour", "palette": CLOTH_PALETTE},
	],
}

# option id -> [source model, [mesh names]]
const PARTS := {
	"hair": {"short": ["Knight", ["Knight_Head"]], "long": ["Rogue", ["Rogue_Head"]], "neat": ["Mage", ["Mage_Head"]],
		"beard": ["Barbarian", ["Barbarian_Head"]], "hood": ["Rogue_Hooded", ["Rogue_Head_Hooded"]]},
	"hat": {"none": ["", []], "wizard": ["Mage", ["Mage_Hat"]], "bear": ["Barbarian", ["Barbarian_Hat"]],
		"helmet": ["Knight", ["Knight_Helmet"]]},
	"top": {"rogue": ["Rogue", ["Rogue_Body"]], "mage": ["Mage", ["Mage_Body"]],
		"barbarian": ["Barbarian", ["Barbarian_Body"]], "knight": ["Knight", ["Knight_Body"]]},
	"arms": {"rogue": ["Rogue", ["Rogue_ArmLeft", "Rogue_ArmRight"]], "mage": ["Mage", ["Mage_ArmLeft", "Mage_ArmRight"]],
		"barbarian": ["Barbarian", ["Barbarian_ArmLeft", "Barbarian_ArmRight"]],
		"knight": ["Knight", ["Knight_ArmLeft", "Knight_ArmRight"]]},
	"legs": {"rogue": ["Rogue", ["Rogue_LegLeft", "Rogue_LegRight"]], "mage": ["Mage", ["Mage_LegLeft", "Mage_LegRight"]],
		"barbarian": ["Barbarian", ["Barbarian_LegLeft", "Barbarian_LegRight"]],
		"knight": ["Knight", ["Knight_LegLeft", "Knight_LegRight"]]},
	"cape": {"none": ["", []], "rogue": ["Rogue", ["Rogue_Cape"]], "mage": ["Mage", ["Mage_Cape"]],
		"knight": ["Knight", ["Knight_Cape"]], "barbarian": ["Barbarian", ["Barbarian_Cape"]]},
}

# Atlas cells (8 columns x 4 rows; index = row * 8 + col) to recolour per mesh:
#   mesh -> [colour slot, [cells], reference cell]   (reference = the cell whose shade maps to the chosen colour)
const TINT := {
	"Knight_Head": ["hair_color", [1], 1], "Rogue_Head": ["hair_color", [1], 1], "Mage_Head": ["hair_color", [1], 1],
	"Barbarian_Head": ["hair_color", [1], 1], "Rogue_Head_Hooded": ["hat_color", [9], 9],
	"Mage_Hat": ["hat_color", [9], 9], "Barbarian_Hat": ["hat_color", [7], 7], "Knight_Helmet": ["hat_color", [3, 7], 3],
	"Rogue_Body": ["top_color", [8, 9], 8], "Mage_Body": ["top_color", [8], 8], "Barbarian_Body": ["top_color", [8, 9], 8],
	"Knight_Body": ["top_color", [3, 7], 3],
	"Rogue_ArmLeft": ["top_color", [8, 9], 8], "Rogue_ArmRight": ["top_color", [8, 9], 8],
	"Mage_ArmLeft": ["top_color", [8], 8], "Mage_ArmRight": ["top_color", [8], 8],
	"Barbarian_ArmLeft": ["top_color", [8, 9], 9], "Barbarian_ArmRight": ["top_color", [8, 9], 9],
	"Knight_ArmLeft": ["top_color", [3, 7], 3], "Knight_ArmRight": ["top_color", [3, 7], 3],
	"Rogue_LegLeft": ["legs_color", [15], 15], "Rogue_LegRight": ["legs_color", [15], 15],
	"Mage_LegLeft": ["legs_color", [15], 15], "Mage_LegRight": ["legs_color", [15], 15],
	"Barbarian_LegLeft": ["legs_color", [19], 19], "Barbarian_LegRight": ["legs_color", [19], 19],
	"Knight_LegLeft": ["legs_color", [3, 15], 3], "Knight_LegRight": ["legs_color", [3, 15], 3],
	"Rogue_Cape": ["cape_color", [9], 9], "Mage_Cape": ["cape_color", [10], 10],
	"Knight_Cape": ["cape_color", [8], 8], "Barbarian_Cape": ["cape_color", [7], 7],
}
# Skin cells per source model (bare skin: faces, hands, knees).
const SKIN_CELLS := {"Knight": [0], "Barbarian": [0], "Mage": [0, 23], "Rogue": [0], "Rogue_Hooded": [0]}
const HAIR_CELL := 1

# Held items: grip offset per model basename (identity = KayKit weapon convention:
# origin at the grip, shaft along +Y of the handslot bone).
const GRIPS := {
	"axe": {"pos": Vector3(0, -0.05, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
	"pickaxe": {"pos": Vector3(0, -0.1, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
	"hoe": {"pos": Vector3(0, -0.35, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
	"hammer": {"pos": Vector3(0, -0.05, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
	"watering_can": {"pos": Vector3(0, 0, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
	"fishing_rod": {"pos": Vector3(0, -0.1, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
	"bug_net": {"pos": Vector3(0, -0.2, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
	"seed_bag": {"pos": Vector3(0, 0.05, 0.05), "rot": Vector3(0, 0, 0), "scale": 1.0},
}
## Items whose model is not tool-sized (food from the restaurant kit, crops...) are fitted to this size.
const HELD_FIT_SIZE := 0.55

const LOCO_ANIMS := ["Idle", "Walking_A", "Running_A"]
const UPPER_BONES := ["spine", "chest", "upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l",
	"upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r", "head", "elbowIK.l", "handIK.l",
	"elbowIK.r", "handIK.r"]
const XFADE := 0.18

static var _lib: Dictionary = {}          # mesh name -> {mesh, skin, bone, xform, model, cull}
static var _textures: Dictionary = {}     # model -> Texture2D
static var _anim_lib: AnimationLibrary
static var _anim_lib_loop: AnimationLibrary
static var _warned: Dictionary = {}

var skeleton: Skeleton3D
var anim_tree: AnimationTree
var _base: Node3D
var _head_attach: BoneAttachment3D
var _chest_attach: BoneAttachment3D
var _hand_attach: BoneAttachment3D
var _held_root: Node3D
var _held_path := ""
var _appearance: Dictionary = {}
var _part_nodes: Dictionary = {}          # category -> Array[MeshInstance3D]
var _act_slot := 0
var _current_action := ""
var _upper_target := 0.0
var _upper_amount := 0.0
var _upper_anim := ""

func _init() -> void:
	_ensure_library()
	_build()
	set_appearance(default_appearance())

# ================================================================== public API
static func default_appearance() -> Dictionary:
	return {
		"hair": "long", "hat": "none", "top": "rogue", "arms": "rogue", "legs": "rogue", "cape": "none",
		"skin": "#f6c8a2", "hair_color": "#7a4a2c", "top_color": "#8fb07a", "legs_color": "#6b4632",
		"cape_color": "#a83a32", "hat_color": "#d9a42b",
	}

static func random_appearance() -> Dictionary:
	var a := {}
	for cat in OPTIONS.categories:
		var opts: Array = cat.options
		a[cat.id] = opts[randi() % opts.size()].id
	# Hats and capes are accessories: a bit less common.
	if randf() < 0.45: a.hat = "none"
	if randf() < 0.4: a.cape = "none"
	if a.hair == "hood": a.hat = "none"
	for c in OPTIONS.colors:
		var pal: Array = c.palette
		a[c.id] = pal[randi() % pal.size()]
	return a

## Fills missing/invalid keys from the default appearance.
static func sanitize(d: Dictionary) -> Dictionary:
	var out := default_appearance()
	if d == null: return out
	for cat in OPTIONS.categories:
		var v = d.get(cat.id, null)
		if v is String and PARTS[cat.id].has(v):
			out[cat.id] = v
	for c in OPTIONS.colors:
		var v = d.get(c.id, null)
		if v is String and Color.html_is_valid(v):
			out[c.id] = "#" + Color.html(v).to_html(false)
	return out

func set_appearance(d: Dictionary) -> void:
	var a := sanitize(d)
	for cat in OPTIONS.categories:
		var id: String = cat.id
		if _appearance.get(id, "") != a[id] or not _part_nodes.has(id):
			_set_part(id, a[id])
	_appearance = a
	_apply_tints()
	# Hats don't fit over a hood.
	for n in _part_nodes.get("hat", []):
		n.visible = a.hair != "hood"

func get_appearance() -> Dictionary:
	return _appearance.duplicate()

## Play an animation on the whole body. loop=false: holds the last frame until the next call.
## Names are KayKit clip names (see SPEC). Locomotion names ("Idle", "Walking_A", "Running_A") are fine too.
func play(anim: String, loop := true) -> void:
	if not _has_anim(anim):
		_warn_once("anim:" + anim, "CharacterModel: unknown animation '%s'" % anim)
		return
	_act_slot = 1 - _act_slot
	var slot := "act_a" if _act_slot == 0 else "act_b"
	var node: AnimationNodeAnimation = (anim_tree.tree_root as AnimationNodeBlendTree).get_node(slot)
	node.animation = ("loop/" + anim) if loop else anim
	anim_tree.set("parameters/state/transition_request", slot)
	_current_action = anim

## Back to locomotion (idle/walk/run blend driven by set_locomotion).
func play_locomotion() -> void:
	_current_action = ""
	anim_tree.set("parameters/state/transition_request", "loco")

## Airborne loop (Jump_Idle).
func play_air() -> void:
	_current_action = "Jump_Idle"
	anim_tree.set("parameters/state/transition_request", "air")

## blend: 0 = idle, 1 = walk, 2 = run.  speed_scale: playback speed of the gait.
func set_locomotion(blend: float, speed_scale := 1.0) -> void:
	anim_tree.set("parameters/loco/blend_position", blend)
	anim_tree.set("parameters/loco_speed/scale", speed_scale)

## Upper-body overlay (arms/torso/head) on top of whatever the legs are doing.
func play_upper(anim: String, loop := false) -> void:
	if not _has_anim(anim): return
	var node: AnimationNodeAnimation = (anim_tree.tree_root as AnimationNodeBlendTree).get_node("upper_anim")
	node.animation = ("loop/" + anim) if loop else anim
	anim_tree.set("parameters/upper_seek/seek_request", 0.0)
	_upper_anim = anim
	_upper_target = 1.0

func stop_upper() -> void:
	_upper_target = 0.0
	_upper_anim = ""

func current_action() -> String:
	return _current_action

static func anim_length(anim: String) -> float:
	_ensure_library()
	if _anim_lib.has_animation(anim):
		return _anim_lib.get_animation(anim).length
	return 1.0

## Attach a model to the right hand. "" clears. Missing files are ignored (with one warning).
func set_held(model_path: String) -> void:
	if model_path == _held_path: return
	_held_path = model_path
	for c in _held_root.get_children():
		c.queue_free()
	if model_path == "": return
	if not ResourceLoader.exists(model_path):
		_warn_once("held:" + model_path, "CharacterModel: held model missing: %s" % model_path)
		return
	var res = load(model_path)
	if not (res is PackedScene): return
	var inst: Node3D = res.instantiate()
	var key := model_path.get_file().get_basename()
	var g: Dictionary = GRIPS.get(key, {})
	if g.is_empty():
		# Unknown item (food, produce...): fit into the palm.
		var aabb := _scene_aabb(inst)
		var s := 1.0
		var biggest := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		if biggest > 0.001: s = HELD_FIT_SIZE / biggest
		inst.scale = Vector3.ONE * s
		inst.position = -aabb.get_center() * s + Vector3(0, 0.12, 0)
	else:
		inst.position = g.pos
		inst.rotation_degrees = g.rot
		inst.scale = Vector3.ONE * float(g.scale)
	_held_root.add_child(inst)

func get_held() -> String:
	return _held_path

## World-space position of the head (for name tags, speech bubbles).
func head_position() -> Vector3:
	return _head_attach.global_position

# ================================================================== building
static func _ensure_library() -> void:
	if not _lib.is_empty(): return
	for model in ["Knight", "Barbarian", "Mage", "Rogue", "Rogue_Hooded"]:
		var path: String = CHAR_DIR + model + ".glb"
		if not ResourceLoader.exists(path):
			push_error("CharacterModel: missing %s" % path)
			continue
		var inst: Node = load(path).instantiate()
		for m in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			var parent := mi.get_parent()
			var entry := {"mesh": mi.mesh, "skin": mi.skin, "model": model, "bone": "", "xform": mi.transform, "cull": true}
			if parent is BoneAttachment3D:
				entry.bone = (parent as BoneAttachment3D).bone_name
			var mat := mi.mesh.surface_get_material(0)
			if mat is BaseMaterial3D:
				entry.cull = (mat as BaseMaterial3D).cull_mode != BaseMaterial3D.CULL_DISABLED
				if not _textures.has(model) and (mat as BaseMaterial3D).albedo_texture:
					_textures[model] = (mat as BaseMaterial3D).albedo_texture
			if not _lib.has(mi.name):
				_lib[mi.name] = entry
		if model == BASE_MODEL:
			var ap: AnimationPlayer = inst.get_node_or_null("AnimationPlayer")
			if ap: _build_anim_libs(ap)
		inst.free()

static func _build_anim_libs(ap: AnimationPlayer) -> void:
	_anim_lib = AnimationLibrary.new()
	_anim_lib_loop = AnimationLibrary.new()
	var src: AnimationLibrary = ap.get_animation_library("")
	for n in src.get_animation_list():
		var a: Animation = src.get_animation(n)
		var once: Animation = a.duplicate(true)
		once.loop_mode = Animation.LOOP_NONE
		_anim_lib.add_animation(n, once)
		var lp: Animation = a.duplicate(true)
		lp.loop_mode = Animation.LOOP_LINEAR
		_anim_lib_loop.add_animation(n, lp)

func _build() -> void:
	_base = Node3D.new()
	_base.name = "Base"
	add_child(_base)
	var rig := Node3D.new()
	rig.name = "Rig"
	_base.add_child(rig)
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	rig.add_child(skeleton)
	_copy_skeleton()

	_head_attach = _make_attach("head")
	_chest_attach = _make_attach("chest")
	_hand_attach = _make_attach("handslot.r")
	_held_root = Node3D.new()
	_held_root.name = "Held"
	_hand_attach.add_child(_held_root)

	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	_base.add_child(anim_tree)
	anim_tree.root_node = NodePath("..")
	if _anim_lib:
		anim_tree.add_animation_library("", _anim_lib)
		anim_tree.add_animation_library("loop", _anim_lib_loop)
	anim_tree.tree_root = _make_tree()
	anim_tree.active = true
	set_locomotion(0.0, 1.0)

func _copy_skeleton() -> void:
	var inst: Node = load(CHAR_DIR + BASE_MODEL + ".glb").instantiate()
	var src: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	for i in src.get_bone_count():
		skeleton.add_bone(src.get_bone_name(i))
	for i in src.get_bone_count():
		skeleton.set_bone_parent(i, src.get_bone_parent(i))
		skeleton.set_bone_rest(i, src.get_bone_rest(i))
		skeleton.set_bone_pose_position(i, src.get_bone_pose_position(i))
		skeleton.set_bone_pose_rotation(i, src.get_bone_pose_rotation(i))
		skeleton.set_bone_pose_scale(i, src.get_bone_pose_scale(i))
	skeleton.transform = src.transform
	(skeleton.get_parent() as Node3D).transform = (src.get_parent() as Node3D).transform
	inst.free()

func _make_attach(bone: String) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	b.name = bone.replace(".", "_")
	skeleton.add_child(b)
	b.bone_name = bone
	return b

func _make_tree() -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace1D.new()
	loco.min_space = 0.0
	loco.max_space = 2.0
	loco.sync = true
	for i in LOCO_ANIMS.size():
		var a := AnimationNodeAnimation.new()
		a.animation = "loop/" + LOCO_ANIMS[i]
		loco.add_blend_point(a, float(i))
	bt.add_node("loco", loco, Vector2(0, 0))
	bt.add_node("loco_speed", AnimationNodeTimeScale.new(), Vector2(200, 0))
	bt.connect_node("loco_speed", 0, "loco")

	var air := AnimationNodeAnimation.new()
	air.animation = "loop/Jump_Idle"
	bt.add_node("air", air, Vector2(0, 150))
	for slot in ["act_a", "act_b"]:
		var a := AnimationNodeAnimation.new()
		a.animation = "loop/Idle"
		bt.add_node(slot, a, Vector2(0, 300 if slot == "act_a" else 450))

	var tr := AnimationNodeTransition.new()
	tr.xfade_time = XFADE
	for input_name in ["loco", "air", "act_a", "act_b"]:
		tr.add_input(input_name)
	bt.add_node("state", tr, Vector2(400, 150))
	bt.connect_node("state", 0, "loco_speed")
	bt.connect_node("state", 1, "air")
	bt.connect_node("state", 2, "act_a")
	bt.connect_node("state", 3, "act_b")

	var up := AnimationNodeAnimation.new()
	up.animation = "Interact"
	bt.add_node("upper_anim", up, Vector2(400, 450))
	bt.add_node("upper_seek", AnimationNodeTimeSeek.new(), Vector2(550, 450))
	bt.connect_node("upper_seek", 0, "upper_anim")
	var blend := AnimationNodeBlend2.new()
	blend.filter_enabled = true
	for b in UPPER_BONES:
		blend.set_filter_path(NodePath("Rig/Skeleton3D:" + b), true)
	bt.add_node("upper", blend, Vector2(700, 200))
	bt.connect_node("upper", 0, "state")
	bt.connect_node("upper", 1, "upper_seek")
	bt.connect_node("output", 0, "upper")
	return bt

func _process(delta: float) -> void:
	if not is_equal_approx(_upper_amount, _upper_target):
		_upper_amount = move_toward(_upper_amount, _upper_target, delta / XFADE)
		anim_tree.set("parameters/upper/blend_amount", _upper_amount)

func _has_anim(anim: String) -> bool:
	return _anim_lib != null and _anim_lib.has_animation(anim)

func _set_part(category: String, id: String) -> void:
	for n in _part_nodes.get(category, []):
		n.queue_free()
	var nodes: Array = []
	var spec: Array = PARTS[category].get(id, ["", []])
	for mesh_name in spec[1]:
		if not _lib.has(mesh_name):
			_warn_once("mesh:" + mesh_name, "CharacterModel: missing mesh %s" % mesh_name)
			continue
		var e: Dictionary = _lib[mesh_name]
		var mi := MeshInstance3D.new()
		mi.name = mesh_name
		mi.mesh = e.mesh
		if e.bone == "":
			mi.skin = e.skin
			skeleton.add_child(mi)
			mi.skeleton = NodePath("..")
		else:
			var parent: Node3D = skeleton
			match e.bone:
				"head": parent = _head_attach
				"chest": parent = _chest_attach
				_: parent = _make_attach(e.bone)
			parent.add_child(mi)
			mi.transform = e.xform
		mi.set_meta("model", e.model)
		mi.set_meta("cull", e.cull)
		nodes.append(mi)
	_part_nodes[category] = nodes

func _apply_tints() -> void:
	for cat in _part_nodes:
		for mi in _part_nodes[cat]:
			_tint_mesh(mi)

func _tint_mesh(mi: MeshInstance3D) -> void:
	var model: String = mi.get_meta("model")
	var mat: ShaderMaterial = mi.material_override as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = RECOLOR_SHADER if mi.get_meta("cull") else RECOLOR_SHADER_2SIDED
		mat.set_shader_parameter("albedo_tex", _textures.get(model))
		mi.material_override = mat
	# skin
	var skin_cells: Array = SKIN_CELLS.get(model, [0])
	mat.set_shader_parameter("cells_skin", _cells(skin_cells))
	mat.set_shader_parameter("col_skin", _with_ref(_appearance.get("skin", "#f6c8a2"), skin_cells[0]))
	# main tint for this mesh
	var t: Array = TINT.get(String(mi.name), [])
	if t.is_empty():
		mat.set_shader_parameter("cells_main", _cells([]))
	else:
		mat.set_shader_parameter("cells_main", _cells(t[1]))
		mat.set_shader_parameter("col_main", _with_ref(_appearance.get(t[0], "#ffffff"), t[2]))
	# hair also on hooded heads (the fringe under the hood)
	if String(mi.name) == "Rogue_Head_Hooded":
		mat.set_shader_parameter("cells_hair", _cells([HAIR_CELL]))
		mat.set_shader_parameter("col_hair", _with_ref(_appearance.get("hair_color", "#7a4a2c"), HAIR_CELL))
	else:
		mat.set_shader_parameter("cells_hair", _cells([]))

static func _with_ref(hex: String, ref_cell: int) -> Color:
	var c := Color.html(hex)
	c.a = (float(ref_cell) + 0.5) / 32.0
	return c

static func _cells(cells: Array) -> Vector4:
	var v := Vector4(-1, -1, -1, -1)
	for i in mini(cells.size(), 4):
		v[i] = float(cells[i])
	return v

static func _scene_aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var xf := Transform3D.IDENTITY
		var p: Node = mi
		while p != null and p != n:
			if p is Node3D: xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var box: AABB = xf * mi.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out

static func _warn_once(key: String, msg: String) -> void:
	if _warned.has(key): return
	_warned[key] = true
	push_warning(msg)
