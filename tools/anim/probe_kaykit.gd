extends SceneTree
func _init() -> void:
	var inst: Node = load("res://assets/kaykit/characters/Knight.glb").instantiate()
	var sk: Skeleton3D = inst.find_children("*", "Skeleton3D", true, false)[0]
	print("skel path: ", inst.get_path_to(sk), " parent xf ", (sk.get_parent() as Node3D).transform, " sk xf ", sk.transform)
	for i in sk.get_bone_count():
		if i < 12: print(sk.get_bone_name(i), " rest ", sk.get_bone_rest(i))
	var ap: AnimationPlayer = inst.get_node("AnimationPlayer")
	var a := ap.get_animation("Idle")
	print("Idle len ", a.length, " tracks ", a.get_track_count())
	for t in mini(a.get_track_count(), 8):
		print(a.track_get_path(t), " type ", a.track_get_type(t), " keys ", a.track_get_key_count(t))
	inst.free()
	quit()
