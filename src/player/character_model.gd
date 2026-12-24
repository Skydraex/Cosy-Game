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

const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")   # facecustom (preload: no class-cache dependency)
## hairkit: lock-built hair (kits/hair/hair_kit.json) + local sway of the long styles (see _attach_hair_kit)
const HairKit := preload("res://assets/custom/characters/v2/kits/hair/hair_kit.gd")
const HairSpring := preload("res://assets/custom/characters/v2/kits/hair/hair_spring.gd")
const HAIR_KIT_PREFIX := "ca_hk_"
const Wardrobe := preload("res://assets/custom/characters/v2/wardrobe.gd")   # wardrobe: creator list, per-build files, body mask, fabric
const BuildRetarget := preload("res://assets/custom/characters/v2/build_retarget.gd")   # wardrobe P2: slim clips re-expressed per build (bone rolls differ)
const BodyTypes := preload("res://assets/custom/characters/v2/body_types.gd")   # SPEC v25: masculine bodies "<build>_m" (Character Body lead)
const MT := preload("res://src/player/movement_tuning.gd")   # movement: every feel number lives there
const HAIR_KIT_ALIAS := {"ca_bob": "bob_fringe", "ca_braids": "braided_pigtails", "ca_pigtails": "braided_pigtails",
	"ca_curly_puff": "curly_crop", "ca_long_wavy": "long_waves", "ca_man_bun": "messy_bun", "ca_ponytail": "shoulder_straight",
	"ca_short_spiky": "swept_undercut", "ca_tousled": "swept_undercut", "ca_undercut": "swept_undercut",
	# KayKit-era ids still used by villagers.json / NPC sample looks
	"short": "swept_undercut", "long": "long_curls", "neat": "bob_fringe", "beard": "curly_crop", "hood": "shoulder_straight"}
## Hats that are only a band or a wreath: the hair keeps its full shape (and its sway) under them.
const HAIR_OPEN_HATS := ["ca_flower_crown"]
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
## v2 humanoid rig (Charart, SkeletonProfileHumanoid names, T-pose, skeleton "Rig/Skeleton3D"). Used automatically
## when assets/custom/characters/v2/body/slim.glb exists; the KayKit rig stays as the fallback.
const V2_DIR := "res://assets/custom/characters/v2/"
const V2_BUILDS := ["slim", "sturdy", "elder", "child", "slim_m", "sturdy_m", "elder_m"]   # "<build>_m" = masculine body (BodyTypes)
const V2_BUILD_LABELS := {"slim": "Feminine Slim", "sturdy": "Feminine Sturdy", "elder": "Feminine Elder", "child": "Child",
	"slim_m": "Masculine Slim", "sturdy_m": "Masculine Sturdy", "elder_m": "Masculine Elder"}
const V2_SLOTS := {"hair": "hair", "top": "top", "bottom": "legs", "shoes": "shoes", "hat": "hat", "acc": "acc"}
## KayKit clips baked onto the v2 rig (src/player/retarget/bake_kaykit_v2.gd).
const RETARGET_LIB := "res://src/player/retarget/kaykit_v2.res"
const HUMANOID_SKELETON := "GeneralSkeleton"
const HUMANOID_HAND_SOCKETS := ["RightHandSlot", "RightHand"]
## Tools are modelled for the 2.35 m KayKit characters; on the 1.74-1.86 m v2 bodies they're scaled down.
const HUMANOID_TOOL_SCALE := 0.68
const HUMANOID_SKIN := ["#ffe3cc", "#f8cfae", "#efbb92", "#dba27a", "#c58a62", "#a86d48", "#865235", "#633b26"]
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
static var _h_lib: AnimationLibrary         # KayKit clips retargeted to SkeletonProfileHumanoid (src/player/retarget/)
static var _h_lib_loop: AnimationLibrary
static var _extra_info: Dictionary = {}     # file key -> {name: logical lib name, rig, build}
static var _meta_by_key: Dictionary = {}    # file key -> {clip: sidecar dict}
static var _humanoid_body := "?"            # cached result of humanoid_body_path()
## Tests/tools can force a humanoid body (e.g. the retargeted KayKit mock "res://src/player/retarget/kaykit_anims.glb").
static var force_rig := ""                   # tests: "kaykit" or "humanoid"
static var _loco_speed_cache: Dictionary = {} # "rig/build/clip" -> natural ground speed (m/s)
static var _extra_libs: Dictionary = {}   # file key -> [once AnimationLibrary, looping AnimationLibrary]
static var _warned: Dictionary = {}
static var _charart: Dictionary = {}       # category -> [{id, label, path}]
static var _charart_scanned := false
static var _charart_scenes: Dictionary = {}  # path -> PackedScene

var skeleton: Skeleton3D
## "kaykit" or "humanoid" (fixed at creation)
var rig_kind := "kaykit"
var _track_prefix := "Rig/Skeleton3D"
var _bone_head := "head"
var _bone_chest := "chest"
var anim_tree: AnimationTree
var _base: Node3D
var _head_attach: BoneAttachment3D
var _chest_attach: BoneAttachment3D
var _hand_attach: BoneAttachment3D
var _held_root: Node3D
var _held_rest := Transform3D.IDENTITY
var _slim_hips_y := 0.92
var _build_name := "slim"
var _held_path := ""
var _appearance: Dictionary = {}
var _part_nodes: Dictionary = {}          # category -> Array[MeshInstance3D]
var _act_slot := 0
var _current_action := ""
var _upper_target := 0.0
var _upper_amount := 0.0
var _upper_anim := ""
var _life: SkeletonModifier3D
var _foot_lock: SkeletonModifier3D = null
var _idle_weight_target := 1.0
var _jiggles: Array = []                  # [{pivot: Node3D, kind: "cape"|"hat", ang: Vector2, vel: Vector2, prev: Vector3, pvel: Vector3}]
var _squash_tween: Tween
var _trail: MeshInstance3D
var _trail_on := false
var _trail_pts: Array = []                # [[tip: Vector3, mid: Vector3, age: float]]
var _held_len := 0.8
## NPC villager models only: may use the child build (players never can; SPEC v15). Set before set_appearance().
var allow_child := false
var _eyes: Array = []                  # meshes with a "blink" blend shape
var _blink_t := randf_range(1.0, 5.0)   # staggered so villagers loaded together don't blink in unison
## Enable/disable procedural secondary motion (capes/hats), breathing and look-around.
var secondary_motion := true
var _loco_clips: Array = ["Idle", "Walking_A", "Running_A"]   # movement: logical clips of the idle/walk/run blend
## Animation Polish (P69 / v0.3): phase-synced locomotion. Walk, jog, sprint (and the on-the-spot turning step) share ONE
## normalised stride phase (left heel strike = 0) and are seeked to it every frame, so blending gaits of different
## lengths never crosses the legs; the cadence comes from the real ground speed (planted feet don't skate).
var _sprint_clip := ""                      # "hv/sprint" when this rig has it (else the run clip doubles as sprint)
var _turn_clip := ""                        # "hv/step_turn" when present
var _fall_clip := ""                        # "hv/fall" replaces KayKit Jump_Idle in the air state
var _land_clip := ""                        # "hv/land_soft" replaces KayKit Jump_Land
var _loco_len := [1.0, 1.0, 1.0, 1.0]       # walk, run, sprint, turn clip lengths (s)
var _loco_nat := [1.5, 4.5, 4.5]            # walk, run, sprint natural ground speeds (m/s)
var _phase := 0.0                           # shared stride phase 0..1
var _turn_phase := 0.0
var _w_gait := 0.0                          # 0 = standing (idle / turn), 1 = striding
var _w_run := 0.0                           # walk -> run
var _w_sprint := 0.0                        # run -> sprint
var _w_turn := 0.0
var _last_yaw := NAN
var _yaw_rate := 0.0                        # deg/s, smoothed (+ = turning left)
var _loco_driven := false                   # drive_locomotion() was used this frame (else set_locomotion's legacy mapping)
var _lean := Vector2.ZERO                   # movement: x = roll into turns, y = pitch (radians), eased
var _lean_goal := Vector2.ZERO
var _hair_spring = null                     # hairkit sway: HairSpring SkeletonModifier3D (null for rigid styles / hats)

func _init() -> void:
	_ensure_library()
	if humanoid_available():
		rig_kind = "humanoid"
		_bone_head = "Head"
		_bone_chest = "Chest"
	_build()
	set_appearance(default_appearance())

# ================================================================== public API
static func default_appearance() -> Dictionary:
	if humanoid_available():
		var d := {}
		var o := get_options()
		for cat in o.categories:
			d[cat.id] = cat.options[0].id
		for c in o.colors:
			d[c.id] = HUMANOID_DEFAULTS.get(c.id, c.palette[0])
		d["face"] = FaceStyle.default_face()   # facecustom: face{} block (makeup, eyes, brows...)
		if d.has("body"): d.body = "slim"      # new characters start on the reviewed build
		return d
	return {
		"hair": "long", "hat": "none", "top": "rogue", "arms": "rogue", "legs": "rogue", "cape": "none",
		"skin": "#f6c8a2", "hair_color": "#7a4a2c", "top_color": "#8fb07a", "legs_color": "#6b4632",
		"cape_color": "#a83a32", "hat_color": "#d9a42b",
	}

## skin #efbb92 = the approved eyekit_8 default (facecustom, AD round 65); keep in step with FaceStyle "Peach Cream".
const HUMANOID_DEFAULTS := {"skin": "#efbb92", "hair_color": "#7a4a2c", "eye_color": "#2e8049", "top_color": "#8fb07a",
	"top_color2": "#f2e6c8", "legs_color": "#6b4632", "legs_color2": "#3d3d44", "shoes_color": "#6b4632",
	"hat_color": "#d9a42b", "acc_color": "#a83a32"}

## Options kept out of the creator / wardrobe lists and out of random looks until fixed (existing saves keep them).
const CREATOR_HIDDEN := {}      # matched as a substring of the option id, e.g. {"hat": ["straw"]}. Sun hat: AD round 69 approved the fit -> shown (wardrobe)

static func creator_hidden(category: String, id: String) -> bool:
	for h in CREATOR_HIDDEN.get(category, []):
		if id.contains(h): return true
	return false

