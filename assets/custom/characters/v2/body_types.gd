extends RefCounted
## Body types (SPEC v25): a masculine and a feminine body, each in the player builds slim / sturdy / elder.
## No class_name on purpose - preload it:  const BodyTypes := preload("res://assets/custom/characters/v2/body_types.gd")
##
## A BODY ID is what appearance.body holds: "<build>" = feminine (every save from before v25 stays exactly as it was),
## "<build>_m" = masculine. Both share the skeleton, bone names and rig; the masculine one is the feminine build passed
## through one smooth field (tools/charart/masc/): flat chest, broader shoulders, narrower hips, thicker neck, a little
## larger hands and feet. Its head chain (Hips..Head, eyes, jaw) has the exact feminine rest, so the face kit, the hair
## kit and hats bind unchanged.
##
## Garments: every garment id has one file per body id (<slot>/<id>.glb, <slot>/<build>/<id>.glb, <slot>/<build>_m/<id>.glb).
## Wardrobe.path_for(category, id, body) already resolves by body id, so ANY outfit, gift, shop or mystery item is shown
## in the variant matching the wearer's body. wardrobe.json parts carry "body_types" {fem, masc: {status, label, builds}}
## from body_types.json (status: refit / needs_design / designed - see that file).

const Wardrobe := preload("res://assets/custom/characters/v2/wardrobe.gd")
const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")
const BuildRetarget := preload("res://assets/custom/characters/v2/build_retarget.gd")

const SUFFIX := "_m"
const FEM := "fem"
const MASC := "masc"
const TYPES := [MASC, FEM]                                    # creator order (both equal choices)
const TYPE_LABELS := {MASC: "Masculine", FEM: "Feminine"}
const PLAYER_BUILDS := ["slim", "sturdy", "elder"]          # owner SPEC v15: no child player; soft is not offered
const BUILD_LABELS := {"slim": "Slim", "sturdy": "Sturdy", "elder": "Elder", "soft": "Soft", "child": "Child"}
const GARMENT_CATEGORIES := ["top", "legs", "shoes", "hat", "acc"]

# ------------------------------------------------------------------ body ids
static func is_masc(body: String) -> bool:
	return body.ends_with(SUFFIX)

static func type_of(body: String) -> String:
	return MASC if is_masc(body) else FEM

## "sturdy_m" -> "sturdy" (the feminine build it is made from; also the hair kit / animation library build).
static func base_build(body: String) -> String:
	return body.trim_suffix(SUFFIX) if is_masc(body) else body

static func body_id(build: String, type: String) -> String:
	var b := base_build(build)
	return b + SUFFIX if type == MASC else b

## Every player body id, feminine then masculine: slim, sturdy, elder, slim_m, sturdy_m, elder_m.
static func player_bodies() -> Array:
	var out: Array = []
	for t in [FEM, MASC]:
		for b in PLAYER_BUILDS: out.append(body_id(b, t))
	return out

static func label(body: String) -> String:
	return "%s %s" % [TYPE_LABELS[type_of(body)], BUILD_LABELS.get(base_build(body), base_build(body).capitalize())]

# ------------------------------------------------------------------ garments
## {status, label, builds} for a garment on a body type ({} for parts that are not in wardrobe.json).
static func garment_info(category: String, id: String, type: String) -> Dictionary:
	var e: Dictionary = Wardrobe.entry(category, id)
	if e.is_empty(): return {}
	return e.get("body_types", {}).get(type, {"status": "designed" if type == FEM else "refit"})

## True when the creator / wardrobe lists should offer this garment on this body. A masculine "needs_design" garment
## (a feminine cut whose designed counterpart has not landed yet) is not offered, but it still RESOLVES (interim refit)
## when the character already wears it or receives it.
static func offered(category: String, id: String, body: String) -> bool:
	if id in ["", "none"]: return true
	var info := garment_info(category, id, type_of(body))
	return String(info.get("status", "refit")) != "needs_design"

## Label of a garment for the wearer's body type (a designed masculine counterpart may have its own name).
static func garment_label(category: String, id: String, body: String, fallback := "") -> String:
	var info := garment_info(category, id, type_of(body))
	if is_masc(body) and String(info.get("status", "")) == "designed" and info.has("label"): return String(info.label)
	var e: Dictionary = Wardrobe.entry(category, id)
	return String(e.get("label", fallback))

