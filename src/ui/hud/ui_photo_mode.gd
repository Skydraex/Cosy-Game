class_name UiPhotoMode
extends Control
## Photo Mode (P, or Pause > Photo mode). Hides the HUD and every other CanvasLayer, flies a free camera
## within RANGE metres of the player (WASD / Q-E / Shift, RMB drag to look, wheel = FOV), and offers:
##   Camera: FOV, roll, speed, reset      Look: depth of field + focus distance, exposure, filters, vignette, hide player
##   Pose:   emotes / dance / laugh / sit   Time: freeze time of day
##   Capture (Enter / C or the button): PNG into user://photos/ with flash + shutter, toast shows the folder.
## Opened/closed by the HUD (open_photo / close_photo). Emits Events.ui_panel_toggled("photo", …).

signal closed

const RANGE := 25.0
const FILTERS := {
	"None": {"tint": Color(1, 1, 1), "sat": 1.0, "contrast": 1.0, "lift": 0.0, "bloom": 0.0},
	"Warm": {"tint": Color(1.08, 1.0, 0.88), "sat": 1.08, "contrast": 1.02, "lift": 0.02, "bloom": 0.1},
	"Dreamy": {"tint": Color(1.04, 0.97, 1.06), "sat": 0.92, "contrast": 0.9, "lift": 0.07, "bloom": 0.45},
	"Golden Hour": {"tint": Color(1.14, 0.98, 0.78), "sat": 1.15, "contrast": 1.06, "lift": 0.03, "bloom": 0.25},
	"Moonlit": {"tint": Color(0.82, 0.92, 1.15), "sat": 0.7, "contrast": 1.05, "lift": 0.04, "bloom": 0.2},
}
const POSES := [   # hv/ = Hearthvale clip library (Emotes specialist found the missing prefix: every pose fell back to Cheer)
	["Wave", "hv/emote_wave", "Cheer"], ["Dance", "hv/emote_dance", "Cheer"], ["Laugh", "hv/emote_laugh", "Cheer"],
	["Clap", "hv/emote_clap", ""], ["Think", "hv/emote_think", ""], ["Shrug", "hv/emote_shrug", ""],
	["Point", "hv/emote_point", ""], ["Peace", "hv/emote_peace", ""], ["Heart", "hv/emote_heart", ""],
	["Bow", "hv/emote_bow", ""], ["Thumbs up", "hv/emote_thumbsup", ""], ["Yawn", "hv/emote_yawn", ""], ["Sit", "@sit", ""],
]
const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);
uniform float sat = 1.0;
uniform float contrast = 1.0;
uniform float lift = 0.0;
uniform float bloom = 0.0;
uniform float vignette = 0.25;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	if (bloom > 0.0) {
		vec3 soft = textureLod(screen_tex, SCREEN_UV, 3.0).rgb;
		c = mix(c, max(c, soft), bloom * 0.6) + soft * bloom * 0.12;
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, sat);
	c = (c - 0.5) * contrast + 0.5;
	c = c * tint;
	c = c * (1.0 - lift) + lift;
	vec2 d = UV - 0.5;
	float v = smoothstep(0.85, 0.2, length(d * vec2(1.25, 1.0)));
	c *= mix(1.0, v, vignette);
	COLOR = vec4(c, 1.0);
}
"""

var hud: Node
var cam: Camera3D
var _prev_cam: Camera3D
var _player: Node3D
var _filter_layer: CanvasLayer
var _filter_rect: ColorRect
var _mat: ShaderMaterial
var _attrs: CameraAttributesPractical
var _card: PanelContainer
var _hint: PanelContainer
var _flash: ColorRect
var _pages := {}
var _tabs := ButtonGroup.new()
var _yaw := 0.0
var _pitch := 0.0
var _roll := 0.0
var _speed := 4.0
var _looking := false
var _hidden_layers: Array = []
var _freeze := false
var _frozen_time := {}
var _frozen_accum := 0.0
var _player_hidden := false
var _ui_hidden := false
var _filter := "None"
var _vignette := 0.25
var _status: Label

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS

# ------------------------------------------------------------------ open / close
func begin() -> void:
	_player = Net.local_player()
	_prev_cam = get_viewport().get_camera_3d()
	cam = Camera3D.new()
	cam.name = "PhotoCamera"
	_attrs = CameraAttributesPractical.new()
	cam.attributes = _attrs
	get_tree().root.add_child(cam)
	if _prev_cam:
		cam.global_transform = _prev_cam.global_transform
		cam.fov = _prev_cam.fov
		cam.near = _prev_cam.near
		cam.far = _prev_cam.far
		if _prev_cam.attributes is CameraAttributesPractical:
			var pa := _prev_cam.attributes as CameraAttributesPractical
			_attrs.exposure_multiplier = pa.exposure_multiplier
	else:
		var base := _player.global_position if _player else Vector3.ZERO
		cam.look_at_from_position(base + Vector3(0, 2.5, 5), base + Vector3(0, 1, 0))
	var e := cam.global_rotation
	_yaw = e.y
	_pitch = e.x
	_roll = 0.0
	cam.current = true
	# hide every other CanvasLayer (HUD widgets, other teams' overlays)
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if l == hud or not l.visible: continue
		_hidden_layers.append(l)
		l.visible = false
	# filter layer under the photo UI
	_filter_layer = CanvasLayer.new()
	_filter_layer.layer = 9
	get_tree().root.add_child(_filter_layer)
	_filter_rect = ColorRect.new()
	_filter_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_filter_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SHADER
	_mat.shader = sh
	_filter_rect.material = _mat
	_filter_layer.add_child(_filter_rect)
	_build_ui()
	_apply_filter()
	UiStyle.sfx("ui_open")

func end() -> void:
	if _freeze: _set_freeze(false)
	if _player_hidden and is_instance_valid(_player): _player.visible = true
	for l in _hidden_layers:
		if is_instance_valid(l): l.visible = true
	_hidden_layers.clear()
	if is_instance_valid(_prev_cam): _prev_cam.current = true
	if is_instance_valid(cam): cam.queue_free()
	if is_instance_valid(_filter_layer): _filter_layer.queue_free()
	UiStyle.sfx("ui_close")
	closed.emit()

# ------------------------------------------------------------------ UI
func _build_ui() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UiStyle.hud_box(0.94, 24))
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 24)
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card.custom_minimum_size = Vector2(380, 0)
	add_child(_card)
	var v := UiStyle.vbox(12)
	_card.add_child(v)
	var head := UiStyle.hbox(10)
	var cam_icon: Control = preload("res://src/ui/hud/ui_camera_icon.gd").new()
	cam_icon.custom_minimum_size = Vector2(38, 38)
	head.add_child(cam_icon)
	head.add_child(UiStyle.label("Photo Mode", 26, UiStyle.INK, "head"))
	v.add_child(head)
	var tabs := UiStyle.hbox(6)
	v.add_child(tabs)
	var body := PanelContainer.new()
	body.theme_type_variation = "InsetPanel"
	body.custom_minimum_size = Vector2(0, 330)
	v.add_child(body)
	for t in [["camera", "Camera"], ["look", "Look"], ["pose", "Pose"], ["time", "Time"]]:
		var b := UiStyle.button(t[1], "TabButton")
		b.toggle_mode = true
		b.button_group = _tabs
		b.set_meta("page", t[0])
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(_show_page.bind(t[0]))
		tabs.add_child(b)
	var stack := MarginContainer.new()
	body.add_child(stack)
	_pages["camera"] = _camera_page()
	_pages["look"] = _look_page()
	_pages["pose"] = _pose_page()
	_pages["time"] = _time_page()
	for k in _pages: stack.add_child(_pages[k])
	var shoot := UiStyle.button("Take photo", "AccentButton")
	shoot.pressed.connect(capture)
	v.add_child(shoot)
	var row := UiStyle.hbox(8)
	var hide_btn := UiStyle.button("Hide panel (Tab)", "")
	hide_btn.add_theme_font_size_override("font_size", 16)
	hide_btn.pressed.connect(_toggle_ui)
	row.add_child(hide_btn)
	row.add_child(UiStyle.expander())
	var done := UiStyle.button("Done", "PrimaryButton")
	done.pressed.connect(end)
	row.add_child(done)
	v.add_child(row)
	_status = UiStyle.label("", 14, UiStyle.INK_SOFT, "text")
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.x = 340
	v.add_child(_status)
	# controls hint bar
	_hint = PanelContainer.new()
	_hint.add_theme_stylebox_override("panel", UiStyle.hud_box(0.9, 18))
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.offset_bottom = -22
	add_child(_hint)
	var hh := UiStyle.hbox(12)
	_hint.add_child(hh)
	for k in [["WASD", "Fly"], ["Q/E", "Down/Up"], ["Shift", "Faster"], ["RMB", "Look"], ["Wheel", "Zoom"], ["Enter", "Photo"], ["Tab", "Hide panel"], ["Esc", "Exit"]]:
		hh.add_child(UiStyle.key_cap(k[0], 14))
		hh.add_child(UiStyle.label(k[1], 16, UiStyle.INK, "body"))
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_show_page("camera")
	UiStyle.pop_in.call_deferred(_card)
	for b in find_children("*", "BaseButton", true, false): UiStyle.juice(b)

func _show_page(key: String) -> void:
	for k in _pages: _pages[k].visible = k == key
	for b in _tabs.get_buttons(): b.set_pressed_no_signal(b.get_meta("page") == key)

func _slider_row(parent: VBoxContainer, text: String, lo: float, hi: float, step: float, val: float, fmt: Callable, cb: Callable) -> HSlider:
	var row := UiStyle.vbox(2)
	var top := UiStyle.hbox(6)
	top.add_child(UiStyle.label(text, 17, UiStyle.INK, "body"))
	top.add_child(UiStyle.expander())
	var vl := UiStyle.label(fmt.call(val), 16, UiStyle.INK_SOFT, "bold")
	top.add_child(vl)
	row.add_child(top)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = val
	s.custom_minimum_size = Vector2(300, 26)
	s.value_changed.connect(func(x: float):
		vl.text = fmt.call(x)
		cb.call(x))
	row.add_child(s)
	parent.add_child(row)
	return s

func _toggle_row(parent: VBoxContainer, text: String, on: bool, cb: Callable) -> CheckButton:
	var row := UiStyle.hbox(6)
	row.add_child(UiStyle.label(text, 17, UiStyle.INK, "body"))
	row.add_child(UiStyle.expander())
	var c := CheckButton.new()
	c.button_pressed = on
	c.toggled.connect(cb)
	row.add_child(c)
	parent.add_child(row)
	return c

func _camera_page() -> Control:
	var p := UiStyle.vbox(10)
	_slider_row(p, "Field of view", 20, 100, 1, cam.fov, func(x: float) -> String: return "%d°" % x, func(x: float): cam.fov = x)
	_slider_row(p, "Roll", -30, 30, 0.5, 0.0, func(x: float) -> String: return "%.1f°" % x, func(x: float): _roll = deg_to_rad(x))
	_slider_row(p, "Fly speed", 1, 12, 0.5, _speed, func(x: float) -> String: return "%.1f m/s" % x, func(x: float): _speed = x)
	var reset := UiStyle.button("Back to my villager", "WoodButton")
	reset.pressed.connect(_reset_camera)
	p.add_child(reset)
	var tip := UiStyle.label("The camera can roam up to %d m from you." % int(RANGE), 15, UiStyle.INK_SOFT, "text")
	p.add_child(tip)
	return p

func _look_page() -> Control:
	var p := UiStyle.vbox(10)
	_toggle_row(p, "Depth of field", false, func(on: bool):
		_attrs.dof_blur_far_enabled = on
		_attrs.dof_blur_near_enabled = on)
	_slider_row(p, "Focus distance", 0.5, 30, 0.1, 4.0, func(x: float) -> String: return "%.1f m" % x, _set_focus)
	_set_focus(4.0)
	_slider_row(p, "Blur strength", 0.0, 0.3, 0.01, 0.1, func(x: float) -> String: return "%d%%" % roundi(x / 0.3 * 100), func(x: float): _attrs.dof_blur_amount = x)
	_attrs.dof_blur_amount = 0.1
	_slider_row(p, "Exposure", 0.4, 2.0, 0.05, _attrs.exposure_multiplier, func(x: float) -> String: return "%.2fx" % x, func(x: float): _attrs.exposure_multiplier = x)
	var fl := UiStyle.hbox(6)
	fl.add_child(UiStyle.label("Filter", 17, UiStyle.INK, "body"))
	fl.add_child(UiStyle.expander())
	var ob := OptionButton.new()
	for f in FILTERS: ob.add_item(f)
	ob.item_selected.connect(func(i: int):
		_filter = ob.get_item_text(i)
		_apply_filter())
	fl.add_child(ob)
	p.add_child(fl)
	_slider_row(p, "Vignette", 0.0, 1.0, 0.01, _vignette, func(x: float) -> String: return "%d%%" % roundi(x * 100), func(x: float):
		_vignette = x
		_apply_filter())
	_toggle_row(p, "Show my villager", true, func(on: bool):
		_player_hidden = not on
		if is_instance_valid(_player): _player.visible = on)
	return p

func _pose_page() -> Control:
	var p := UiStyle.vbox(10)
	p.add_child(UiStyle.label("Strike a pose!", 19, UiStyle.INK, "head"))
	var grid := GridContainer.new()
	grid.columns = 3
	for pose in POSES:
		var b := UiStyle.button(pose[0], "RowButton")
		b.custom_minimum_size = Vector2(108, 36)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.pressed.connect(_pose.bind(pose[1], pose[2]))
		grid.add_child(b)
	p.add_child(grid)
	return p

func _time_page() -> Control:
	var p := UiStyle.vbox(10)
	_toggle_row(p, "Freeze time of day", false, _set_freeze)
	var l := UiStyle.label("Hold the light exactly where you like it while you frame your shot. Time carries on when you leave Photo Mode.", 15, UiStyle.INK_SOFT, "text")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 320
	p.add_child(l)
	var clock := UiStyle.label("", 22, UiStyle.INK, "head")
	clock.name = "Clock"
	p.add_child(clock)
	return p

# ------------------------------------------------------------------ actions
func _set_focus(x: float) -> void:
	_attrs.dof_blur_far_distance = x + 1.5
	_attrs.dof_blur_far_transition = maxf(2.0, x * 0.6)
	_attrs.dof_blur_near_distance = maxf(0.1, x * 0.5)
	_attrs.dof_blur_near_transition = maxf(0.2, x * 0.3)

func _apply_filter() -> void:
	var f: Dictionary = FILTERS.get(_filter, FILTERS["None"])
	var t: Color = f.tint
	_mat.set_shader_parameter("tint", Vector3(t.r, t.g, t.b))
	_mat.set_shader_parameter("sat", f.sat)
	_mat.set_shader_parameter("contrast", f.contrast)
	_mat.set_shader_parameter("lift", f.lift)
	_mat.set_shader_parameter("bloom", f.bloom)
	_mat.set_shader_parameter("vignette", _vignette)
	_filter_rect.visible = _filter != "None" or _vignette > 0.001

func _pose(anim: String, fallback: String) -> void:
	if not is_instance_valid(_player): return
	if anim == "@sit":
		if _player.has_method("emote"): _player.emote("sit")
		return
	if _player.has_method("play_action"):
		var a := anim
		var model = _player.get("model")
		if model and model.has_method("_has_anim") and not model._has_anim(anim) and fallback != "":
			a = fallback
		_player.play_action(a, 6.0, "", true)

func _set_freeze(on: bool) -> void:
	_freeze = on
	if on:
		_frozen_time = GameState.world.time.duplicate()
		_frozen_accum = GameState._minute_accum

func _reset_camera() -> void:
	if not is_instance_valid(_player): return
	var base := _player.global_position
	var fwd: Vector3 = _player.get_forward() if _player.has_method("get_forward") else Vector3.FORWARD
	cam.look_at_from_position(base + fwd * 3.2 + Vector3(0, 1.6, 0), base + Vector3(0, 1.1, 0))
	_yaw = cam.global_rotation.y
	_pitch = cam.global_rotation.x

func _toggle_ui() -> void:
	_ui_hidden = not _ui_hidden
	_card.visible = not _ui_hidden
	_hint.visible = not _ui_hidden

func capture() -> void:
	var was_card := _card.visible
	_card.visible = false
	_hint.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var gallery := get_tree().get_first_node_in_group("profiles")   # v22: every shot goes to the private gallery (Social)
	if gallery and img: gallery.add_photo(img)
	DirAccess.make_dir_recursive_absolute("user://photos")
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := "user://photos/hearthvale_%s.png" % stamp
	var err := img.save_png(path)
	_card.visible = was_card
	_hint.visible = not _ui_hidden
	_flash.color.a = 0.85
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.45)
	UiStyle.sfx("shutter")
	UiStyle.sfx("camera_shutter")
	var folder := ProjectSettings.globalize_path("user://photos")
	if err == OK:
		_status.text = "Saved to %s" % ProjectSettings.globalize_path(path)
		# one toast per shot: the gallery (Social, v22) announces it; this one only when there is no gallery
		if gallery == null: Events.toast.emit("Photo saved to %s" % folder, "good")
	else:
		_status.text = "Couldn't save the photo (%s)." % error_string(err)

# ------------------------------------------------------------------ input + camera
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			_looking = e.pressed
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if e.pressed else Input.MOUSE_MODE_VISIBLE
			get_viewport().set_input_as_handled()
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam.fov = clampf(cam.fov - 2.0, 20.0, 100.0)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam.fov = clampf(cam.fov + 2.0, 20.0, 100.0)
	elif e is InputEventMouseMotion and _looking:
		_yaw -= e.relative.x * 0.004
		_pitch = clampf(_pitch - e.relative.y * 0.004, -1.45, 1.45)
		get_viewport().set_input_as_handled()

## Keys routed from the HUD's _input (so text fields elsewhere are never affected).
func handle_key(e: InputEventKey) -> bool:
	match e.keycode:
		KEY_ESCAPE, KEY_P:
			end()
			return true
		KEY_ENTER, KEY_KP_ENTER, KEY_C:
			capture()
			return true
		KEY_TAB:
			_toggle_ui()
			return true
	return false

func _process(delta: float) -> void:
	if not is_instance_valid(cam): return
	if _freeze and not _frozen_time.is_empty():
		GameState.world.time = _frozen_time.duplicate()
		GameState._minute_accum = _frozen_accum
	var clock: Label = _pages.get("time").find_child("Clock", true, false) if _pages.has("time") else null
	if clock: clock.text = GameState.clock_text()
	var dir := Vector3.ZERO
	var fe := get_viewport().gui_get_focus_owner()
	if not (fe is LineEdit):
		if Input.is_physical_key_pressed(KEY_W): dir.z -= 1
		if Input.is_physical_key_pressed(KEY_S): dir.z += 1
		if Input.is_physical_key_pressed(KEY_A): dir.x -= 1
		if Input.is_physical_key_pressed(KEY_D): dir.x += 1
		if Input.is_physical_key_pressed(KEY_E): dir.y += 1
		if Input.is_physical_key_pressed(KEY_Q): dir.y -= 1
	var sp := _speed * (2.5 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
	cam.rotation = Vector3(_pitch, _yaw, _roll)
	if dir != Vector3.ZERO:
		var b := cam.global_transform.basis
		var move := (b.x * dir.x + b.z * dir.z).normalized() * Vector2(dir.x, dir.z).length() + Vector3.UP * dir.y
		cam.global_position += move.normalized() * sp * delta
	if is_instance_valid(_player):
		var center := _player.global_position + Vector3(0, 1.2, 0)
		var off := cam.global_position - center
		if off.length() > RANGE:
			cam.global_position = center + off.normalized() * RANGE
	var w := get_tree().root.get_node_or_null("Main/WorldRoot/World")
	if w and w.has_method("height_at"):
		var gy := float(w.height_at(cam.global_position.x, cam.global_position.z)) + 0.3
		if cam.global_position.y < gy: cam.global_position.y = gy
