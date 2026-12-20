class_name UiWardrobePanel
extends UiPanel
## In-game wardrobe: the character creator editor in "wardrobe" mode.
## Save -> Net.local_player().set_appearance(d) (applies, syncs to everyone, saves to profile).

var _holder: VBoxContainer

func _init() -> void:
	super()
	title = "Wardrobe"
	window_size = Vector2(1240, 740)

func _build() -> void:
	_holder = win.body

func refresh() -> void:
	if _holder == null: return
	UiStyle.clear(_holder)
	var ed := UiCharacterEditor.new("wardrobe")
	ed.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ed.setup(String(GameState.profile.get("name", "")), GameState.profile.get("appearance", {}))
	ed.cancelled.connect(func(): close_requested.emit())
	ed.confirmed.connect(_on_save)
	_holder.add_child(ed)

func _on_save(_n: String, appearance: Dictionary) -> void:
	var me := Net.local_player()
	if me and me.has_method("set_appearance"):
		me.set_appearance(appearance)
	else:
		GameState.profile.appearance = appearance
	GameState.save_character()
	Events.toast.emit("Looking good!", "good")
	close_requested.emit()
