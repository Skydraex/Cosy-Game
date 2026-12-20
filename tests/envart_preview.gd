extends Node
## Standalone look-dev preview (no game world boot):
## ENVART_SET=buildings xvfb-run -a -s "-screen 0 1600x900x24" tools/godot.sh --audio-driver Dummy \
##   --rendering-method gl_compatibility --resolution 1600x900 res://tests/envart_preview.tscn
## Saves /tmp/env_<set>.png for each set, then quits.

func _ready() -> void:
	name = "SmokeTest"
	var we := WorldEnvironment.new()
	we.environment = Lookdev.environment()
	add_child(we)
	await get_tree().process_frame
	var steps = load("res://tests/envart_steps.gd")
	await steps.run(get_tree())
	get_tree().quit()

func snap(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("[envart] saved ", path)