## The file the wearer gets for a garment (same as Wardrobe.path_for; here for gifts / shops / mystery rewards).
static func variant_path(category: String, id: String, body: String) -> String:
	return Wardrobe.path_for(category, id, body)

## Validation: every player-facing garment (wardrobe.json creator lists) has a file for every player body id.
## Returns problem strings (empty = ok). tests/body_types_check.gd fails on any.
static func validate() -> Array:
	var out: Array = []
	var cr: Dictionary = Wardrobe.data().get("creator", {})
	for slot in cr:
		var cat := "legs" if slot == "bottom" else String(slot)
		for k in cr[slot]:
			for body in player_bodies():
				var p := Wardrobe.path_for(cat, String(k), body)
				if p == "" or not ResourceLoader.exists(p):
					out.append("%s/%s has no %s variant for %s" % [slot, k, TYPE_LABELS[type_of(body)].to_lower(), body])
	return out

## Garments whose masculine variant is still the interim refit of a feminine cut (Wardrobe specialist to design).
static func pending_designs() -> Array:
	var out: Array = []
	var parts: Dictionary = Wardrobe.data().get("parts", {})
	for k in parts:
		if String((parts[k] as Dictionary).get("body_types", {}).get(MASC, {}).get("status", "")) == "needs_design": out.append(k)
	return out

# ------------------------------------------------------------------ faces
## Masculine face presets (same format as FaceStyle.PRESETS): no liner flick, no lash fan, bare lips, fuller brows,
## eye_size ~0: the masculine kit already has the narrower male eye. lashes "natural" = the masculine kit's own short lash line (kits/*/*_<b>_m.glb, Face Artist), optional stubble (FaceStyle "stubble"),
## squarer / longer face shapes. Every one keeps the cozy stylised face (big soft eyes, gentle smile).
const MASC_PRESETS := [
	{"id": "m_cedar", "label": "Cedar", "skin": "#c08b62", "eye_color": "#4e2e1a",
		"face": {"eye_shape": "almond", "eye_size": 0.0, "brow": "straight", "brow_thick": 0.75, "lashes": "natural", "liner": "tight",
		"liner_thick": 0.35, "liner_color": "#2b1d1c", "shadow": "none", "blush": "low", "blush_amt": 0.25, "lip_amt": 0.0,
		"lip_gloss": 0.15, "face_shape": "soft_square", "nose": "soft_straight", "mouth": "wide_smile", "expression": "gentle"}},
	{"id": "m_bramble", "label": "Bramble", "skin": "#f2cca8", "eye_color": "#3f8a4e",
		"face": {"eye_shape": "upturned", "eye_size": 0.05, "brow": "natural_full", "brow_thick": 0.7, "lashes": "natural", "liner": "tight",
		"liner_thick": 0.3, "shadow": "none", "blush": "apples", "blush_amt": 0.3, "freckles": "nose", "freckle_amt": 0.7,
		"lip_amt": 0.0, "lip_gloss": 0.15, "face_shape": "wide_cheek", "nose": "small_round", "mouth": "wide_smile", "expression": "cheerful"}},
	{"id": "m_alder", "label": "Alder", "skin": "#5e3826", "eye_color": "#8c5a2e",
		"face": {"eye_shape": "downturned", "eye_size": -0.05, "brow": "angled", "brow_thick": 0.8, "lashes": "none", "liner": "tight",
		"liner_thick": 0.35, "liner_color": "#2b1d1c", "shadow": "none", "blush": "low", "blush_amt": 0.2, "lip_amt": 0.0,
		"lip_gloss": 0.2, "face_shape": "long_soft", "nose": "broad_flat", "mouth": "full", "expression": "gentle", "stubble": "light"}},
	{"id": "m_basil", "label": "Basil", "skin": "#e6d2ac", "eye_color": "#3a2216",
		"face": {"eye_shape": "monolid", "eye_size": 0.0, "brow": "straight", "brow_thick": 0.6, "lashes": "natural", "liner": "tight",
		"liner_thick": 0.3, "shadow": "none", "blush": "low", "blush_amt": 0.25, "lip_amt": 0.0, "lip_gloss": 0.15,
		"face_shape": "oval", "nose": "soft_straight", "mouth": "thin", "expression": "gentle"}},
	{"id": "m_thistle", "label": "Thistle", "skin": "#f9e3d8", "eye_color": "#5c8ed0",
		"face": {"eye_shape": "downturned", "eye_size": 0.05, "brow": "bushy", "brow_thick": 0.7, "lashes": "natural", "liner": "tight",
		"liner_thick": 0.3, "shadow": "none", "blush": "apples", "blush_amt": 0.3, "freckles": "sparse", "freckle_amt": 0.5,
		"lip_amt": 0.0, "lip_gloss": 0.15, "face_shape": "soft_square", "nose": "upturned", "mouth": "full", "expression": "sleepy", "stubble": "full", "stubble_amt": 0.5}},
	{"id": "m_flint", "label": "Flint", "skin": "#94603f", "eye_color": "#6e7e94",
		"face": {"eye_shape": "almond", "eye_size": -0.1, "brow": "angled", "brow_thick": 0.85, "lashes": "none", "liner": "tight",
		"liner_thick": 0.4, "liner_color": "#2b1d1c", "shadow": "none", "blush": "none", "lip_amt": 0.0, "lip_gloss": 0.1,
		"mark": "jaw", "face_shape": "soft_square", "nose": "soft_aquiline", "mouth": "thin", "expression": "gentle", "stubble": "shadow", "stubble_amt": 0.7}},
]

