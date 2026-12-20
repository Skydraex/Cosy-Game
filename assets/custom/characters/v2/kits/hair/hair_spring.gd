## Hearthvale hair kit: lightweight verlet spring for the HairL/R/B_1..3 chains of `<style>_spring.glb` (no class_name; preload).
##
##   const HairSpring = preload("res://assets/custom/characters/v2/kits/hair/hair_spring.gd")
##   # 1) BEFORE binding the hair mesh to the shared skeleton (mi.skeleton = ...), add the chain bones:
##   HairSpring.add_chains(skeleton, hair_glb_instance)
##   # 2) after binding, attach the simulator (one per character, local only - nothing to sync in co-op):
##   HairSpring.attach(skeleton, tuning)       # tuning = hair_kit.json styles[i].spring_tuning
##
## Each chain point follows its animated (rest-relative-to-Head) target with a soft spring, keeps its segment length,
## gets gravity + drag, is clamped to max_angle_deg from the target direction and pushed out of head/shoulder spheres.
## Reacts to anything that moves the Head/body (walk, run, turn, jump, tool swings) with overshoot that settles.
extends SkeletonModifier3D

var stiffness := 1.5
var drag := 0.42
var gravity := 1.0
var radius := 0.025
var max_angle := deg_to_rad(32.0)
var stiffness_scale: Array = [1.0, 0.7, 0.45]
var drag_scale: Array = [1.0, 0.85, 0.7]

var _chains: Array = []      # [{bones: PackedInt32Array, pts: Array[Vector3], prev: Array[Vector3], rest_len: Array[float]}]
var _head := -1
var _colliders: Array = []   # [[bone_idx, local_offset: Vector3, radius: float]]
var _ready_sim := false


static func add_chains(skeleton: Skeleton3D, hair_root: Node) -> int:
	var src: Skeleton3D = null
	for n in hair_root.find_children("*", "Skeleton3D", true, false):
		src = n
		break
	if src == null:
		return 0
	var added := 0
	for i in src.get_bone_count():
		var nm := src.get_bone_name(i)
		if not nm.begins_with("Hair") or skeleton.find_bone(nm) >= 0:
			continue
		var p := src.get_bone_parent(i)
		var pidx := skeleton.find_bone(src.get_bone_name(p)) if p >= 0 else -1
		var idx := skeleton.get_bone_count()
		skeleton.add_bone(nm)
		skeleton.set_bone_parent(idx, pidx)
		skeleton.set_bone_rest(idx, src.get_bone_rest(i))
		skeleton.reset_bone_pose(idx)
		added += 1
	return added


static func attach(skeleton: Skeleton3D, tuning: Dictionary = {}) -> Node:
	var s = load("res://assets/custom/characters/v2/kits/hair/hair_spring.gd").new()
	s.name = "HairSpring"
	s.configure(tuning)
	skeleton.add_child(s)
	return s


func configure(t: Dictionary) -> void:
	stiffness = float(t.get("stiffness", stiffness))
	drag = float(t.get("drag", drag))
	gravity = float(t.get("gravity", gravity))
	radius = float(t.get("radius", radius))
	max_angle = deg_to_rad(float(t.get("max_angle_deg", rad_to_deg(max_angle))))
	stiffness_scale = t.get("stiffness_scale", stiffness_scale)
	drag_scale = t.get("drag_scale", drag_scale)
	_ready_sim = false


func _setup(sk: Skeleton3D) -> void:
	_chains.clear()
	_colliders.clear()
	_head = sk.find_bone("Head")
	var by_chain := {}
	for i in sk.get_bone_count():
		var nm := sk.get_bone_name(i)
		if nm.begins_with("Hair") and nm.contains("_"):
			var key := nm.get_slice("_", 0)
			if not by_chain.has(key):
				by_chain[key] = []
			by_chain[key].append(i)
	for key in by_chain:
		var bones: Array = by_chain[key]
		bones.sort_custom(func(a, b): return sk.get_bone_name(a) < sk.get_bone_name(b))
		var c := {"bones": bones, "pts": [], "prev": [], "rest_len": []}
		var tg := _targets(sk, bones)
		for p in tg:
			c.pts.append(p)
			c.prev.append(p)
		for j in range(1, tg.size()):
			c.rest_len.append(tg[j].distance_to(tg[j - 1]))
		_chains.append(c)
	# simple sphere colliders: skull + shoulders + upper chest (bone-local offsets, metres)
	for spec in [["Head", Vector3(0, 0.09, 0.01), 0.115], ["LeftUpperArm", Vector3.ZERO, 0.06],
			["RightUpperArm", Vector3.ZERO, 0.06], ["UpperChest", Vector3(0, 0.05, -0.03), 0.12],
			["Neck", Vector3.ZERO, 0.055]]:
		var b := sk.find_bone(spec[0])
		if b >= 0:
			_colliders.append([b, spec[1], spec[2]])
	_ready_sim = true


