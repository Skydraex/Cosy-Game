## Hearthvale hair kit: sway for the Hair<L|R|B>_1..3 chains of `<style>_spring.glb` (no class_name; preload).
##
##   const HairSpring = preload("res://assets/custom/characters/v2/kits/hair/hair_spring.gd")
##   # 1) BEFORE binding the hair mesh to the shared skeleton (mi.skeleton = ...), add / update the chain bones:
##   var bones := HairSpring.add_chains(skeleton, hair_glb_instance)
##   # 2) after binding, attach the simulator (one per character; local only - nothing to sync in co-op):
##   HairSpring.attach(skeleton, tuning, bones)   # tuning = hair_kit.json styles[i].spring_tuning
##   # swapping hair: HairSpring.detach(skeleton), then 1) + 2) again (bones are reused, rests updated)
##
## A small verlet solver in WORLD space with fixed 1/60 s steps: every chain point is pulled toward its styled place,
## keeps its segment length, has drag + gravity, and is kept out of head / neck / shoulder / chest spheres. Because the
## points live in world space, anything that moves the head or the body makes the hair lag, overshoot and settle:
## walking, running, turning, jumping, landing, tool swings. `hang` lets the lower hair keep hanging when the head or
## the spine tilts (chopping, bowing) instead of sticking out like a helmet. Cost: <= 9 bones per character.
extends SkeletonModifier3D

const STEP := 1.0 / 60.0
const MAX_STEPS := 4

var stiffness := 1.5
var drag := 0.4
var gravity := 1.0
var radius := 0.025
var max_angle := deg_to_rad(34.0)
var stiffness_scale: Array = [1.0, 0.65, 0.4]
var drag_scale: Array = [1.0, 0.8, 0.6]
var hang: Array = [0.25, 0.5, 0.7]
var inertia := 0.3
var max_out := 0.02
var max_bend := deg_to_rad(28.0)
## Bones to simulate (empty = every Hair*_N bone on the skeleton).
var chain_bones: PackedStringArray = PackedStringArray()
## Largest swing away from the styled shape in the last frame, degrees (for tests / tuning; NAN if the sim broke).
var swing_deg := 0.0

var _chains: Array = []      # [{bones, pts (world), prev (world), len (skeleton units), col_r: per joint, per collider radius}]
var _head := -1
var _head_rest_inv := Quaternion.IDENTITY
var _colliders: Array = []   # [[bone_idx, bone-local offset, radius]]
var _ready_sim := false
var _acc := 0.0
var _prev_origin := Vector3.ZERO
var _has_prev := false


## Adds the Hair* bones of a spring GLB to `skeleton` (or updates their rests when they already exist: every style
## and body build has its own chain shape). Returns the names of the bones this hair uses.
static func add_chains(skeleton: Skeleton3D, hair_root: Node) -> PackedStringArray:
	var names := PackedStringArray()
	var src: Skeleton3D = null
	if hair_root is Skeleton3D:
		src = hair_root
	else:
		for n in hair_root.find_children("*", "Skeleton3D", true, false):
			src = n
			break
	if src == null:
		return names
	for i in src.get_bone_count():
		var nm := src.get_bone_name(i)
		if not nm.begins_with("Hair"):
			continue
		var p := src.get_bone_parent(i)
		var pidx := skeleton.find_bone(src.get_bone_name(p)) if p >= 0 else -1
		if pidx < 0:
			continue
		var idx := skeleton.find_bone(nm)
		if idx < 0:
			idx = skeleton.get_bone_count()
			skeleton.add_bone(nm)
		if skeleton.get_bone_parent(idx) != pidx:
			skeleton.set_bone_parent(idx, pidx)
		skeleton.set_bone_rest(idx, src.get_bone_rest(i))
		skeleton.reset_bone_pose(idx)
		names.append(nm)
	return names


static func attach(skeleton: Skeleton3D, tuning: Dictionary = {}, bones: PackedStringArray = PackedStringArray()) -> Node:
	detach(skeleton)
	var s = load("res://assets/custom/characters/v2/kits/hair/hair_spring.gd").new()
	s.name = "HairSpring"
	s.chain_bones = bones
	s.configure(tuning)
	skeleton.add_child(s)
	return s


