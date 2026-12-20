extends SceneTree
## Regenerates res://src/ui/theme/hearthvale_theme.tres from UiThemeBuilder.
##   tools/godot.sh --headless -s res://src/ui/theme/save_theme.gd

func _initialize() -> void:
	var builder = load("res://src/ui/theme/theme_builder.gd")
	if builder and builder.can_instantiate():
		var t: Theme = builder.build()
		var err := ResourceSaver.save(t, "res://src/ui/theme/hearthvale_theme.tres")
		print("[theme] saved: ", error_string(err))
	else:
		print("[theme] builder failed to load")
	quit()
