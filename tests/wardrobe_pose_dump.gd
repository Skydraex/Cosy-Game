extends Node3D
## Dumps skeleton-space joint positions of a clip pose (wardrobe: the sit drape is baked against the real pose).
##   godot --path . res://tests/wardrobe_pose_dump.tscn -- --clip=Sit_Floor_Idle --body=slim --out=/tmp/pose.json
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var m := CharacterModel.new()
	add_child(m)
	var ap := CharacterModel.default_appearance()
	ap["body"] = String(args.get("body", "slim"))
	m.set_appearance(ap)
	await get_tree().process_frame
	m.play(String(args.get("clip", "Sit_Floor_Idle")), true)
	await get_tree().create_timer(1.2).timeout
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var out := {}
	for i in sk.get_bone_count():
		var o := sk.get_bone_global_pose(i).origin
		out[sk.get_bone_name(i)] = [o.x, o.y, o.z]
	var f := FileAccess.open(String(args.get("out", "/tmp/pose.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	print("POSEDUMP ok ", out.size())
	get_tree().quit()