static func detach(skeleton: Skeleton3D) -> void:
	var old := skeleton.get_node_or_null("HairSpring")
	if old:
		skeleton.remove_child(old)
		old.queue_free()
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).begins_with("Hair"):
			skeleton.reset_bone_pose(i)


func configure(t: Dictionary) -> void:
	stiffness = float(t.get("stiffness", stiffness))
	drag = float(t.get("drag", drag))
	gravity = float(t.get("gravity", gravity))
	radius = float(t.get("radius", radius))
	max_angle = deg_to_rad(float(t.get("max_angle_deg", rad_to_deg(max_angle))))
	stiffness_scale = t.get("stiffness_scale", stiffness_scale)
	drag_scale = t.get("drag_scale", drag_scale)
	hang = t.get("hang", hang)
	inertia = clampf(float(t.get("inertia", inertia)), 0.0, 1.0)
	max_out = float(t.get("max_out", max_out))
	max_bend = deg_to_rad(float(t.get("max_bend_deg", rad_to_deg(max_bend))))
	_ready_sim = false


## Snap the hair to its styled shape (call after cutscene poses; teleports are caught automatically).
func reset() -> void:
	_ready_sim = false


static func _at(a: Array, i: int, d: float) -> float:
	return float(a[mini(i, a.size() - 1)]) if not a.is_empty() else d


func _setup(sk: Skeleton3D) -> void:
	_chains.clear()
	_colliders.clear()
	_head = sk.find_bone("Head")
	if _head < 0:
		return
	var head_rest := sk.get_bone_global_rest(_head)
	_head_rest_inv = head_rest.basis.get_rotation_quaternion().inverse()
	# --- colliders, placed in the rest pose (skeleton space, Y up) and stored bone-local so they follow the animation.
	# Sizes scale with the build (child = smaller).
	var neck := sk.find_bone("Neck")
	var neck_o: Vector3 = sk.get_bone_global_rest(neck).origin if neck >= 0 else head_rest.origin - Vector3(0, 0.08, 0)
	var u := clampf(maxf(head_rest.origin.distance_to(neck_o), 0.04) / 0.085, 0.6, 1.4)     # ~1 on the slim build
	var defs: Array = [
		["Head", head_rest.origin + Vector3(0, 0.085, 0.012) * u, 0.108 * u],     # skull
		["Head", head_rest.origin + Vector3(0, 0.02, 0.03) * u, 0.085 * u],       # jaw / cheeks
		["Head", head_rest.origin + Vector3(0, 0.055, 0.075) * u, 0.07 * u],      # face: hair never swings across it
		["Head", head_rest.origin + Vector3(0, 0.0, 0.07) * u, 0.06 * u],         # mouth / chin
		["Neck", neck_o.lerp(head_rest.origin, 0.4), 0.052 * u],
	]
	var la := sk.find_bone("LeftUpperArm")
	var ra := sk.find_bone("RightUpperArm")
	if la >= 0 and ra >= 0:
		var lo := sk.get_bone_global_rest(la).origin
		var ro := sk.get_bone_global_rest(ra).origin
		var half := lo.distance_to(ro) * 0.5
		var mid := (lo + ro) * 0.5
		var cb := "UpperChest" if sk.find_bone("UpperChest") >= 0 else "Chest"
		defs.append(["LeftUpperArm", lo, half * 0.42])
		defs.append(["RightUpperArm", ro, half * 0.42])
		defs.append([cb, mid.lerp(lo, 0.5) - Vector3(0, half * 0.12, 0), half * 0.5])     # shoulder slopes
		defs.append([cb, mid.lerp(ro, 0.5) - Vector3(0, half * 0.12, 0), half * 0.5])
		defs.append([cb, mid - Vector3(0, half * 0.58, 0), half * 0.62])                   # chest / upper back
	for d in defs:
		var b := sk.find_bone(d[0])
		if b >= 0:
			_colliders.append([b, sk.get_bone_global_rest(b).affine_inverse() * (d[1] as Vector3), float(d[2])])
	# --- chains
	var by_chain := {}
	for i in sk.get_bone_count():
		var nm := sk.get_bone_name(i)
		if not nm.begins_with("Hair") or not nm.contains("_"):
			continue
		if not chain_bones.is_empty() and not chain_bones.has(nm):
			continue
		var key := nm.get_slice("_", 0)
		if not by_chain.has(key):
			by_chain[key] = []
		by_chain[key].append(i)
	var xf := sk.global_transform
	for key in by_chain:
		var bones: Array = by_chain[key]
		bones.sort_custom(func(a, b): return sk.get_bone_name(a) < sk.get_bone_name(b))
		# rest joints (skeleton space): collider radii are shrunk so the styled shape itself never collides
		var rest: Array = []
		for b in bones:
			rest.append(sk.get_bone_global_rest(b).origin)
		rest.append(_tail(rest))
		var c := {"bones": bones, "pts": [], "prev": [], "len": [], "col_r": []}
		for j in rest.size():
			var rr: Array = []
			for col in _colliders:
				var cc: Vector3 = sk.get_bone_global_rest(col[0]) * (col[1] as Vector3)
				rr.append(minf(float(col[2]) + radius, (rest[j] as Vector3).distance_to(cc) - 0.003))
			c.col_r.append(rr)
			if j > 0:
				c.len.append((rest[j] as Vector3).distance_to(rest[j - 1]))
		var tg := _targets(sk, bones, c.len)
		for p in tg:
			c.pts.append(xf * (p as Vector3))
			c.prev.append(xf * (p as Vector3))
		_chains.append(c)
	_acc = 0.0
	_has_prev = false
	_ready_sim = true


