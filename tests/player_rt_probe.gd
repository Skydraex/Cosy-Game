extends SceneTree
# Dev check: the retargeted KayKit import (src/player/retarget/kaykit_anims.glb).
func _init():
	var s = load("res://src/player/retarget/kaykit_anims.glb").instantiate()
	var sk: Skeleton3D = s.find_children("*", "Skeleton3D", true, false)[0]
	print("[rt] skeleton ", sk.name, " unique=", sk.unique_name_in_owner, " path=", s.get_path_to(sk))
	var names = []
	for i in sk.get_bone_count(): names.append(sk.get_bone_name(i))
	print("[rt] bones ", names)
	var ap: AnimationPlayer = s.find_children("*", "AnimationPlayer", true, false)[0]
	var a: Animation = ap.get_animation("Walking_A")
	var paths = []
	for t in a.get_track_count(): paths.append(str(a.track_get_path(t)))
	print("[rt] walk tracks ", a.get_track_count(), " ", paths.slice(0, 6))
	print("[rt] anims ", ap.get_animation_list().size())
	s.free()
	quit()
