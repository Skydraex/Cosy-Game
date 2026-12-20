class_name UiPausePanel
extends UiPanel
## Esc menu: Resume, Unstuck, Settings, Controls, Invite friends (LAN IPs + port), Save & quit to menu.

var _main: VBoxContainer
var _settings: UiSettingsView
var _invite: PanelContainer

func _init() -> void:
	super()
	title = "Paused"
	window_size = Vector2(560, 0)
	dim_alpha = 0.5

func _build() -> void:
	_main = UiStyle.vbox(12)
	win.body.add_child(_main)
	var world := UiStyle.label(GameState.world_name, 22, UiStyle.INK_SOFT, "head")
	world.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	world.name = "World"
	_main.add_child(world)
	var resume := UiStyle.button("Resume", "BigButton")
	resume.pressed.connect(func(): close_requested.emit())
	_main.add_child(resume)
	var inv := UiStyle.button("Invite friends", "BigCreamButton")
	inv.pressed.connect(func(): _invite.visible = not _invite.visible)
	_main.add_child(inv)
	_invite = PanelContainer.new()
	_invite.add_theme_stylebox_override("panel", UiStyle.box(Color("fff4d4"), 14, UiStyle.GOLD, 2, 0, 14))
	_invite.visible = false
	_main.add_child(_invite)
	var mp := UiStyle.button("My plot: permissions", "BigCreamButton")
	mp.name = "MyPlot"
	mp.pressed.connect(func():
		var h := hud()
		var f := UiBag.farm()
		if h and f and f.has_method("my_plot_id"): h.open_panel("plot_permissions", {"plot_id": int(f.my_plot_id())}))
	_main.add_child(mp)
	var fr := UiStyle.button("Friends", "BigCreamButton")
	fr.pressed.connect(func():
		var h := hud()
		if h: h.open_panel("friends", {}))
	_main.add_child(fr)
	var cj := UiStyle.button("Collection journal", "BigCreamButton")
	cj.pressed.connect(func():
		var h := hud()
		if h: h.open_panel("collection", {}))
	_main.add_child(cj)
	var ph := UiStyle.button("Photo mode", "BigCreamButton")
	ph.pressed.connect(func():
		var h := hud()
		close_requested.emit()
		if h: h.open_photo.call_deferred())
	_main.add_child(ph)
	# Movement specialist (owner request): put the player on the closest spot they can stand, anywhere in the world
	var us := UiStyle.button("Unstuck", "BigCreamButton")
	us.name = "Unstuck"
	us.tooltip_text = "Stuck somewhere? Moves you to the nearest safe spot."
	us.pressed.connect(func():
		var lp = Net.local_player()
		close_requested.emit()
		if lp and lp.has_method("unstuck"): lp.unstuck.call_deferred())
	_main.add_child(us)
	var st := UiStyle.button("Settings", "BigCreamButton")
	st.pressed.connect(_show_settings)
	_main.add_child(st)
	var ctl := UiStyle.button("Controls", "BigCreamButton")
	ctl.pressed.connect(func():
		var h := hud()
		if h: h.open_panel("controls", {}))
	_main.add_child(ctl)
	var quit := UiStyle.button("Save & quit to menu", "DangerButton")
	quit.pressed.connect(_quit)
	_main.add_child(UiStyle.spacer(4))
	_main.add_child(quit)
	_settings = UiSettingsView.new()
	_settings.visible = false
	_settings.done.connect(func():
		_settings.visible = false
		_main.visible = true
		set_title("Paused"))
	win.body.add_child(_settings)

func refresh() -> void:
	if _main == null: return
	_settings.visible = false
	_main.visible = true
	set_title("Paused")
	(_main.get_node("World") as Label).text = GameState.world_name
	var pf := UiBag.farm()
	(_main.get_node("MyPlot") as Button).visible = pf != null and pf.has_method("my_plot_id") and int(pf.my_plot_id()) >= 0
	if data.get("settings", false): _show_settings.call_deferred()
	UiStyle.clear(_invite)
	var v := UiStyle.vbox(4)
	_invite.add_child(v)
	if not Net.is_host():
		v.add_child(_wrap("You're visiting a friend's valley. Ask the host to share their address with others."))
	elif Net.offline:
		v.add_child(_wrap("This is a solo valley. To play together, save & quit, then choose \"Host co-op\" for this valley."))
	else:
		v.add_child(UiStyle.label("Friends can join with:", 17, UiStyle.INK, "body"))
		var ips: PackedStringArray = load("res://src/ui/main_menu.gd").lan_addresses()
		var al := UiStyle.label("%s   •   port %d" % ["  or  ".join(ips) if ips.size() > 0 else "your IP address", Net.DEFAULT_PORT], 20, UiStyle.WOOD_DARK, "bold")
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(al)
		v.add_child(_wrap("%d / %d villagers here" % [Net.players.size(), Net.MAX_PLAYERS]))

func _wrap(t: String) -> Label:
	var l := UiStyle.label(t, 16, UiStyle.INK_SOFT, "text")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 460
	return l

func _show_settings() -> void:
	_main.visible = false
	_settings.visible = true
	set_title("Settings")

func _quit() -> void:
	var d := UiDialog.open(self, "Leave the valley?", "Your character and world will be saved." if Net.is_host() else "Your character will be saved.",
		[["Stay", ""], ["Save & quit", "DangerButton"]])
	var i: int = await d.chosen
	if i != 1: return
	UiSettings.save()
	var main := get_node_or_null("/root/Main")
	close_requested.emit()
	if main and main.has_method("leave_to_menu"):
		main.leave_to_menu.call_deferred()
