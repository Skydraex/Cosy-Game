extends SceneTree
## UI team: loads every script under src/ui and reports which fail to compile.
func _initialize() -> void:
	var bad := 0
	var stack := ["res://src/ui"]
	while stack.size() > 0:
		var d: String = stack.pop_back()
		var da := DirAccess.open(d)
		for sub in da.get_directories(): stack.append(d + "/" + sub)
		for f in da.get_files():
			if f.ends_with(".gd"):
				var s = load(d + "/" + f)
				if s == null or not (s as Script).can_instantiate():
					print("[ui_parse] FAIL ", d + "/" + f)
					bad += 1
	print("[ui_parse] done, failures: ", bad)
	quit()
