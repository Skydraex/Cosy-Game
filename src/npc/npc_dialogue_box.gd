class_name NpcDialogueBox
extends CanvasLayer
## Villager dialogue box (one per machine; dialogue is local per player).
## Bottom-centre cream panel in the UI team's style: live 3D portrait (SubViewport), name + title,
## friendship hearts, typewriter text, choice buttons, "E ▸" continue hint.
## NpcManager drives the flow: show_line() then await `advanced` / `chose(index)` / `closed`.

signal advanced
signal chose(index: int)
signal close_requested

const CHARS_PER_SEC := 52.0
const PANEL_W := 1000.0
const PORTRAIT := 196.0

var is_open := false
var _root: Control
var _catcher: Control
var _panel: PanelContainer
var _portrait_frame: PanelContainer
var _vp: SubViewport
var _cam: Camera3D
var _model: CharacterModel
var _name: Label
var _title: Label
var _hearts: NpcHearts
var _text: RichTextLabel
var _choices: VBoxContainer
var _hint: HBoxContainer
var _typing := false
var _tw: Tween
var _choice_count := 0
var _appear_tw: Tween
var _frame_t := 0.0
var _talk_t := 0.0
var _last_choices: Array = []
var _voice_t := 0.0
var voice_pitch := 1.0

func _ready() -> void:
	layer = 12
	name = "NPCDialogue"
	_build()
	_root.visible = false

