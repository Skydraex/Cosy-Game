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
			if s == null or not (s is GDScript) or not s.can_instantiate() and not s.has_source_code():
				bad += 1
				print("[parse] BAD ", dir + "/" + f)
			elif s is GDScript and s.reload() != OK:
				bad += 1
				print("[parse] BAD ", dir + "/" + f)
	print("[parse] scripts=%d bad=%d" % [n, bad])
	get_tree().quit(1 if bad else 0)
