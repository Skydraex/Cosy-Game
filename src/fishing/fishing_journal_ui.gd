extends CanvasLayer
const FishingFinds := preload("res://src/fishing/fishing_finds.gd")
## Fishing Journal (F): every species with its silhouette, stars, where/when it bites, the bait
## it needs, how many you've caught and your personal best. Uncaught fish stay mysterious.

var _root: Control
var _win: PanelContainer
var _prev_mouse := Input.MOUSE_MODE_CAPTURED
var _closing := false

func _ready() -> void:
	layer = 40
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = UiStyle.DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: close())
	_root.add_child(dim)
	_win = UiStyle.panel(UiStyle.window_box())
	_root.add_child(_win)
	var v := UiStyle.vbox(12)
	_win.add_child(v)
	# header
	var head := UiStyle.hbox(12)
	v.add_child(head)
	var tv := UiStyle.vbox(0)
	head.add_child(tv)
	tv.add_child(UiStyle.outlined(UiStyle.label("Fishing Journal", 34, UiStyle.CREAM, "bold"), UiStyle.WOOD_DARK, 8))
	tv.add_child(UiStyle.label("%d of %d species  ·  %d fish caught" % [FishingJournal.species_caught(), FishingJournal.species_total(), FishingJournal.total_caught()], 17, UiStyle.INK_SOFT, "text"))
	head.add_child(UiStyle.expander())
	var now := UiStyle.panel(UiStyle.box(UiStyle.CREAM_2, 14, UiStyle.CREAM_3, 2, 0, 8))
	var mgr := get_tree().root.get_node_or_null("Main/WorldRoot/Fishing")
	var weather: String = mgr.current_weather() if mgr else "clear"
	now.add_child(UiStyle.label("Now: %s, %s" % [FishingSpecies.time_bucket(GameState.hour_float()).capitalize(), weather.capitalize()], 16, UiStyle.INK, "body"))
	now.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(now)
	var close_b := UiStyle.button("Close")
	close_b.pressed.connect(close)
	close_b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(close_b)
	# grid
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	v.add_child(grid)
	for f in FishingSpecies.FISH:
		grid.add_child(_card(f))
	v.add_child(_finds_strip())
	v.add_child(UiStyle.label("Better bait reaches higher tiers  ·  Rare bubbling pools give rarer fish  ·  Q changes bait while holding a rod", 15, UiStyle.INK_SOFT, "text"))
	# open
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var me := Net.local_player()
	if me and me.has_method("set_input_locked"): me.set_input_locked(true)
	Events.ui_panel_toggled.emit("fishing_journal", true)
	FishingFx.sound("ui_click")
	await get_tree().process_frame
	_layout()
	get_viewport().size_changed.connect(_layout)
	_win.pivot_offset = _win.size / 2.0
	_win.scale = Vector2(0.9, 0.9)
	_win.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_win, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_win, "modulate:a", 1.0, 0.15)

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	_win.reset_size()
	_win.position = ((vs - _win.size) / 2.0).floor()

func _card(f: Dictionary) -> Control:
	var caught := FishingJournal.count(f.id) > 0
	var stars := int(f.stars)
	var rc: Color = FishingSpecies.RARITY_COLORS[stars]
	var card := UiStyle.panel(UiStyle.box(UiStyle.CREAM_2 if caught else Color("efe3cc"), 16, rc if caught else UiStyle.CREAM_3, 3 if caught else 2, 0, 10))
	card.custom_minimum_size = Vector2(250, 0)
	var v := UiStyle.vbox(3)
	card.add_child(v)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(220, 64)
	pic.draw.connect(_draw_fish.bind(pic, f, caught))
	v.add_child(pic)
	var top := UiStyle.hbox(6)
	v.add_child(top)
	top.add_child(UiStyle.label(String(f.name) if caught else "???", 20, UiStyle.INK if caught else UiStyle.INK_SOFT, "bold"))
	top.add_child(UiStyle.expander())
	top.add_child(FishingFx.stars_control(stars, 5, 7.0, rc, UiStyle.CREAM_3))
	var where := ", ".join((f.where as Array).map(func(w): return String(FishingSpecies.WATER_NAMES.get(w, w))))
	var when := "Any time" if (f.time as Array).is_empty() else ", ".join((f.time as Array).map(func(t): return String(t).capitalize()))
	var hint := UiStyle.label("%s\n%s" % [where, when], 14, UiStyle.INK_SOFT, "text")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(220, 0)
	v.add_child(hint)
	var need := "Tier %d  ·  %s" % [int(f.tier), ItemDB.display_name(FishingSpecies.bait_for_tier(int(f.tier))) if int(f.tier) > 1 else "any bait"]
	v.add_child(UiStyle.label(need, 14, rc.darkened(0.3), "bold"))
	if caught:
		v.add_child(UiStyle.label("Caught %d  ·  Best %s" % [FishingJournal.count(f.id), FishingSpecies.format_size(FishingJournal.best(f.id))], 15, UiStyle.INK, "body"))
	else:
		v.add_child(UiStyle.label("Not caught yet", 15, UiStyle.INK_SOFT, "body"))
	return card