# ------------------------------------------------------------------ public
func open_for(v: Dictionary, hearts_level: int, hearts_progress: float) -> void:
	_name.text = String(v.get("name", "?"))
	voice_pitch = float(v.get("voice_pitch", 1.0))
	_title.text = String(v.get("title", ""))
	_title.visible = _title.text != ""
	var pc := Color(String(v.get("portrait_color", "#c4925f")))
	(_portrait_frame.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = pc.lightened(0.55)
	(_portrait_frame.get_theme_stylebox("panel") as StyleBoxFlat).border_color = pc.lightened(0.1)
	_model.set_appearance(v.get("appearance", {}))
	_model.set_held("")
	_model.play_locomotion()
	_hearts.set_value(hearts_level, hearts_progress)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if not is_open:
		is_open = true
		_root.visible = true
		_panel.pivot_offset = Vector2(PANEL_W * 0.5, _panel.size.y)
		_panel.scale = Vector2(0.92, 0.85)
		_panel.modulate.a = 0.0
		if _appear_tw: _appear_tw.kill()
		_appear_tw = create_tween().set_parallel()
		_appear_tw.tween_property(_panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_appear_tw.tween_property(_panel, "modulate:a", 1.0, 0.18)
	_frame_portrait.call_deferred()

func set_hearts(level: int, progress: float) -> void:
	_hearts.set_value(level, progress)

## Show one line; `choices` (Array of String) turns into buttons once the text has finished typing.
func show_line(text: String, choices: Array = [], gesture := "") -> void:
	_text.text = text
	_text.visible_characters = 0
	for c in _choices.get_children():
		c.queue_free()
	_choice_count = choices.size()
	_last_choices = choices
	_choices.visible = false
	_hint.visible = false
	_typing = true
	if _tw: _tw.kill()
	var n := _text.get_total_character_count()
	_tw = create_tween()
	_tw.tween_property(_text, "visible_characters", n, maxf(0.15, n / CHARS_PER_SEC))
	_tw.tween_callback(_finish_typing.bind(choices))
	_talk_t = minf(2.5, n / CHARS_PER_SEC)
	if gesture != "" and NpcVillager.model_has(_model, gesture):
		_model.play(gesture, false)
		get_tree().create_timer(CharacterModel.anim_length(gesture)).timeout.connect(func():
			if is_open and _model.current_action() == gesture: _model.play_locomotion())
	else:
		_model.play_upper("Interact")

func close() -> void:
	if not is_open: return
	is_open = false
	if _tw: _tw.kill()
	if _appear_tw: _appear_tw.kill()
	_appear_tw = create_tween().set_parallel()
	_appear_tw.tween_property(_panel, "scale", Vector2(0.95, 0.9), 0.14)
	_appear_tw.tween_property(_panel, "modulate:a", 0.0, 0.14)
	_appear_tw.chain().tween_callback(func():
		if not is_open:
			_root.visible = false
			_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED)

# ------------------------------------------------------------------ flow
func _finish_typing(choices: Array) -> void:
	_typing = false
	_text.visible_characters = -1
	_model.stop_upper()
	if choices.is_empty():
		_hint.visible = true
		return
	_choices.visible = true
	for i in choices.size():
		var b := Button.new()
		b.theme_type_variation = "RowButton"
		b.text = "%d.  %s" % [i + 1, String(choices[i])]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_ALL
		b.add_theme_font_override("font", UiStyle.font("body"))
		b.add_theme_font_size_override("font_size", 21)
		b.add_theme_color_override("font_color", UiStyle.INK)
		b.add_theme_color_override("font_hover_color", UiStyle.WOOD_DARK)
		b.pressed.connect(_on_choice.bind(i))
		_choices.add_child(b)
	if _choices.get_child_count() > 0:
		(_choices.get_child(0) as Button).grab_focus.call_deferred()

func _on_choice(i: int) -> void:
	if not is_open or _typing: return
	UiStyle.sfx("ui_click")
	chose.emit(i)

func _skip_or_advance() -> void:
	if _typing:
		if _tw: _tw.kill()
		_tw = null
		_finish_typing(_last_choices)
		return
	if _choice_count == 0:
		UiStyle.sfx("ui_click")
		advanced.emit()

func _input(e: InputEvent) -> void:
	if not is_open: return
	if e is InputEventKey and e.pressed and not e.echo:
		var k := (e as InputEventKey)
		if k.keycode == KEY_ESCAPE:
			close_requested.emit()
		elif k.physical_keycode == KEY_E or k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
			var fo := get_viewport().gui_get_focus_owner()
			if _choice_count > 0 and not _typing and fo is Button and _choices.is_ancestor_of(fo):
				(fo as Button).pressed.emit()
			else:
				_skip_or_advance()
		elif k.keycode >= KEY_1 and k.keycode <= KEY_9:
			var i := k.keycode - KEY_1
			if not _typing and i < _choice_count: _on_choice(i)
		elif k.keycode in [KEY_UP, KEY_DOWN, KEY_W, KEY_S, KEY_TAB]:
			return    # let focus navigation through
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.pressed:
		var jb := e as InputEventJoypadButton
		if jb.button_index == JOY_BUTTON_B:
			close_requested.emit()
			get_viewport().set_input_as_handled()
		elif jb.button_index == JOY_BUTTON_A and (_typing or _choice_count == 0):
			_skip_or_advance()
			get_viewport().set_input_as_handled()

func _on_catcher_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_skip_or_advance()

func _process(delta: float) -> void:
	if not is_open: return
	_frame_t += delta
	if _typing:
		_voice_t -= delta
		if _voice_t <= 0.0:
			_voice_t = randf_range(0.075, 0.105)
			Audio.play("talk", null, -5.0, voice_pitch * randf_range(0.95, 1.06))
	# portrait: gentle idle sway so the bust feels alive
	if _model:
		_model.rotation.y = sin(_frame_t * 0.6) * 0.12

# ------------------------------------------------------------------ build
func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_catcher = Control.new()
	_catcher.name = "ClickCatcher"
	_catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_catcher.gui_input.connect(_on_catcher_input)
	_root.add_child(_catcher)
	# soft vignette at the bottom so the panel reads over bright scenes
	var shade := TextureRect.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top = -330
	var g := Gradient.new()
	g.set_color(0, Color(0.16, 0.1, 0.06, 0.0))
	g.set_color(1, Color(0.16, 0.1, 0.06, 0.38))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_root.add_child(shade)

	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.add_theme_stylebox_override("panel", UiStyle.window_box())
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -PANEL_W * 0.5
	_panel.offset_right = PANEL_W * 0.5
	_panel.offset_bottom = -34
	_panel.offset_top = -34 - 236
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.gui_input.connect(_on_catcher_input)
	_root.add_child(_panel)

	var row := UiStyle.hbox(22)
	_panel.add_child(row)

	# portrait
	var ps := UiStyle.box(Color("f6d7c8"), 22, Color("e8b9a6"), 5, 0, 0)
	_portrait_frame = UiStyle.panel(ps)
	_portrait_frame.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_portrait_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	row.add_child(_portrait_frame)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_frame.add_child(svc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.size = Vector2i(int(PORTRAIT) * 2, int(PORTRAIT) * 2)
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	svc.add_child(_vp)
	_build_portrait_scene()

	# right column
	var col := UiStyle.vbox(6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var head := UiStyle.hbox(12)
	col.add_child(head)
	_name = UiStyle.label("Name", 32, UiStyle.WOOD_DARK, "bold")
	head.add_child(_name)
	_title = UiStyle.label("Title", 20, UiStyle.INK_SOFT, "body")
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tbox := UiStyle.panel(UiStyle.box(UiStyle.CREAM_2, 12, UiStyle.CREAM_3, 2, 0, 4))
	(tbox.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 12
	(tbox.get_theme_stylebox("panel") as StyleBoxFlat).content_margin_right = 12
	tbox.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tbox.add_child(_title)
	head.add_child(tbox)
	_title.visibility_changed.connect(func(): tbox.visible = _title.visible)
	head.add_child(UiStyle.expander())
	_hearts = NpcHearts.new()
	_hearts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_hearts)

	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(0, 92)
	_text.add_theme_font_override("normal_font", UiStyle.font("text"))
	_text.add_theme_font_size_override("normal_font_size", 24)
	_text.add_theme_color_override("default_color", UiStyle.INK)
	_text.add_theme_constant_override("line_separation", 4)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	col.add_child(_text)

	_choices = UiStyle.vbox(6)
	col.add_child(_choices)

	_hint = UiStyle.hbox(8)
	_hint.alignment = BoxContainer.ALIGNMENT_END
	_hint.add_child(UiStyle.key_cap("E", 16))
	_hint.add_child(UiStyle.label("Continue  ▸", 18, UiStyle.INK_SOFT, "body"))
	_hint.visible = false
	col.add_child(_hint)

func _build_portrait_scene() -> void:
	var root := Node3D.new()
	_vp.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe9d6")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color("fff1dc")
	key.light_energy = 1.25
	key.rotation_degrees = Vector3(-28, 30, 0)
	root.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("ffc98f")
	rim.light_energy = 0.9
	rim.rotation_degrees = Vector3(-15, 160, 0)
	root.add_child(rim)
	_model = CharacterModel.new()
	_model.allow_child = true     # facecustom (SPEC v15): the speaking villager may be a child
	root.add_child(_model)
	_cam = Camera3D.new()
	_cam.fov = 26
	_cam.position = Vector3(0, 1.75, 2.4)
	root.add_child(_cam)
	_cam.current = true

func _frame_portrait() -> void:
	await get_tree().process_frame
	if not is_instance_valid(_model): return
	var head := _model.head_position()
	var h := head.y
	if h < 0.6 or h > 4.0: h = 1.65
	_cam.position = Vector3(0.0, h + 0.12, 2.35)
	_cam.look_at(Vector3(0, h - 0.18, 0), Vector3.UP)
