extends UiPanel
## "player_menu" (SPEC v22): small menu for another player (interact key near them, or right-click their nameplate).
## data = {name}. Inspect / Add friend.

const BITS := preload("res://src/social/profile/ui/ui_profile_bits.gd")

func _init() -> void:
	super()
	title = ""
	window_size = Vector2(360, 0)
	dim_alpha = 0.12

func refresh() -> void:
	if win == null: return
	var who := String(data.get("name", ""))
	set_title(who)
	UiStyle.clear(win.body)
	var m = BITS.mgr(self)
	var tag: Dictionary = m.tag_of(who) if m else {}
	var c := {"name": who, "title": tag.get("title", ""), "flair": tag.get("flair", "")}
	win.body.add_child(BITS.name_plate(c, UiStyle.HEADER))
	var ins := UiStyle.button("Inspect", "PrimaryButton")
	ins.name = "Inspect"
	ins.pressed.connect(func(): Events.open_panel.emit("inspect", {"name": who}))
	win.body.add_child(ins)
	var fr = load("res://src/ui/ui_friends.gd") if ResourceLoader.exists("res://src/ui/ui_friends.gd") else null
	if fr:
		var is_f: bool = fr.is_friend(who)
		var fb := UiStyle.button("Friends" if is_f else "Add friend", "WoodButton")
		fb.name = "Friend"
		fb.disabled = is_f
		fb.pressed.connect(func():
			var err = fr.add(who)
			if err is String and err != "": Events.toast.emit(err, "warn")
			else: Events.toast.emit("%s is now on your friends list." % who, "good")
			refresh())
		win.body.add_child(fb)
	var close := UiStyle.button("Close", "GhostButton")
	close.pressed.connect(func(): close_requested.emit())
	win.body.add_child(close)
