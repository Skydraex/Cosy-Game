class_name UiSkillsPanel
extends UiPanel
## Skills overview: 8 skill cards with badge, level, XP bar and XP to next level.

var _grid: GridContainer

func _init() -> void:
	super()
	title = "Skills"
	window_size = Vector2(980, 0)

func _build() -> void:
	var total := UiStyle.label("", 18, UiStyle.INK_SOFT, "text")
	total.name = "Total"
	win.body.add_child(total)
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 14)
	win.body.add_child(_grid)
	Events.xp_gained.connect(func(_s, _a, _t): refresh())

func refresh() -> void:
	if _grid == null or not is_inside_tree(): return
	UiStyle.clear(_grid)
	var sum := 0
	for k in Skills.SKILLS:
		sum += Skills.level(k)
		_grid.add_child(_card(k))
	var t: Label = win.body.get_node("Total")
	t.text = "Total level %d  •  Every action you take in the valley trains a skill." % sum

func _card(k: String) -> Control:
	var col := UiStyle.skill_color(k)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiStyle.box(Color("fffbf2"), 18, col.lightened(0.45), 2, 3, 14))
	p.custom_minimum_size = Vector2(440, 0)
	var h := UiStyle.hbox(14)
	p.add_child(h)
	var badge := UiSkillBadge.new()
	badge.skill = k
	badge.custom_minimum_size = Vector2(70, 70)
	h.add_child(badge)
	var v := UiStyle.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var top := UiStyle.hbox(8)
	top.add_child(UiStyle.label(Skills.SKILLS[k].name, 22, UiStyle.INK, "head"))
	top.add_child(UiStyle.expander())
	var lvl := Skills.level(k)
	top.add_child(UiStyle.label("Lv %d" % lvl, 22, col.darkened(0.3), "bold"))
	v.add_child(top)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 18)
	bar.max_value = 1.0
	bar.value = Skills.progress(k)
	var fill := UiStyle.box(col, 9, Color.TRANSPARENT, 0, 0, 0)
	fill.border_color = Color(1, 1, 1, 0.3)
	fill.border_width_top = 3
	bar.add_theme_stylebox_override("fill", fill)
	v.add_child(bar)
	var xp := int(Skills.xp.get(k, 0))
	var sub := ""
	if lvl >= Skills.MAX_LEVEL:
		sub = "Mastered!  %s XP" % UiStyle.format_num(xp)
	else:
		var need := Skills.xp_for_level(lvl + 1) - xp
		sub = "%s XP  •  %s to level %d" % [UiStyle.format_num(xp), UiStyle.format_num(need), lvl + 1]
	v.add_child(UiStyle.label(sub, 15, UiStyle.INK_SOFT, "text"))
	return p
