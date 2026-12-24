## Hearthvale wardrobe: sway for skirts and aprons (no class_name; preload).
##   Garment GLBs with a hanging part carry chains Cloth_<id>_<kk>_1 (weighted, head on the waist ring, parented to Hips)
##   and Cloth_<id>_<kk>_2 (unweighted end bone on the hem ring). Wardrobe.add_cloth_bones() copies them onto the
##   character's skeleton before the mesh is bound; Wardrobe.update_cloth_spring() attaches this modifier.
## Verlet in WORLD space with fixed 1/60 s steps, like hair_spring.gd: each hem point is pulled back to where it hangs
## when the hips carry it rigidly, keeps its length, lags the body's travel (a running skirt trails, a jump lifts the
## hem and it settles on landing) and is pushed out of thigh and shin capsules so a stride lifts the cloth instead of
## going through it. The garment weights keep 40-60 % on the legs, so the sway rides on top of the leg-following shape.
extends SkeletonModifier3D

const STEP := 1.0 / 60.0
const MAX_STEPS := 4

var stiffness := 2.2          # pull back to the hanging shape (per 1/60 s, scaled like hair_spring)
var drag := 0.18
var gravity := 0.6
var inertia := 0.45           # share of the body's travel the hem does NOT feel (0 = full lag)
var max_angle := deg_to_rad(32.0)
var clearance := 0.03         # cloth distance kept from the leg capsules (slim metres, scaled with the legs)
var chain_bones: PackedStringArray = PackedStringArray()
var swing_deg := 0.0
## AD r94: meshes with a "sit" drape shape (skirt-type cloth). Its weight follows how far BOTH thighs are raised, so a
## floor / bench sit lays the cloth over the legs instead of a flat tray; a stride or a jump (one leg back) never sets it.
var sit_meshes: Array = []
var sit_weight := 0.0

var _chains: Array = []       # [{b1, len (skel units), off_tip (Hips... rest-relative tip in b1 parent space), p, prev}]
var _caps: Array = []         # [[bone_a, bone_b, radius]]
var _ready_sim := false
var _acc := 0.0
var _prev_origin := Vector3.ZERO
var _has_prev := false


func configure(t: Dictionary) -> void:
	for k in ["stiffness", "drag", "gravity", "inertia", "clearance"]:
		if t.has(k): set(k, float(t[k]))
	if t.has("max_angle_deg"): max_angle = deg_to_rad(float(t.max_angle_deg))
	_ready_sim = false


func reset() -> void:
	_ready_sim = false


## Swing multiplier per garment: heavy cloth (the leather work apron) swings less (AD round 70: it flared out like a cape).
static func _calm(bone_name: String) -> float:
	if bone_name.contains("kilt"): return 0.55        # AD r82/r88: heavy pleated wool - no hem flick off the leading thigh
	return 0.6 if (bone_name.contains("work_apron") or bone_name.contains("apron_smock")) else 1.0


## Layers worn over trousers sit further off the leg (work apron, tunic flare), so their hem must clear the trouser leg too.
static func _extra_clearance(bone_name: String) -> float:
	if bone_name.contains("hooded_cloak"): return 0.085      # the cape hangs behind the legs (and over a maxi skirt): a back kick lifts it clear
	if bone_name.contains("kilt"): return 0.018          # AD r88: the hem stays ahead of a raised knee
	for over in ["work_apron", "apron_smock", "tunic", "raincoat"]:
		if bone_name.contains(over): return 0.022
	return 0.0


var _leg_u := 1.0


## [leg share, left/right split width, shin share] of skirt_weights in the builder, per garment (default skirts).
static func _follow_params(bone_name: String) -> Array:
	if bone_name.contains("kilt"): return [0.88, 0.22, 0.30, 0.45]      # 4th: leg share kept at the back
	if bone_name.contains("hooded_cloak"): return [0.6, 0.3, 0.2]
	return [0.86, 0.15, 0.34]


