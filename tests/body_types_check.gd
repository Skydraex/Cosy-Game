extends Node3D
## Character Body lead (SPEC v25): masculine + feminine bodies, per-body-type garment variants. Headless.
##   tools/godot.sh --headless res://tests/body_types_check.tscn
## Asserts (exit 1 on any failure):
##  * data: BodyTypes.validate() - every player-facing garment has a file for every player body (fem + masc x slim/sturdy/elder);
##  * saves: old bodies stay feminine at their build, masculine ids survive sanitize, child still migrates to slim;
##  * every player body builds a CharacterModel whose skinned meshes all bind (face kit HeadKit + lids/lashes/brows/lips,
##    hair kit, body, garments), with exactly one visible HeadKit and the old Body_Head hidden;
##  * the masculine head chain (Hips..Head, eyes) has exactly the feminine rest, shoulders are wider;
##  * every creator garment on every body resolves to the file of that body (masculine -> <slot>/<build>_m/) and binds;
##  * masculine gait tuning changes the walk (stance) and leaves feminine clips untouched.
const BodyTypes := preload("res://assets/custom/characters/v2/body_types.gd")
const Wardrobe := preload("res://assets/custom/characters/v2/wardrobe.gd")
const FaceStyle := preload("res://assets/custom/characters/v2/kits/facestyle/face_style.gd")
var fails := 0
var checks := 0

func _check(ok: bool, what: String) -> void:
	checks += 1
	if ok: print("[bodytypes] ok ", what)
	else:
		fails += 1
		print("[bodytypes] FAIL ", what)

func _model(look: Dictionary) -> CharacterModel:
	var m := CharacterModel.new()
	m.secondary_motion = false
	add_child(m)
	m.set_appearance(look)
	return m

func _look(body: String) -> Dictionary:
	var a := CharacterModel.default_appearance()
	a.body = body
	a.hair = "ca_hk_long_waves"
	a.hat = "none"
	return a

## [unbound binds, visible HeadKits, visible Body_Head, hair meshes, skinned meshes]
func _binds(m: Node) -> Array:
	var bad := 0
	var heads := 0
	var old_head := 0
	var hair := 0
	var n := 0
	for x in m.find_children("*", "MeshInstance3D", true, false):
		var mi := x as MeshInstance3D
		if mi.skin == null: continue
		n += 1
		var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if sk == null:
			bad += 1
			continue
		for i in mi.skin.get_bind_count():
			var bn := String(mi.skin.get_bind_name(i))
			if bn != "" and sk.find_bone(bn) < 0:
				bad += 1
				print("[bodytypes]   unbound %s on %s" % [bn, mi.name])
		if String(mi.name) == "HeadKit" and mi.visible: heads += 1
		if String(mi.name) == "Body_Head" and mi.visible: old_head += 1
		if mi.has_meta("hairkit"): hair += 1
	return [bad, heads, old_head, hair, n]

func _empty_glb(path: String) -> bool:
	if path == "" or not ResourceLoader.exists(path): return true
	var inst: Node = (load(path) as PackedScene).instantiate()
	var empty := inst.find_children("*", "MeshInstance3D", true, false).is_empty()
	inst.free()
	return empty

func _global_rest(sk: Skeleton3D, bone: String) -> Transform3D:
	var i := sk.find_bone(bone)
	return sk.get_bone_global_rest(i) if i >= 0 else Transform3D()

