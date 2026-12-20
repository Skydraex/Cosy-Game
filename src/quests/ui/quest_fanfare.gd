class_name QuestFanfare
extends Control
## "Quest complete!" celebration: wooden ribbon banner, quest title, reward chips and confetti.
## Also used for "Chapter N" title cards. Frees itself when done. Several queue up politely.

const HOLD := 4.2
const HOLD_NEW := 3.2

var _card: Control
var _t := 0.0
var _confetti: Array = []
var _mode := "quest"
var _q: Dictionary
var _granted: Dictionary
var _mgr: QuestManager
var _ch := 1
var _ch_title := ""
var _ch_blurb := ""

func setup(q: Dictionary, granted: Dictionary, mgr: QuestManager) -> void:
	_mode = "quest"
	_q = q
	_granted = granted
	_mgr = mgr

func setup_new(q: Dictionary, line: String, mgr: QuestManager) -> void:
	_mode = "new"
	_q = q
	_mgr = mgr
	_ch_blurb = line

var _is_group := false
func setup_bundle(d: Dictionary, granted: Dictionary, mgr: QuestManager, is_group: bool) -> void:
	_mode = "bundle"
	_q = d
	_granted = granted
	_mgr = mgr
	_is_group = is_group

func setup_chapter(n: int, title: String, blurb: String) -> void:
	_mode = "chapter"
	_ch = n
	_ch_title = title
	_ch_blurb = blurb

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = load("res://src/ui/theme/hearthvale_theme.tres") if ResourceLoader.exists("res://src/ui/theme/hearthvale_theme.tres") else null
	# wait for earlier fanfares to finish
	var idx := get_index()
	if idx > 0:
		visible = false
		set_process(false)
		var prev := get_parent().get_child(idx - 1)
		await prev.tree_exited
		if not is_inside_tree(): return
		visible = true
		set_process(true)
	_build()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cols := [UiStyle.GOLD, UiStyle.LEAF, UiStyle.SKY, UiStyle.BERRY, UiStyle.PLUM, Color.WHITE]
	for i in (0 if _mode == "new" else 70):
		var a := rng.randf_range(-PI * 0.95, -PI * 0.05)
		var sp := rng.randf_range(220, 520)
		_confetti.append({"p": Vector2.ZERO, "v": Vector2(cos(a), sin(a)) * sp, "c": cols[i % cols.size()],
			"r": rng.randf() * TAU, "w": rng.randf_range(-8, 8), "s": rng.randf_range(5, 10)})