static func _tail(joints: Array) -> Vector3:
	var n := joints.size()
	if n >= 2:
		return joints[n - 1] + (joints[n - 1] - joints[n - 2])
	return joints[0] + Vector3(0, -0.1, 0)


## Pose of a chain bone as if it followed its parent rigidly (skeleton space), ignoring our own overrides.
func _follow_global(sk: Skeleton3D, b: int) -> Transform3D:
	var p := sk.get_bone_parent(b)
	var pg := Transform3D.IDENTITY
	if p >= 0:
		pg = _follow_global(sk, p) if sk.get_bone_name(p).begins_with("Hair") else sk.get_bone_global_pose(p)
	return pg * sk.get_bone_rest(b)


## Target joints (skeleton space), joints 0..n. Joint 0 rides the head. Each segment direction is blended between
## "follows the head rigidly" and "hangs as styled, only turning with the head's yaw" by the per-bone `hang`.
func _targets(sk: Skeleton3D, bones: Array, lens: Array) -> Array:
	var follow: Array = []
	for b in bones:
		follow.append(_follow_global(sk, b).origin)
	follow.append(_tail(follow))
	var hq := sk.get_bone_global_pose(_head).basis.get_rotation_quaternion() * _head_rest_inv   # head rotation vs rest
	var yaw := Quaternion(0.0, hq.y, 0.0, hq.w)
	yaw = yaw.normalized() if yaw.length_squared() > 1e-8 else Quaternion.IDENTITY
	var undo := yaw * hq.inverse()            # takes a head-following direction back to "upright, yaw only"
	var out: Array = [follow[0]]
	for j in range(1, follow.size()):
		var d: Vector3 = (follow[j] - follow[j - 1])
		var L: float = lens[j - 1] if j - 1 < lens.size() else d.length()
		if d.length_squared() < 1e-12:
			out.append(out[j - 1])
			continue
		d = d.normalized()
		var h := clampf(_at(hang, j - 1, 0.0), 0.0, 1.0)
		if h > 0.0:
			d = d.slerp((undo * d).normalized(), h)
		out.append(out[j - 1] + d * L)
	return out


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if not _ready_sim:
		_setup(sk)
		if not _ready_sim:
			return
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
	var head_o := sk.get_bone_global_pose(_head).origin
	var cols: Array = []
	for c in _colliders:
		cols.append(xf * (sk.get_bone_global_pose(c[0]) * (c[1] as Vector3)))
	# The body's travel (model origin): the hair only feels `inertia` of it, otherwise a steady run would pin it to
	# the angle cap. Vertical travel (jump / land) counts double. Turns and bone animation are always felt fully.
	var travel := (xf.origin - _prev_origin) if _has_prev else Vector3.ZERO
	_prev_origin = xf.origin
	_has_prev = true
	var snap := travel.length() > 1.5 * sc                  # teleport / respawn: no whip
	var carry := Vector3(travel.x * (1.0 - inertia), travel.y * (1.0 - minf(1.0, inertia * 2.0)), travel.z * (1.0 - inertia))
	var swing := 0.0
	for c in _chains:
		var bones: Array = c.bones
		var tg_s: Array = _targets(sk, bones, c.len)       # skeleton space
		var n := tg_s.size()
		var tg: Array = []
		for p in tg_s:
			tg.append(xf * (p as Vector3))
		var pts: Array = c.pts
		var prev: Array = c.prev
		if snap:
			for j in n:
				pts[j] = tg[j]
				prev[j] = tg[j]
		else:
			for j in range(1, n):
				pts[j] += carry
				prev[j] += carry
		pts[0] = tg[0]
		prev[0] = tg[0]
		for _s in steps:
			for j in range(1, n):
				var k_s := stiffness * _at(stiffness_scale, j - 1, 1.0)
				var k_d := clampf(drag * _at(drag_scale, j - 1, 1.0), 0.0, 0.95)
				var q: Vector3 = pts[j]
				var vel: Vector3 = (q - prev[j]) * (1.0 - k_d)
				prev[j] = q
				q += vel + g
				q += (tg[j] - q) * (1.0 - exp(-k_s * 8.0 * STEP))
				pts[j] = q
		# constraints (every frame, also when no step ran)
		var prev_rot := Quaternion.IDENTITY
		for j in range(1, n):
			var a: Vector3 = pts[j - 1]
			var L: float = c.len[j - 1] * sc
			var p: Vector3 = pts[j]
			var td: Vector3 = (tg[j] - tg[j - 1]).normalized()
			var cd := p - a
			cd = cd.normalized() if cd.length_squared() > 1e-12 else td
			var ang := td.angle_to(cd)
			if ang > max_angle:
				cd = td.slerp(cd, max_angle / ang).normalized()
			p = a + cd * L
			# cap the outward flare (far side of a turn): distance from the head's vertical axis vs the styled one
			var ps := inv * p
			var ts: Vector3 = tg_s[j]
			var rp := Vector2(ps.x - head_o.x, ps.z - head_o.z)
			var lim := Vector2(ts.x - head_o.x, ts.z - head_o.z).length() + max_out * j
			if rp.length() > lim and rp.length() > 1e-5:
				rp = rp.normalized() * (lim + (rp.length() - lim) * 0.25)
				p = xf * Vector3(head_o.x + rp.x, ps.y, head_o.z + rp.y)
			# colliders
			var rr: Array = c.col_r[j]
			for ci in cols.size():
				var r: float = rr[ci] * sc
				if r <= 0.0:
					continue
				var v: Vector3 = p - cols[ci]
				var vl := v.length()
				if vl < r and vl > 1e-6:
					p = cols[ci] + v * (r / vl)
			cd = p - a
			if cd.length_squared() > 1e-12:
				cd = cd.normalized()
				# a collider may bend a segment past max_angle, but never fold the hair right over
				var ang2 := td.angle_to(cd)
				if ang2 > max_angle * 1.5:
					cd = td.slerp(cd, max_angle * 1.5 / ang2).normalized()
				# no kinks: a segment may only bend max_bend away from where the segment above it points
				var expect: Vector3 = (prev_rot * td).normalized()
				var bend := expect.angle_to(cd)
				if bend > max_bend:
					cd = expect.slerp(cd, max_bend / bend).normalized()
				prev_rot = Quaternion(td, cd)
				p = a + cd * L
			if not p.is_finite():
				p = tg[j]
				prev[j] = p
				swing = NAN
			elif not is_nan(swing):
				swing = maxf(swing, td.angle_to((p - a).normalized()))
			pts[j] = p
		# write the bones: each one rotates from its head-following direction to the simulated one
		for i in bones.size():
			var b: int = bones[i]
			var fol := _follow_global(sk, b)
			var fd: Vector3
			if i + 1 < bones.size():
				fd = _follow_global(sk, bones[i + 1]).origin - fol.origin
			elif i > 0:
				fd = fol.origin - _follow_global(sk, bones[i - 1]).origin     # last bone continues the previous segment
			else:
				fd = Vector3(0, -0.1, 0)
			var a_s: Vector3 = inv * pts[i]
			var sd: Vector3 = (inv * pts[i + 1]) - a_s
			if fd.length_squared() < 1e-12 or sd.length_squared() < 1e-12:
				continue
			var rot := Quaternion(fd.normalized(), sd.normalized())
			sk.set_bone_global_pose(b, Transform3D(Basis(rot) * fol.basis, a_s))
	swing_deg = rad_to_deg(swing)