func _setup(sk: Skeleton3D) -> void:
	_chains.clear()
	_caps.clear()
	var u := 1.0
	var lu := sk.find_bone("LeftUpperLeg")
	var ll := sk.find_bone("LeftLowerLeg")
	if lu >= 0 and ll >= 0:
		u = clampf(sk.get_bone_global_rest(lu).origin.distance_to(sk.get_bone_global_rest(ll).origin) / 0.43, 0.5, 1.4)
	_leg_u = u
	for side in ["Left", "Right"]:
		var a := sk.find_bone(side + "UpperLeg")
		var b := sk.find_bone(side + "LowerLeg")
		var c := sk.find_bone(side + "Foot")
		if a >= 0 and b >= 0: _caps.append([a, b, (0.072 + clearance) * u])
		if b >= 0 and c >= 0: _caps.append([b, c, (0.052 + clearance) * u])
	for i in sk.get_bone_count():
		var nm := sk.get_bone_name(i)
		if not (nm.begins_with("Cloth_") and nm.ends_with("_1")): continue
		if not chain_bones.is_empty() and not chain_bones.has(nm): continue
		var tip := sk.find_bone(nm.trim_suffix("_1") + "_2")
		if tip < 0: continue
		var head_r := sk.get_bone_global_rest(i).origin
		var tip_r := sk.get_bone_global_rest(tip).origin
		_chains.append({"b1": i, "tip": tip, "len": head_r.distance_to(tip_r), "p": Vector3.ZERO, "prev": Vector3.ZERO,
			"tip_rest": tip_r, "follow": _leg_follow(sk, tip_r, _follow_params(nm)), "extra": _extra_clearance(nm) * _leg_u, "calm": _calm(nm)})
	_acc = 0.0
	_has_prev = false
	_ready_sim = not _chains.is_empty()
	var xf := sk.global_transform
	for c in _chains:
		var t := _target(sk, c)
		c.p = xf * t[1]
		c.prev = c.p


## Hips / thigh / shin weights of a hem point, the same blend the garment builder gives the cloth's leg-following
## share (tools/charart/wardrobe.py skirt_weights): the chain's resting target is where the cloth would be WITHOUT
## sway, so a stride carries the hem forward exactly as before and the spring only adds lag and swing on top.
static func _leg_follow(sk: Skeleton3D, p: Vector3, fp: Array = [0.86, 0.15, 0.34]) -> Array:
	var hips := sk.find_bone("Hips")
	var lu := sk.find_bone("LeftUpperLeg")
	var ru := sk.find_bone("RightUpperLeg")
	var ll := sk.find_bone("LeftLowerLeg")
	var rl := sk.find_bone("RightLowerLeg")
	if hips < 0 or lu < 0 or ru < 0 or ll < 0 or rl < 0: return [[maxi(hips, 0), 1.0]]
	var k := maxf(sk.get_bone_global_rest(hips).origin.y / 0.988, 0.3)
	var hz := sk.get_bone_global_rest(lu).origin.y
	var kz := sk.get_bone_global_rest(ll).origin.y
	var sm := func(x: float) -> float:
		x = clampf(x, 0.0, 1.0)
		return x * x * (3.0 - 2.0 * x)
	var leg: float = float(fp[0]) * float(sm.call((hz + 0.04 * k - p.y) / (0.24 * k)))
	if fp.size() > 3:                       # glTF -Z is the back: the back panel follows the legs less
		leg *= lerpf(1.0, float(fp[3]), float(sm.call((-p.z) / 0.06)))
	var shin: float = float(fp[2]) * float(sm.call((kz + 0.03 * k - p.y) / (0.16 * k)))
	var side: float = float(sm.call((p.x + float(fp[1]) * 0.5 * k) / (float(fp[1]) * k)))
	return [[hips, 1.0 - leg], [lu, leg * side * (1.0 - shin)], [ru, leg * (1.0 - side) * (1.0 - shin)],
		[ll, leg * side * shin], [rl, leg * (1.0 - side) * shin]]