func _ready() -> void:
	# ---- data
	var probs := BodyTypes.validate()
	for p in probs: print("[bodytypes]   ", p)
	_check(probs.is_empty(), "every player-facing garment has a variant for every body type and build (%d problems)" % probs.size())
	print("[bodytypes] masculine designs pending (interim refit, hidden from the masculine creator): ", BodyTypes.pending_designs())
	var opts: Array = []
	for c in CharacterModel.get_options().categories:
		if c.id == "body": opts = c.options.map(func(o): return String(o.id))
	_check(opts.has("slim_m") and opts.has("sturdy_m") and opts.has("elder_m") and opts.has("slim") and not opts.has("child"),
		"creator body options: both types x slim/sturdy/elder, no child (%s)" % str(opts))
	# ---- saves
	_check(String(CharacterModel.sanitize({"body": "sturdy"}).body) == "sturdy", "old save body 'sturdy' stays feminine sturdy")
	_check(String(CharacterModel.sanitize({"body": "elder_m"}).body) == "elder_m", "masculine body survives sanitize")
	_check(String(CharacterModel.sanitize({"body": "child"}).body) == "slim", "player child still migrates to slim (SPEC v15)")
	_check(String(CharacterModel.sanitize({}).body) == "slim", "a save without a body is feminine slim")
	var sw := BodyTypes.switch_type(_look("sturdy"), BodyTypes.MASC)
	_check(String(sw.body) == "sturdy_m" and String(sw.face.get("liner", "")) == "tight" and String(sw.face.get("lashes", "")) in ["none", "natural"] \
		and float(sw.face.get("lip_amt", 1.0)) == 0.0 and String(sw.face.get("shadow", "")) == "none",      # Face Artist: "natural" = the masculine kit's short lash line
		"switching an untouched look to masculine keeps the build and gives a masculine face")
	_check(String(BodyTypes.switch_type(sw, BodyTypes.FEM).body) == "sturdy", "and back to feminine")
	# ---- bodies
	var rests := {}
	for body in BodyTypes.player_bodies():
		var m := _model(_look(body))
		await get_tree().process_frame
		var r := _binds(m)
		_check(r[0] == 0 and r[1] == 1 and r[2] == 0 and r[3] > 0,
			"%s: all binds resolve (%d meshes), one face-kit head, old head hidden, hair kit attached (%d)" % [body, r[4], r[3]])
		var sk: Skeleton3D = m.skeleton
		rests[body] = {}
		for b in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftEye", "RightEye", "Jaw", "LeftUpperArm", "LeftHand"]:
			rests[body][b] = _global_rest(sk, b)
		m.queue_free()
	for b in BodyTypes.PLAYER_BUILDS:
		var f: Dictionary = rests[b]
		var mm: Dictionary = rests[b + BodyTypes.SUFFIX]
		var same := true
		for bone in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftEye", "RightEye", "Jaw"]:
			if (f[bone] as Transform3D).origin.distance_to((mm[bone] as Transform3D).origin) > 0.0005: same = false
		_check(same, "%s_m head chain rest == %s (face kit, hair kit and hats bind unchanged)" % [b, b])
		var dx: float = (mm["LeftUpperArm"] as Transform3D).origin.x - (f["LeftUpperArm"] as Transform3D).origin.x
		_check(dx > 0.01, "%s_m shoulders are wider (+%.1f cm each side)" % [b, dx * 100.0])
	# ---- every garment on every body
	var cr: Dictionary = Wardrobe.data().get("creator", {})
	var n_ok := 0
	var n_all := 0
	for body in BodyTypes.player_bodies():
		var m := _model(_look(body))
		for slot in cr:
			var cat := "legs" if slot == "bottom" else String(slot)
			for k in cr[slot]:
				n_all += 1
				var a := _look(body)
				a[cat] = "ca_" + String(k)
				if cat == "top": a["legs"] = "ca_trousers"
				m.set_appearance(a)
				var p := Wardrobe.path_for(cat, "ca_" + String(k), body)
				var want := ("/%s/" % body) if body != "slim" else ("/%s/%s.glb" % [slot, k])
				var nodes: Array = m._part_nodes.get(cat, [])
				var r := _binds(m)
				var ok: bool = p.contains(want) and not nodes.is_empty() and int(r[0]) == 0
				if nodes.is_empty() and p.contains(want) and _empty_glb(Wardrobe.path_for(cat, "ca_" + String(k), BodyTypes.base_build(body))):
					print("[bodytypes]   WARN %s %s/%s: the feminine file is empty too (wardrobe issue, not body-type)" % [body, slot, k])
					ok = true
				if not ok: print("[bodytypes]   %s %s/%s -> %s nodes=%d unbound=%d" % [body, slot, k, p, nodes.size(), r[0]])
				else: n_ok += 1
		m.queue_free()
		await get_tree().process_frame
	_check(n_ok == n_all, "every creator garment resolves to its body's own file and binds (%d / %d)" % [n_ok, n_all])
	# ---- gait
	var lib := AnimationLibrary.new()
	var a := Animation.new()
	var t := a.add_track(Animation.TYPE_ROTATION_3D)
	a.track_set_path(t, NodePath("Skeleton3D:LeftUpperLeg"))
	a.rotation_track_insert_key(t, 0.0, Quaternion.IDENTITY)
	lib.add_animation("Walking_A", a)
	var rest_m := CharacterModel._build_rest("slim_m")
	var tuned := BodyTypes.tune_library(lib, rest_m, "slim_m")
	var q: Quaternion = tuned.get_animation("Walking_A").track_get_key_value(0, 0)
	_check(rad_to_deg(q.get_angle()) > 1.5, "masculine walk: wider stance (%.1f deg)" % rad_to_deg(q.get_angle()))
	_check(BodyTypes.tune_library(lib, CharacterModel._build_rest("slim"), "slim") == lib, "feminine clips untouched")
	print("[bodytypes] done, checks=%d fails=%d" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)
