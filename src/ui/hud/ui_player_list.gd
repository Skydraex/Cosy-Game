class_name UiPlayerList
extends VBoxContainer
## Top-left co-op roster: valley name + player count, then a chip per player (host marked).

var _title: Label
var _list: VBoxContainer

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UiStyle.hud_box(0.9, 16))
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hh := UiStyle.hbox(8)
	head.add_child(hh)
	var ic := UiModeIcon.new()
	ic.kind = "people"
	ic.color = UiStyle.LEAF
	ic.custom_minimum_size = Vector2(30, 30)
	hh.add_child(ic)
	_title = UiStyle.label("", 17, UiStyle.INK, "head")
	hh.add_child(_title)
	add_child(head)
	_list = UiStyle.vbox(4)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_list)
	Net.players_changed.connect(refresh)
	refresh()

func refresh() -> void:
	visible = not Net.offline
	if not visible: return
	_title.text = "%s  •  %d/%d" % [GameState.world_name, Net.players.size(), Net.MAX_PLAYERS]
	UiStyle.clear(_list)
	var ids := Net.players.keys()
	ids.sort()
	for pid in ids:
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := UiStyle.box(Color(UiStyle.CREAM, 0.82), 14, Color.TRANSPARENT, 0, 0, 5)
		sb.content_margin_left = 10
		sb.content_margin_right = 14
		p.add_theme_stylebox_override("panel", sb)
		var h := UiStyle.hbox(8)
		p.add_child(h)
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(12, 12)
		dot.color = UiMinimap._peer_color(int(pid))
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		var nm := String(Net.players[pid].get("name", "Traveller"))
		var me := int(pid) == Net.my_id()
		h.add_child(UiStyle.label(nm + (" (you)" if me else ""), 16, UiStyle.INK, "bold"))
		if int(pid) == 1:
			h.add_child(UiStyle.label("host", 13, UiStyle.GOLD_DARK, "bold"))
		_list.add_child(p)
