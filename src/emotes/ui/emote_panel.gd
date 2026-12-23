extends UiPanel
## HUD panel "emotes" (SPEC v30): hosts the emote-wheel editor until the v18 character screen embeds
## src/emotes/ui/emote_editor_view.gd as its own section. Opened by right-click on the emote wheel, or
## Events.open_panel("emotes", {"wheel": 0..2}).

const EditorView := preload("res://src/emotes/ui/emote_editor_view.gd")

var view

func _init() -> void:
	super()
	title = "Emote Wheels"
	window_size = Vector2(1000, 640)

func _build() -> void:
	view = EditorView.new()
	win.body.add_child(view)

func refresh() -> void:
	if view == null: return
	if data.has("wheel"):
		view.select_wheel(int(data.wheel))
		data.erase("wheel")
	else:
		view.refresh()