## Face presets offered on the Face tab for a body (masculine bodies get the masculine set first, then the feminine one,
## so nobody is locked out of a look).
static func face_presets(body: String) -> Array:
	if is_masc(body): return MASC_PRESETS + FaceStyle.PRESETS
	return FaceStyle.PRESETS + MASC_PRESETS

static func face_preset(id: String) -> Dictionary:
	for p in MASC_PRESETS:
		if p.id == id: return p
	return FaceStyle.preset(id)

## FaceStyle.with_preset for any preset (feminine or masculine).
static func with_face_preset(appearance: Dictionary, id: String) -> Dictionary:
	if not FaceStyle.preset(id).is_empty(): return FaceStyle.with_preset(appearance, id)
	var p := face_preset(id)
	var a := appearance.duplicate(true)
	if p.is_empty(): return a
	var f := FaceStyle.default_face()
	for k in p.face: f[k] = p.face[k]
	var old: Dictionary = a.get("face", {}) if a.get("face") is Dictionary else {}
	for k in ["hair_pattern", "hair_color2", "hair_blend"]:
		if old.has(k): f[k] = old[k]
	f.preset = id
	f.child_makeup = false
	a.face = FaceStyle.sanitize(f, FaceStyle.is_child_look(a))
	a.skin = p.skin
	a.eye_color = p.eye_color
	return a

## Switching body type in the creator: an untouched default face (or a preset of the other type) follows the new type,
## a face the player edited is kept as it is.
static func switch_type(appearance: Dictionary, type: String) -> Dictionary:
	var a := appearance.duplicate(true)
	var old_body := String(a.get("body", "slim"))
	a.body = body_id(base_build(old_body), type)
	var f: Dictionary = a.get("face", {}) if a.get("face") is Dictionary else {}
	var pid := String(f.get("preset", ""))
	var untouched := pid == "" and _same_face(f, FaceStyle.default_face())
	var other_preset := pid != "" and (pid.begins_with("m_") != (type == MASC))
	if untouched or other_preset:
		var keep_skin = a.get("skin")
		var keep_eye = a.get("eye_color")
		if type == MASC:
			a = with_face_preset(a, "m_cedar")
		else:
			a.face = FaceStyle.default_face()
		if keep_skin != null: a.skin = keep_skin           # the player's skin tone and eye colour stay theirs
		if keep_eye != null: a.eye_color = keep_eye
		if type == MASC: (a.face as Dictionary)["preset"] = ""
	return a

static func _same_face(f: Dictionary, d: Dictionary) -> bool:
	for k in ["eye_shape", "brow", "lashes", "liner", "shadow", "lip_amt", "blush", "face_shape", "nose", "mouth"]:
		if f.has(k) and str(f[k]) != str(d.get(k)): return false
	return true

# ------------------------------------------------------------------ masculine walk / idle tuning
## Masculine locomotion: a slightly wider stance (legs abducted MASC_STANCE_DEG each) and less hip sway (pelvis roll and
## yaw, and its side-to-side travel, scaled by MASC_HIP_SWAY) on walk / run / idle clips. Applied once per library on
## masculine bodies, on top of the build retarget. Pure key edits, cached; feminine bodies are untouched.
const MASC_STANCE_DEG := 2.5
const MASC_HIP_SWAY := 0.55
const MASC_CLIP_HINTS := ["idle", "walk", "run", "jog", "stand", "loco", "sprint", "strafe"]
static var _gait_cache: Dictionary = {}

