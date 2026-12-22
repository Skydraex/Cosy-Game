extends RefCounted
## Build retarget (wardrobe, owner playtest P2 "sturdy waist warped into itself").
## No class_name on purpose - preload it:  const BuildRetarget := preload("res://assets/custom/characters/v2/build_retarget.gd")
##
## The v2 body builds do not share bone ROLLS: e.g. Chest and Neck rest rotations are turned 180 degrees about the bone on
## sturdy / elder / child compared with slim. The base clips (KayKit retarget, Idle / Walking / Running / Jump ...) hold
## LOCAL rotations baked for slim, so on any other build the chest section was turned back to front between waist and
## neck: the pinched "X" waist. convert() re-expresses a slim clip for another build so that every bone gets the same
## WORLD-space rotation away from its own rest pose as on slim:
##     C(b)   = global_rest_slim(b)^-1 * global_rest_build(b)          (rotation only, constant per bone)
##     q_build = C(parent)^-1 * q_slim * C(b)
## Position tracks other than Hips are dropped (they carry slim's bone lengths); Hips keeps its track (motion_scale).

static var _cache: Dictionary = {}       # "<lib instance id>|<build>" -> AnimationLibrary

## rest dictionaries: bone name -> [parent name, rest Transform3D]   (CharacterModel._build_rest)
static func convert(lib: AnimationLibrary, rest_slim: Dictionary, rest_build: Dictionary, build: String) -> AnimationLibrary:
	if lib == null or build == "slim" or rest_slim.is_empty() or rest_build.is_empty(): return lib
	var ck: String = "%d|%s" % [lib.get_instance_id(), build]
	if _cache.has(ck): return _cache[ck]
	var corr: Dictionary = corrections(rest_slim, rest_build)
	var out: AnimationLibrary = AnimationLibrary.new()
	for n in lib.get_animation_list():
		var a: Animation = (lib.get_animation(n) as Animation).duplicate(true)
		convert_clip(a, corr, rest_build)
		out.add_animation(n, a)
	_cache[ck] = out
	return out

static func _global_basis(rest: Dictionary, bone: String) -> Basis:
	var b: Basis = Basis.IDENTITY
	var cur: String = bone
	var guard: int = 0
	while cur != "" and rest.has(cur) and guard < 64:
		var e: Array = rest[cur]
		var t: Transform3D = e[1]
		b = t.basis.orthonormalized() * b
		cur = String(e[0])
		guard += 1
	return b

## bone -> Quaternion C(b)
static func corrections(rest_slim: Dictionary, rest_build: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for bone in rest_build:
		var bn: String = String(bone)
		if not rest_slim.has(bn): continue
		var gs: Basis = _global_basis(rest_slim, bn)
		var gb: Basis = _global_basis(rest_build, bn)
		out[bn] = (gs.inverse() * gb).get_rotation_quaternion()
	return out

static func convert_clip(a: Animation, corr: Dictionary, rest_build: Dictionary) -> void:
	if a == null or a.has_meta("hv_build_retarget"): return
	a.set_meta("hv_build_retarget", true)
	var drop: Array = []
	for ti in a.get_track_count():
		var path: String = String(a.track_get_path(ti))
		var bone: String = path.get_slice(":", 1)
		var tt: int = a.track_get_type(ti)
		if bone == "" or not rest_build.has(bone): continue
		if a.track_is_compressed(ti): continue
		if tt == Animation.TYPE_ROTATION_3D:
			if not corr.has(bone): continue
			var cb: Quaternion = corr[bone]
			var parent: String = String((rest_build[bone] as Array)[0])
			var cpi: Quaternion = Quaternion.IDENTITY
			if parent != "" and corr.has(parent): cpi = (corr[parent] as Quaternion).inverse()
			for ki in a.track_get_key_count(ti):
				var q: Quaternion = a.track_get_key_value(ti, ki)
				a.track_set_key_value(ti, ki, (cpi * q * cb).normalized())
		elif tt == Animation.TYPE_POSITION_3D and bone != "Hips" and bone != "Root":
			drop.append(ti)
		elif tt == Animation.TYPE_SCALE_3D:
			drop.append(ti)
	drop.reverse()
	for ti in drop: a.remove_track(ti)

## Largest angle (degrees) between the build's rest and slim's rest per bone, for reports/tests.
static func worst_roll(rest_slim: Dictionary, rest_build: Dictionary) -> Dictionary:
	var worst: float = 0.0
	var who: String = ""
	for bone in rest_build:
		var bn: String = String(bone)
		if not rest_slim.has(bn): continue
		var a: Quaternion = ((rest_slim[bn] as Array)[1] as Transform3D).basis.get_rotation_quaternion()
		var b: Quaternion = ((rest_build[bn] as Array)[1] as Transform3D).basis.get_rotation_quaternion()
		var ang: float = rad_to_deg(a.angle_to(b))
		if ang > worst:
			worst = ang
			who = bn
	return {"bone": who, "deg": worst}
