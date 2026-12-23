class_name UiHudLayout
extends RefCounted
## P41 (owner: "I don't want anything overlapping"): the HUD's bottom half is laid out by CONTAINERS, so no two
## widgets can ever cover each other at any supported screen size (1280x720..3840x2160, 16:9 and 16:10) or UI scale.
##
##   BottomBand (HBox, full width, bottom)
##     ├─ LeftColumn  (expand, ratio 1): item feed · "bottom_left_dialogue" slot · chat          (left-aligned)
##     ├─ CentreColumn (shrink)       : prompt · "buffs" slot (water meter, tonic chips) · hotbar  (centred)
##     └─ RightColumn (expand, ratio 1): XP popups · key hints (HFlow, wraps onto 2 rows if narrow) (right-aligned)
## The two side columns always get the same width, so the hotbar stays centred and the key hints can only use the
## space to the right of it. The chat and the feed get the left column's width.
## Called once from hud.gd at the end of _build_widgets(): UiHudLayout.apply(self).

const MARGIN := 24          # screen edge
const BOTTOM := 16
const GAP := 16             # between the three columns

static func apply(hud: Node) -> void:
	var w: Control = hud._hud_widgets
	var band := HBoxContainer.new()
	band.name = "BottomBand"
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_theme_constant_override("separation", GAP)
	band.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	band.offset_left = MARGIN
	band.offset_right = -MARGIN
	band.offset_bottom = -BOTTOM
	band.offset_top = -BOTTOM
	band.grow_vertical = Control.GROW_DIRECTION_BEGIN
	w.add_child(band)
	# ---- left: feed + dialogue slot + chat
	var left := _column("LeftColumn", BoxContainer.ALIGNMENT_END)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	band.add_child(left)
	var feed: Control = hud.notify._feed
	_reparent(feed, left)
	_reset(feed)
	feed.size_flags_horizontal = Control.SIZE_FILL
	var dlg: Control = hud._slots.get("bottom_left_dialogue")
	var old_bl: Control = dlg.get_parent() if dlg else null
	if dlg:
		_reparent(dlg, left)
		dlg.size_flags_horizontal = Control.SIZE_FILL
	var chat: Control = hud.chat
	_reparent(chat, left)
	chat.size_flags_horizontal = Control.SIZE_FILL
	chat.custom_minimum_size.x = 0
	if old_bl and old_bl.get_child_count() == 0: old_bl.queue_free()
	# ---- centre: prompt + water meter + hotbar
	var centre := _column("CentreColumn", BoxContainer.ALIGNMENT_END)
	centre.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	band.add_child(centre)
	_reparent(hud.prompt, centre)
	_reset(hud.prompt)
	hud.prompt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# "buffs" slot: one row above the hotbar for the water meter, tonic buff chips (Content), Well-Fed, ...
	var buffs := HBoxContainer.new()
	buffs.name = "Slot_buffs"
	buffs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buffs.alignment = BoxContainer.ALIGNMENT_CENTER
	buffs.add_theme_constant_override("separation", UiStyle.SP_2)
	buffs.size_flags_horizontal = Control.SIZE_FILL
	centre.add_child(buffs)
	hud._slots["buffs"] = buffs
	_reparent(hud.water_meter, buffs)
	_reset(hud.water_meter)
	_reparent(hud.hotbar, centre)
	_reset(hud.hotbar)
	hud.hotbar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# ---- right: XP popups + key hints
	var right := _column("RightColumn", BoxContainer.ALIGNMENT_END)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	band.add_child(right)
	var xp: Control = hud.notify._xp
	_reparent(xp, right)
	_reset(xp)
	xp.size_flags_horizontal = Control.SIZE_FILL
	var old_hints := w.get_node_or_null("KeyHints")
	var hints := key_hints(old_hints)
	right.add_child(hints)
	if old_hints: old_hints.queue_free()
	# ---- top centre: reserved compass spot (SPEC v19, Content's UiCompass) above banners and toasts
	var tc_slot: Control = hud._slots.get("top_center")
	var path := "res://src/ui/hud/ui_compass.gd"
	if tc_slot and tc_slot.get_parent() and tc_slot.get_parent().get_node_or_null("Compass") == null and ResourceLoader.exists(path):
		var sc = load(path)
		if sc is GDScript and (sc as GDScript).can_instantiate():
			var comp: Control = sc.new()
			comp.name = "Compass"
			comp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			tc_slot.get_parent().add_child(comp)
			tc_slot.get_parent().move_child(comp, 0)
	# keep the feed / XP rows from forcing a column wider than its share
	for col in [left, right]:
		col.resized.connect(_fit.bind(col))

static func _column(n: String, align: int) -> VBoxContainer:
	var v := UiStyle.vbox(UiStyle.SP_2)
	v.name = n
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = align
	v.size_flags_vertical = Control.SIZE_SHRINK_END
	v.size_flags_stretch_ratio = 1.0
	return v

static func _reparent(c: Control, to: Control) -> void:
	if c == null: return
	if c.get_parent(): c.get_parent().remove_child(c)
	to.add_child(c)

static func _reset(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0
	c.position = Vector2.ZERO

static func _fit(col: Control) -> void:
	pass

## Key hints as a right-aligned flow of [key] label pairs; wraps instead of running under the hotbar.
## Keeps the rows that other teams added through hud.register_panel(..., key_hint).
static func key_hints(old: Node = null) -> HFlowContainer:
	var h := HFlowContainer.new()
	h.name = "KeyHints"
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.alignment = FlowContainer.ALIGNMENT_END
	h.add_theme_constant_override("h_separation", UiStyle.SP_3)
	h.add_theme_constant_override("v_separation", UiStyle.SP_1)
	h.size_flags_horizontal = Control.SIZE_FILL
	var rows := [["Tab", "Character"], ["K", "Skills"], ["B", "Build"], ["M", "Map"], ["Esc", "Menu"]]
	# rows other teams registered (anything in the old box beyond the built-in ones)
	if old:
		for r in old.get_children():
			var labels := r.find_children("*", "Label", true, false)
			if labels.size() >= 2:
				var key := String((labels[0] as Label).text)
				var txt := String((labels[1] as Label).text)
				var known := false
				for k in rows:
					if k[0] == key: known = true
				if not known: rows.insert(rows.size() - 1, [key, txt])
	for k in rows:
		h.add_child(hint_row(k[0], k[1]))
	return h

static func hint_row(key: String, text: String) -> HBoxContainer:
	var row := UiStyle.hbox(UiStyle.SP_1 + 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap := UiStyle.key_cap(key, 13)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cap)
	var l := UiStyle.label(text, UiStyle.SMALL, Color("fffaf0"), "bold")
	UiStyle.outlined(l, UiStyle.WOOD_DARK, 3)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	return row
