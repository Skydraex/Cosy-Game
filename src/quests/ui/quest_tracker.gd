class_name QuestTracker
extends PanelContainer
## HUD quest tracker: the tracked quest's chapter, title and objective checklist, plus the distance
## to its waypoint. Sits in the HUD "right_quest" slot, or follows the minimap when there's no slot.

const WIDTH := 300.0

var manager: QuestManager
var follow_minimap := false
var _body: VBoxContainer
var _dist: Label
var _dimmed := false
var _sig := ""

func _ready() -> void:
	name = "QuestTracker"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiStyle.hud_box(0.93, 18))
	custom_minimum_size = Vector2(WIDTH, 0)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	_body = UiStyle.vbox(6)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	if manager:
		manager.changed.connect(_rebuild)
		manager.quest_progressed.connect(func(_q): _pulse())
		manager.quest_accepted.connect(func(_q): _pulse())
	_rebuild()

func set_dimmed(on: bool) -> void:
	_dimmed = on
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.35 if on else 1.0, 0.15)

func _rebuild() -> void:
	if manager == null or _body == null: return
	var qid := manager.tracked_id()
	var ns: Dictionary = manager.next_step()
	var sig := "%s|%s|%s|%s" % [qid, str(manager.progress_of(qid)), manager.active_ids().size(), str(ns.get("text", "")) + str(ns.get("quest", ""))]
	if qid != "": sig += str(manager.all_objectives_done(qid))
	if sig == _sig: return
	_sig = sig
	UiStyle.clear(_body)
	_dist = null
	if qid == "":
		# Nothing tracked: always show where the story continues (P10).
		if ns.is_empty():
			visible = false
			return
		visible = true
		_next_step_card(ns)
		return
	visible = true
	var q := manager.get_quest(qid)
	var head := UiStyle.hbox(6)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(QuestCheck.new("star", 16))
	var kind_txt := "SIDE QUEST"
	if q.kind == "main":
		kind_txt = ("CHAPTER %d  ·  %s" % [q.chapter, manager.db.chapter_info(q.chapter).title]).to_upper()
	var kl := UiStyle.label(kind_txt, 13, UiStyle.GOLD_DARK if q.kind == "main" else UiStyle.SKY_DARK, "bold")
	kl.clip_text = true
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(kl)
	_body.add_child(head)
	var t := UiStyle.label(q.title, 21, UiStyle.INK, "head")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = WIDTH - 24
	_body.add_child(t)
	if manager.all_objectives_done(qid) and q.turn_in != "":
		_body.add_child(_row("star", "Return to %s" % manager.npc_name(q.turn_in), ""))
	else:
		for i in q.objectives.size():
			var o: Dictionary = q.objectives[i]
			var done := manager.objective_done(qid, i)
			var open := manager.objective_open(qid, i)
			var p: int = manager.progress_of(qid)[i]
			var cnt := "%d/%d" % [p, o.count] if o.count > 1 and not done else ""
			_body.add_child(_row("done" if done else ("open" if open else "locked"), QuestManager.fmt(o.text), cnt))
	if not ns.is_empty():      # a side quest is tracked while the story waits somewhere else
		_body.add_child(_row("star", "Story: %s" % String(ns.text), ""))
	var foot := UiStyle.hbox(6)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dist = UiStyle.label("", 15, UiStyle.GOLD_DARK, "bold")
	foot.add_child(_dist)
	foot.add_child(UiStyle.expander())
	var more := manager.active_ids().size() - 1
	if more > 0:
		foot.add_child(UiStyle.label("+%d more" % more, 15, UiStyle.INK_SOFT, "body"))
	foot.add_child(UiStyle.key_cap("J", 13))
	foot.add_child(UiStyle.label("Journal", 15, UiStyle.INK_SOFT, "body"))
	_body.add_child(UiStyle.spacer(2))
	_body.add_child(foot)
	_update_distance()

func _next_step_card(ns: Dictionary) -> void:
	var head := UiStyle.hbox(6)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(QuestCheck.new("star", 16))
	head.add_child(UiStyle.label("NEXT STEP", 13, UiStyle.GOLD_DARK, "bold"))
	_body.add_child(head)
	var t := UiStyle.label(String(ns.get("text", "")), 21, UiStyle.INK, "head")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = WIDTH - 24
	_body.add_child(t)
	_body.add_child(_row("open" if ns.get("kind", "") == "offer" else "locked", String(ns.get("sub", "")), ""))
	var foot := UiStyle.hbox(6)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dist = UiStyle.label("", 15, UiStyle.GOLD_DARK, "bold")
	foot.add_child(_dist)
	foot.add_child(UiStyle.expander())
	foot.add_child(UiStyle.key_cap("J", 13))
	foot.add_child(UiStyle.label("Journal", 15, UiStyle.INK_SOFT, "body"))
	_body.add_child(UiStyle.spacer(2))
	_body.add_child(foot)
	_update_distance()

func _row(st: String, text: String, count: String) -> Control:
	var h := UiStyle.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(QuestCheck.new(st, 18))
	var col := UiStyle.INK
	if st == "done": col = Color(UiStyle.INK_SOFT, 0.75)
	elif st == "locked": col = Color(UiStyle.INK_SOFT, 0.6)
	elif st == "star": col = UiStyle.WOOD_DARK
	var l := UiStyle.label(text, 16, col, "text")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 180
	h.add_child(l)
	if count != "":
		h.add_child(UiStyle.label(count, 16, UiStyle.LEAF_DARK, "bold"))
	return h

func _pulse() -> void:
	if not is_inside_tree(): return
	pivot_offset = Vector2(size.x, 0)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	scale = Vector2(1.05, 1.05)
	tw.tween_property(self, "scale", Vector2.ONE, 0.35)
	self_modulate = Color(1.15, 1.1, 0.9)
	var tw2 := create_tween()
	tw2.tween_property(self, "self_modulate", Color.WHITE, 0.6)

var _acc := 0.0
func _process(delta: float) -> void:
	if follow_minimap: _follow()
	_acc += delta
	if _acc > 0.25:
		_acc = 0.0
		_update_distance()

func _update_distance() -> void:
	if _dist == null or manager == null: return
	var d := manager.waypoint_distance()
	_dist.text = ("%d m away" % int(round(d))) if d >= 0.0 else ""

func _follow() -> void:
	var mm = manager._minimap() if manager else null
	var vp := get_viewport_rect().size
	var right := vp.x - 22.0
	var top := 300.0
	if mm and mm is Control and mm.is_visible_in_tree():
		# AD r97: the minimap can be drawn scaled (HUD layout / hover zoom) and puts its area label just under its rect,
		# so use the transformed rect plus the label, never the unscaled get_global_rect() (it clipped the quest card)
		var c := mm as Control
		var r: Rect2 = c.get_global_transform() * Rect2(Vector2.ZERO, c.size)
		var lbl_h := 0.0
		for ch in c.get_children():
			if ch is Label and (ch as Label).visible:
				var lr: Rect2 = (ch as Label).get_global_transform() * Rect2(Vector2.ZERO, (ch as Label).size)
				lbl_h = maxf(lbl_h, lr.end.y - r.end.y)
		right = r.end.x
		top = r.end.y + maxf(lbl_h, 0.0) + 14.0
	position = Vector2(right - size.x, top)
