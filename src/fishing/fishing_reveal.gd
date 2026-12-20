class_name FishingReveal
extends CanvasLayer
## Catch reveal card: the 3D fish turning in a little aquarium window, its name, rarity stars,
## size (+ personal best) and XP. Pops in with a bounce, then floats away. Click to dismiss.

static var _active: FishingReveal = null

## info: {id, size, xp, new_species, new_best, previous_best, in_pool}
static func show_catch(info: Dictionary) -> FishingReveal:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return null
	if _active and is_instance_valid(_active):
		_active.queue_free()
	var c := FishingReveal.new()
	c.info = info
	tree.root.add_child(c)
	_active = c
	return c

var info: Dictionary = {}
var hold_secs := 3.6
var _card: PanelContainer
var _spin: Node3D
var _fish: Node3D
var _t := 0.0
var _closing := false
var _deco: Control

func _ready() -> void:
	layer = 61
	var id: String = info.get("id", "minnow")
	var sp := FishingSpecies.get_fish(id)
	var stars: int = int(sp.get("stars", 1))
	var rc: Color = FishingSpecies.RARITY_COLORS[clampi(stars, 1, 5)]
	_card = UiStyle.panel(UiStyle.window_box())
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.custom_minimum_size = Vector2(380, 0)
	add_child(_card)
	var v := UiStyle.vbox(4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.add_child(v)
	# ribbon
	var ribbon_text := ""
	if info.get("new_species", false): ribbon_text = "New species!"
	elif info.get("new_best", false): ribbon_text = "New personal best!"
	if ribbon_text != "":
		var rib := UiStyle.panel(UiStyle.box(UiStyle.GOLD, 14, UiStyle.GOLD_DARK, 0, 0, 6))
		var sb := rib.get_theme_stylebox("panel") as StyleBoxFlat
		sb.border_width_bottom = 4
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		rib.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var rl := UiStyle.label(ribbon_text, 18, Color.WHITE, "bold")
		UiStyle.outlined(rl, UiStyle.GOLD_DARK, 5)
		rib.add_child(rl)
		v.add_child(rib)
	# aquarium
	var aq := UiStyle.panel(UiStyle.box(Color("bfe6f2"), 20, Color("8fcbe0"), 3, 0, 0))
	aq.custom_minimum_size = Vector2(336, 176)
	aq.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(aq)
	var deco := Control.new()
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deco.draw.connect(_draw_aquarium.bind(deco, rc))
	_deco = deco
	aq.add_child(deco)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aq.add_child(svc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.size = Vector2i(336, 176)
	svc.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 28.0
	vp.add_child(cam)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.7, 0.5, 0)
	key.light_energy = 1.25
	key.light_color = Color("fff1d6")
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(-0.3, PI + 0.4, 0)
	rim.light_energy = 0.7
	rim.light_color = Color("bfe8ff")
	vp.add_child(rim)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff1d6")
	env.environment.ambient_light_energy = 0.75
	vp.add_child(env)
	_spin = Node3D.new()
	vp.add_child(_spin)
	_fish = FishingModels.fish(id, 1.0)
	_spin.add_child(_fish)
	cam.position = Vector3(0, 0.16, 1.95)
	cam.look_at(Vector3(0, 0.0, 0))
	# name
	var name_l := UiStyle.label(String(sp.get("name", ItemDB.display_name(id))), 32, UiStyle.INK, "bold")
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	# stars + rarity
	var sr := UiStyle.hbox(8)
	sr.alignment = BoxContainer.ALIGNMENT_CENTER
	sr.add_child(FishingFx.stars_control(stars, 5, 11.0, rc, UiStyle.CREAM_3))
	var rl2 := UiStyle.label(String(FishingSpecies.RARITY[clampi(stars, 1, 5)]), 18, rc.darkened(0.15), "bold")
	sr.add_child(rl2)
	v.add_child(sr)
	# size row
	var size_cm: float = float(info.get("size", 0.0))
	var sz := UiStyle.hbox(10)
	sz.alignment = BoxContainer.ALIGNMENT_CENTER
	var chip := UiStyle.panel(UiStyle.box(UiStyle.CREAM_2, 12, UiStyle.CREAM_3, 2, 0, 6))
	(chip.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 14
	(chip.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 14
	chip.add_child(UiStyle.label(FishingSpecies.format_size(size_cm), 20, UiStyle.INK, "bold"))
	sz.add_child(chip)
	var prev := float(info.get("previous_best", 0.0))
	var best_text := ""
	if info.get("new_best", false) and prev > 0.0:
		best_text = "Old best %s" % FishingSpecies.format_size(prev)
	elif not info.get("new_species", false):
		best_text = "Best %s" % FishingSpecies.format_size(maxf(prev, size_cm))
	if best_text != "":
		sz.add_child(UiStyle.label(best_text, 16, UiStyle.INK_SOFT, "text"))
	v.add_child(sz)
	# xp + journal
	var foot := UiStyle.hbox(14)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_child(UiStyle.label("+%d Fishing XP" % int(info.get("xp", 0)), 16, UiStyle.skill_color("fishing").darkened(0.2), "bold"))
	foot.add_child(UiStyle.label("Journal %d/%d" % [FishingJournal.species_caught(), FishingJournal.species_total()], 16, UiStyle.INK_SOFT, "text"))
	if info.get("in_pool", false):
		foot.add_child(UiStyle.label("Pool catch", 16, Color("3aa6b8"), "bold"))
	v.add_child(foot)
	# animate in
	await get_tree().process_frame
	_layout()
	_card.pivot_offset = _card.size / 2.0
	_card.scale = Vector2(0.35, 0.35)
	_card.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_card, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_card, "modulate:a", 1.0, 0.2)
	get_viewport().size_changed.connect(_layout)
	get_tree().create_timer(hold_secs + 0.4).timeout.connect(close)

func _draw_aquarium(c: Control, rc: Color) -> void:
	var s := c.size
	var ctr := s / 2.0
	for i in 6:
		var k := 1.0 - i / 6.0
		c.draw_circle(ctr, s.y * 0.55 * k, Color(1, 1, 1, 0.07))
	c.draw_circle(ctr + Vector2(0, s.y * 0.05), s.y * 0.36, Color(rc, 0.18))
	# sand + weeds
	var sand := PackedVector2Array()
	for i in 21:
		sand.append(Vector2(s.x * i / 20.0, s.y - 18.0 + sin(i * 0.9) * 3.0))
	sand.append(Vector2(s.x, s.y)); sand.append(Vector2(0, s.y))
	c.draw_colored_polygon(sand, Color("f1dcae"))
	for x in [26.0, 44.0, s.x - 40.0, s.x - 26.0]:
		var pts := PackedVector2Array()
		for j in 8:
			pts.append(Vector2(x + sin(_t * 1.6 + j * 0.8 + x) * 4.0, s.y - 14.0 - j * 9.0))
		c.draw_polyline(pts, Color("6fae46"), 4.0, true)
	for i in 5:
		var bx := fmod(i * 67.0 + 20.0, s.x)
		var by := s.y - fmod(_t * 28.0 + i * 37.0, s.y)
		c.draw_arc(Vector2(bx, by), 3.0 + i % 2, 0, TAU, 12, Color(1, 1, 1, 0.55), 1.5, true)

func _layout() -> void:
	var vs := get_viewport().get_visible_rect().size
	_card.position = Vector2((vs.x - _card.size.x) / 2.0, vs.y * 0.12)

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and _t > 0.6:
		close()

func close() -> void:
	if _closing or not is_inside_tree(): return
	_closing = true
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_card, "modulate:a", 0.0, 0.35)
	tw.tween_property(_card, "position:y", _card.position.y - 30.0, 0.35).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)

func _process(delta: float) -> void:
	_t += delta
	if _spin:
		_spin.rotation.y = -PI / 2.0 + sin(_t * 0.9) * 0.7
		_spin.position.y = sin(_t * 2.0) * 0.03
		if _fish and _fish.get_child_count() > 0:
			_fish.rotation.z = sin(_t * 3.0) * 0.08
	if _deco:
		_deco.queue_redraw()