## Animated joint targets (global, skeleton space) for a chain: joints 0..n (tail of the last bone extrapolated).
func _targets(sk: Skeleton3D, bones: Array) -> Array:
	var out: Array = []
	for b in bones:
		out.append(_animated_global(sk, b).origin)
	var n := out.size()
	if n >= 2:
		out.append(out[n - 1] + (out[n - 1] - out[n - 2]))
	elif n == 1:
		out.append(out[0] + Vector3(0, -0.1, 0))
	return out


## Global pose of a chain bone as if it followed its parent rigidly (rest-relative), ignoring our own overrides.
func _animated_global(sk: Skeleton3D, b: int) -> Transform3D:
	var p := sk.get_bone_parent(b)
	var pg: Transform3D = Transform3D.IDENTITY
	if p >= 0:
		pg = _animated_global(sk, p) if sk.get_bone_name(p).begins_with("Hair") else sk.get_bone_global_pose(p)
	return pg * sk.get_bone_rest(b)


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if not _ready_sim:
		_setup(sk)
	var dt := clampf(get_process_delta_time(), 1.0 / 240.0, 1.0 / 20.0)
	var f60 := dt * 60.0
	var to_local := sk.global_transform.affine_inverse()
	var g := to_local.basis * Vector3(0, -gravity, 0)
	var cols: Array = []
	for c in _colliders:
		cols.append([sk.get_bone_global_pose(c[0]) * c[1], c[2]])
	for c in _chains:
		var bones: Array = c.bones
		var tg := _targets(sk, bones)
		var pts: Array = c.pts
		var prev: Array = c.prev
		pts[0] = tg[0]
		prev[0] = tg[0]
		for j in range(1, pts.size()):
			var si := mini(j - 1, stiffness_scale.size() - 1)
			var k_s := stiffness * float(stiffness_scale[si])
			var k_d := drag * float(drag_scale[mini(j - 1, drag_scale.size() - 1)])
			var p: Vector3 = pts[j]
			var vel: Vector3 = (p - prev[j]) * pow(1.0 - clampf(k_d, 0.0, 0.95), f60)
			prev[j] = p
			p += vel + g * dt * dt
			p = p.lerp(tg[j], 1.0 - exp(-k_s * 8.0 * dt))
			# keep segment length
			var a: Vector3 = pts[j - 1]
			var d := p - a
			var L: float = c.rest_len[j - 1]
			if d.length() > 1e-6:
				p = a + d.normalized() * L
			# clamp angle to the animated direction
			var td: Vector3 = (tg[j] - tg[j - 1]).normalized()
			var cd := (p - a).normalized()
			var ang := td.angle_to(cd)
			if ang > max_angle and ang > 1e-4:
				p = a + td.slerp(cd, max_angle / ang).normalized() * L
			# colliders
			for col in cols:
				var cc: Vector3 = col[0]
				var r: float = col[1] + radius
				var v := p - cc
				if v.length() < r and v.length() > 1e-6:
					p = cc + v.normalized() * r
			pts[j] = p
		# write bone global poses: rotate each bone so its rest direction points at the simulated next joint
		for i in bones.size():
			var b: int = bones[i]
			var anim := _animated_global(sk, b)
			var rest_dir: Vector3 = (tg[i + 1] - tg[i])
			var sim_dir: Vector3 = (pts[i + 1] - pts[i])
			if rest_dir.length() < 1e-6 or sim_dir.length() < 1e-6:
				continue
			var q := Quaternion(rest_dir.normalized(), sim_dir.normalized())
			var t := Transform3D(Basis(q) * anim.basis, pts[i])
			sk.set_bone_global_pose(b, t)
	swing_deg = rad_to_deg(swing)
