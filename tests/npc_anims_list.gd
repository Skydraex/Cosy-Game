extends SceneTree
func _init():
	var inst = load("res://assets/kaykit/characters/Knight.glb").instantiate()
	var ap: AnimationPlayer = inst.get_node("AnimationPlayer")
	var out := []
	for n in ap.get_animation_list(): out.append("%s(%.2f)" % [n, ap.get_animation(n).length])
	print(", ".join(out))
	quit()
