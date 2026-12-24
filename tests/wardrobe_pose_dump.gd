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
		await _dump(String(body), String(args.get("clip", "Sit_Floor_Idle")), path, args.has("full"))
	get_tree().quit()


func _dump(body: String, clip: String, path: String, full: bool) -> void:
	var m := CharacterModel.new()
	if "allow_child" in m: m.set("allow_child", true)     # the child build is for NPCs; its skirts still drape
	add_child(m)
	var ap := CharacterModel.default_appearance()
	ap["body"] = body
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
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	print("POSEDUMP ok ", body, " ", out.size())
	m.queue_free()
	await get_tree().process_frame
