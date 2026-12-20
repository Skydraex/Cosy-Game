extends SceneTree
## Bakes the 76 KayKit clips onto the v2 humanoid rig (Charart, SkeletonProfileHumanoid names, T-pose).
##   tools/godot.sh --headless -s res://src/player/retarget/bake_kaykit_v2.gd
## Method: global-rotation delta retarget. Both rigs rest in a T-pose, so for every mapped bone
##   target_global = source_global * source_rest_global^-1 * target_rest_global
## Unmapped target bones (UpperChest, Neck, shoulders, fingers, eyes, jaw) keep their rest relative to the parent;
## fingers get a relaxed curl (KayKit has no fingers) so held tools sit in a loose fist. The hips position is the
## source offset from rest scaled by the hip-height ratio. Output: AnimationLibrary with "Rig/Skeleton3D:<Bone>" tracks.

const SRC := "res://assets/kaykit/characters/Knight.glb"
const DST := "res://assets/custom/characters/v2/body/slim.glb"
const MAP := "res://src/player/retarget/kaykit_bonemap.tres"
const OUT := "res://src/player/retarget/kaykit_v2.res"
const FPS := 30.0
const FINGER_CURL := 32.0     # degrees per finger joint
const THUMB_CURL := 14.0
## KayKit's chibi torso is wide, so its idle arms stand far out; on adult proportions we lower the whole arm chain
## by this much in the rest frame (applied to UpperArm, LowerArm and Hand so the elbow doesn't kink).
const ARM_ADDUCT := 22.0

func _init() -> void:
	var src_scene: Node = load(SRC).instantiate()
	var dst_scene: Node = load(DST).instantiate()
	var S: Skeleton3D = src_scene.find_children("*", "Skeleton3D", true, false)[0]
	var T: Skeleton3D = dst_scene.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = src_scene.get_node("AnimationPlayer")
	var bm: BoneMap = load(MAP)
	var map := {}   # target bone idx -> source bone idx
	for i in T.get_bone_count():
		var sn := String(bm.get_skeleton_bone_name(T.get_bone_name(i)))
		if sn != "" and S.find_bone(sn) >= 0:
			map[i] = S.find_bone(sn)
	var t_hips := T.find_bone("Hips")
	var s_hips: int = map.get(t_hips, -1)
	var ratio := T.get_bone_global_rest(t_hips).origin.y / maxf(S.get_bone_global_rest(s_hips).origin.y, 0.001)
	print("[bake] mapped ", map.size(), " bones, hip ratio ", ratio)

	# target rest data + finger curls (local rotation used for unmapped bones)
	var t_rest_g: Array = []
	var t_local: Array = []
	for i in T.get_bone_count():
		t_rest_g.append(T.get_bone_global_rest(i).basis.orthonormalized())
	for i in T.get_bone_count():
		var lr: Basis = T.get_bone_rest(i).basis.orthonormalized()
		var n := T.get_bone_name(i)
		var curl := 0.0
		if ("Index" in n or "Middle" in n or "Ring" in n or "Little" in n): curl = FINGER_CURL
		elif "Thumb" in n and not "Metacarpal" in n: curl = THUMB_CURL
		if curl != 0.0:
			var sgn := -1.0 if n.begins_with("Left") else 1.0
			var rz := Basis(Vector3(0, 0, 1), deg_to_rad(curl) * sgn)
			lr = lr * (t_rest_g[i].inverse() * rz * t_rest_g[i])
		t_local.append(lr.orthonormalized())
	var corr := {}
	for side in ["Left", "Right"]:
		var c := Basis(Vector3(0, 0, 1), deg_to_rad(ARM_ADDUCT) * (-1.0 if side == "Left" else 1.0))
		for b in ["UpperArm", "LowerArm", "Hand"]:
			var bi := T.find_bone(side + b)
			if bi >= 0: corr[bi] = c
	var s_rest_g: Array = []
	for i in S.get_bone_count():
		s_rest_g.append(S.get_bone_global_rest(i).basis.orthonormalized())

	var lib := AnimationLibrary.new()
	var src_lib: AnimationLibrary = ap.get_animation_library("")
	for clip in src_lib.get_animation_list():
		var a: Animation = src_lib.get_animation(clip)
		var out := Animation.new()
		out.length = a.length
		out.loop_mode = Animation.LOOP_NONE
		var tracks := {}
		for i in T.get_bone_count():
			var tr := out.add_track(Animation.TYPE_ROTATION_3D)
			out.track_set_path(tr, NodePath("Rig/Skeleton3D:" + T.get_bone_name(i)))
			tracks[i] = tr
		var hips_tr := out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(hips_tr, NodePath("Rig/Skeleton3D:Hips"))
		var frames := int(ceil(a.length * FPS))
		for f in frames + 1:
			var t := minf(f / FPS, a.length)
			var sgp := _source_globals(S, a, t)
			var g: Array = []
			g.resize(T.get_bone_count())
			for i in T.get_bone_count():
				var p := T.get_bone_parent(i)
				var pg: Basis = g[p] if p >= 0 else Basis.IDENTITY
				var gb: Basis
				if map.has(i):
					var si: int = map[i]
					var sg: Basis = (sgp[si] as Transform3D).basis.orthonormalized()
					gb = (sg * s_rest_g[si].inverse() * (corr.get(i, Basis.IDENTITY) as Basis) * t_rest_g[i]).orthonormalized()
				else:
					gb = (pg * t_local[i]).orthonormalized()
				g[i] = gb
				var local := (pg.inverse() * gb).orthonormalized()
				out.rotation_track_insert_key(tracks[i], t, local.get_rotation_quaternion())
			# hips position (parent frame = Root at rest)
			var s_off: Vector3 = (sgp[s_hips] as Transform3D).origin - S.get_bone_global_rest(s_hips).origin
			var hips_g := T.get_bone_global_rest(t_hips).origin + s_off * ratio
			var root_g := T.get_bone_global_rest(T.get_bone_parent(t_hips)) if T.get_bone_parent(t_hips) >= 0 else Transform3D.IDENTITY
			out.position_track_insert_key(hips_tr, t, root_g.affine_inverse() * hips_g)
		# drop constant tracks to keep the file small (but keep every deform bone keyed once)
		lib.add_animation(clip, out)
	var err := ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("[bake] saved ", OUT, " clips=", lib.get_animation_list().size(), " err=", err)
	src_scene.free()
	dst_scene.free()
	quit()

## Source skeleton global bone transforms at time t (manual FK: the skeleton isn't in a tree here).
func _source_globals(S: Skeleton3D, a: Animation, t: float) -> Array:
	var pos := {}
	var rot := {}
	var scl := {}
	for tr in a.get_track_count():
		var b := S.find_bone(String(a.track_get_path(tr)).get_slice(":", 1))
		if b < 0: continue
		match a.track_get_type(tr):
			Animation.TYPE_POSITION_3D: pos[b] = a.position_track_interpolate(tr, t)
			Animation.TYPE_ROTATION_3D: rot[b] = a.rotation_track_interpolate(tr, t)
			Animation.TYPE_SCALE_3D: scl[b] = a.scale_track_interpolate(tr, t)
	var g: Array = []
	g.resize(S.get_bone_count())
	for i in S.get_bone_count():
		var rest := S.get_bone_rest(i)
		var basis: Basis = Basis(rot[i]) if rot.has(i) else rest.basis
		if scl.has(i): basis = basis.scaled(scl[i])
		var lt := Transform3D(basis, pos.get(i, rest.origin))
		var p := S.get_bone_parent(i)
		g[i] = (g[p] * lt) if p >= 0 else lt
	return g