static func tune_library(lib: AnimationLibrary, rest: Dictionary, body: String) -> AnimationLibrary:
	if lib == null or not is_masc(body) or rest.is_empty(): return lib
	var ck := "%d|%s" % [lib.get_instance_id(), body]
	if _gait_cache.has(ck): return _gait_cache[ck]
	var out := AnimationLibrary.new()
	for n in lib.get_animation_list():
		var a: Animation = lib.get_animation(n)
		if _is_loco(String(n)):
			a = a.duplicate(true)
			tune_clip(a, rest)
		out.add_animation(n, a)
	_gait_cache[ck] = out
	return out

static func _is_loco(clip: String) -> bool:
	var c := clip.to_lower()
	for h in MASC_CLIP_HINTS:
		if c.contains(h): return true
	return false

static func tune_clip(a: Animation, rest: Dictionary) -> void:
	if a == null or a.has_meta("hv_masc_gait"): return
	a.set_meta("hv_masc_gait", true)
	var fwd_in_hips := Vector3(0, 0, 1)
	if rest.has("Hips"):
		fwd_in_hips = (BuildRetarget._global_basis(rest, "Hips").inverse() * Vector3(0, 0, 1)).normalized()
	var hips_rest := Quaternion.IDENTITY
	if rest.has("Hips"): hips_rest = ((rest["Hips"] as Array)[1] as Transform3D).basis.get_rotation_quaternion()
	for ti in a.get_track_count():
		if a.track_is_compressed(ti): continue
		var bone := String(a.track_get_path(ti)).get_slice(":", 1)
		var tt := a.track_get_type(ti)
		if tt == Animation.TYPE_ROTATION_3D and (bone == "LeftUpperLeg" or bone == "RightUpperLeg"):
			var ang := deg_to_rad(MASC_STANCE_DEG) * (1.0 if bone == "LeftUpperLeg" else -1.0)
			var r := Quaternion(fwd_in_hips, ang)
			for k in a.track_get_key_count(ti):
				a.track_set_key_value(ti, k, (r * (a.track_get_key_value(ti, k) as Quaternion)).normalized())
		elif tt == Animation.TYPE_ROTATION_3D and bone == "Hips":
			for k in a.track_get_key_count(ti):
				var q: Quaternion = a.track_get_key_value(ti, k)
				var dev := q * hips_rest.inverse()                 # deviation in the parent (Root) frame
				var e := dev.get_euler(EULER_ORDER_YXZ)            # x = pitch (kept), y = yaw, z = roll (reduced)
				e.y *= MASC_HIP_SWAY
				e.z *= MASC_HIP_SWAY
				a.track_set_key_value(ti, k, (Quaternion.from_euler(e) * hips_rest).normalized())
		elif tt == Animation.TYPE_POSITION_3D and bone == "Hips":
			var n := a.track_get_key_count(ti)
			if n < 2: continue
			var mx := 0.0
			for k in n: mx += (a.track_get_key_value(ti, k) as Vector3).x
			mx /= n
			for k in n:
				var v: Vector3 = a.track_get_key_value(ti, k)
				v.x = mx + (v.x - mx) * MASC_HIP_SWAY
				a.track_set_key_value(ti, k, v)

# ------------------------------------------------------------------ relaxed hands (owner P49: "hands splayed like claws")
## The base clips (KayKit retarget) and most hv clips carry no finger tracks, so fingers stayed at the straight, spread
## T-pose rest. relax_hands() adds a constant, softly curled pose (fingers fanning from index to little, thumb resting
## across) to every clip that has no track for that finger bone; clips that animate fingers (grips, gestures) keep theirs.
## All bodies (feminine and masculine), cached per library and body.
const FINGER_CURL := {          # degrees of flexion: [proximal, intermediate, distal]
	"Index": [18.0, 28.0, 18.0], "Middle": [24.0, 34.0, 20.0], "Ring": [30.0, 38.0, 22.0], "Little": [35.0, 42.0, 24.0]}
const THUMB_CURL := [10.0, 18.0, 15.0]   # metacarpal, proximal, distal (towards the palm)
static var _hand_cache: Dictionary = {}