func _build() -> void:
	var col := UiStyle.vbox(-18)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card = col
	add_child(col)
	# ribbon
	var ribbon := PanelContainer.new()
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon.add_theme_stylebox_override("panel", UiStyle.lip_box(UiStyle.WOOD, UiStyle.WOOD_DARK, 22, 8, 46, 12))
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ribbon.z_index = 1
	var rtxt := "Quest complete!"
	if _mode == "chapter": rtxt = "Chapter %d" % _ch
	elif _mode == "new": rtxt = "New quest"
	elif _mode == "bundle": rtxt = "Room restored!" if _is_group else "Bundle complete!"
	var rt := UiStyle.label(rtxt, 30 if _mode == "new" else 40, UiStyle.CREAM, "bold")
	UiStyle.outlined(rt, UiStyle.WOOD_DARK, 8)
	rt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ribbon.add_child(rt)
	col.add_child(ribbon)
	# card
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiStyle.window_box()
	sb.content_margin_top = 34
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(520, 0)
	col.add_child(card)
	var v := UiStyle.vbox(10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(v)
	if _mode == "new":
		card.custom_minimum_size = Vector2(440, 0)
		var kind: String = ("Chapter %d  ·  %s" % [_q.chapter, _mgr.db.chapter_info(_q.chapter).title]) if _q.kind == "main" else "Side quest"
		var k := UiStyle.label(kind.to_upper(), 14, UiStyle.GOLD_DARK if _q.kind == "main" else UiStyle.SKY_DARK, "bold")
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(k)
		var t := UiStyle.label(_q.title, 28, UiStyle.INK, "head")
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		if _ch_blurb != "":
			var b := UiStyle.label(_ch_blurb, 17, UiStyle.INK_SOFT, "text")
			b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.x = 400
			v.add_child(b)
	elif _mode == "bundle":
		var k := UiStyle.label(("The Hearthlight Ledger" if not _is_group else String(_q.get("name", ""))).to_upper(), 15, UiStyle.GOLD_DARK, "bold")
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(k)
		var title: String = String(_q.get("restores", {}).get("name", _q.get("name", ""))) if _is_group else String(_q.get("name", ""))
		var t := UiStyle.label(title, 30, UiStyle.INK, "head")
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 460
		v.add_child(t)
		var txt: String = String(_q.get("restores", {}).get("text", "")) if _is_group else ""
		if txt != "":
			var b := UiStyle.label(QuestManager.fmt(txt), 17, UiStyle.INK_SOFT, "text")
			b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.x = 460
			v.add_child(b)
		var chips := QuestRewardChips.build(_granted, _mgr, true)
		if chips.get_child_count() > 0:
			chips.alignment = FlowContainer.ALIGNMENT_CENTER
			v.add_child(chips)
	elif _mode == "chapter":
		var art := QuestChapterArt.make_header(_ch, 150)
		v.add_child(art)
		var t := UiStyle.label(_ch_title, 34, UiStyle.INK, "head")
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		if _ch_blurb != "":
			var b := UiStyle.label(_ch_blurb, 18, UiStyle.INK_SOFT, "text")
			b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.x = 460
			v.add_child(b)
	else:
		var kind: String = ("Chapter %d" % _q.chapter) if _q.kind == "main" else "Side quest"
		var k := UiStyle.label(kind.to_upper(), 15, UiStyle.GOLD_DARK, "bold")
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(k)
		var t := UiStyle.label(_q.title, 32, UiStyle.INK, "head")
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		var chips := QuestRewardChips.build(_granted, _mgr, true)
		if chips.get_child_count() > 0:
			var rl := UiStyle.label("Rewards", 16, UiStyle.INK_SOFT, "bold")
			rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(rl)
			chips.alignment = FlowContainer.ALIGNMENT_CENTER
			v.add_child(chips)
	_layout.call_deferred()

func _layout() -> void:
	if _card == null: return
	_card.reset_size()
	var vp := get_viewport_rect().size
	_card.position = Vector2((vp.x - _card.size.x) * 0.5, vp.y * 0.16)
	_card.pivot_offset = _card.size * 0.5

func _process(delta: float) -> void:
	_t += delta
	if _card:
		var appear := clampf(_t / 0.4, 0.0, 1.0)
		var s := _ease_back(appear)
		_card.scale = Vector2.ONE * lerpf(0.6, 1.0, s)
		var fade := clampf((_hold() - _t) / 0.6, 0.0, 1.0)
		_card.modulate.a = minf(appear * 1.5, fade)
		if _t > _hold() - 0.6:
			_card.position.y -= delta * 40.0
	for c in _confetti:
		c.v.y += 520 * delta
		c.v *= 0.985
		c.p += c.v * delta
		c.r += c.w * delta
	queue_redraw()
	if _t > _hold() + 0.1:
		queue_free()

func _hold() -> float:
	return HOLD_NEW if _mode == "new" else HOLD

func _draw() -> void:
	if _card == null or _t > 2.6: return
	var a := clampf((2.6 - _t) / 0.8, 0.0, 1.0)
	var origin := _card.position + Vector2(_card.size.x * 0.5, 40)
	for c in _confetti:
		var p: Vector2 = origin + c.p
		draw_set_transform(p, c.r, Vector2.ONE)
		draw_rect(Rect2(Vector2(-c.s * 0.5, -c.s * 0.3), Vector2(c.s, c.s * 0.6)), Color(c.c, a))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

static func _ease_back(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(t - 1.0, 3) + c1 * pow(t - 1.0, 2)
