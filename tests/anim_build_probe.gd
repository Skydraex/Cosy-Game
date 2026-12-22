extends Node
## Animation check per body build: plays a clip on each v2 build and prints where the hips and head end up
## (model space, metres). Absolute furniture clips (bed, seats) must give the same hips height on every build.
##   godot --headless res://tests/anim_build_probe.tscn -- --clips=hv/bed_sleep,hv/sit_bench_idle,hv/swim_idle
func _ready() -> void:
	var clips := PackedStringArray(["hv/bed_sleep", "hv/sit_bench_idle", "hv/idle", "hv/swim_idle", "hv/swim_forward"])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clips="): clips = a.substr(8).split(",")
	for build in CharacterModel.V2_BUILDS:
		var m := CharacterModel.new()
		add_child(m)
		var ap := CharacterModel.default_appearance()
		ap["body"] = build
		m.set_appearance(ap)
		await get_tree().process_frame
		for clip in clips:
			if not CharacterModel.has_animation(clip):
				print("[probe] %s %s MISSING" % [build, clip])
				continue
			m.play(clip, true)
			await get_tree().create_timer(0.7).timeout      # past the crossfade, whatever the frame rate
			var sk: Skeleton3D = m.skeleton
			var hips := sk.find_bone("Hips")
			var head := sk.find_bone("Head")
			var inv := m.global_transform.affine_inverse()
			var hp: Vector3 = inv * (sk.global_transform * sk.get_bone_global_pose(hips).origin)
			var hd: Vector3 = inv * (sk.global_transform * sk.get_bone_global_pose(head).origin)
			print("[probe] %-6s %-18s build=%s motion_scale=%.3f hips=(%.2f, %.2f, %.2f) head=(%.2f, %.2f, %.2f)" % [build, clip, m.get("_build_name"), sk.motion_scale, hp.x, hp.y, hp.z, hd.x, hd.y, hd.z])
		m.queue_free()
	get_tree().quit()