## SPEC v23: oddities that came up on the line. Found ones show their name and count; the rest stay "???".
func _finds_strip() -> Control:
	var box := UiStyle.vbox(6)
	var fd = GameState.profile.get("fishing", {}).get("finds", {}) if GameState.profile.get("fishing", {}) is Dictionary else {}
	var counts: Dictionary = fd.get("count", {}) if fd is Dictionary else {}
	var returned: Dictionary = fd.get("returned", {}) if fd is Dictionary else {}
	var notes: Dictionary = fd.get("notes", {}) if fd is Dictionary else {}
	var total := 0
	for k in counts: total += int(counts[k])
	box.add_child(UiStyle.label("Finds  ·  %d brought up  ·  %d of %d bottle notes read  ·  %d of %d lost things returned" % [total, notes.size(),
		FishingFinds.BOTTLE_NOTES.size(), returned.size(), FishingFinds.LOST_ITEMS.size()], 18, UiStyle.INK, "bold"))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 6)
	flow.custom_minimum_size = Vector2(1040, 0)
	box.add_child(flow)
	var ids: Array = FishingFinds.FINDS.keys()
	for e in FishingFinds.SEASONAL: ids.append(e[0])
	for id in ids:
		var n := int(counts.get(id, 0))
		var nm: String = FishingFinds._name(String(id)) if n > 0 else "???"
		var chip := UiStyle.panel(UiStyle.box(UiStyle.CREAM_2 if n > 0 else Color("efe3cc"), 10, UiStyle.CREAM_3, 2, 0, 6))
		chip.add_child(UiStyle.label(("%s x%d" % [nm, n]) if n > 0 else nm, 14, UiStyle.INK if n > 0 else UiStyle.INK_SOFT, "body"))
		flow.add_child(chip)
	return box

func _draw_fish(c: Control, f: Dictionary, caught: bool) -> void:
	var ctr := c.size / 2.0
	var body: Color = f.body if caught else Color("8c7b66")
	var belly: Color = f.belly if caught else Color("8c7b66")
	var fin: Color = f.fin if caught else Color("7a6a57")
	var L := 62.0
	var H := 18.0
	match String(f.get("shape", "slim")):
		"round": H = 24.0
		"perch", "sun": H = 22.0
		"moon": H = 28.0; L = 52.0
		"sturgeon": L = 76.0; H = 15.0
		"catfish": L = 68.0; H = 17.0
	var tail := PackedVector2Array([ctr + Vector2(L * 0.42, 0), ctr + Vector2(L * 0.72, -H * 0.9), ctr + Vector2(L * 0.62, 0), ctr + Vector2(L * 0.72, H * 0.9)])
	c.draw_colored_polygon(tail, fin)
	c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-L * 0.15, -H * 0.85), ctr + Vector2(-L * 0.02, -H * 1.55), ctr + Vector2(L * 0.2, -H * 0.8)]), fin)
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(ctr + Vector2(cos(a) * L * 0.5, sin(a) * H))
	c.draw_colored_polygon(pts, body)
	var bp := PackedVector2Array()
	for i in 15:
		var a := PI * i / 14.0
		bp.append(ctr + Vector2(cos(a) * L * 0.42, H * 0.15 + sin(a) * H * 0.7))
	c.draw_colored_polygon(bp, belly.lerp(body, 0.15))
	if caught:
		c.draw_circle(ctr + Vector2(-L * 0.32, -H * 0.2), 4.2, Color.WHITE)
		c.draw_circle(ctr + Vector2(-L * 0.33, -H * 0.2), 2.4, Color("1d1a22"))
		if f.has("glow"):
			c.draw_arc(ctr, L * 0.6, 0, TAU, 40, Color(f.glow, 0.35), 4.0, true)
	else:
		c.draw_string(UiStyle.font("bold"), ctr + Vector2(-8, 9), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, 0.8))

func _input(e: InputEvent) -> void:
	if _closing: return
	if (e is InputEventKey and e.pressed and not e.echo and ((e as InputEventKey).keycode == KEY_ESCAPE)) or e.is_action_pressed("fishing_journal"):
		get_viewport().set_input_as_handled()
		close()

func close() -> void:
	if _closing: return
	_closing = true
	var me := Net.local_player()
	if me and me.has_method("set_input_locked"): me.set_input_locked(false)
	Input.mouse_mode = _prev_mouse
	Events.ui_panel_toggled.emit("fishing_journal", false)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_win, "modulate:a", 0.0, 0.15)
	tw.tween_property(_win, "scale", Vector2(0.95, 0.95), 0.15)
	tw.chain().tween_callback(queue_free)
