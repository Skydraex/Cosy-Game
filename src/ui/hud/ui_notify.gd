class_name UiNotify
extends Control
## Feedback layer: toasts (top centre), item-gained feed (right), XP popups with animated bars
## (bottom right) and the big level-up banner. Listens to Events directly.

const TOAST_TIME := 3.6
const FEED_TIME := 3.2
const XP_TIME := 2.8

var _toasts: VBoxContainer
var _feed: VBoxContainer
var _xp: VBoxContainer
var _banner_holder: CenterContainer
var _feed_rows := {}     # item_id -> {node, qty, label, t}
var _xp_rows := {}       # skill -> {node, bar, amount_label, t, amount}

func _ready() -> void:
	_box(self, 0.0, 1.0, 0.0, 1.0, 0, 0, 0, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts = UiStyle.vbox(8)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box(_toasts, 0.0, 1.0, 0.0, 0.0, 300, -300, 22, 260)
	add_child(_toasts)
	_feed = UiStyle.vbox(6)
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.alignment = BoxContainer.ALIGNMENT_END
	_box(_feed, 0.0, 0.0, 0.3, 0.7, 24, 400, 0, 0)
	add_child(_feed)
	_xp = UiStyle.vbox(8)
	_xp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp.alignment = BoxContainer.ALIGNMENT_END
	_box(_xp, 1.0, 1.0, 1.0, 1.0, -350, -24, -330, -72)
	add_child(_xp)
	_banner_holder = CenterContainer.new()
	_banner_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box(_banner_holder, 0.0, 1.0, 0.0, 0.0, 0, 0, 110, 300)
	add_child(_banner_holder)
	Events.toast.connect(toast)
	Events.item_gained.connect(item_gained)
	Events.xp_gained.connect(xp_gained)
	Events.level_up.connect(level_up)

func _box(c: Control, al: float, ar: float, at: float, ab: float, ol: float, orr: float, ot: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_right = ar
	c.anchor_top = at
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_right = orr
	c.offset_top = ot
	c.offset_bottom = ob

# ------------------------------------------------------------------ toasts
func toast(text: String, kind: String = "info") -> void:
	if kind == "level": return   # shown by the level-up banner instead
	for c in _toasts.get_children():
		if c.get_meta("text", "") == text and not c.is_queued_for_deletion():
			c.set_meta("born", Time.get_ticks_msec())
			_bounce(c)
			return
	var col: Color = {"good": UiStyle.LEAF, "warn": UiStyle.BERRY, "info": UiStyle.SKY}.get(kind, UiStyle.SKY)
	var p := PanelContainer.new()
	var sb := UiStyle.hud_box(0.96)
	sb.content_margin_left = UiStyle.SP_2
	sb.content_margin_right = UiStyle.SP_4
	sb.content_margin_top = UiStyle.SP_2
	sb.content_margin_bottom = UiStyle.SP_2
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.set_meta("text", text)
	p.set_meta("born", Time.get_ticks_msec())
	var h := UiStyle.hbox(10)
	p.add_child(h)
	var badge := UiToastBadge.new()
	badge.kind = kind
	badge.color = col
	badge.custom_minimum_size = Vector2(UiStyle.ICON_SM + 4, UiStyle.ICON_SM + 4)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(badge)
	var l := UiStyle.label(text, UiStyle.BODY, UiStyle.INK, "body")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# long toasts wrap inside the top-centre column instead of running under the clock / roster (P41)
	var tw_px := UiStyle.font("body").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UiStyle.BODY).x
	if tw_px > 520.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 520
	h.add_child(l)
	_toasts.add_child(p)
	while _toasts.get_child_count() > 4:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	p.modulate.a = 0.0
	var tw := p.create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.18)
	_bounce(p)
	if kind == "warn": UiStyle.sfx("fail")

func _bounce(c: Control) -> void:
	c.pivot_offset = c.get_combined_minimum_size() * 0.5
	c.scale = Vector2(0.88, 0.88)
	var tw := c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "scale", Vector2.ONE, 0.25)

# ------------------------------------------------------------------ item feed
func item_gained(item_id: String, qty: int) -> void:
	if _feed_rows.has(item_id) and is_instance_valid(_feed_rows[item_id].node):
		var r: Dictionary = _feed_rows[item_id]
		r.qty += qty
		r.t = 0.0
		r.label.text = "+%d  %s" % [r.qty, ItemDB.display_name(item_id)]
		r.node.modulate.a = 1.0
		_bounce(r.node)
		return
	var p := PanelContainer.new()
	var sb := UiStyle.hud_box(0.94)
	sb.content_margin_top = UiStyle.SP_1
	sb.content_margin_bottom = UiStyle.SP_1
	sb.content_margin_left = UiStyle.SP_2
	sb.content_margin_right = UiStyle.SP_4
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var h := UiStyle.hbox(8)
	p.add_child(h)
	var ic := UiItemIcon.new(item_id)
	ic.custom_minimum_size = Vector2(UiStyle.ICON_MD + 4, UiStyle.ICON_MD + 4)
	h.add_child(ic)
	var l := UiStyle.label("+%d  %s" % [qty, ItemDB.display_name(item_id)], 19, UiStyle.INK, "head")
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	_feed.add_child(p)
	_feed_rows[item_id] = {"node": p, "qty": qty, "label": l, "t": 0.0}
	p.modulate.a = 0.0
	var tw := p.create_tween().set_parallel()
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	while _feed.get_child_count() > 6:
		var old := _feed.get_child(0)
		_feed.remove_child(old)
		old.queue_free()