## [head, tip, head transform] in skeleton space: head rides its parent (Hips); the tip goes where the leg-following
## cloth would put it.
func _target(sk: Skeleton3D, c: Dictionary) -> Array:
	var b: int = c.b1
	var pg := sk.get_bone_global_pose(sk.get_bone_parent(b))
	var g1 := pg * sk.get_bone_rest(b)
	var tip := Vector3.ZERO
	var rest_tip: Vector3 = c.tip_rest
	for fw in c.follow:
		var bi: int = fw[0]
		var w: float = fw[1]
		if w <= 0.0: continue
		var m := sk.get_bone_global_pose(bi) * sk.get_bone_global_rest(bi).affine_inverse()
		tip += (m * rest_tip) * w
	return [g1.origin, tip, g1]


static func _closest_on_segment(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
	return a + ab * t


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null: return
	if not _ready_sim:
		_setup(sk)
		if not _ready_sim: return
	var dt := clampf(get_process_delta_time(), 0.0, 0.1)
	_acc += dt
	var steps := int(_acc / STEP)
	if steps > MAX_STEPS:
		steps = MAX_STEPS
		_acc = 0.0
	else:
		_acc -= steps * STEP
	var xf := sk.global_transform
	var inv := xf.affine_inverse()
	var sc := xf.basis.get_scale().y
	var g := Vector3(0, -gravity * sc, 0) * STEP * STEP
	var travel := (xf.origin - _prev_origin) if _has_prev else Vector3.ZERO
	_prev_origin = xf.origin
	_has_prev = true
	var snap := travel.length() > 1.5 * sc
	var carry := travel * (1.0 - inertia)
	var caps: Array = []
	for cp in _caps:
		caps.append([xf * sk.get_bone_global_pose(cp[0]).origin, xf * sk.get_bone_global_pose(cp[1]).origin, float(cp[2]) * sc])
	var swing := 0.0
	for c in _chains:
		var t := _target(sk, c)
		var head: Vector3 = xf * (t[0] as Vector3)
		var tg: Vector3 = xf * (t[1] as Vector3)
		var p: Vector3 = c.p
		var prev: Vector3 = c.prev
		if snap or not p.is_finite():
			p = tg
			prev = tg
		else:
			p += carry
			prev += carry
		for _s in steps:
			var vel := (p - prev) * (1.0 - drag)
			prev = p
			p += vel + g
			p += (tg - p) * (1.0 - exp(-stiffness * 8.0 * STEP))
		var L: float = (tg - head).length()          # the leg-following target may stretch the chain a little
		var td := (tg - head).normalized()
		var cd := (p - head)
		cd = cd.normalized() if cd.length_squared() > 1e-12 else td
		var ang := td.angle_to(cd)
		var calm: float = float(c.calm)
		if calm < 1.0 and ang > 1e-5:
			cd = td.slerp(cd, calm).normalized()      # keep only part of the free swing (the leg push below is unchanged)
			ang = td.angle_to(cd)
		if ang > max_angle * calm: cd = td.slerp(cd, max_angle * calm / ang).normalized()
		p = head + cd * L
		for cp in caps:                      # legs push the hem out (twice: thigh then shin may hand it on)
			var q := _closest_on_segment(p, cp[0], cp[1])
			var v := p - q
			var r: float = float(cp[2]) + float(c.extra) * sc
			if v.length() < r:
				p = q + (v.normalized() if v.length_squared() > 1e-10 else td) * r
		cd = (p - head).normalized() if (p - head).length_squared() > 1e-12 else td
		# AD r98: the side-sit drape shape is baked with each chain exactly on its leg-following target (no leg push,
		# no sway); while it is on, the chains go there too, or the corrective shape lands on differently posed bones
		if side_weight > 0.0:
			cd = cd.slerp(td, clampf(side_weight * 1.5, 0.0, 1.0)).normalized()
		p = head + cd * L
		c.p = p
		c.prev = prev
		swing = maxf(swing, td.angle_to(cd))
		var g1: Transform3D = t[2]
		var rest_dir: Vector3 = (g1 * sk.get_bone_rest(c.tip)).origin - g1.origin      # where the hips alone would point it
		var rot := Quaternion(rest_dir.normalized(), cd) if rest_dir.length_squared() > 1e-12 else Quaternion(td, cd)
		sk.set_bone_global_pose(c.b1, Transform3D(Basis(rot) * g1.basis, g1.origin))
	swing_deg = rad_to_deg(swing)
	_update_sit(sk)


static func _thigh_raise(sk: Skeleton3D, side: String) -> float:
	var a := sk.find_bone(side + "UpperLeg")
	var b := sk.find_bone(side + "LowerLeg")
	if a < 0 or b < 0: return 0.0
	var rest := sk.get_bone_global_rest(b).origin - sk.get_bone_global_rest(a).origin
	var now := sk.get_bone_global_pose(b).origin - sk.get_bone_global_pose(a).origin
	var hips := sk.find_bone("Hips")
	if hips >= 0:                    # measured in the hips' frame: leaning the whole body is not a sit
		var hb := sk.get_bone_global_pose(hips).basis * sk.get_bone_global_rest(hips).basis.inverse()
		now = hb.inverse() * now
	if rest.length_squared() < 1e-10 or now.length_squared() < 1e-10: return 0.0
	return rest.angle_to(now)


var cross_weight := 0.0


## Knees above the hip joints (knees-up sit) -> 0, knees below them (cross-legged) -> 1.
static func _cross(sk: Skeleton3D) -> float:
	var h := sk.find_bone("Hips")
	var l := sk.find_bone("LeftLowerLeg")
	var r := sk.find_bone("RightLowerLeg")
	var lu := sk.find_bone("LeftUpperLeg")
	if h < 0 or l < 0 or r < 0 or lu < 0: return 0.0
	var hp := sk.get_bone_global_pose(h)
	var up := (hp.basis * sk.get_bone_global_rest(h).basis.inverse()) * Vector3.UP
	var hy := up.dot(sk.get_bone_global_pose(lu).origin)
	var ky := up.dot((sk.get_bone_global_pose(l).origin + sk.get_bone_global_pose(r).origin) * 0.5)
	var x := clampf((hy - ky) / 0.12 + 0.5, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


var side_weight := 0.0
var _model: Node = null


## The CharacterModel this skeleton belongs to (for its current action).
func _find_model() -> Node:
	if _model != null and is_instance_valid(_model): return _model
	var n: Node = get_parent()
	while n != null and not n.has_method("current_action"): n = n.get_parent()
	_model = n
	return n


## AD r97: skirt outfits sit side-saddle (hv/sit_side_*): the "sit_side" drape follows that action - full in the idle,
## following the thighs while sitting down / standing up. NPCs' cross-legged ground sit uses "sit_cross" (both thighs
## raised, knees low). The knees-up floor sit is for trousers only and has no drape.
func _update_sit(sk: Skeleton3D) -> void:
	if sit_meshes.is_empty(): return
	var m := _find_model()
	var act := String(m.call("current_action")) if m != null else ""
	var side_t := 0.0
	if act.contains("sit_side_idle"):
		side_t = 1.0
	elif act.contains("sit_side"):
		var up := maxf(_thigh_raise(sk, "Left"), _thigh_raise(sk, "Right"))
		var y := clampf((up - deg_to_rad(25.0)) / deg_to_rad(35.0), 0.0, 1.0)
		side_t = y * y * (3.0 - 2.0 * y)
	var both := minf(_thigh_raise(sk, "Left"), _thigh_raise(sk, "Right"))
	var x := clampf((both - deg_to_rad(30.0)) / deg_to_rad(22.0), 0.0, 1.0)
	var cross_t := 0.0 if side_t > 0.0 else x * x * (3.0 - 2.0 * x) * _cross(sk)
	var a := clampf(get_process_delta_time() * 8.0, 0.0, 1.0)
	side_weight = lerpf(side_weight, side_t, a)
	cross_weight = lerpf(cross_weight, cross_t, a)
	sit_weight = maxf(side_weight, cross_weight)
	for mi in sit_meshes:
		if not is_instance_valid(mi): continue
		var mm := mi as MeshInstance3D
		var i1 := mm.find_blend_shape_by_name("sit_side")
		var i2 := mm.find_blend_shape_by_name("sit_cross")
		if i1 >= 0: mm.set_blend_shape_value(i1, side_weight)
		if i2 >= 0: mm.set_blend_shape_value(i2, cross_weight)
