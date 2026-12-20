extends SceneTree
## Parse check for the NPC team's scripts: tools/godot.sh --headless -s res://tests/npc_parse.gd
func _init() -> void:
	for f in DirAccess.get_files_at("res://src/npc"):
		if f.ends_with(".gd"):
			var s = load("res://src/npc/" + f)
			print("[npc-parse] ", f, " ", "OK" if s != null and s.can_instantiate() else "FAIL")
	quit()