# ------------------------------------------------------------------ XP popups
func xp_gained(skill: String, amount: int, total: int) -> void:
	var lvl := Skills.level(skill)
	var prog := Skills.progress(skill)
	if _xp_rows.has(skill) and is_instance_valid(_xp_rows[skill].node):
		var r: Dictionary = _xp_rows[skill]
		r.amount += amount
		r.t = 0.0
		r.amount_label.text = "+%d XP" % r.amount
		r.level_label.text = "Lv %d" % lvl
		r.node.modulate.a = 1.0
		_animate_bar(r.bar, prog)
		return
	var col := UiStyle.skill_color(skill)
	var p := PanelContainer.new()
	var sb := UiStyle.hud_box(0.95, 20)
	sb.content_margin_left = 8
	sb.content_margin_right = 16
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size.x = 280     # fits the HUD's right column at 1280x720 logical (P41)
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	var h := UiStyle.hbox(10)
	p.add_child(h)
	var badge := UiSkillBadge.new()
	badge.skill = skill
	badge.custom_minimum_size = Vector2(UiStyle.ICON_LG, UiStyle.ICON_LG)
	h.add_child(badge)
	var v := UiStyle.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var top := UiStyle.hbox(6)
	top.add_child(UiStyle.label(Skills.SKILLS.get(skill, {}).get("name", skill), 18, UiStyle.INK, "head"))
	var lv := UiStyle.label("Lv %d" % lvl, 15, col.darkened(0.3), "bold")
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(lv)
	top.add_child(UiStyle.expander())
	var amt := UiStyle.label("+%d XP" % amount, 18, col.darkened(0.25), "bold")
	top.add_child(amt)
	v.add_child(top)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.custom_minimum_size = Vector2(0, 6)
	var fill := UiStyle.box(col, 2, Color.TRANSPARENT, 0, 0, 0)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", UiStyle.box(Color("e6d6b8"), 2, Color.TRANSPARENT, 0, 0, 0))
	bar.value = clampf(prog - float(amount) / maxf(1.0, float(Skills.xp_for_level(lvl + 1) - Skills.xp_for_level(lvl))), 0.0, 1.0)
	v.add_child(bar)
	_xp.add_child(p)
	_xp_rows[skill] = {"node": p, "bar": bar, "amount_label": amt, "level_label": lv, "t": 0.0, "amount": amount}
	p.modulate.a = 0.0
	p.create_tween().tween_property(p, "modulate:a", 1.0, 0.2)
	_animate_bar(bar, prog)
	while _xp.get_child_count() > 3:
		var old := _xp.get_child(0)
		_xp.remove_child(old)
		old.queue_free()

func _animate_bar(bar: ProgressBar, to: float) -> void:
	var tw := bar.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if to < bar.value:
		tw.tween_property(bar, "value", 1.0, 0.25)
		tw.tween_property(bar, "value", 0.0, 0.0)
	tw.tween_property(bar, "value", to, 0.6)

# ------------------------------------------------------------------ level-up banner
func level_up(skill: String, level: int) -> void:
	UiStyle.clear(_banner_holder)
	var b := UiLevelBanner.new()
	b.skill = skill
	b.level = level
	_banner_holder.add_child(b)
	UiStyle.sfx("level")

# ------------------------------------------------------------------ ageing
func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	for c in _toasts.get_children():
		var age := (now - int(c.get_meta("born", now))) / 1000.0
		if age > TOAST_TIME and not c.has_meta("dying"):
			c.set_meta("dying", true)
			var tw := c.create_tween()
			tw.tween_property(c, "modulate:a", 0.0, 0.35)
			tw.tween_callback(c.queue_free)
	for id in _feed_rows.keys():
		var r: Dictionary = _feed_rows[id]
		if not is_instance_valid(r.node):
			_feed_rows.erase(id)
			continue
		r.t += delta
		if r.t > FEED_TIME:
			r.node.modulate.a = clampf(1.0 - (r.t - FEED_TIME) / 0.5, 0.0, 1.0)
			if r.t > FEED_TIME + 0.5:
				r.node.queue_free()
				_feed_rows.erase(id)
	for s in _xp_rows.keys():
		var x: Dictionary = _xp_rows[s]
		if not is_instance_valid(x.node):
			_xp_rows.erase(s)
			continue
		x.t += delta
		if x.t > XP_TIME:
			x.node.modulate.a = clampf(1.0 - (x.t - XP_TIME) / 0.6, 0.0, 1.0)
			if x.t > XP_TIME + 0.6:
				x.node.queue_free()
				_xp_rows.erase(s)
