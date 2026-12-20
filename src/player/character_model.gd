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
	# Tools put their business end at tool -X; the handslot's X axis is the knuckle direction, so the
	# striking tools are turned 180 deg about the shaft (Animation team's hv clips are authored for this).
	"axe": {"pos": Vector3(0, -0.05, 0), "rot": Vector3(0, 180, 0), "scale": 1.0},
	"pickaxe": {"pos": Vector3(0, -0.1, 0), "rot": Vector3(0, 180, 0), "scale": 1.0},
	"hoe": {"pos": Vector3(0, -0.35, 0), "rot": Vector3(0, 180, 0), "scale": 1.0},
	"hammer": {"pos": Vector3(0, -0.05, 0), "rot": Vector3(0, 180, 0), "scale": 1.0},
	"watering_can": {"pos": Vector3(0, 0, 0), "rot": Vector3(0, 180, 0), "scale": 1.0},
	"fishing_rod": {"pos": Vector3(0, -0.1, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
	"fishing_rod_copper": {"pos": Vector3(0, -0.1, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
	"fishing_rod_iron": {"pos": Vector3(0, -0.1, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
	"fishing_rod_gold": {"pos": Vector3(0, -0.1, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
	"fishing_rod_starsteel": {"pos": Vector3(0, -0.1, 0), "rot": Vector3(0, 0, 0), "scale": 1.0},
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

## Character-art team's stylised parts (skinned to the KayKit rig): assets/custom/characters/<slot>/<id>.glb.
## Discovered at runtime and offered through get_options() with ids "ca_<file>". Choosing a body other than
## "classic" switches to the storybook look: Charart body + face + hair, KayKit clothing drawn over it (covered
## body regions hidden). Surfaces are recoloured by material name: skin, hair, eye, primary, secondary, fixed_*.
const CHARART_DIR := "res://assets/custom/characters/"
const CHARART_SLOTS := {"body": "body", "face": "face", "hair": "hair", "top": "top", "bottom": "legs",
	"shoes": "shoes", "hat": "hat", "acc": "acc"}
## Body regions hidden by each KayKit clothing category in storybook mode.
const HIDES := {"top": ["Body_Torso", "Body_Neck"], "arms": ["Body_UpperArms", "Body_Forearms", "Body_Hands"],
	"legs": ["Body_Thighs", "Body_Shins", "Body_Feet", "Body_Pelvis"]}
## Extra AnimationLibraries (Animation team): every *.res/*.tres AnimationLibrary in this folder is merged in.
## "hv_anims.res" becomes library "hv" (clips addressed "hv/<clip>"); "hv_anims.json" next to it = metadata.
const EXTRA_ANIM_DIR := "res://assets/custom/animations/"

static var _lib: Dictionary = {}          # mesh name -> {mesh, skin, bone, xform, model, cull}
static var _textures: Dictionary = {}     # model -> Texture2D
static var _anim_lib: AnimationLibrary
static var _anim_lib_loop: AnimationLibrary
static var _extra_libs: Dictionary = {}   # lib name -> [once AnimationLibrary, looping AnimationLibrary]
static var _anim_meta: Dictionary = {}    # "lib/clip" -> sidecar metadata (impact, events, held, replaces…)
static var _warned: Dictionary = {}
static var _charart: Dictionary = {}       # category -> [{id, label, path}]
static var _charart_scanned := false
static var _charart_scenes: Dictionary = {}  # path -> PackedScene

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
var _life: SkeletonModifier3D
var _idle_weight_target := 1.0
var _jiggles: Array = []                  # [{pivot: Node3D, kind: "cape"|"hat", ang: Vector2, vel: Vector2, prev: Vector3, pvel: Vector3}]
var _squash_tween: Tween
var _trail: MeshInstance3D
var _trail_on := false
var _trail_pts: Array = []                # [[tip: Vector3, mid: Vector3, age: float]]
var _held_len := 0.8
## Enable/disable procedural secondary motion (capes/hats), breathing and look-around.
var secondary_motion := true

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
	var opts := get_options()
	for cat in opts.categories:
		var v = d.get(cat.id, null)
		if v is String and _option_exists(cat, v):
			out[cat.id] = v
		elif not out.has(cat.id) and not (cat.options as Array).is_empty():
			out[cat.id] = cat.options[0].id
	for c in opts.colors:
		var v = d.get(c.id, null)
		if v is String and Color.html_is_valid(v):
			out[c.id] = "#" + Color.html(v).to_html(false)
		elif not out.has(c.id):
			out[c.id] = c.palette[0]
	# storybook (Charart) body needs a Charart face + hair; classic needs a KayKit head
	if is_storybook(out):
		if not String(out.get("hair", "")).begins_with("ca_"):
			var hs: Array = _charart.get("hair", [])
			if not hs.is_empty(): out.hair = hs[0].id
		if not out.has("face") or String(out.face) == "":
			var fs: Array = _charart.get("face", [])
			if not fs.is_empty(): out.face = fs[0].id
	elif String(out.get("hair", "")).begins_with("ca_"):
		out.hair = "long"
	return out

static func is_storybook(a: Dictionary) -> bool:
	return String(a.get("body", "classic")) != "classic" and _charart.has("body")

static func _option_exists(cat: Dictionary, v: String) -> bool:
	for o in cat.options:
		if o.id == v: return true
	return false

## OPTIONS plus any Charart parts found on disk (use this to build editors; same shape as OPTIONS).
static func get_options() -> Dictionary:
	_scan_charart()
	if _charart.is_empty(): return OPTIONS
	var out := OPTIONS.duplicate(true)
	var cats: Array = out.categories
	if _charart.has("body"):
		var body_opts: Array = [{"id": "classic", "label": "Classic"}]
		for e in _charart.body: body_opts.append({"id": e.id, "label": e.label})
		cats.insert(0, {"id": "body", "label": "Body", "options": body_opts})
	if _charart.has("face"):
		var face_opts: Array = []
		for e in _charart.face: face_opts.append({"id": e.id, "label": e.label})
		cats.insert(1, {"id": "face", "label": "Face", "options": face_opts})
	for cat in cats:
		var extra: Array = _charart.get(cat.id, []) if not (cat.id in ["body", "face"]) else []
		for e in extra: (cat.options as Array).append({"id": e.id, "label": e.label})
	for slot in ["shoes", "acc"]:
		if _charart.has(slot):
			var o: Array = [{"id": "none", "label": "None"}]
			for e in _charart[slot]: o.append({"id": e.id, "label": e.label})
			cats.append({"id": slot, "label": slot.capitalize(), "options": o})
	var cols: Array = out.colors
	cols.append({"id": "eye_color", "label": "Eye Colour", "palette": ["#4a3426", "#3f7fbf", "#4f9a48", "#8a6a3a", "#6b6f7a", "#8a5ac8"]})
	cols.append({"id": "top_color2", "label": "Top Trim", "palette": CLOTH_PALETTE})
	cols.append({"id": "legs_color2", "label": "Trousers Trim", "palette": CLOTH_PALETTE})
	return out

static func _scan_charart() -> void:
	if _charart_scanned: return
	_charart_scanned = true
	for slot in CHARART_SLOTS:
		var d := DirAccess.open(CHARART_DIR + slot)
		if d == null: continue
		var list: Array = []
		for f in d.get_files():
			f = f.trim_suffix(".remap").trim_suffix(".import")
			if not f.ends_with(".glb"): continue
			if not ResourceLoader.exists(CHARART_DIR + slot + "/" + f): continue   # not imported yet
			var id := "ca_" + f.get_basename()
			if list.any(func(e): return e.id == id): continue
			list.append({"id": id, "label": f.get_basename().replace("_", " ").capitalize(), "path": CHARART_DIR + slot + "/" + f})
		if not list.is_empty():
			list.sort_custom(func(a, b): return a.id < b.id)
			_charart[CHARART_SLOTS[slot]] = list

static func _charart_path(category: String, id: String) -> String:
	for e in _charart.get(category, []):
		if e.id == id: return e.path
	return ""

func set_appearance(d: Dictionary) -> void:
	var a := sanitize(d)
	var story := is_storybook(a)
	var mode_changed := story != is_storybook(_appearance) or _appearance.is_empty()
	for cat in get_options().categories:
		var id: String = cat.id
		if mode_changed or _appearance.get(id, "") != a[id] or not _part_nodes.has(id):
			_set_part(id, a[id], a)
	_appearance = a
	_update_body_visibility()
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
	node.animation = _resolve(anim, loop)
	set_action_speed(1.0)
	anim_tree.set("parameters/state/transition_request", slot)
	_current_action = anim

## Back to locomotion (idle/walk/run blend driven by set_locomotion).
## Playback speed of the current full-body action (anticipation / strike / hit-stop timing).
func set_action_speed(s: float) -> void:
	anim_tree.set("parameters/act_a_ts/scale", s)
	anim_tree.set("parameters/act_b_ts/scale", s)

## Convenience for NPCs: drive idle/walk/run from a horizontal speed in m/s.
func set_move_speed(mps: float, walk_speed := 2.2, run_speed := 5.2) -> void:
	var blend := 0.0
	var ts := 1.0
	if mps > 0.05:
		if mps < walk_speed:
			blend = mps / walk_speed
			ts = lerpf(0.75, 1.0, blend)
		else:
			blend = 1.0 + clampf((mps - walk_speed) / maxf(run_speed - walk_speed, 0.01), 0.0, 1.0)
			if mps > run_speed: ts = mps / run_speed
	set_locomotion(blend, ts)
	_idle_weight_target = 1.0 if mps < 0.1 else 0.0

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
	node.animation = _resolve(anim, loop)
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
	var l := _lib_for(anim)
	if l: return l.get_animation(anim.get_slice("/", 1) if "/" in anim else anim).length
	return 1.0

## Attach a model to the right hand. "" clears. Missing files are ignored (with one warning).
func set_held(model_path: String) -> void:
	if model_path == _held_path: return
	_held_path = model_path
	_held_root.rotation = Vector3.ZERO
	for c in _held_root.get_children():
		c.queue_free()
	if model_path == "": return
	if not ResourceLoader.exists(model_path):
		_warn_once("held:" + model_path, "CharacterModel: held model missing: %s" % model_path)
		return
	var res = load(model_path)
	if not (res is PackedScene): return
	var inst: Node3D = res.instantiate()
	var g := _grip_for(model_path.get_file().get_basename())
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
	var box := _scene_aabb(inst)
	_held_len = maxf(0.3, (inst.transform * box).end.y)

## Grip for a model basename; tier variants ("axe_copper", "pickaxe_starsteel") use their base tool's grip.
static func _grip_for(key: String) -> Dictionary:
	if GRIPS.has(key): return GRIPS[key]
	var best := ""
	for k in GRIPS:
		if key.begins_with(k + "_") and k.length() > best.length(): best = k
	return GRIPS.get(best, {})

func get_held() -> String:
	return _held_path

## The held model's root node (null if nothing is held). Fishing uses it to find the rod tip.
func get_held_node() -> Node3D:
	return _held_root.get_child(0) as Node3D if _held_root.get_child_count() > 0 else null

## True if a model basename (tier variants included) has a tool grip (otherwise it's palm-fitted).
static func has_grip(basename: String) -> bool:
	return not _grip_for(basename).is_empty()

## Tilt the held item forward (pouring the watering can), hold, then return.
func tilt_held(deg := 50.0, hold := 0.5) -> void:
	var t := create_tween()
	t.tween_property(_held_root, "rotation_degrees:x", deg, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(hold)
	t.tween_property(_held_root, "rotation_degrees:x", 0.0, 0.3).set_trans(Tween.TRANS_SINE)

## Quick whip of the held tool (rod cast flick, net swoop): pitches forward and springs back.
func whip_held(amount_deg := 28.0) -> void:
	var t := create_tween()
	t.tween_property(_held_root, "rotation_degrees:x", -amount_deg, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(_held_root, "rotation_degrees:x", amount_deg * 0.4, 0.12).set_trans(Tween.TRANS_SINE)
	t.tween_property(_held_root, "rotation_degrees:x", 0.0, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## World-space position of the head (for name tags, speech bubbles).
func head_position() -> Vector3:
	return _head_attach.global_position

# ================================================================== building
static func _ensure_library() -> void:
	if not _lib.is_empty(): return
	_load_extra_anim_libs()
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

static func _load_extra_anim_libs() -> void:
	var d := DirAccess.open(EXTRA_ANIM_DIR)
	if d == null: return
	for f in d.get_files():
		f = f.trim_suffix(".remap")
		if not (f.ends_with(".res") or f.ends_with(".tres")): continue
		var path := EXTRA_ANIM_DIR + f
		var lib = load(path)
		if not (lib is AnimationLibrary): continue
		var lib_name := f.get_basename().trim_suffix("_anims").validate_node_name().replace("/", "_")
		if lib_name == "" or lib_name == "loop" or _extra_libs.has(lib_name): continue
		var once := AnimationLibrary.new()
		var looped := AnimationLibrary.new()
		for n in (lib as AnimationLibrary).get_animation_list():
			var a: Animation = lib.get_animation(n)
			var o: Animation = a.duplicate(true)
			o.loop_mode = Animation.LOOP_NONE
			once.add_animation(n, o)
			var l: Animation = a.duplicate(true)
			l.loop_mode = Animation.LOOP_LINEAR
			looped.add_animation(n, l)
		_extra_libs[lib_name] = [once, looped]
		var meta_path := path.get_basename() + ".json"
		if FileAccess.file_exists(meta_path):
			var j = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
			if j is Dictionary:
				for clip in j:
					if j[clip] is Dictionary: _anim_meta[lib_name + "/" + clip] = j[clip]

## True if a clip exists ("Idle", "hv/axe_chop_2h", ...).
static func has_animation(anim: String) -> bool:
	_ensure_library()
	return _lib_for(anim) != null

static func _lib_for(anim: String) -> AnimationLibrary:
	if "/" in anim:
		var lib_name := anim.get_slice("/", 0)
		if not _extra_libs.has(lib_name): return null
		var l: AnimationLibrary = _extra_libs[lib_name][0]
		return l if l.has_animation(anim.get_slice("/", 1)) else null
	return _anim_lib if _anim_lib and _anim_lib.has_animation(anim) else null

## Animation-team metadata for a clip ({} if none): impact (0..1), events, held, replaces, length, loop.
static func anim_meta(anim: String) -> Dictionary:
	_ensure_library()
	return _anim_meta.get(anim, {})

## All clips of an extra library whose metadata says they replace `kayKit_clip` (optionally for a held tool kind).
static func find_replacement(kaykit_clip: String, held_kind: String = "") -> String:
	_ensure_library()
	var fallback := ""
	for k in _anim_meta:
		var m: Dictionary = _anim_meta[k]
		if String(m.get("replaces", "")) != kaykit_clip or _lib_for(k) == null: continue
		if held_kind != "" and String(m.get("held", "")) == held_kind: return k
		if fallback == "" and String(m.get("held", "")) in ["", held_kind]: fallback = k
	return fallback

static func _resolve(anim: String, loop: bool) -> String:
	if "/" in anim:
		return (anim.get_slice("/", 0) + "_loop/" + anim.get_slice("/", 1)) if loop else anim
	return ("loop/" + anim) if loop else anim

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
	_life = preload("res://src/player/character_life.gd").new()
	_life.name = "Life"
	skeleton.add_child(_life)

	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	_base.add_child(anim_tree)
	anim_tree.root_node = NodePath("..")
	if _anim_lib:
		anim_tree.add_animation_library("", _anim_lib)
		anim_tree.add_animation_library("loop", _anim_lib_loop)
	for lib_name in _extra_libs:
		anim_tree.add_animation_library(lib_name, _extra_libs[lib_name][0])
		anim_tree.add_animation_library(lib_name + "_loop", _extra_libs[lib_name][1])
	anim_tree.tree_root = _make_tree()
	anim_tree.active = true
	set_locomotion(0.0, 1.0)
	play_locomotion()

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
		bt.add_node(slot + "_ts", AnimationNodeTimeScale.new(), Vector2(200, 300 if slot == "act_a" else 450))
		bt.connect_node(slot + "_ts", 0, slot)

	var tr := AnimationNodeTransition.new()
	tr.xfade_time = XFADE
	for input_name in ["loco", "air", "act_a", "act_b"]:
		tr.add_input(input_name)
	bt.add_node("state", tr, Vector2(400, 150))
	bt.connect_node("state", 0, "loco_speed")
	bt.connect_node("state", 1, "air")
	bt.connect_node("state", 2, "act_a_ts")
	bt.connect_node("state", 3, "act_b_ts")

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
	var in_loco := _current_action == ""
	_life.idle_weight = (_idle_weight_target if in_loco and _upper_target == 0.0 else 0.0) if secondary_motion else 0.0
	if secondary_motion and is_inside_tree():
		_update_jiggles(delta)
	if _trail_on or not _trail_pts.is_empty():
		_update_trail(delta)

## Head look-at (world position) for chats/interaction; null clears.
func look_at_point(world_pos) -> void:
	_life.look_target = world_pos

## Squash & stretch: amount > 0 squashes (landing), < 0 stretches (take-off).
func squash(amount := 0.14) -> void:
	if _squash_tween: _squash_tween.kill()
	var a := amount
	_squash_tween = create_tween()
	_squash_tween.tween_property(_base, "scale", Vector3(1.0 + a * 0.6, 1.0 - a, 1.0 + a * 0.6), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(_base, "scale", Vector3.ONE, 0.38).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## Swing trail behind the held tool's head (Disney-style smear).
func trail(on: bool) -> void:
	_trail_on = on
	if on and _trail == null:
		_trail = MeshInstance3D.new()
		_trail.name = "SwingTrail"
		_trail.top_level = true
		_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_trail.mesh = ImmediateMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.vertex_color_use_as_albedo = true
		m.no_depth_test = false
		_trail.material_override = m
		add_child(_trail)
		_trail.global_transform = Transform3D.IDENTITY

func _update_trail(delta: float) -> void:
	for p in _trail_pts: p[2] += delta
	while not _trail_pts.is_empty() and _trail_pts[0][2] > 0.16:
		_trail_pts.pop_front()
	if _trail_on and _held_root.get_child_count() > 0:
		var xf := _held_root.global_transform
		_trail_pts.append([xf * Vector3(0, _held_len, 0), xf * Vector3(0, _held_len * 0.45, 0), 0.0])
	var im := _trail.mesh as ImmediateMesh
	im.clear_surfaces()
	if _trail_pts.size() < 2: return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for p in _trail_pts:
		var a := clampf(1.0 - p[2] / 0.16, 0.0, 1.0) * 0.55
		im.surface_set_color(Color(1.0, 0.98, 0.9, a))
		im.surface_add_vertex(p[0])
		im.surface_set_color(Color(1.0, 0.98, 0.9, 0.0))
		im.surface_add_vertex(p[1])
	im.surface_end()

func _update_jiggles(delta: float) -> void:
	if delta <= 0.0: return
	var inv := global_basis.inverse()
	for j in _jiggles:
		var pivot: Node3D = j.pivot
		if not is_instance_valid(pivot) or not pivot.is_inside_tree(): continue
		var pos := (pivot.get_parent() as Node3D).global_position
		var vel: Vector3 = (pos - j.prev) / delta if j.prev != Vector3.INF else Vector3.ZERO
		if vel.length() > 30.0: vel = Vector3.ZERO      # teleport
		var acc: Vector3 = (vel - j.pvel) / delta
		j.prev = pos
		j.pvel = vel
		var lv := inv * vel
		var la := inv * acc
		var goal := Vector2.ZERO
		var k := 70.0
		var damp := 10.0
		if j.kind == "cape":
			goal.x = clampf(lv.z * 0.11 - lv.y * 0.05, -0.12, 1.0) + sin(Time.get_ticks_msec() * 0.0021) * 0.03
			goal.y = clampf(-lv.x * 0.06, -0.35, 0.35)
			j.vel += Vector2(la.z, -la.x) * 0.004
		else:
			k = 160.0
			damp = 9.0
			j.vel += Vector2(la.z, -la.x) * -0.0025 + Vector2(-la.y * 0.002, 0.0)
		var ang: Vector2 = j.ang
		var v: Vector2 = j.vel
		v += ((goal - ang) * k - v * damp) * delta
		ang += v * delta
		ang = ang.clamp(Vector2(-0.5, -0.5), Vector2(1.2, 0.5)) if j.kind == "cape" else ang.clamp(Vector2(-0.25, -0.25), Vector2(0.25, 0.25))
		j.ang = ang
		j.vel = v
		pivot.rotation = Vector3(ang.x, 0.0, ang.y)

func _has_anim(anim: String) -> bool:
	return _lib_for(anim) != null

func _set_part(category: String, id: String, a: Dictionary = {}) -> void:
	var old: Array = _part_nodes.get(category, [])
	_jiggles = _jiggles.filter(func(j): return not (j.pivot in old))
	for n in old:
		n.queue_free()
	var nodes: Array = []
	var story := is_storybook(a)
	# Charart (storybook) parts
	if id.begins_with("ca_") or (category == "face" and story):
		if (category == "face" or category == "body") and not story:
			_part_nodes[category] = nodes
			return
		var path := _charart_path(category, id)
		if path != "": nodes = _attach_charart(path)
		_part_nodes[category] = nodes
		return
	if category == "body" or category == "face" or not PARTS.has(category):
		_part_nodes[category] = nodes
		return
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
			if category in ["cape", "hat"]:
				# hinge pivot for secondary motion (cape swings from the shoulders, hats wobble on the head)
				var pivot := Node3D.new()
				pivot.name = mesh_name + "_Pivot"
				parent.add_child(pivot)
				pivot.position = (e.xform as Transform3D).origin
				pivot.add_child(mi)
				mi.transform = Transform3D((e.xform as Transform3D).basis, Vector3.ZERO)
				_jiggles.append({"pivot": pivot, "kind": category, "ang": Vector2.ZERO, "vel": Vector2.ZERO,
					"prev": Vector3.INF, "pvel": Vector3.ZERO})
				nodes.append(pivot)
				mi.set_meta("model", e.model)
				mi.set_meta("cull", e.cull)
				continue
			parent.add_child(mi)
			mi.transform = e.xform
		mi.set_meta("model", e.model)
		mi.set_meta("cull", e.cull)
		nodes.append(mi)
	_part_nodes[category] = nodes

func _attach_charart(path: String) -> Array:
	var out: Array = []
	if not ResourceLoader.exists(path): return out
	var ps: PackedScene = _charart_scenes.get(path)
	if ps == null:
		ps = load(path)
		_charart_scenes[path] = ps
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

## Hide Charart body regions that KayKit clothing covers (storybook mode only).
func _update_body_visibility() -> void:
	var hidden := {}
	if is_storybook(_appearance):
		for cat in HIDES:
			if not String(_appearance.get(cat, "")).begins_with("ca_"):
				for r in HIDES[cat]: hidden[r] = true
		# KayKit legs are short: keep the pelvis covered by the top too
	for n in _part_nodes.get("body", []):
		if n is MeshInstance3D: n.visible = not hidden.has(String(n.name))

func _tint_charart(mi: MeshInstance3D, category: String) -> void:
	var slot_col := {"top": "top_color", "legs": "legs_color", "hat": "hat_color", "cape": "cape_color",
		"shoes": "legs_color2", "acc": "hat_color"}
	for si in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(si)
		var mname := src.resource_name.to_lower() if src else ""
		var key := ""
		match mname:
			"skin": key = "skin"
			"hair": key = "hair_color"
			"eye": key = "eye_color"
			"primary": key = slot_col.get(category, "top_color")
			"secondary": key = String(slot_col.get(category, "top_color")) + "2" if category in ["top", "legs"] else "hair_color"
		if key == "":
			mi.set_surface_override_material(si, null)
			continue
		var c := Color.html(String(_appearance.get(key, "#ffffff")))
		var cur := mi.get_surface_override_material(si)
		if cur is StandardMaterial3D:
			(cur as StandardMaterial3D).albedo_color = c
			continue
		var mat := cur as ShaderMaterial
		if mat == null:
			mat = ShaderMaterial.new()
			var sh = load("res://src/lookdev/shaders/toon.gdshader") if ResourceLoader.exists("res://src/lookdev/shaders/toon.gdshader") else null
			if sh == null:
				var sm := StandardMaterial3D.new()
				sm.albedo_color = c
				sm.vertex_color_use_as_albedo = true
				mi.set_surface_override_material(si, sm)
				continue
			mat.shader = sh
			mat.set_shader_parameter("use_vertex_color", true)
			mat.set_shader_parameter("grad_strength", 0.0)
			mat.set_shader_parameter("noise_strength", 0.02)
			mi.set_surface_override_material(si, mat)
		mat.set_shader_parameter("albedo", c)

func _apply_tints() -> void:
	for cat in _part_nodes:
		for n in _part_nodes[cat]:
			if n is MeshInstance3D and n.has_meta("charart"):
				_tint_charart(n, cat)
	_apply_kaykit_tints()

func _apply_kaykit_tints() -> void:
	for cat in _part_nodes:
		for n in _part_nodes[cat]:
			if n is MeshInstance3D and n.has_meta("charart"): continue
			if n is MeshInstance3D: _tint_mesh(n)
			else:
				for c in n.get_children():
					if c is MeshInstance3D: _tint_mesh(c)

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