static func _global_xf(rest: Dictionary, bone: String) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur := bone
	var guard := 0
	while cur != "" and rest.has(cur) and guard < 64:
		t = ((rest[cur] as Array)[1] as Transform3D) * t
		cur = String((rest[cur] as Array)[0])
		guard += 1
	return t

## bone -> local rest rotation with the curl applied (computed once per rest).
static func hand_pose(rest: Dictionary) -> Dictionary:
	var out := {}
	for side in ["Left", "Right"]:
		var chains := {}
		for f in FINGER_CURL: chains[f] = [side + f + "Proximal", side + f + "Intermediate", side + f + "Distal"]
		chains["Thumb"] = [side + "ThumbMetacarpal", side + "ThumbProximal", side + "ThumbDistal"]
		var palm := Vector3.DOWN                       # T-pose rest: palms face down
		if rest.has(side + "Hand") and rest.has(side + "MiddleProximal") and rest.has(side + "ThumbProximal"):
			var mid := _global_xf(rest, side + "MiddleProximal").origin
			var th := _global_xf(rest, side + "ThumbProximal").origin
			for f in chains:
				var bones: Array = chains[f]
				var degs: Array = THUMB_CURL if f == "Thumb" else FINGER_CURL[f]
				for k in bones.size():
					var b: String = bones[k]
					if not rest.has(b): continue
					var g := _global_xf(rest, b)
					var nxt: String = bones[k + 1] if k + 1 < bones.size() else ""
					var d: Vector3
					if nxt != "" and rest.has(nxt): d = _global_xf(rest, nxt).origin - g.origin
					else: d = g.origin - _global_xf(rest, String((rest[b] as Array)[0])).origin
					if d.length() < 1e-5: continue
					d = d.normalized()
					var n := palm
					if f == "Thumb": n = (palm * 0.6 + (mid - th).normalized() * 0.8).normalized()
					var axis_w := d.cross(n)
					if axis_w.length() < 1e-4: continue
					var axis_l := (g.basis.orthonormalized().inverse() * axis_w.normalized()).normalized()
					var r0: Quaternion = ((rest[b] as Array)[1] as Transform3D).basis.get_rotation_quaternion()
					out[b] = (r0 * Quaternion(axis_l, deg_to_rad(float(degs[k])))).normalized()
	return out

static func relax_hands(lib: AnimationLibrary, rest: Dictionary, body: String) -> AnimationLibrary:
	if lib == null or rest.is_empty(): return lib
	var ck := "%d|%s" % [lib.get_instance_id(), body]
	if _hand_cache.has(ck): return _hand_cache[ck]
	var pose := hand_pose(rest)
	if pose.is_empty(): return lib
	var out := AnimationLibrary.new()
	for n in lib.get_animation_list():
		var a: Animation = lib.get_animation(n)
		var prefix := ""
		var have := {}            # finger bone -> track index (only tracks that really animate the finger count)
		for ti in a.get_track_count():
			var path := String(a.track_get_path(ti))
			if path.contains(":"):
				if prefix == "": prefix = path.get_slice(":", 0)
				if a.track_get_type(ti) == Animation.TYPE_ROTATION_3D: have[path.get_slice(":", 1)] = ti
		if prefix != "":
			a = a.duplicate(true)
			for b in pose:
				if have.has(b):
					# the KayKit retarget carries finger tracks that only HOLD a pose (KayKit hands have no fingers): the
					# splayed "claw" in the creator idle (P49). A finger track that does not move (< 4 deg over the clip)
					# gets the relaxed pose; fingers that really animate (emotes, grips) are kept.
					var ti: int = have[b]
					if a.track_is_compressed(ti) or a.track_get_key_count(ti) == 0: continue
					var q0: Quaternion = a.track_get_key_value(ti, 0)
					var still := true
					for k in a.track_get_key_count(ti):
						if (a.track_get_key_value(ti, k) as Quaternion).angle_to(q0) > deg_to_rad(4.0):
							still = false
							break
					if still:
						for k in a.track_get_key_count(ti): a.track_set_key_value(ti, k, pose[b])
					continue
				var t := a.add_track(Animation.TYPE_ROTATION_3D)
				a.track_set_path(t, NodePath("%s:%s" % [prefix, b]))
				a.rotation_track_insert_key(t, 0.0, pose[b])
		out.add_animation(n, a)
	_hand_cache[ck] = out
	return out
