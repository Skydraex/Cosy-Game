extends SceneTree
## Prints triangle counts + import LOD chain for the environment GLBs (needs a real renderer: run under xvfb, not --headless).
## xvfb-run -a tools/godot.sh --audio-driver Dummy --rendering-driver opengl3 --rendering-method gl_compatibility -s res://tests/envart_lod.gd
func _init() -> void:
	var steps = load("res://tests/envart_steps.gd")
	for sub in ["buildings", "trees"]:
		var d := DirAccess.open("res://assets/custom/environment/" + sub)
		if d == null:
			continue
		var files := d.get_files()
		files.sort()
		for f in files:
			if not f.ends_with(".glb"):
				continue
			var path := "res://assets/custom/environment/%s/%s" % [sub, f]
			var ps: PackedScene = load(path)
			if ps == null:
				continue
			var n: Node3D = ps.instantiate()
			root.add_child(n)
			steps._lod_report(n, path)
			n.free()
	quit()
