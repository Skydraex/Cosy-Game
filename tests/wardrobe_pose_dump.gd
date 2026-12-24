extends Node3D
## Dumps skeleton-space joint positions of a clip pose (wardrobe: the sit drape is baked against the real pose).
##   godot --path . res://tests/wardrobe_pose_dump.tscn -- --clip=Sit_Floor_Idle --body=slim --out=/tmp/pose.json
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	# --bodies=a,b,c with --out=<prefix> writes <prefix>_<body>.json for each (one engine launch)
	var bodies: Array = String(args.get("bodies", args.get("body", "slim"))).split(",")
	for body in bodies:
		var path := String(args.get("out", "/tmp/pose.json"))
		if args.has("bodies"): path = path + "_" + String(body) + ".json"
		await _dump(String(body), String(args.get("clip", "Sit_Floor_Idle")), path, args.has("full"), args.has("skin"))
	get_tree().quit()


func _dump(body: String, clip: String, path: String, full: bool, skin := false) -> void:
	var m := CharacterModel.new()
	if "allow_child" in m: m.set("allow_child", true)     # the child build is for NPCs; its skirts still drape
	add_child(m)
	var ap := CharacterModel.default_appearance()
	ap["body"] = body
	if skin: ap["legs"] = "ca_long_skirt"        # a skinned garment whose skin matrices we read
	m.set_appearance(ap)
	await get_tree().process_frame
	m.play(clip, true)
	await get_tree().create_timer(1.2).timeout
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var out := {}
	for i in sk.get_bone_count():
		var g := sk.get_bone_global_pose(i)
		var r := sk.get_bone_global_rest(i)
		var o := g.origin
		if full:                         # rotations too (wardrobe bakes from the exact transforms, AD r98)
			var bb := g.basis.orthonormalized()
			var rb := r.basis.orthonormalized()
			out[sk.get_bone_name(i)] = {"o": [o.x, o.y, o.z], "ro": [r.origin.x, r.origin.y, r.origin.z],
				"b": [bb.x.x, bb.x.y, bb.x.z, bb.y.x, bb.y.y, bb.y.z, bb.z.x, bb.z.y, bb.z.z],
				"rb": [rb.x.x, rb.x.y, rb.x.z, rb.y.x, rb.y.y, rb.y.z, rb.z.x, rb.z.y, rb.z.z]}
		else:
			out[sk.get_bone_name(i)] = [o.x, o.y, o.z]
	if skin:
		# AD r98: the EXACT skinning matrices the engine applies (bone global pose * the garment's bind pose), in
		# skeleton space. Blender reproduces these, whatever the engine rest / bone rolls are.
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var mm := mi as MeshInstance3D
			if mm.skin == null or not mm.visible: continue
			var sk2 := mm.get_node_or_null(mm.skeleton) as Skeleton3D
			if sk2 == null: continue
			var rel := sk2.global_transform.affine_inverse() * mm.global_transform
			var sm := {}
			for bi in mm.skin.get_bind_count():
				var bn := mm.skin.get_bind_name(bi)
				var idx := sk2.find_bone(bn) if bn != "" else mm.skin.get_bind_bone(bi)
				if idx < 0: continue
				var S := sk2.get_bone_global_pose(idx) * mm.skin.get_bind_pose(bi) * rel
				var b := S.basis
				sm[sk2.get_bone_name(idx)] = [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, S.origin.x, S.origin.y, S.origin.z]
			out["__skin__" + String(mm.name)] = sm
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	print("POSEDUMP ok ", body, " ", out.size())
	m.queue_free()
	await get_tree().process_frame
