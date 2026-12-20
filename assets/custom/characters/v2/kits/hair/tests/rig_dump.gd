## Prints the rest positions the hair spring colliders are built from: tools/godot.sh --headless -s res://assets/custom/characters/v2/kits/hair/tests/rig_dump.gd
extends SceneTree

func _initialize() -> void:
	for b in ["slim", "sturdy", "elder", "child"]:
		var p := "res://assets/custom/characters/v2/body/%s.glb" % b
		if not ResourceLoader.exists(p): continue
		var body: Node3D = (load(p) as PackedScene).instantiate()
		var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
		print("RIG ", b, " skel xf=", sk.transform, " parent=", (sk.get_parent() as Node3D).transform)
		for n in ["Hips", "Chest", "UpperChest", "Neck", "Head", "LeftShoulder", "LeftUpperArm", "RightUpperArm", "LeftEye"]:
			var i := sk.find_bone(n)
			if i >= 0: print("RIG   ", n, " ", sk.get_bone_global_rest(i).origin, " basisY=", sk.get_bone_global_rest(i).basis.y)
		var top := -1.0
		for m in body.find_children("*", "MeshInstance3D", true, false):
			var ab: AABB = (m as MeshInstance3D).get_aabb()
			top = maxf(top, ab.end.y)
			print("RIG   mesh ", m.name, " aabb=", ab)
		for st in ["long_curls", "braided_pigtails", "messy_bun"]:
			var hp := "res://assets/custom/characters/v2/kits/hair/%s%s_spring.glb" % ["" if b == "slim" else b + "/", st]
			if not ResourceLoader.exists(hp):
				print("RIG   missing ", hp)
				continue
			var hair: Node = (load(hp) as PackedScene).instantiate()
			var hs: Skeleton3D = hair.find_children("*", "Skeleton3D", true, false)[0]
			for i in hs.get_bone_count():
				if hs.get_bone_name(i).begins_with("Hair"):
					print("RIG   ", st, " ", hs.get_bone_name(i), " ", hs.get_bone_global_rest(i).origin)
			hair.free()
		body.free()
	quit()
