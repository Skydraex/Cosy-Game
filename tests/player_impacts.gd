extends SceneTree
# Dev tool: find impact frames of KayKit tool clips (tool head lowest point after its peak, and peak speed).
func _init():
	var m = CharacterModel.new()
	get_root().add_child.call_deferred(m)
	await process_frame
	var sk: Skeleton3D = m.skeleton
	var at: AnimationTree = m.anim_tree
	at.active = false
	var bi := sk.find_bone("handslot.r")
	for clip in ["1H_Melee_Attack_Chop", "2H_Melee_Attack_Chop", "1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Slice_Diagonal", "1H_Ranged_Shoot", "Use_Item", "Interact", "PickUp", "1H_Melee_Attack_Stab", "Throw"]:
		var anim: Animation = CharacterModel._anim_lib.get_animation(clip)
		var n := int(anim.length * 60)
		var hs := []
		var prev = null
		var best_v := 0.0; var best_vt := 0.0
		for i in n + 1:
			var t := float(i) / 60.0
			for tr in anim.get_track_count():
				var path := String(anim.track_get_path(tr))
				var bone := path.get_slice(":", 1)
				var b := sk.find_bone(bone)
				if b < 0: continue
				match anim.track_get_type(tr):
					Animation.TYPE_POSITION_3D: sk.set_bone_pose_position(b, anim.position_track_interpolate(tr, t))
					Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(b, anim.rotation_track_interpolate(tr, t))
					Animation.TYPE_SCALE_3D: sk.set_bone_pose_scale(b, anim.scale_track_interpolate(tr, t))
			var g := sk.get_bone_global_pose(bi)
			var head := g.origin + g.basis.y.normalized() * 0.7
			hs.append(head.y)
			if prev != null:
				var v = (head - prev).length() * 60.0
				if v > best_v: best_v = v; best_vt = t
			prev = head
		var imax := 0
		for i in hs.size(): if hs[i] > hs[imax]: imax = i
		var imin := imax
		for i in range(imax, hs.size()): if hs[i] < hs[imin]: imin = i
		print("[impact] %s len=%.2f peak=%.2f low=%.2f (%.2f) maxspeed@%.2f (%.2f)" % [clip, anim.length, imax/60.0, imin/60.0, imin/60.0/anim.length, best_vt, best_vt/anim.length])
	quit()
