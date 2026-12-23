extends RefCounted
## SPEC v16 world map (M) with the lettered grid: one screenshot for review.
##   tools/godot.sh --shot /tmp/map_end.png 4 --script=res://tests/map_grid_shot_steps.gd
static func run(tree: SceneTree) -> void:
	var smoke = tree.root.get_node("SmokeTest")
	var hud = tree.root.get_node_or_null("Main/WorldRoot/HUD")
	if hud == null: return
	await tree.create_timer(1.0).timeout
	await smoke.snap("/tmp/map_hud.png")
	hud.open_panel("map", {})
	await tree.create_timer(1.2).timeout
	await smoke.snap("/tmp/map_panel.png")