static func random_appearance() -> Dictionary:
	if humanoid_available():
		var r := {}
		var o := get_options()
		for cat in o.categories:
			var opts: Array = cat.options
			r[cat.id] = opts[randi() % opts.size()].id
		if r.has("body"): r.body = ["slim", "slim_m"].pick_random()   # AD round 60: slim build; SPEC v25: either body type
		if r.has("body") and BodyTypes.is_masc(String(r.body)):
			for cat in ["top", "legs"]:                          # a garment still waiting for its masculine design is not rolled
				if r.has(cat) and not BodyTypes.offered(cat, String(r[cat]), String(r.body)): r[cat] = "ca_" + ("sweater" if cat == "top" else "trousers")
		if creator_hidden("hat", String(r.get("hat", ""))): r.hat = "none"
		for c in o.colors:
			var pal: Array = c.palette
			r[c.id] = pal[randi() % pal.size()]
		r["face"] = FaceStyle.random_face()
		if r.has("body") and BodyTypes.is_masc(String(r.body)):
			r = BodyTypes.with_face_preset(r, (BodyTypes.MASC_PRESETS.pick_random() as Dictionary).id)
		return r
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
## allow_child: only NPC villager models may use the child build (owner, SPEC v15: no child player; children are NPCs only).
## Every player path passes false, so an old save or a synced look with body "child" migrates to slim, keeping what fits slim.
static func sanitize(d: Dictionary, allow_child := false) -> Dictionary:
	var out := default_appearance()
	if d == null: return out
	var opts := get_options()
	for cat in opts.categories:
		var v = d.get(cat.id, null)
		if cat.id == "hair" and v is String and HAIR_KIT_ALIAS.has(v) and _option_exists(cat, HAIR_KIT_PREFIX + String(HAIR_KIT_ALIAS[v])):
			v = HAIR_KIT_PREFIX + String(HAIR_KIT_ALIAS[v])      # hairkit: retired v2/hair id -> closest kit style
		if v is String and _option_exists(cat, v):
			out[cat.id] = v
		elif v is String and Wardrobe.data().get("hidden", {}).has(Wardrobe.slot(cat.id) + "/" + Wardrobe.key(v)):
			out[cat.id] = v          # wardrobe: hidden while it is redesigned - kept in the save, drawn as its fallback
		elif not out.has(cat.id) and not (cat.options as Array).is_empty():
			out[cat.id] = cat.options[0].id
	for c in opts.colors:
		var v = d.get(c.id, null)
		if v is String and Color.html_is_valid(v):
			out[c.id] = "#" + Color.html(v).to_html(false)
		elif not out.has(c.id):
			out[c.id] = c.palette[0]
	if allow_child and d != null and String(d.get("body", "")) == "child" and ResourceLoader.exists(V2_DIR + "body/child.glb"):
		out["body"] = "child"                                    # NPC child (not offered to players)
	if humanoid_available():
		out["face"] = FaceStyle.sanitize(FaceStyle.face_or_default(d.get("face", {}), String(out.get("body", ""))), String(out.get("body", d.get("body", ""))).contains("child"))   # facecustom: old saves get defaults; children no makeup
	# storybook (Charart) body needs a Charart face + hair; classic needs a KayKit head
	if is_storybook(out):
		if not String(out.get("hair", "")).begins_with("ca_"):
			var hs: Array = _charart.get("hair", [])
			if not hs.is_empty(): out.hair = hs[0].id
		if not (out.get("face") is Dictionary) and (not out.has("face") or String(out.face) == ""):   # v2: face is the facecustom block
			var fs: Array = _charart.get("face", [])
			if not fs.is_empty(): out.face = fs[0].id
	elif String(out.get("hair", "")).begins_with("ca_"):
		out.hair = "long"
	return out

static func is_storybook(a: Dictionary) -> bool:
	if humanoid_available(): return true
	return String(a.get("body", "classic")) != "classic" and _charart.has("body")

static func _option_exists(cat: Dictionary, v: String) -> bool:
	for o in cat.options:
		if o.id == v: return true
	return false

## OPTIONS plus any Charart parts found on disk (use this to build editors; same shape as OPTIONS).
static func get_options() -> Dictionary:
	_scan_charart()
	if humanoid_available(): return _humanoid_options()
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

static func _humanoid_options() -> Dictionary:
	var cats: Array = []
	var builds: Array = []
	for b in V2_BUILDS:
		if b == "child": continue          # owner, SPEC v15: no child player body (NPC children use allow_child)
		if ResourceLoader.exists(V2_DIR + "body/%s.glb" % b): builds.append({"id": b, "label": V2_BUILD_LABELS[b]})
	cats.append({"id": "body", "label": "Body", "options": builds})
	var labels := {"hair": "Hair", "top": "Top", "legs": "Bottoms", "shoes": "Shoes", "hat": "Hat", "acc": "Accessory"}
	for cat in ["hair", "top", "legs", "shoes", "hat", "acc"]:
		var opts: Array = []
		if cat in ["hat", "acc"]: opts.append({"id": "none", "label": "None"})
		for e in _charart.get(cat, []): opts.append({"id": e.id, "label": e.label})
		if cat == "shoes": opts.append({"id": "none", "label": "Barefoot"})   # wardrobe: shoes on by default, barefoot is a choice
		if opts.is_empty(): continue
		cats.append({"id": cat, "label": labels[cat], "options": opts})
	var cols: Array = [
		{"id": "skin", "label": "Skin Tone", "palette": FaceStyle.SKIN_TONES.map(func(t): return t[0])},
		{"id": "hair_color", "label": "Hair Colour", "palette": FaceStyle.HAIR_COLOURS.map(func(t): return t[0])},
		{"id": "eye_color", "label": "Eye Colour", "palette": ["#4a3426", "#3f7fbf", "#2e8049", "#8a6a3a", "#6b6f7a", "#8a5ac8"]},
		{"id": "top_color", "label": "Top Colour", "palette": CLOTH_PALETTE},
		{"id": "top_color2", "label": "Top Trim", "palette": CLOTH_PALETTE},
		{"id": "legs_color", "label": "Bottoms Colour", "palette": CLOTH_PALETTE},
		{"id": "legs_color2", "label": "Bottoms Trim", "palette": CLOTH_PALETTE},
		{"id": "shoes_color", "label": "Shoes Colour", "palette": CLOTH_PALETTE},
		{"id": "hat_color", "label": "Hat Colour", "palette": CLOTH_PALETTE},
		{"id": "acc_color", "label": "Accessory Colour", "palette": CLOTH_PALETTE},
	]
	return {"categories": cats, "colors": cols}

## True when the v2 humanoid body + baked animations exist (or forced by tests).
static func humanoid_available() -> bool:
	if force_rig == "kaykit": return false
	return humanoid_body_path() != "" and ResourceLoader.exists(RETARGET_LIB)

static func _scan_charart() -> void:
	if _charart_scanned: return
	_charart_scanned = true
	if humanoid_available():
		for slot in V2_SLOTS:
			var d := DirAccess.open(V2_DIR + slot)
			if d == null: continue
			var list: Array = []
			for f in d.get_files():
				f = f.trim_suffix(".remap").trim_suffix(".import")   # exported builds list "x.glb.import" only
				if not f.ends_with(".glb") or not ResourceLoader.exists(V2_DIR + slot + "/" + f): continue
				var id := "ca_" + f.get_basename()
				if list.any(func(e): return e.id == id): continue
				list.append({"id": id, "label": f.get_basename().replace("_", " ").capitalize(), "path": V2_DIR + slot + "/" + f})
			if not list.is_empty():
				list.sort_custom(func(a, b): return a.id < b.id)
				_charart[V2_SLOTS[slot]] = Wardrobe.creator_list(V2_SLOTS[slot], list)   # wardrobe: audited parts only, default first
		# hairkit: the lock-built styles come first (the first one is the default hair); ids "ca_hk_<style>"
		var kit: Array = []
		for st in HairKit.styles():
			var sid := String(st.get("id", ""))
			var kp := HairKit.DIR + String(st.get("file", ""))
			if sid == "" or not ResourceLoader.exists(kp): continue
			kit.append({"id": HAIR_KIT_PREFIX + sid, "label": String(st.get("label", sid.capitalize())), "path": kp})
		# Only the kit styles are offered: the older v2/hair meshes have no scalp cap (bald patches) and no hat
		# variant (they poke through hats). Old ids in saves / NPC looks are mapped by HAIR_KIT_ALIAS in sanitize().
		if not kit.is_empty():
			_charart["hair"] = kit
		return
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

const CHARART_HELPER := "res://assets/custom/characters/charart_parts.gd"
const CHARART_SLOT_OF := {"legs": "bottom"}     # our category -> Charart slot name

## Charart catalogue entry ({} if no catalogue / unknown): {id, file, hides, replaces, variants, colours}
static func _charart_entry(category: String, id: String) -> Dictionary:
	if not ResourceLoader.exists(CHARART_HELPER) or not FileAccess.file_exists(CHARART_DIR + "catalogue.json"): return {}
	var helper = load(CHARART_HELPER)
	return helper.part(CHARART_SLOT_OF.get(category, category), id)

static func _charart_path_for(category: String, id: String, build: String) -> String:
	var e := _charart_entry(category, id)
	if not e.is_empty():
		var helper = load(CHARART_HELPER)
		var p: String = helper.part_path(CHARART_SLOT_OF.get(category, category), id, build)
		if ResourceLoader.exists(p): return p
	return _charart_path(category, id)

## v2 part file for a build: v2/<slot>/<build>/<id>.glb if that variant exists, else v2/<slot>/<id>.glb.
static func _v2_part_path(category: String, id: String, build: String) -> String:
	if not Wardrobe.entry(category, id).is_empty():
		return Wardrobe.path_for(category, id, build)      # wardrobe: never a mesh fitted to another build's skeleton (a hidden piece -> its fallback)
	var base := _charart_path(category, id)
	if base == "": return ""
	var variant := base.get_base_dir() + "/" + build + "/" + base.get_file()
	return variant if ResourceLoader.exists(variant) else base

static func _charart_path(category: String, id: String) -> String:
	for e in _charart.get(category, []):
		if e.id == id: return e.path
	return ""

func set_appearance(d: Dictionary) -> void:
	var a := sanitize(d, allow_child)
	var story := is_storybook(a)
	var mode_changed := story != is_storybook(_appearance) or _appearance.is_empty() \
		or (rig_kind == "humanoid" and String(a.get("body", "")) != String(_appearance.get("body", "")))
	for cat in get_options().categories:
		var id: String = cat.id
		var redo: bool = mode_changed or _appearance.get(id, "") != a[id] or not _part_nodes.has(id)
		# hairkit: putting a hat on / taking it off swaps the hair file (pressed crown under the hat)
		if not redo and id == "hair" and String(a[id]).begins_with(HAIR_KIT_PREFIX) \
				and _hat_presses_hair(a) != _hat_presses_hair(_appearance):
			redo = true
		if redo:
			_set_part(id, a[id], a)
	_appearance = a
	_update_body_visibility()
	_apply_tints()
	if rig_kind == "humanoid":
		FaceStyle.apply(self, a)   # facecustom: skin/makeup/iris/brows/lashes + eye-shape keys (kits/facestyle/)
	_eyes.clear()
	for cat in _part_nodes:
		for n in _part_nodes[cat]:
			if n is MeshInstance3D and (n as MeshInstance3D).mesh and (n as MeshInstance3D).find_blend_shape_by_name("blink") >= 0:
				_eyes.append(n)

func get_appearance() -> Dictionary:
	return _appearance.duplicate()

## Play an animation on the whole body. loop=false: holds the last frame until the next call.
## Names are KayKit clip names (see SPEC). Locomotion names ("Idle", "Walking_A", "Running_A") are fine too.
func play(anim: String, loop := true) -> void:
	if anim == "Idle" and _loco_clips[0] != "Idle": anim = _loco_clips[0]      # the standing idle in use (creator preview etc.)
	if anim == "Jump_Land" and _land_clip != "": anim = _land_clip              # Animation Polish: soft hv landing
	if anim in ["hv/fish_lift", "hv/fish_show"]: react_face("catch")
	if not _has_anim(anim):
		_warn_once("anim:" + anim, "CharacterModel: unknown animation '%s'" % anim)
		return
	_act_slot = 1 - _act_slot
	var slot := "act_a" if _act_slot == 0 else "act_b"
	var node: AnimationNodeAnimation = (anim_tree.tree_root as AnimationNodeBlendTree).get_node(slot)
	node.animation = _resolve(anim, loop)
	set_action_speed(1.0)
	var meta := anim_meta(anim)
	var imp := -1.0
	if meta.get("impact") != null and anim_tree.has_animation(node.animation):
		imp = float(meta.impact) * anim_tree.get_animation(node.animation).length
	_set_xfade_for(node.animation, imp)
	anim_tree.set("parameters/state/transition_request", slot)
	_current_action = anim

## Back to locomotion (idle/walk/run blend driven by set_locomotion).
## Playback speed of the current full-body action (anticipation / strike / hit-stop timing).
func set_action_speed(s: float) -> void:
	anim_tree.set("parameters/act_a_ts/scale", s)
	anim_tree.set("parameters/act_b_ts/scale", s)

