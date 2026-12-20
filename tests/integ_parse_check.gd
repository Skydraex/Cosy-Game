extends Node
## Integration: loads every .gd under src/, autoload/, scenes/ and reports scripts that fail to compile.
##   tools/godot.sh --headless res://tests/integ_parse_check.tscn   (a scene, so the autoloads exist)
func _ready() -> void:
	var bad := 0
	var n := 0
	var stack := ["res://src", "res://autoload", "res://scenes"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		var d := DirAccess.open(dir)
		if d == null: continue
		for sub in d.get_directories(): stack.append(dir + "/" + sub)
		for f in d.get_files():
			if not f.ends_with(".gd"): continue
			n += 1
			var s = load(dir + "/" + f)
			# can_instantiate() is false for a script that failed to compile. Do not call s.reload():
			# it fails on live autoloads and is shadowed by scripts with their own static reload() (story.gd).
			if s == null or not (s is GDScript) or not s.can_instantiate():
				bad += 1
				print("[parse] BAD ", dir + "/" + f)
	print("[parse] scripts=%d bad=%d" % [n, bad])
	get_tree().quit(1 if bad else 0)
