extends UiPanel
## "inspect" panel (SPEC v22): another player's read-only profile. data = {name}.
## Live preview in their current outfit, name + title + flair, skills, bio, Gallery and Report.

const VIEW := preload("res://src/social/profile/ui/ui_profile_view.gd")
const BITS := preload("res://src/social/profile/ui/ui_profile_bits.gd")

var view
var _report_box: VBoxContainer
var _report_msg: Label
var _reason := ""

func _init() -> void:
	super()
	title = "Profile"
	window_size = Vector2(900, 560)

func _build() -> void:
	pass

func refresh() -> void:
	if win == null: return
	var who := String(data.get("name", ""))
	set_title("%s's profile" % who if who != "" else "Profile")
	UiStyle.clear(win.body)
	view = VIEW.new()
	view.name = "ProfileView"
	view.setup({"mode": "other", "name": who})
	view.gallery_requested.connect(func(o): Events.open_panel.emit("gallery", {"owner": o}))
	view.report_requested.connect(_show_report)
	win.body.add_child(view)
	_report_box = null
	var m = BITS.mgr(self)
	if m: m.request_card(who)

func _show_report(who: String) -> void:
	if _report_box:
		_report_box.visible = not _report_box.visible
		return
	var m = BITS.mgr(self)
	_report_box = UiStyle.vbox(UiStyle.SP_2)
	_report_box.name = "ReportBox"
	var inset := PanelContainer.new()
	inset.theme_type_variation = "InsetPanel"
	inset.add_child(_report_box)
	win.body.add_child(inset)
	_report_box.add_child(UiStyle.label("Report %s's profile. What's wrong?" % who, UiStyle.BODY, UiStyle.INK, "bold"))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", UiStyle.SP_2)
	var group := ButtonGroup.new()
	for k in m.REPORT_REASONS:
		var b := UiStyle.button(String(m.REPORT_REASONS[k]), "RowButton")
		b.name = "Reason_" + k
		b.toggle_mode = true
		b.button_group = group
		b.pressed.connect(func(): _reason = k)
		flow.add_child(b)
	_report_box.add_child(flow)
	var row := UiStyle.hbox(UiStyle.SP_2)
	var note := LineEdit.new()
	note.name = "Note"
	note.placeholder_text = "Anything else? (optional)"
	note.max_length = 200
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(note)
	var send := UiStyle.button("Send report", "DangerButton")
	send.name = "SendReport"
	send.pressed.connect(func():
		if _reason == "":
			BITS.set_msg(_report_msg, "Pick a reason first.")
			return
		if m.report(who, _reason, note.text):
			BITS.set_msg(_report_msg, "Thank you. Your report was saved and will be reviewed.", true)
			send.disabled = true
		else:
			BITS.set_msg(_report_msg, "That report couldn't be saved."))
	row.add_child(send)
	_report_box.add_child(row)
	_report_msg = BITS.message_label()
	_report_box.add_child(_report_msg)