## Natural ground speed (m/s) of a locomotion clip on this rig/build, measured from the planted foot.
func natural_speed(clip: String) -> float:
	var key := "%s/%s/%s" % [rig_kind, _build_name, clip]
	if _loco_speed_cache.has(key): return _loco_speed_cache[key]
	var lib := _h_lib if rig_kind == "humanoid" else _anim_lib
	var v := 0.0
	if "/" in clip:
		# Animation-team clip: the sidecar carries the authored ground speed for this build
		var lk := _pick(clip.get_slice("/", 0), rig_kind, _build_name)
		var cn := clip.get_slice("/", 1)
		v = float(_meta_by_key.get(lk, {}).get(cn, {}).get("speed", 0.0))
		if v <= 0.05 and lk != "" and (_extra_libs[lk][0] as AnimationLibrary).has_animation(cn):
			v = _measure_speed((_extra_libs[lk][0] as AnimationLibrary).get_animation(cn), cn)
	elif lib and lib.has_animation(clip):
		v = _measure_speed(lib.get_animation(clip), clip)
	if v <= 0.05: v = 2.2 if ("Walk" in clip or "walk" in clip) else 5.2
	_loco_speed_cache[key] = v
	return v

## {walk, run} natural speeds of the locomotion blend points (for foot-locked playback speed).
func loco_speeds() -> Dictionary:
	return {"walk": _loco_nat[0], "run": _loco_nat[1], "sprint": _loco_nat[2]}

func _measure_speed(a: Animation, clip := "") -> float:
	var feet := [skeleton.find_bone("LeftFoot" if rig_kind == "humanoid" else "foot.l"),
		skeleton.find_bone("RightFoot" if rig_kind == "humanoid" else "foot.r")]
	if feet[0] < 0 or feet[1] < 0: return 0.0
	var tracks := {}
	for t in a.get_track_count():
		var b := skeleton.find_bone(String(a.track_get_path(t)).get_slice(":", 1))
		if b >= 0: tracks[[b, a.track_get_type(t)]] = t
	var n := 40
	var zmin := INF
	var zmax := -INF
	for k in n + 1:
		var time := a.length * k / n
		var g: Array = []
		g.resize(skeleton.get_bone_count())
		for i in skeleton.get_bone_count():
			var rest := skeleton.get_bone_rest(i)
			var basis := rest.basis
			var origin := rest.origin
			if tracks.has([i, Animation.TYPE_ROTATION_3D]): basis = Basis(a.rotation_track_interpolate(tracks[[i, Animation.TYPE_ROTATION_3D]], time))
			if tracks.has([i, Animation.TYPE_POSITION_3D]): origin = a.position_track_interpolate(tracks[[i, Animation.TYPE_POSITION_3D]], time) * skeleton.motion_scale
			var lt := Transform3D(basis, origin)
			var pi := skeleton.get_bone_parent(i)
			g[i] = (g[pi] * lt) if pi >= 0 else lt
		var z: float = g[feet[0]].origin.z
		zmin = minf(zmin, z)
		zmax = maxf(zmax, z)
	# one foot travels the stride backwards while planted (about half the cycle walking, ~40 % running)
	var stance := 0.4 if ("Run" in clip or "jog" in clip) else 0.5
	return (zmax - zmin) / maxf(a.length * stance, 0.01)


## Convenience for NPCs: drive idle/walk/run from a horizontal speed in m/s.
func set_move_speed(mps: float, walk_speed := -1.0, run_speed := -1.0) -> void:
	if walk_speed < 0.0: walk_speed = natural_speed(_loco_clips[1])
	if run_speed < 0.0: run_speed = natural_speed(_loco_clips[2])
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
	_set_xfade_for(_resolve(_loco_clips[0], true) if _w_gait < 0.5 else _resolve(_loco_clips[1], true))
	anim_tree.set("parameters/state/transition_request", "loco")

## Airborne loop (Jump_Idle).
func play_air() -> void:
	_current_action = "Jump_Idle"
	_set_xfade_for(_resolve(_fall_clip, true) if _fall_clip != "" else "loop/Jump_Idle")
	anim_tree.set("parameters/state/transition_request", "air")

## Animation Polish (P69 phase 2): crossfade length from how far the body has to travel. A clip that starts close to the
## current pose blends in the usual ~0.17-0.22 s; one that starts far away (tool held up, seated, fish cradled: 100-160
## degrees at the hands) gets up to 0.42 s, so limbs don't whip across in a fifth of a second. Never longer than 60 % of
## the time to the clip's impact, so Skill-feel's contact frames land exactly as before.
const _GAP_BONES := ["Hips", "Spine", "Chest", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm",
	"RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg"]
func _set_xfade_for(anim_res: String, impact_s := -1.0) -> void:
	var tr := (anim_tree.tree_root as AnimationNodeBlendTree).get_node("state") as AnimationNodeTransition
	if tr == null: return
	var base := float(MT.current().xfade)
	var xf := base
	var a: Animation = anim_tree.get_animation(anim_res) if anim_res != "" and anim_tree.has_animation(anim_res) else null
	_rebase_arms_for(a)
	if a and rig_kind == "humanoid":
		var gap := 0.0
		for bn in _GAP_BONES:
			var bi := skeleton.find_bone(bn)
			var ti := a.find_track(NodePath(_track_prefix + ":" + bn), Animation.TYPE_ROTATION_3D)
			if bi < 0 or ti < 0: continue
			gap = maxf(gap, rad_to_deg(skeleton.get_bone_pose_rotation(bi).angle_to(a.rotation_track_interpolate(ti, 0.0))))
		xf = clampf(base * 0.75 + gap / 600.0, base * 0.7, 0.42)
	if impact_s > 0.0: xf = minf(xf, maxf(0.1, impact_s * 0.6))
	tr.xfade_time = xf
	_last_xfade = xf

var _last_xfade := 0.22

## blend: 0 = idle, 1 = walk, 2 = run.  speed_scale: playback speed of the gait.
## (Legacy callers; drive_locomotion is preferred.) The stride stays phase-synced either way.
func set_locomotion(blend: float, speed_scale := 1.0) -> void:
	_w_gait = clampf(blend, 0.0, 1.0)
	_w_run = clampf(blend - 1.0, 0.0, 1.0)
	_w_sprint = 0.0
	_w_turn = 0.0
	_legacy_rate = speed_scale / maxf(_cycle_length(), 0.05) if blend > 0.001 else 0.0
	_apply_loco()

var _legacy_rate := 0.0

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
	_held_root.transform = _held_rest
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
		var ts := float(g.scale) * (HUMANOID_TOOL_SCALE if rig_kind == "humanoid" else 1.0)
		inst.position = g.pos * (HUMANOID_TOOL_SCALE if rig_kind == "humanoid" else 1.0)
		inst.rotation_degrees = g.rot
		inst.scale = Vector3.ONE * ts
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
	t.tween_property(_held_root, "rotation_degrees:x", rad_to_deg(_held_rest.basis.get_euler().x), 0.3).set_trans(Tween.TRANS_SINE)

