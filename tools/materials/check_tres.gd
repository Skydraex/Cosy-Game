extends SceneTree
# tools/godot.sh --headless -s res://tools/materials/check_tres.gd  -> loads every assets/textures/*/*.tres
func _init() -> void:
	var ok := 0
	var bad := 0
	var d := DirAccess.open("res://assets/textures")
	for sub in d.get_directories():
		var p := "res://assets/textures/%s/%s.tres" % [sub, sub]
		if not ResourceLoader.exists(p):
			continue
		var m = load(p)
		if m is StandardMaterial3D and m.albedo_texture and m.normal_texture and m.roughness_texture and m.ao_texture:
			ok += 1
		else:
			bad += 1
			print("BAD ", p)
	print("materials ok=%d bad=%d" % [ok, bad])
	quit()
