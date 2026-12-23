extends UiPanel
## "profile" panel (SPEC v22): your own profile as a window. The same view can live inside the Tab character screen
## (see ui_profile_view.gd); this panel exists so the feature works before that slot does.

const VIEW := preload("res://src/social/profile/ui/ui_profile_view.gd")
var view

func _init() -> void:
	super()
	title = "My Profile"
	window_size = Vector2(900, 560)

func _build() -> void:
	view = VIEW.new()
	view.name = "ProfileView"
	view.setup({"mode": "self"})
	view.gallery_requested.connect(func(_o): Events.open_panel.emit("gallery", {"owner": ""}))
	win.body.add_child(view)

func refresh() -> void:
	if view and view.is_inside_tree(): view.rebuild()
