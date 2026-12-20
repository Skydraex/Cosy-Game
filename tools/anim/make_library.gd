extends SceneTree
## Converts tools/anim/baked/*.json (Blender bakes) into the Godot AnimationLibrary
## res://assets/custom/animations/hv_anims.res  (+ sidecar hv_anims.json).
## Run:  tools/godot.sh --headless -s res://tools/anim/make_library.gd
##   other rigs:  ... -- --src=res://tools/anim/baked_humanoid/ --out=res://assets/custom/animations/hv_anims.res
##   (rest poses + skeleton path + root/hips names come from the JSON when the bake carries them)
## Tracks are written for the KayKit skeleton exactly as CharacterModel builds it ("Rig/Skeleton3D:<bone>"),
## pose = KayKit rest * baked rest-relative basis (bone frames are identical to Blender's).

const BAKED := "res://tools/anim/baked/"
const OUT_LIB := "res://assets/custom/animations/hv_anims.res"
const OUT_META := "res://assets/custom/animations/hv_anims.json"
const SKEL_PATH := "Rig/Skeleton3D"
## Extra names other teams look up (same Animation resource).
const ALIASES := {
	"Fishing_Cast": "fish_cast", "Fishing_Idle": "fish_wait", "Fishing_Reel": "fish_reel",
	"Fishing_Land": "fish_catch", "Fishing_Show": "fish_show",
}
const POS_BONES := ["root", "hips"]

var BAKED_DIR := BAKED
var OUT_LIB_PATH := OUT_LIB
var OUT_META_PATH := OUT_META

func _init() -> void:
	var jobs: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--src="): BAKED_DIR = a.substr(6)
		elif a.begins_with("--out="):
			OUT_LIB_PATH = a.substr(6)
		elif a.begins_with("--jobs="):   # src>out,src>out,...  (one Godot run for several builds)
			for j in a.substr(7).split(","):
				jobs.append(j.split(">"))
	if jobs.is_empty():
		jobs.append([BAKED_DIR, OUT_LIB_PATH])
	for j in jobs:
		BAKED_DIR = j[0]
		OUT_LIB_PATH = j[1]
		OUT_META_PATH = OUT_LIB_PATH.get_basename() + ".json"
		_build()
	quit()

func _build() -> void:
	var inst: Node = load("res://assets/kaykit/characters/Knight.glb").instantiate()
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	var rest := {}
	for i in sk.get_bone_count():
		rest[sk.get_bone_name(i)] = sk.get_bone_rest(i)
	inst.free()

	var lib := AnimationLibrary.new()
	var meta := {}
	var files := DirAccess.get_files_at(BAKED_DIR)
	files.sort()
	var count := 0
	for f in files:
		if not f.ends_with(".json") or f.begins_with("test_"): continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BAKED_DIR + f))
		var anim := _make(d, rest)
		lib.add_animation(d.name, anim)
		var m := {"length": anim.length, "loop": d.loop, "held": d.get("held", ""),
			"replaces": d.get("replaces", ""), "notes": d.get("notes", "")}
		if d.get("impact") != null: m["impact"] = snappedf(float(d.impact), 0.001)
		var ev: Dictionary = d.get("events", {})
		if not ev.is_empty():
			var e2 := {}
			for k in ev: e2[k] = snappedf(float(ev[k]), 0.001)
			m["events"] = e2
		if d.get("speed") != null: m["speed"] = snappedf(float(d.speed), 0.01)
		meta[d.name] = m
		count += 1
	for alias in ALIASES:
		var target: String = ALIASES[alias]
		if lib.has_animation(target):
			lib.add_animation(alias, lib.get_animation(target))
			meta[alias] = {"alias_of": target}
	var err := ResourceSaver.save(lib, OUT_LIB_PATH)
	var fa := FileAccess.open(OUT_META_PATH, FileAccess.WRITE)
	fa.store_string(JSON.stringify(meta, "  ", true))
	fa.close()
	print("[anim] wrote %d clips (+%d aliases) -> %s (err %d)" % [count, ALIASES.size(), OUT_LIB_PATH, err])

func _make(d: Dictionary, rest_kk: Dictionary) -> Animation:
	var a := Animation.new()
	var rest := rest_kk
	var skel: String = d.get("skel_path", SKEL_PATH)
	var pos_bones: Array = d.get("pos_bones", POS_BONES)
	if d.get("rest") != null:
		rest = {}
		for bn in d.rest:
			var r: Array = d.rest[bn]
			var q: Array = r[1]
			rest[bn] = Transform3D(Basis(Quaternion(q[1], q[2], q[3], q[0])), Vector3(r[0][0], r[0][1], r[0][2]))
	var fps := float(d.fps)
	var n := int(d.frames)
	a.length = float(n - 1) / fps
	a.loop_mode = Animation.LOOP_LINEAR if d.loop else Animation.LOOP_NONE
	a.step = 1.0 / fps
	var bones: Dictionary = d.bones
	for bone in bones:
		if not rest.has(bone): continue
		var r: Transform3D = rest[bone]
		var rq := r.basis.get_rotation_quaternion()
		var b: Dictionary = bones[bone]
		var path := NodePath("%s:%s" % [skel, bone])
		var rt := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(rt, path)
		a.track_set_interpolation_type(rt, Animation.INTERPOLATION_LINEAR)
		a.track_set_interpolation_loop_wrap(rt, d.loop)
		var rots: Array = b.rot
		for i in n:
			var q: Array = rots[i]
			var bq := Quaternion(q[1], q[2], q[3], q[0]).normalized()
			a.rotation_track_insert_key(rt, float(i) / fps, (rq * bq).normalized())
		if bone in pos_bones:
			var pt := a.add_track(Animation.TYPE_POSITION_3D)
			a.track_set_path(pt, path)
			a.track_set_interpolation_loop_wrap(pt, d.loop)
			var locs: Array = b.get("loc", [])
			for i in n:
				var off := Vector3.ZERO
				if not locs.is_empty():
					var l: Array = locs[i]
					off = r.basis * Vector3(l[0], l[1], l[2])
				a.position_track_insert_key(pt, float(i) / fps, r.origin + off)
	return a