## Quick whip of the held tool (rod cast flick, net swoop): pitches forward and springs back.
func whip_held(amount_deg := 28.0) -> void:
	var t := create_tween()
	t.tween_property(_held_root, "rotation_degrees:x", -amount_deg, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(_held_root, "rotation_degrees:x", amount_deg * 0.4, 0.12).set_trans(Tween.TRANS_SINE)
	t.tween_property(_held_root, "rotation_degrees:x", rad_to_deg(_held_rest.basis.get_euler().x), 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

## World-space position of the head (for name tags, speech bubbles).
func head_position() -> Vector3:
	return _head_attach.global_position

# ================================================================== building
static func _ensure_library() -> void:
	if not _lib.is_empty(): return
	_load_extra_anim_libs()
	_load_retargeted()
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

## Path of the v2 body GLB for a build (falls back to slim), or "" if v2 isn't there.
static func humanoid_body_path(build := "slim") -> String:
	var p := V2_DIR + "body/%s.glb" % build
	if ResourceLoader.exists(p): return p
	p = V2_DIR + "body/slim.glb"
	return p if ResourceLoader.exists(p) else ""

static func _load_retargeted() -> void:
	if not ResourceLoader.exists(RETARGET_LIB): return
	var src = load(RETARGET_LIB)
	if not (src is AnimationLibrary): return
	_h_lib = AnimationLibrary.new()
	_h_lib_loop = AnimationLibrary.new()
	for n in (src as AnimationLibrary).get_animation_list():
		var a: Animation = src.get_animation(n)
		var o: Animation = a.duplicate(true)
		_to_unique_paths(o)
		o.loop_mode = Animation.LOOP_NONE
		_level_clip(n, o, "slim", false)
		_h_lib.add_animation(n, o)
		var l: Animation = o.duplicate(true)
		l.loop_mode = Animation.LOOP_LINEAR
		_h_lib_loop.add_animation(n, l)

## Loads every AnimationLibrary in EXTRA_ANIM_DIR (+ builds/). Each file gets a logical library name, rig and build:
##   hv_anims.res            -> "hv" (humanoid v2, slim)       builds/hv_<build>_anims.res -> "hv" (humanoid, <build>)
##   hv_kaykit_anims.res     -> "hv" (KayKit rig)              anything else -> its own name, rig from its tracks
## A character only ever registers the file matching its rig (and build), so no track points at a missing bone.
## Humanoid track paths are normalised to "%GeneralSkeleton:<Bone>".
static func _load_extra_anim_libs() -> void:
	for dir_v in [EXTRA_ANIM_DIR, EXTRA_ANIM_DIR + "builds/"]:
		var dir: String = dir_v
		var d := DirAccess.open(dir)
		if d == null: continue
		for f in d.get_files():
			f = f.trim_suffix(".remap")
			if not (f.ends_with(".res") or f.ends_with(".tres")): continue
			var key := f.get_basename().trim_suffix("_anims").validate_node_name().replace("/", "_")
			if key == "" or key == "loop" or _extra_libs.has(key): continue
			var lib = load(dir + f)
			if not (lib is AnimationLibrary): continue
			var rig := _lib_rig(lib)
			var logical := key
			var build := ""
			if key == "hv_kaykit" and rig == "kaykit": logical = "hv"
			elif key == "hv" and rig == "humanoid": build = "slim"
			elif key.begins_with("hv_") and rig == "humanoid" and key.trim_prefix("hv_") in V2_BUILDS:
				logical = "hv"
				build = key.trim_prefix("hv_")
			var once := AnimationLibrary.new()
			var looped := AnimationLibrary.new()
			for n in (lib as AnimationLibrary).get_animation_list():
				var src: Animation = lib.get_animation(n)
				var o: Animation = src.duplicate(true)
				if rig == "humanoid":
					_to_unique_paths(o)
					# Per-build libraries carry ABSOLUTE hip heights for their build, but the skeleton multiplies every
					# position track by motion_scale (build hips / slim hips, needed for the slim-baked base clips). Undo it
					# here, or the child ran 25 cm and the elder 12 cm under the ground.
					if build != "" and build != "slim": _unscale_positions(o, _motion_scale_for(build))
					_level_clip(n, o, build if build != "" else "slim", build != "" and build != "slim")
				o.loop_mode = Animation.LOOP_NONE
				once.add_animation(n, o)
				var l: Animation = o.duplicate(true)
				l.loop_mode = Animation.LOOP_LINEAR
				looped.add_animation(n, l)
			# movement: a still, relaxed standing idle from the opening pose of a native clip (feet under the hips)
			var pose_src := String(MT.current().idle_pose_from)
			if rig == "humanoid" and logical == "hv" and once.has_animation(pose_src) and not once.has_animation("idle_stand"):
				var still := _still_from(once.get_animation(pose_src), 0.0, 4.0)
				_relax_arms(still, _build_rest(build if build != "" else "slim"), float(MT.current().idle_arm_angle_deg))
				once.add_animation("idle_stand", still)
				var still_loop: Animation = still.duplicate(true)
				still_loop.loop_mode = Animation.LOOP_LINEAR
				looped.add_animation("idle_stand", still_loop)
			_extra_libs[key] = [once, looped]
			_extra_info[key] = {"name": logical, "rig": rig, "build": build}
			var meta := {}
			var meta_path: String = (dir + f).get_basename() + ".json"
			if FileAccess.file_exists(meta_path):
				var j = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
				if j is Dictionary:
					for clip in j:
						if j[clip] is Dictionary: meta[clip] = j[clip]
			_meta_by_key[key] = meta

static func _lib_rig(lib: AnimationLibrary) -> String:
	for n in lib.get_animation_list():
		var a: Animation = lib.get_animation(n)
		for ti in a.get_track_count():
			var bn := String(a.track_get_path(ti)).get_slice(":", 1)
			if bn in ["Hips", "Spine", "LeftUpperArm", "RightUpperArm", "Head"]: return "humanoid"
			if bn in ["hips", "spine", "upperarm.l", "upperarm.r", "head"]: return "kaykit"
	return "kaykit"

static func _to_unique_paths(a: Animation) -> void:
	for ti in a.get_track_count():
		var p := String(a.track_get_path(ti))
		if ":" in p and not p.begins_with("%" + HUMANOID_SKELETON + ":"):
			a.track_set_path(ti, NodePath("%" + HUMANOID_SKELETON + ":" + p.get_slice(":", 1)))

static func _default_rig() -> String:
	return "humanoid" if humanoid_available() else "kaykit"

## File key of the library to use for a logical name on a rig/build ("" if none).
static func _pick(logical: String, rig: String, build := "slim") -> String:
	var fallback := ""
	var base := BodyTypes.base_build(build)       # masculine body: the feminine build's library (same rest rotations, same hips)
	for key in _extra_info:
		var inf: Dictionary = _extra_info[key]
		if inf.name != logical or inf.rig != rig: continue
		if rig == "kaykit" or inf.build == build: return key
		if inf.build == base and base != build: fallback = key
		elif inf.build == "slim" and (fallback == "" or _extra_info[fallback].build != base): fallback = key
		elif fallback == "": fallback = key
	return fallback

## True if a clip exists ("Idle", "hv/axe_chop_2h", ...).
static func has_animation(anim: String) -> bool:
	_ensure_library()
	return _lib_for(anim) != null

static func _lib_for(anim: String) -> AnimationLibrary:
	if "/" in anim:
		var key := _pick(anim.get_slice("/", 0), _default_rig())
		if key == "": return null
		var l: AnimationLibrary = _extra_libs[key][0]
		return l if l.has_animation(anim.get_slice("/", 1)) else null
	return _anim_lib if _anim_lib and _anim_lib.has_animation(anim) else null

## Animation-team metadata for a clip ({} if none): impact (0..1), events, held, replaces, length, loop.
static func anim_meta(anim: String) -> Dictionary:
	_ensure_library()
	if not ("/" in anim): return {}
	var key := _pick(anim.get_slice("/", 0), _default_rig())
	return _meta_by_key.get(key, {}).get(anim.get_slice("/", 1), {})

## All clips of an extra library whose metadata says they replace `kayKit_clip` (optionally for a held tool kind).
static func find_replacement(kaykit_clip: String, held_kind: String = "") -> String:
	_ensure_library()
	var fallback := ""
	var key := _pick("hv", _default_rig())
	var metas: Dictionary = _meta_by_key.get(key, {})
	for clip in metas:
		var k := "hv/" + String(clip)
		var m: Dictionary = metas[clip]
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
	skeleton.name = "Skeleton3D" if rig_kind == "kaykit" else HUMANOID_SKELETON
	rig.add_child(skeleton)
	if rig_kind == "humanoid":
		# humanoid libraries address the skeleton as %GeneralSkeleton (Animation team's convention)
		skeleton.owner = _base
		skeleton.unique_name_in_owner = true
		_track_prefix = "%" + HUMANOID_SKELETON
		_copy_skeleton_from(humanoid_body_path("slim"))
		_slim_hips_y = skeleton.get_bone_global_rest(skeleton.find_bone("Hips")).origin.y
	else:
		_copy_skeleton()

	_head_attach = _make_attach(_bone_head)
	_chest_attach = _make_attach(_bone_chest)
	var hand_bone := "handslot.r"
	if rig_kind == "humanoid":
		for b in HUMANOID_HAND_SOCKETS:
			if skeleton.find_bone(b) >= 0:
				hand_bone = b
				break
	_hand_attach = _make_attach(hand_bone)
	_held_root = Node3D.new()
	_held_root.name = "Held"
	_hand_attach.add_child(_held_root)
	if hand_bone == "RightHand": _held_root.transform = _palm_socket()
	_held_rest = _held_root.transform
	_life = preload("res://src/player/character_life.gd").new()
	_life.name = "Life"
	_life.head_bone = _bone_head
	_life.chest_bone = _bone_chest
	_life.breath_scale = float(MT.current().idle_breath)
	skeleton.add_child(_life)
	if rig_kind == "humanoid":        # Animation Polish: planted feet stay put in the world (foot_lock.gd)
		_foot_lock = preload("res://src/player/foot_lock.gd").new()
		_foot_lock.name = "FootLock"
		_foot_lock.model = self
		skeleton.add_child(_foot_lock)

	anim_tree = AnimationTree.new()
	anim_tree.name = "AnimationTree"
	_base.add_child(anim_tree)
	anim_tree.root_node = NodePath("..")
	var base_lib := _h_lib if rig_kind == "humanoid" else _anim_lib
	var base_loop := _h_lib_loop if rig_kind == "humanoid" else _anim_lib_loop
	if base_lib:
		anim_tree.add_animation_library("", base_lib)
		anim_tree.add_animation_library("loop", base_loop)
	_register_extra_libs()
	anim_tree.tree_root = _make_tree()
	anim_tree.active = true
	_refresh_loco_nat()
	_rest_arms_to_idle()
	set_locomotion(0.0, 1.0)
	play_locomotion()

func _copy_skeleton() -> void:
	_copy_skeleton_from(CHAR_DIR + BASE_MODEL + ".glb")

func _copy_skeleton_from(path: String) -> void:
	var inst: Node = load(path).instantiate()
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

## (Re)register the extra libraries matching this model's rig and build under their logical names.
func _register_extra_libs() -> void:
	var names := {}
	for key in _extra_info: names[_extra_info[key].name] = true
	for logical in names:
		var key := _pick(logical, rig_kind, _build_name)
		for suffix in ["", "_loop"]:
			if anim_tree.has_animation_library(logical + suffix):
				anim_tree.remove_animation_library(logical + suffix)
		if key == "": continue
		var lib_once: AnimationLibrary = _extra_libs[key][0]
		var lib_loop: AnimationLibrary = _extra_libs[key][1]
		if rig_kind == "humanoid" and _build_name != "slim" and String(_extra_info[key].get("build", "")) in ["", "slim"]:
			# wardrobe P2: a slim-baked library on another build twists the torso (bone rolls differ) -> re-express it
			lib_once = BuildRetarget.convert(lib_once, _build_rest("slim"), _build_rest(_build_name), _build_name)
			lib_loop = BuildRetarget.convert(lib_loop, _build_rest("slim"), _build_rest(_build_name), _build_name)
		if rig_kind == "humanoid" and BodyTypes.is_masc(_build_name):      # SPEC v25: wider stance, less hip sway
			lib_once = BodyTypes.tune_library(lib_once, _build_rest(_build_name), _build_name)
			lib_loop = BodyTypes.tune_library(lib_loop, _build_rest(_build_name), _build_name)
		if rig_kind == "humanoid":              # owner P49: softly curled fingers wherever a clip does not animate them
			lib_once = BodyTypes.relax_hands(lib_once, _build_rest(_build_name), _build_name)
			lib_loop = BodyTypes.relax_hands(lib_loop, _build_rest(_build_name), _build_name)
		anim_tree.add_animation_library(logical, lib_once)
		anim_tree.add_animation_library(logical + "_loop", lib_loop)
	if rig_kind == "humanoid":
		# base clips (Idle / Walking / Running / Jump..., baked for slim): same treatment per build
		for pair in [["", _h_lib], ["loop", _h_lib_loop]]:
			var lname: String = pair[0]
			var base: AnimationLibrary = pair[1]
			if base == null or not anim_tree.has_animation_library(lname): continue
			var want: AnimationLibrary = BuildRetarget.convert(base, _build_rest("slim"), _build_rest(_build_name), _build_name)
			want = BodyTypes.tune_library(want, _build_rest(_build_name), _build_name)   # masculine gait (no-op on feminine bodies)
			want = BodyTypes.relax_hands(want, _build_rest(_build_name), _build_name)    # owner P49: relaxed, softly curled hands
			if anim_tree.get_animation_library(lname) != want:
				anim_tree.remove_animation_library(lname)
				anim_tree.add_animation_library(lname, want)

## Animation Polish (P69): blending reference for the arms. Godot blends every bone rotation as a slerp away from the
## skeleton REST (a RESET animation is ignored for bones: animation_mixer.cpp). This rig's T-pose rest leaves the upper
## arms, forearms and hands 130-175 degrees from any real pose, so mid-crossfade (idle -> jog, jog -> sprint, idle ->
## any action) the partial rotations composed badly and a hand flicked up to ~10000 deg/s for a frame. Re-basing those
## rests on the standing idle keeps every blend short. Animation values are absolute local poses, so no clip changes at
## full weight, the skin uses its own bind poses, and nothing reads arm rests after the held-item socket is computed
## (call this AFTER _palm_socket()).
const _ARM_REST_BONES := ["LeftShoulder", "RightShoulder", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"]
## Phase 2b (net-swoop probe): Godot blends each bone as slerp(rest -> pose), the SHORTEST way, so a pose near 180 degrees
## from the rest flips direction mid-blend: net_swoop's grip hand is 170-179 degrees from the idle hand and its blend-in
## jumped 53 and 99 degrees in single frames. No single fixed reference fits every pose the arms take (tool grips, fish,
## emotes span almost the whole sphere at the hands), so the reference is re-based per crossfade: for the arm bones it is
## set to the halfway rotation between the pose we're leaving and the clip we're entering, which keeps both ends within
## ~90 degrees of it. Only the blend reference changes: a clip at full weight and the skin are unaffected.
func _rest_arms_to_idle() -> void:
	if rig_kind != "humanoid" or anim_tree == null or not anim_tree.has_animation("hv/idle"): return
	var idle: Animation = anim_tree.get_animation("hv/idle")
	for bn in _ARM_REST_BONES:
		var bi := skeleton.find_bone(bn)
		var ti := idle.find_track(NodePath(_track_prefix + ":" + bn), Animation.TYPE_ROTATION_3D)
		if bi < 0 or ti < 0: continue
		var r := skeleton.get_bone_rest(bi)
		skeleton.set_bone_rest(bi, Transform3D(Basis(idle.rotation_track_interpolate(ti, 0.0)).scaled(r.basis.get_scale()), r.origin))
	if anim_tree.has_method("clear_caches"): anim_tree.clear_caches()

## Re-base the arm bones' blend reference halfway between the current pose and `a` at time 0 (called before each crossfade).
func _rebase_arms_for(a: Animation) -> void:
	if rig_kind != "humanoid" or a == null: return
	var changed := false
	for bn in _ARM_REST_BONES:
		var bi := skeleton.find_bone(bn)
		var ti := a.find_track(NodePath(_track_prefix + ":" + bn), Animation.TYPE_ROTATION_3D)
		if bi < 0 or ti < 0: continue
		var cur := skeleton.get_bone_pose_rotation(bi).normalized()
		var tgt := a.rotation_track_interpolate(ti, 0.0).normalized()
		var mid := cur.slerp(tgt, 0.5).normalized()
		var r := skeleton.get_bone_rest(bi)
		if r.basis.get_rotation_quaternion().angle_to(mid) < 0.02: continue
		skeleton.set_bone_rest(bi, Transform3D(Basis(mid).scaled(r.basis.get_scale()), r.origin))
		changed = true
	if changed and anim_tree.has_method("clear_caches"): anim_tree.clear_caches()

func _upper_bones() -> Array:
	if rig_kind == "kaykit": return UPPER_BONES
	var out: Array = []
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		if n in ["Spine", "Chest", "UpperChest", "Neck", "Head"] or ((n.begins_with("Left") or n.begins_with("Right")) \
				and not ("Leg" in n or "Foot" in n or "Toes" in n)) or n.begins_with("handslot"):
			out.append(n)
	return out

## Held-item socket on RightHand when the rig has no RightHandSlot: palm centre, X = finger direction,
## Z = back of the hand, Y = Z x X (same frame as KayKit's handslot.r, so GRIPS carry over).
func _palm_socket() -> Transform3D:
	var h := skeleton.find_bone("RightHand")
	var m := skeleton.find_bone("RightMiddleProximal")
	if h < 0 or m < 0: return Transform3D.IDENTITY
	var hg := skeleton.get_bone_global_rest(h)
	var mg := skeleton.get_bone_global_rest(m)
	var to := mg.origin - hg.origin
	var x := to.normalized()
	var z := (Vector3.UP - x * x.dot(Vector3.UP)).normalized()   # T-pose palms down: back of hand = +Y
	var y := z.cross(x)
	var sock := Transform3D(Basis(x, y, z), hg.origin + to * 0.8 - z * 0.022)
	return hg.affine_inverse() * sock

## v2: switch the skeleton proportions to another build (same bone names) and attach its body meshes.
func _apply_build(build: String) -> Array:
	var path := humanoid_body_path(build)
	var inst: Node = load(path).instantiate()
	var src: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	for i in src.get_bone_count():
		var j := skeleton.find_bone(src.get_bone_name(i))
		if j >= 0: skeleton.set_bone_rest(j, src.get_bone_rest(i))
	skeleton.reset_bone_poses()
	var hy := src.get_bone_global_rest(src.find_bone("Hips")).origin.y
	skeleton.motion_scale = hy / maxf(_slim_hips_y, 0.01)   # hips position tracks were baked for slim
	var out: Array = []
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var sm := m as MeshInstance3D
		if sm.skin == null: continue
		if CharArtV2.has_face_kit(build) and CharArtV2.replaced_by_face_kit(sm.name): continue   # eyeface: kit head replaces these
		var mi := MeshInstance3D.new()
		mi.name = sm.name
		mi.mesh = sm.mesh
		mi.skin = sm.skin
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.set_meta("charart", true)
		out.append(mi)
	inst.free()
	for mi in CharArtV2.face_kit_meshes(build):      # eyeface: stylised head, eyes, lids, lashes, brows, lips (kits/README.md)
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.set_meta("charart", true)
		out.append(mi)
	_build_name = build
	if anim_tree:
		_register_extra_libs()
		_refresh_loco_nat()
	if _held_root and _hand_attach and _hand_attach.bone_name == "RightHand":
		_held_rest = _palm_socket()
		_held_root.transform = _held_rest
	_rest_arms_to_idle()
	return out

func _make_attach(bone: String) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	b.name = bone.replace(".", "_")
	skeleton.add_child(b)
	b.bone_name = bone
	return b

static var _ease_curve_res: Curve
## Smoothstep 0..1 curve shared by every crossfade.
static func _ease_curve() -> Curve:
	if _ease_curve_res == null:
		_ease_curve_res = Curve.new()
		for i in 9:
			var x := float(i) / 8.0
			_ease_curve_res.add_point(Vector2(x, x * x * (3.0 - 2.0 * x)))
		_ease_curve_res.bake()
	return _ease_curve_res

func _make_tree() -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	_pick_loco_clips()
	bt.add_node("loco", _make_loco_tree(), Vector2(0, 0))
	bt.add_node("loco_speed", AnimationNodeTimeScale.new(), Vector2(200, 0))
	bt.connect_node("loco_speed", 0, "loco")

	var air := AnimationNodeAnimation.new()
	air.animation = _resolve(_fall_clip, true) if _fall_clip != "" else "loop/Jump_Idle"
	bt.add_node("air", air, Vector2(0, 150))
	for slot in ["act_a", "act_b"]:
		var a := AnimationNodeAnimation.new()
		a.animation = "loop/Idle"
		bt.add_node(slot, a, Vector2(0, 300 if slot == "act_a" else 450))
		bt.add_node(slot + "_ts", AnimationNodeTimeScale.new(), Vector2(200, 300 if slot == "act_a" else 450))
		bt.connect_node(slot + "_ts", 0, slot)

	var tr := AnimationNodeTransition.new()
	tr.xfade_time = float(MT.current().xfade)
	tr.xfade_curve = _ease_curve()      # Animation Polish: eased crossfades (a linear fade kinks bone velocity at both ends)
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
	for b in _upper_bones():
		blend.set_filter_path(NodePath(_track_prefix + ":" + b), true)
	bt.add_node("upper", blend, Vector2(700, 200))
	bt.connect_node("upper", 0, "state")
	bt.connect_node("upper", 1, "upper_seek")
	bt.connect_node("output", 0, "upper")
	return bt

## Locomotion sub-tree: idle + turning step (standing) mixed with walk / run / sprint, each gait seeked to the shared phase.
func _make_loco_tree() -> AnimationNodeBlendTree:
	var lt := AnimationNodeBlendTree.new()
	var names := [_loco_clips[1], _loco_clips[2], _sprint_clip if _sprint_clip != "" else _loco_clips[2],
		_turn_clip if _turn_clip != "" else _loco_clips[0]]
	var ids := ["walk", "run", "sprint", "turn"]
	for i in 4:
		var a := AnimationNodeAnimation.new()
		a.animation = _resolve(names[i], true)
		lt.add_node(ids[i], a, Vector2(0, 120 * i))
		var sk := AnimationNodeTimeSeek.new()
		lt.add_node(ids[i] + "_seek", sk, Vector2(200, 120 * i))
		lt.connect_node(ids[i] + "_seek", 0, ids[i])
		var anim: Animation = anim_tree.get_animation(_resolve(names[i], true)) if anim_tree.has_animation(_resolve(names[i], true)) else null
		_loco_len[i] = anim.length if anim else 1.0
	var idle := AnimationNodeAnimation.new()
	idle.animation = _resolve(_loco_clips[0], true)
	lt.add_node("idle", idle, Vector2(0, 520))
	for n in ["gait_wr", "gait_rs", "still", "mix"]: lt.add_node(n, AnimationNodeBlend2.new(), Vector2(450, 0))
	lt.connect_node("gait_wr", 0, "walk_seek")
	lt.connect_node("gait_wr", 1, "run_seek")
	lt.connect_node("gait_rs", 0, "gait_wr")
	lt.connect_node("gait_rs", 1, "sprint_seek")
	lt.connect_node("still", 0, "idle")
	lt.connect_node("still", 1, "turn_seek")
	lt.connect_node("mix", 0, "still")
	lt.connect_node("mix", 1, "gait_rs")
	lt.connect_node("output", 0, "mix")
	return lt

## Ground speed (m/s) at which this clip's planted foot doesn't skate on THIS build, measured from the final (levelled,
## retargeted) tracks: median backward speed of the lower foot. Falls back to natural_speed(). Cached per build.
func stance_speed(clip: String) -> float:
	var key := "stance/%s/%s/%s" % [rig_kind, _build_name, clip]
	if _loco_speed_cache.has(key): return _loco_speed_cache[key]
	var v := 0.0
	var res := _resolve(clip, true)
	var a: Animation = anim_tree.get_animation(res) if anim_tree and anim_tree.has_animation(res) else null
	var feet := [skeleton.find_bone("LeftFoot" if rig_kind == "humanoid" else "foot.l"),
		skeleton.find_bone("RightFoot" if rig_kind == "humanoid" else "foot.r")]
	if a and feet[0] >= 0 and feet[1] >= 0:
		var tracks := {}
		for t in a.get_track_count():
			var b := skeleton.find_bone(String(a.track_get_path(t)).get_slice(":", 1))
			if b >= 0: tracks[[b, a.track_get_type(t)]] = t
		var n := 96
		var pos: Array = []
		var to_model := (skeleton.get_parent() as Node3D).transform * skeleton.transform
		for k in n:
			var time := a.length * k / n
			var g: Array = []
			g.resize(skeleton.get_bone_count())
			for i in skeleton.get_bone_count():
				var rest := skeleton.get_bone_rest(i)
				var basis := rest.basis
				var origin := rest.origin
				if tracks.has([i, Animation.TYPE_ROTATION_3D]): basis = Basis(a.rotation_track_interpolate(tracks[[i, Animation.TYPE_ROTATION_3D]], time))
				if tracks.has([i, Animation.TYPE_POSITION_3D]): origin = a.position_track_interpolate(tracks[[i, Animation.TYPE_POSITION_3D]], time) * skeleton.motion_scale
				var lt := Transform3D(basis, origin)
				var pi := skeleton.get_bone_parent(i)
				g[i] = (g[pi] * lt) if pi >= 0 else lt
			pos.append([to_model * (g[feet[0]] as Transform3D).origin, to_model * (g[feet[1]] as Transform3D).origin])
		var vs: Array = []
		var dt := a.length / n
		var ymin := [INF, INF]
		for k in n:
			for f in 2: ymin[f] = minf(ymin[f], (pos[k][f] as Vector3).y)
		for k in n:
			var p0: Array = pos[(k - 1 + n) % n]
			var p1: Array = pos[(k + 1) % n]
			var cur: Array = pos[k]
			var f := 0 if (cur[0] as Vector3).y <= (cur[1] as Vector3).y else 1
			if (cur[f] as Vector3).y > float(ymin[f]) + 0.015: continue        # stance samples only
			vs.append(-((p1[f] as Vector3).z - (p0[f] as Vector3).z) / (2.0 * dt))
		if vs.size() >= 4:
			vs.sort()
			v = float(vs[vs.size() / 2])
	if v <= 0.05: v = natural_speed(clip)
	_loco_speed_cache[key] = v
	return v

func _refresh_loco_nat() -> void:
	_loco_nat = [stance_speed(_loco_clips[1]), stance_speed(_loco_clips[2]),
		stance_speed(_sprint_clip) if _sprint_clip != "" else stance_speed(_loco_clips[2])]

## Distance (m) the blended gait covers per stride cycle at the current weights.
func _cycle_distance() -> float:
	var dw: float = _loco_nat[0] * _loco_len[0]
	var dr: float = _loco_nat[1] * _loco_len[1]
	var ds: float = _loco_nat[2] * _loco_len[2]
	return lerpf(lerpf(dw, dr, _w_run), ds, _w_sprint)

## Natural cycle length (s) of the blended gait.
func _cycle_length() -> float:
	return lerpf(lerpf(_loco_len[0], _loco_len[1], _w_run), _loco_len[2], _w_sprint)

## Drive idle / walk / jog / sprint / turn-on-the-spot from the REAL horizontal ground speed (m/s). Call once per frame
## (player, villagers, remotes). who: "player" | "npc" (same rules; kept for tuning and tests).
func drive_locomotion(speed: float, delta: float, _who := "player") -> void:
	_loco_driven = true
	var w: float = _loco_nat[0]
	var r: float = maxf(_loco_nat[1], w + 0.1)
	var k := 1.0 - exp(-14.0 * delta)                 # weights settle in ~0.15 s: soft, never a pop
	var moving := speed > 0.05
	var g_t := smoothstep(0.05, 0.55 * w, speed)
	_w_run = lerpf(_w_run, clampf((speed - w) / (r - w), 0.0, 1.0), k)
	# sprint only ABOVE the default pace (MovementTuning run -> sprint speed), so the everyday jog is always the jog on every
	# build (short-legged builds have a lower natural jog speed) and the v31 ease-off blends sprint -> jog exactly
	var t := MT.current()
	var pace := float(t.run_speed)
	var top := maxf(float(t.sprint_speed), pace + 0.1)
	_w_sprint = lerpf(_w_sprint, clampf((speed - pace) / (top - pace), 0.0, 1.0) if _sprint_clip != "" else 0.0, k)
	# turning on the spot: yaw rate of the model itself
	var yaw := global_rotation.y if is_inside_tree() else 0.0
	if not is_nan(_last_yaw) and delta > 0.0:
		_yaw_rate = lerpf(_yaw_rate, rad_to_deg(wrapf(yaw - _last_yaw, -PI, PI)) / delta, 1.0 - exp(-20.0 * delta))
	_last_yaw = yaw
	var turning := _turn_clip != "" and speed < 0.4 and absf(_yaw_rate) > 35.0
	_w_turn = lerpf(_w_turn, 1.0 if turning else 0.0, 1.0 - exp(-16.0 * delta))
	if turning:
		# step_turn turns RIGHT (yaw decreasing) at TURN_NATURAL deg/s; backwards for a left turn
		var ts := clampf(-_yaw_rate / TURN_NATURAL, -3.5, 3.5)
		_turn_phase = fposmod(_turn_phase + delta * ts / maxf(_loco_len[3], 0.05), 1.0)
	if moving:
		if _w_gait < 0.02:
			_phase = 0.5 if _phase < 0.25 or _phase >= 0.75 else 0.0   # first step: the foot that's free lifts at once
			_phase = fposmod(_phase + 0.2, 1.0)                          # start from mid-stance, feet under the hips
		_w_gait = lerpf(_w_gait, g_t, 1.0 - exp(-22.0 * delta))
		# cadence from ground speed: planted feet travel exactly with the ground
		var rate := speed / maxf(_cycle_distance() * maxf(_w_gait, 0.35), 0.05)
		rate = minf(rate, 1.9 / _cycle_length())          # slow walks just step slower (FootLock covers the rest)
		_phase = fposmod(_phase + rate * delta, 1.0)
	else:
		# stop: the stride freezes with the body (cadence follows speed down to 0) and the gait eases into the idle;
		# FootLock keeps the planted foot on its spot while the legs gather under the hips
		_w_gait = lerpf(_w_gait, 0.0, 1.0 - exp(-11.0 * delta))
		if _w_gait < 0.005: _w_gait = 0.0
	_apply_loco()
	_idle_weight_target = 1.0 if speed < 0.1 else 0.0

## 0 idle .. 1 walk .. 2 run .. 3 sprint (the old blend-space position, for tests and debug overlays).
func gait_blend() -> float:
	return _w_gait * (1.0 + _w_run + _w_sprint)

const TURN_NATURAL := 103.0      # deg/s the step_turn clip turns at playback speed 1 (36 deg per planted step)

func _apply_loco() -> void:
	if anim_tree == null: return
	var ids := ["walk", "run", "sprint", "turn"]
	for i in 4:
		var ph := _turn_phase if i == 3 else _phase
		anim_tree.set("parameters/loco/%s_seek/seek_request" % ids[i], ph * _loco_len[i])
	anim_tree.set("parameters/loco/gait_wr/blend_amount", _w_run)
	anim_tree.set("parameters/loco/gait_rs/blend_amount", _w_sprint)
	anim_tree.set("parameters/loco/still/blend_amount", _w_turn)
	anim_tree.set("parameters/loco/mix/blend_amount", _w_gait)

func _process(delta: float) -> void:
	if not _loco_driven and _legacy_rate > 0.0:
		_phase = fposmod(_phase + _legacy_rate * delta, 1.0)
		_apply_loco()
	_loco_driven = false
	if not is_equal_approx(_upper_amount, _upper_target):
		_upper_amount = move_toward(_upper_amount, _upper_target, delta / XFADE)
		anim_tree.set("parameters/upper/blend_amount", _upper_amount * _upper_amount * (3.0 - 2.0 * _upper_amount))
	if _lean != _lean_goal or _lean != Vector2.ZERO:
		_lean = _lean.lerp(_lean_goal, 1.0 - exp(-float(MT.current().lean_sharpness) * delta))
		if _lean.length() < 0.0005 and _lean_goal == Vector2.ZERO: _lean = Vector2.ZERO
		# model faces +Z: forward pitch = +X rotation, roll to its right (-X side) = +Z rotation
		_base.rotation = Vector3(_lean.y, 0.0, _lean.x)
	var in_loco := _current_action == ""
	_update_react(delta)
	if _foot_lock: _foot_lock.locomotion = in_loco and visible
	_life.idle_weight = (_idle_weight_target if in_loco and _upper_target == 0.0 else 0.0) if secondary_motion else 0.0
	if _hair_spring and is_instance_valid(_hair_spring) and _hair_spring.active != secondary_motion:
		_hair_spring.active = secondary_motion
	if secondary_motion and is_inside_tree():
		_update_jiggles(delta)
	if _trail_on or not _trail_pts.is_empty():
		_update_trail(delta)
	if not _eyes.is_empty():
		_blink_t -= delta
		var v := 0.0
		if _blink_t < 0.14: v = sin(clampf(_blink_t / 0.14, 0.0, 1.0) * PI)
		var rest: float = get_meta("fc_blink_rest", 0.0)        # facecustom: resting lid height (AD: 25-33 % iris cover)
		v = rest + (1.0 - rest) * v
		for e in _eyes:
			if is_instance_valid(e): e.set_blend_shape_value(e.find_blend_shape_by_name("blink"), v)
		if _blink_t <= 0.0: _blink_t = randf_range(2.2, 5.5)

## Animation Polish (phase 2): reaction faces with anime-style timing (snap in, a held key pose, quick settle) on the
## v2 face kit's blend shapes. kind: "land" (a little squeeze on impact, then a pleased smile), "catch" (surprised ->
## beaming), "level_up" (big open delight). Never during emotes (Emotes drives the face then). Local and cheap.
const REACT := {
	# [key, weight, in_at, hold_to, out_by] seconds
	"land": [["eyes", 0.55, 0.0, 0.10, 0.22], ["furrow", 0.35, 0.0, 0.10, 0.22], ["O", 0.35, 0.0, 0.08, 0.2],
		["smile", 0.8, 0.12, 0.6, 0.95], ["raise", 0.35, 0.12, 0.5, 0.85]],
	"catch": [["surprised", 0.85, 0.0, 0.3, 0.45], ["open", 0.6, 0.0, 0.3, 0.45], ["raise", 1.0, 0.0, 1.6, 2.0],
		["smile", 1.0, 0.32, 2.0, 2.5], ["eyes", 0.6, 0.4, 1.8, 2.2], ["E", 0.3, 0.4, 1.8, 2.2]],
	"level_up": [["raise", 1.0, 0.0, 1.4, 1.8], ["open", 0.75, 0.0, 0.9, 1.2], ["smile", 1.0, 0.0, 1.6, 2.0],
		["eyes", 0.65, 0.15, 1.3, 1.7]],
}
var _react_kind := ""
var _react_t := 0.0
var _react_rest := {}           # mesh id -> {key: rest value}
var _react_meshes: Array = []
var _react_eyes0 := 0.0

func react_face(kind: String) -> void:
	if not REACT.has(kind) or _current_action.begins_with("hv/emote_"): return
	if _react_kind == "":
		_react_meshes.clear()
		_react_rest.clear()
		for n in find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null or mi.find_blend_shape_by_name("smile") < 0: continue
			var sv := {}
			for k in ["smile", "soft_smile", "open", "wink", "smirk", "surprised", "raise", "furrow", "E", "O"]:
				var bi := mi.find_blend_shape_by_name(k)
				if bi >= 0: sv[k] = mi.get_blend_shape_value(bi)
			_react_meshes.append(mi)
			_react_rest[mi.get_instance_id()] = sv
		_react_eyes0 = float(get_meta("fc_blink_rest", 0.0))
	_react_kind = kind
	_react_t = 0.0

static func _react_w(k: Array, t: float) -> float:
	var w := float(k[1])
	var a := float(k[2])
	var h := float(k[3])
	var b := float(k[4])
	if t < a: return 0.0
	if t < a + 0.07: return w * smoothstep(a, a + 0.07, t)        # snap in
	if t <= h: return w
	if t < b: return w * (1.0 - smoothstep(h, b, t))               # settle out
	return 0.0

func _update_react(delta: float) -> void:
	if _react_kind == "": return
	if _current_action.begins_with("hv/emote_"):
		_react_t = 99.0
	_react_t += delta
	var keys: Array = REACT[_react_kind]
	var end := 0.0
	var tgt := {}
	for k in keys:
		end = maxf(end, float(k[4]))
		tgt[k[0]] = maxf(float(tgt.get(k[0], 0.0)), _react_w(k, _react_t))
	for mi in _react_meshes:
		if not is_instance_valid(mi): continue
		var sv: Dictionary = _react_rest.get(mi.get_instance_id(), {})
		for k in sv:
			var bi := (mi as MeshInstance3D).find_blend_shape_by_name(k)
			(mi as MeshInstance3D).set_blend_shape_value(bi, maxf(float(sv[k]), float(tgt.get(k, 0.0))))
	set_meta("fc_blink_rest", maxf(_react_eyes0, float(tgt.get("eyes", 0.0))))
	if _react_t > end:
		set_meta("fc_blink_rest", _react_eyes0)
		_react_kind = ""

## Head look-at (world position) for chats/interaction; null clears.
func look_at_point(world_pos) -> void:
	_life.look_target = world_pos

## Squash & stretch: amount > 0 squashes (landing), < 0 stretches (take-off). Soft cushion and ease back, never
## elastic (playtest P6: the old elastic rebound read as a pogo bounce). settle = seconds to return to rest.
func squash(amount := 0.035, settle := -1.0) -> void:
	if _squash_tween: _squash_tween.kill()
	var a := clampf(amount, -0.12, 0.12)
	if absf(a) < 0.002:
		_base.scale = Vector3.ONE
		return
	if settle <= 0.0: settle = float(MT.current().land_settle_time)
	_squash_tween = create_tween()
	_squash_tween.tween_property(_base, "scale", Vector3(1.0 + a * 0.5, 1.0 - a, 1.0 + a * 0.5), 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(_base, "scale", Vector3.ONE, settle).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Whole-body lean (radians), eased: roll > 0 tips towards the character's right, pitch > 0 tips forward.
## Pivot is at the feet, so they stay planted. Player drives it from turn rate and acceleration.
func set_lean(roll: float, pitch: float) -> void:
	_lean_goal = Vector2(roll, pitch)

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
		if is_instance_valid(n):
			if n.get_parent(): n.get_parent().remove_child(n)   # free the name now (TINT is keyed by node name)
			n.queue_free()
	var nodes: Array = []
	var story := is_storybook(a) or rig_kind == "humanoid"
	if rig_kind == "humanoid":
		if category == "hair":
			HairSpring.detach(skeleton)
			_hair_spring = null
		if category == "body":
			nodes = _apply_build(id)
		elif category == "hair" and id.begins_with(HAIR_KIT_PREFIX):
			# masculine bodies share the feminine build's head exactly (BodyTypes): same hair kit file
			nodes = _attach_hair_kit(id.trim_prefix(HAIR_KIT_PREFIX), BodyTypes.base_build(String(a.get("body", _build_name))), _hat_presses_hair(a))
		elif id.begins_with("ca_"):
			var path := _v2_part_path(category, id, String(a.get("body", _build_name)))
			if path != "": nodes = _attach_charart(path)
		_part_nodes[category] = nodes      # KayKit parts don't fit the humanoid skeleton
		return
	# Charart (storybook) parts
	if id.begins_with("ca_") or (category == "face" and story):
		if (category == "face" or category == "body") and not story:
			_part_nodes[category] = nodes
			return
		var path := _charart_path_for(category, id, String(a.get("body", "ca_slim")))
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
				mi.set_meta("part", mesh_name)
				continue
			parent.add_child(mi)
			mi.transform = e.xform
		mi.set_meta("model", e.model)
		mi.set_meta("cull", e.cull)
		mi.set_meta("part", mesh_name)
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
	var cloth_bones := Wardrobe.add_cloth_bones(skeleton, inst)      # wardrobe: skirt/apron sway chains, before binding
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var src := m as MeshInstance3D
		if src.skin and src.skin.get_bind_count() > 0 and skeleton.find_bone(String(src.skin.get_bind_name(0))) < 0:
			_warn_once("rig:" + path, "CharacterModel: %s is skinned to another rig (bone '%s'); skipped" % [path, src.skin.get_bind_name(0)])
			continue
		var mi := MeshInstance3D.new()
		mi.name = src.name
		mi.mesh = src.mesh
		mi.skin = src.skin
		skeleton.add_child(mi)
		mi.skeleton = NodePath("..")
		mi.set_meta("charart", true)
		if not cloth_bones.is_empty(): mi.set_meta("cloth_bones", cloth_bones)
		out.append(mi)
	inst.free()
	return out

## hairkit: attach a lock-built style. Long styles use their spring file: its Hair* chain bones are added to the shared
## skeleton and a HairSpring modifier sways them (local to this client; nothing is synced). Under a hat the pressed
## "hat" file is used, which is rigid. Tuning per style: hair_kit.json -> spring_tuning.
func _attach_hair_kit(style_id: String, build: String, hat: bool) -> Array:
	var st := HairKit.style(style_id)
	if st.is_empty(): return []
	var sway := not hat and st.has("spring_file")
	var path := HairKit.path_for(style_id, build, hat, sway)
	if not ResourceLoader.exists(path):
		sway = false
		path = HairKit.path_for(style_id, build, hat, false)
	if not ResourceLoader.exists(path):
		path = HairKit.path_for(style_id, "slim", hat, false)
	if not ResourceLoader.exists(path): return []
	var bones := PackedStringArray()
	if sway:
		var ps: PackedScene = _charart_scenes.get(path)
		if ps == null:
			ps = load(path)
			_charart_scenes[path] = ps
		var inst := ps.instantiate()
		bones = HairSpring.add_chains(skeleton, inst)      # before the skin is bound
		inst.free()
	var out := _attach_charart(path)
	for n in out:
		(n as MeshInstance3D).set_meta("hairkit", true)
		HairKit.apply(n, Color.html(String(_hair_hex())))
	if sway and not bones.is_empty() and not out.is_empty():
		_hair_spring = HairSpring.attach(skeleton, st.get("spring_tuning", {}), bones)
		_hair_spring.active = secondary_motion
	return out

## True when the worn hat covers the crown, so the pressed "_hat" hair file is needed.
static func _hat_presses_hair(a: Dictionary) -> bool:
	var h := String(a.get("hat", "none"))
	if h == "none" or h == "": return false
	if not (h in HAIR_OPEN_HATS): return true
	# a wreath / band sits on flat-crowned hair; voluminous short styles (curly crop, bun) would swallow it, so they press
	var st := HairKit.style(String(a.get("hair", "")).trim_prefix(HAIR_KIT_PREFIX))
	return not st.has("spring_file") or String(st.get("id", "")) == "messy_bun"

func _hair_hex() -> String:
	return String(_appearance.get("hair_color", HUMANOID_DEFAULTS.hair_color))

## Snap swaying hair back to its styled shape (teleports are caught automatically; use after cutscene poses).
func reset_hair() -> void:
	if _hair_spring and is_instance_valid(_hair_spring): _hair_spring.reset()

## Hide Charart body regions that KayKit clothing covers (storybook mode only).
func _update_body_visibility() -> void:
	var hidden := {}
	var story := is_storybook(_appearance)
	if story and rig_kind != "humanoid":       # v2 humanoid: Wardrobe.apply below (wardrobe.json, per-triangle body mask)
		for cat in ["top", "arms", "legs", "hat", "shoes", "acc", "hair"]:
			var id := String(_appearance.get(cat, ""))
			if id.begins_with("ca_"):
				var e := _charart_entry(cat, id)
				for h in e.get("hides", []): hidden[String(h)] = true
				if e.is_empty() and HIDES.has(cat):
					for r in HIDES[cat]: hidden[r] = true
			elif HIDES.has(cat):
				for r in HIDES[cat]: hidden[r] = true
		# a Charart top brings its own sleeves: drop the KayKit arms
		if String(_appearance.get("top", "")).begins_with("ca_"):
			hidden["slot:arms"] = true
	for cat in _part_nodes:
		for n in _part_nodes[cat]:
			if not (n is Node3D): continue
			if cat == "arms": n.visible = not hidden.has("slot:arms")
			elif n.has_meta("charart") or cat == "body": n.visible = not hidden.has(String(n.name))
	for n in _part_nodes.get("hat", []):
		if String(_appearance.get("hair", "")) == "hood": n.visible = false
	if rig_kind == "humanoid":
		Wardrobe.apply(_part_nodes, _appearance, _build_name)   # wardrobe: one-piece replaces bottoms, skin under cloth removed
		Wardrobe.update_cloth_spring(skeleton, _part_nodes, true)   # wardrobe: skirt / apron sway (always on: the hanging cloth is partly weighted to it)

func _tint_charart(mi: MeshInstance3D, category: String) -> void:
	if mi.has_meta("hairkit"):      # hairkit shader: just the colour (FaceStyle adds ombre / roots afterwards)
		HairKit.set_color(mi, Color.html(String(_appearance.get("hair_color", "#7a4a2c"))))
		return
	var slot_col := {"top": "top_color", "legs": "legs_color", "hat": "hat_color", "cape": "cape_color",
		"shoes": "shoes_color" if rig_kind == "humanoid" else "legs_color2", "acc": "acc_color" if rig_kind == "humanoid" else "hat_color"}
	for si in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(si)
		var mname := src.resource_name.to_lower().get_slice(".", 0) if src else ""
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
		if rig_kind == "humanoid" and mname == "secondary" and category in ["hat", "shoes", "acc"]:
			# wardrobe: trim of hats/shoes/accessories = a tone of the piece's own colour (was the hair colour)
			c = Color.html(String(_appearance.get(String(slot_col.get(category, "hat_color")), "#ffffff")))
			c = c.darkened(0.4) if category == "shoes" else c.lerp(Color("f6ecd6"), 0.62)
		# Own material per surface: a copy of the part's material (keeps its textures/vertex colours) with the
		# role colour as albedo. Works on every renderer (no dependency on the Look-dev shader compiling).
		var cur := mi.get_surface_override_material(si)
		if cur == null:
			if src is BaseMaterial3D:
				cur = (src as BaseMaterial3D).duplicate()
			else:
				cur = StandardMaterial3D.new()
				(cur as StandardMaterial3D).vertex_color_use_as_albedo = true
				(cur as StandardMaterial3D).roughness = 0.85
			mi.set_surface_override_material(si, cur)
		if cur is BaseMaterial3D:
			(cur as BaseMaterial3D).albedo_color = c
			if rig_kind == "humanoid" and mname in ["primary", "secondary"]:      # wardrobe: Materials-library fabric
				Wardrobe.apply_fabric(cur as BaseMaterial3D, category, String(_appearance.get(category, "")), mname)
		continue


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
	var t: Array = TINT.get(String(mi.get_meta("part", mi.name)), [])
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

# ================================================================== movement feel (Movement specialist, playtest P6)
## Chooses the walk / run clips of the locomotion blend from MovementTuning (first candidate this rig/build has).
func _pick_loco_clips() -> void:
	var t := MT.current()
	_loco_clips = [_first_clip(t.idle_clips, "Idle"), _first_clip(t.walk_clips, "Walking_A"), _first_clip(t.run_clips, "Running_A")]
	_sprint_clip = _first_clip(PackedStringArray(["hv/sprint"]), "") if String(_loco_clips[2]).begins_with("hv/") else ""
	_turn_clip = _first_clip(PackedStringArray(["hv/step_turn"]), "") if String(_loco_clips[0]).begins_with("hv/") else ""
	_fall_clip = _first_clip(PackedStringArray(["hv/fall"]), "") if String(_loco_clips[0]).begins_with("hv/") else ""
	_land_clip = _first_clip(PackedStringArray(["hv/land_soft"]), "") if String(_loco_clips[0]).begins_with("hv/") else ""

## Lowers both upper arms of a still pose so they hang `angle_deg` from vertical (in the body's side plane).
static func _relax_arms(a: Animation, rest: Dictionary, angle_deg: float) -> void:
	var tracks := {}
	var prefix := ""
	for ti in a.get_track_count():
		if a.track_get_type(ti) != Animation.TYPE_ROTATION_3D: continue
		var path := String(a.track_get_path(ti))
		tracks[path.get_slice(":", 1)] = ti
		prefix = path.get_slice(":", 0)
	var basis_of := func(bone: String) -> Basis:
		if tracks.has(bone): return Basis(a.rotation_track_interpolate(tracks[bone], 0.0))
		return (rest[bone][1] as Transform3D).basis
	for side in ["Left", "Right"]:
		var upper: String = side + "UpperArm"
		var lower: String = side + "LowerArm"
		if not rest.has(upper) or not rest.has(lower): continue
		var pg := Basis.IDENTITY
		var p: String = rest[upper][0]
		while p != "" and rest.has(p):
			pg = (basis_of.call(p) as Basis) * pg
			p = rest[p][0]
		var g: Basis = (pg * (basis_of.call(upper) as Basis)).orthonormalized()
		var arm_dir: Vector3 = (g * (rest[lower][1] as Transform3D).origin).normalized()
		var side_dir := Vector3(arm_dir.x, arm_dir.y, 0.0)          # model faces +Z: lower the arm in the X / Y plane
		if side_dir.length() < 0.2: continue
		var now := absf(atan2(side_dir.x, -side_dir.y))               # angle from straight down
		var turn := now - deg_to_rad(angle_deg)
		if turn <= 0.01: continue
		var g2 := (Basis(Vector3(0, 0, 1), -turn if arm_dir.x > 0.0 else turn) * g).orthonormalized()
		var q := (pg.orthonormalized().inverse() * g2).orthonormalized().get_rotation_quaternion()
		var rt: int
		if tracks.has(upper):
			rt = tracks[upper]
			while a.track_get_key_count(rt) > 0: a.track_remove_key(rt, 0)
		else:
			rt = a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(rt, NodePath(prefix + ":" + upper))
		for kt in [0.0, a.length]: a.rotation_track_insert_key(rt, kt, q)

## A clip that holds the pose `src` has at `time` (every bone track), `length` seconds long.
static func _still_from(src: Animation, time: float, length: float) -> Animation:
	var out := Animation.new()
	out.length = length
	out.loop_mode = Animation.LOOP_NONE
	for ti in src.get_track_count():
		var tt := src.track_get_type(ti)
		if not tt in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]: continue
		var nt := out.add_track(tt)
		out.track_set_path(nt, src.track_get_path(ti))
		for kt in [0.0, length]:
			match tt:
				Animation.TYPE_POSITION_3D: out.position_track_insert_key(nt, kt, src.position_track_interpolate(ti, time))
				Animation.TYPE_ROTATION_3D: out.rotation_track_insert_key(nt, kt, src.rotation_track_interpolate(ti, time))
				Animation.TYPE_SCALE_3D: out.scale_track_insert_key(nt, kt, src.scale_track_interpolate(ti, time))
	return out

func _first_clip(candidates: PackedStringArray, fallback: String) -> String:
	var base := _h_lib if rig_kind == "humanoid" else _anim_lib
	for c in candidates:
		if "/" in c:
			var key := _pick(c.get_slice("/", 0), rig_kind, _build_name)
			if key != "" and (_extra_libs[key][0] as AnimationLibrary).has_animation(c.get_slice("/", 1)): return c
		elif base and base.has_animation(c):
			return c
	return fallback

## Logical names of the idle / walk / run clips in use.
func loco_clips() -> Array:
	return _loco_clips.duplicate()

const _LEVEL_WALK := ["Walking_A", "Walking_B", "Walking_C", "walk_happy", "walk_carry", "step_turn"]
const _LEVEL_RUN := ["Running_A", "Running_B", "jog", "sprint"]
const _LEVEL_SWING := ["axe_chop_2h", "axe_chop_1h", "pickaxe_strike", "hoe_till", "hammer_tap", "net_swoop", "water_pour", "fish_cast"]
const _LEG_CHAINS := [["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"], ["RightUpperLeg", "RightLowerLeg", "RightFoot"]]
static var _rest_cache: Dictionary = {}     # build -> {bone: [parent name, rest Transform3D]}
## Per clip, what the leveller did: "<build>/<clip>" -> {before, after} vertical hip travel in metres (tests, report).
static var level_report: Dictionary = {}

static func _build_rest(build: String) -> Dictionary:
	if _rest_cache.has(build): return _rest_cache[build]
	var out := {}
	var path := V2_DIR + "body/%s.glb" % build
	if not ResourceLoader.exists(path): path = V2_DIR + "body/slim.glb"
	if ResourceLoader.exists(path):
		var inst: Node = load(path).instantiate()
		var sks := inst.find_children("*", "Skeleton3D", true, false)
		if sks.size() > 0:
			var sk := sks[0] as Skeleton3D
			for i in sk.get_bone_count():
				var pi := sk.get_bone_parent(i)
				out[sk.get_bone_name(i)] = [sk.get_bone_name(pi) if pi >= 0 else "", sk.get_bone_rest(i)]
		inst.free()
	_rest_cache[build] = out
	return out

## Skeleton3D.motion_scale a build runs with (see _apply_build): its hip height over the slim one.
static func _motion_scale_for(build: String) -> float:
	var slim_y := _rest_hips_y(_build_rest("slim"))
	var y := _rest_hips_y(_build_rest(build))
	return y / slim_y if slim_y > 0.01 and y > 0.01 else 1.0

static func _unscale_positions(a: Animation, ms: float) -> void:
	if absf(ms - 1.0) < 0.0005 or ms <= 0.01: return
	for ti in a.get_track_count():
		if a.track_get_type(ti) != Animation.TYPE_POSITION_3D or a.track_is_compressed(ti): continue
		for k in a.track_get_key_count(ti):
			a.track_set_key_value(ti, k, (a.track_get_key_value(ti, k) as Vector3) / ms)

static func _rest_hips_y(rest: Dictionary) -> float:
	if not rest.has("Hips"): return 0.0
	var g: Transform3D = rest["Hips"][1]
	var p: String = rest["Hips"][0]
	while p != "" and rest.has(p):
		g = (rest[p][1] as Transform3D) * g
		p = rest[p][0]
	return g.origin.y

## Applies the hip levelling that MovementTuning asks for to one clip (by clip name). scaled = the clip plays on a
## skeleton whose motion_scale is not 1 (per-build libraries on non-slim builds).
static func _level_clip(clip: String, a: Animation, build: String, scaled: bool) -> void:
	var t := MT.current()
	var keep := 1.0
	var cap := -1.0
	var mode := "cycle"
	var drop := -1.0
	if clip in _LEVEL_WALK:
		keep = t.hips_keep_walk
		cap = t.hips_max_travel
		drop = t.hips_drop_walk
	elif clip in _LEVEL_RUN:
		keep = t.hips_keep_run
		cap = t.hips_max_travel
		drop = t.hips_drop_run
	elif clip == "Idle":
		keep = t.hips_keep_idle
	elif clip == "Jump_Land":
		keep = t.hips_keep_land
		mode = "end"
	elif clip in _LEVEL_SWING:
		keep = t.hips_keep_swing
		mode = "start"
	if keep >= 0.999: return
	var rest := _build_rest(build)
	if rest.is_empty(): return
	var ms := 1.0
	if scaled:
		var slim_y := _rest_hips_y(_build_rest("slim"))
		if slim_y > 0.01: ms = _rest_hips_y(rest) / slim_y
	var ride := NAN
	if drop >= 0.0: ride = _rest_hips_y(rest) - drop
	var r := level_hips(a, rest, keep, float(t.hips_level), cap, mode, ms, ride)
	if not r.is_empty(): level_report["%s/%s" % [build, clip]] = r

static func _arc(u: Vector3, v: Vector3) -> Basis:
	var d := u.dot(v)
	if d > 0.999999 or d < -0.999999: return Basis.IDENTITY
	return Basis(u.cross(v).normalized(), acos(clampf(d, -1.0, 1.0)))

## Flattens the vertical travel of the hips in a humanoid clip to `keep` × authored (optionally capped at max_travel
## metres) and re-solves both legs (two-bone IK, knee direction kept) so the ankles stay exactly where the clip put
## them (a lifted foot follows a lowered body down to its contact height): feet stay planted, only the body stops bobbing. mode: "cycle" levels around a point `level` (0 lowest .. 1
## highest) of the cycle; "start" / "end" keep that frame's height. Returns {before, after} hip travel, or {}.
static func level_hips(a: Animation, rest: Dictionary, keep: float, level := 0.35, max_travel := -1.0, mode := "cycle", motion_scale := 1.0, ride_height := NAN) -> Dictionary:
	if a == null or a.has_meta("hv_levelled") or not rest.has("Hips"): return {}
	var tracks := {}
	var prefix := ""
	for ti in a.get_track_count():
		var path := String(a.track_get_path(ti))
		var bone := path.get_slice(":", 1)
		tracks[[bone, a.track_get_type(ti)]] = ti
		if bone == "Hips": prefix = path.get_slice(":", 0)
		if a.track_is_compressed(ti): return {}
	if not tracks.has(["Hips", Animation.TYPE_POSITION_3D]): return {}
	for chain in _LEG_CHAINS:
		for b in chain:
			if not rest.has(b): return {}
	var local := func(bone: String, time: float) -> Transform3D:
		var rt: Transform3D = rest[bone][1]
		var bs := rt.basis
		var org := rt.origin
		if tracks.has([bone, Animation.TYPE_ROTATION_3D]): bs = Basis(a.rotation_track_interpolate(tracks[[bone, Animation.TYPE_ROTATION_3D]], time))
		if tracks.has([bone, Animation.TYPE_POSITION_3D]): org = a.position_track_interpolate(tracks[[bone, Animation.TYPE_POSITION_3D]], time) * motion_scale
		return Transform3D(bs, org)
	var parent_global := func(bone: String, time: float) -> Transform3D:
		var g := Transform3D.IDENTITY
		var p: String = rest[bone][0]
		while p != "" and rest.has(p):
			g = (local.call(p, time) as Transform3D) * g
			p = rest[p][0]
		return g
	var n := maxi(2, int(ceil(a.length * 30.0))) + 1
	var times: Array = []
	var ys: Array = []
	var ymin := INF
	var ymax := -INF
	var ankle_floor: Array = [INF, INF]      # lowest height each ankle reaches in the clip = its ground contact height
	for k in n:
		var time := a.length * float(k) / float(n - 1)
		times.append(time)
		var gh0: Transform3D = (parent_global.call("Hips", time) as Transform3D) * (local.call("Hips", time) as Transform3D)
		var y: float = gh0.origin.y
		for li in 2:
			var ch: Array = _LEG_CHAINS[li]
			var ga: Transform3D = gh0 * (local.call(ch[0], time) as Transform3D) * (local.call(ch[1], time) as Transform3D) * (local.call(ch[2], time) as Transform3D)
			ankle_floor[li] = minf(ankle_floor[li], ga.origin.y)
		ys.append(y)
		ymin = minf(ymin, y)
		ymax = maxf(ymax, y)
	var travel := ymax - ymin
	if travel < 0.004: return {}
	var k_keep := clampf(keep, 0.0, 1.0)
	if max_travel > 0.0 and travel * k_keep > max_travel: k_keep = max_travel / travel
	var y_ref := lerpf(ymin, ymax, clampf(level, 0.0, 1.0))
	if mode == "start": y_ref = ys[0]
	elif mode == "end": y_ref = ys[n - 1]
	elif not is_nan(ride_height) and k_keep < 0.99:
		# ride at a set height: the cycle's average hip height lands on ride_height (upright, legs long)
		var y_mean := 0.0
		for yv in ys: y_mean += float(yv)
		y_mean /= float(n)
		y_ref = (ride_height - k_keep * y_mean) / (1.0 - k_keep)
	var hips_pos: Array = []
	var rots := {}
	for chain in _LEG_CHAINS:
		for b in chain: rots[b] = []
	for k in n:
		var time: float = times[k]
		var gp: Transform3D = parent_global.call("Hips", time)
		var gh: Transform3D = gp * (local.call("Hips", time) as Transform3D)
		var d := Vector3(0.0, (y_ref + (gh.origin.y - y_ref) * k_keep) - gh.origin.y, 0.0)
		hips_pos.append((gp.affine_inverse() * (gh.origin + d)) / motion_scale)
		var hips_basis := gh.basis.orthonormalized()
		for li in 2:
			var chain: Array = _LEG_CHAINS[li]
			var gu: Transform3D = gh * (local.call(chain[0], time) as Transform3D)
			var gl: Transform3D = gu * (local.call(chain[1], time) as Transform3D)
			var gf: Transform3D = gl * (local.call(chain[2], time) as Transform3D)
			var hip := gu.origin + d
			var knee := gl.origin + d
			var ankle_old := gf.origin + d
			var la := (knee - hip).length()
			var lb := (ankle_old - knee).length()
			# ankle target: where the clip put it. When the body is lowered (the flight / high part of a bouncy cycle)
			# the lifted foot comes down with it, but never below its own ground-contact height, so the leg keeps its
			# shape instead of tucking up under a lowered body, and a planted foot stays planted.
			var ankle_goal := gf.origin
			if d.y < 0.0: ankle_goal.y = maxf(float(ankle_floor[li]), ankle_goal.y + d.y)
			var to := ankle_goal - hip
			var c := clampf(to.length(), absf(la - lb) + 0.0005, (la + lb) * 0.9995)
			var bu := gu.basis.orthonormalized()
			var bl := gl.basis.orthonormalized()
			var bf := gf.basis.orthonormalized()
			if la > 0.001 and lb > 0.001 and to.length() > 0.001 and (ankle_old - hip).length() > 0.001:
				var dir0 := (ankle_old - hip).normalized()
				var that := to.normalized()
				var pole := (knee - hip) - dir0 * (knee - hip).dot(dir0)
				if pole.length() < 0.0005: pole = Vector3(0, 0, 1) - dir0 * dir0.z      # straight leg: knees bend forward (+Z)
				pole = _arc(dir0, that) * pole
				pole = (pole - that * pole.dot(that)).normalized()
				var x := (la * la - lb * lb + c * c) / (2.0 * c)
				var y := sqrt(maxf(la * la - x * x, 0.0))
				var knee_new := hip + that * x + pole * y
				var ankle_new := hip + that * c
				var r1 := _arc((knee - hip).normalized(), (knee_new - hip).normalized())
				bu = (r1 * bu).orthonormalized()
				var low_dir := (r1 * (ankle_old - knee).normalized()).normalized()
				var r2 := _arc(low_dir, (ankle_new - knee_new).normalized())
				bl = (r2 * r1 * bl).orthonormalized()
			rots[chain[0]].append((hips_basis.inverse() * bu).orthonormalized().get_rotation_quaternion())
			rots[chain[1]].append((bu.inverse() * bl).orthonormalized().get_rotation_quaternion())
			rots[chain[2]].append((bl.inverse() * bf).orthonormalized().get_rotation_quaternion())
	# write back (30 fps keys on the hips position and the six leg rotations; every other track is untouched)
	var ht: int = tracks[["Hips", Animation.TYPE_POSITION_3D]]
	while a.track_get_key_count(ht) > 0: a.track_remove_key(ht, 0)
	for k in n: a.position_track_insert_key(ht, times[k], hips_pos[k])
	for b in rots:
		var rt: int
		if tracks.has([b, Animation.TYPE_ROTATION_3D]):
			rt = tracks[[b, Animation.TYPE_ROTATION_3D]]
			while a.track_get_key_count(rt) > 0: a.track_remove_key(rt, 0)
		else:
			rt = a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(rt, NodePath(prefix + ":" + b))
		for k in n: a.rotation_track_insert_key(rt, times[k], rots[b][k])
	a.set_meta("hv_levelled", true)
	return {"before": travel, "after": travel * k_keep}
