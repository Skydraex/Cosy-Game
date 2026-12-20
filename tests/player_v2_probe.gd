extends SceneTree
# Dev check: v2 humanoid bodies + hv library rig.
func _init():
	for b in ["slim", "sturdy", "elder", "child"]:
		var p := "res://assets/custom/characters/v2/body/%s.glb" % b
		if not ResourceLoader.exists(p):
			print("[v2] ", b, " not imported")
			continue
		var s = load(p).instantiate()
		var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
		var names = []
		for i in sk.get_bone_count(): names.append(sk.get_bone_name(i))
		var meshes = []
		for m in s.find_children("*", "MeshInstance3D", true, false):
			var mats = []
			for si in m.mesh.get_surface_count():
				var mt = m.mesh.surface_get_material(si)
				mats.append(mt.resource_name if mt else "-")
			meshes.append("%s%s skin=%s" % [m.name, mats, m.skin != null])
		var hips = sk.get_bone_global_rest(sk.find_bone("Hips")).origin
		var head = sk.get_bone_global_rest(sk.find_bone("Head")).origin
		print("[v2] ", b, " path=", s.get_path_to(sk), " bones=", names.size(), " hips=", hips, " head=", head, " meshes=", meshes)
		if b == "slim":
			print("[v2] bones ", names)
			for bn in ["LeftUpperArm", "LeftHand", "RightHandSlot", "LeftUpperLeg", "LeftFoot", "LeftIndexProximal"]:
				var i = sk.find_bone(bn)
				if i >= 0: print("[v2]  ", bn, " gpos=", sk.get_bone_global_rest(i).origin.snapped(Vector3.ONE*0.01), " gbasis x=", sk.get_bone_global_rest(i).basis.x.snapped(Vector3.ONE*0.01), " y=", sk.get_bone_global_rest(i).basis.y.snapped(Vector3.ONE*0.01))
		var aps = s.find_children("*", "AnimationPlayer", true, false)
		print("[v2]  anims=", aps[0].get_animation_list().size() if aps.size() > 0 else 0)
		s.free()
	var hv = load("res://assets/custom/animations/hv_anims.res")
	if hv:
		var a: Animation = hv.get_animation(hv.get_animation_list()[0])
		print("[v2] hv clips=", hv.get_animation_list().size(), " first track=", a.track_get_path(0))
	quit()
