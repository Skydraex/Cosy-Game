extends SceneTree
func _init():
	var m := CharacterModel.new()
	get_root().add_child.call_deferred(m)
	for i in 10: await process_frame
	var at := m.anim_tree
	print("[d] libs=", at.get_animation_library_list(), " has loop/Idle=", at.has_animation("loop/Idle"), " state=", at.get("parameters/state/current_state"))
	var a := at.get_animation("loop/Idle")
	if a: print("[d] track0=", a.track_get_path(0), " count=", a.get_track_count(), " len=", a.length)
	var sk := m.skeleton
	print("[d] skel path from base=", m._base.get_path_to(sk), " LUA pose=", sk.get_bone_pose_rotation(sk.find_bone("LeftUpperArm")), " rest=", sk.get_bone_rest(sk.find_bone("LeftUpperArm")).basis.get_rotation_quaternion())
	print("[d] root_node=", at.root_node, " active=", at.active, " speeds=", m.loco_speeds())
	quit()
