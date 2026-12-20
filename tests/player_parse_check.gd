extends SceneTree
func _init():
	for p in ["res://src/player/character_model.gd", "res://src/player/player.gd", "res://src/player/player_camera.gd", "res://src/player/player_manager.gd", "res://src/player/character_life.gd"]:
		var s = load(p)
		print("[pc] ", p, " ok=", s != null and s.can_instantiate())
	var m = CharacterModel.new()
	print("[pc] rig=", m.rig_kind, " libs=", m.anim_tree.get_animation_library_list(), " hv axe=", CharacterModel.has_animation("hv/axe_chop_2h"), " meta impact=", CharacterModel.anim_meta("hv/axe_chop_2h").get("impact"))
	m.free()
	quit()
