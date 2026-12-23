class_name UiCharacterPreview
extends Control
## Live 3D character preview in its own SubViewport/world: soft studio lighting, grassy pedestal,
## drag to rotate, idle / cheer animations. Uses the Player team's CharacterModel when present,
## otherwise falls back to a plain KayKit character so menus never look empty.

const MODEL_SCRIPT := "res://src/player/character_model.gd"
const FALLBACK_GLB := "res://assets/kaykit/characters/Knight.glb"

var viewport: SubViewport
var container: SubViewportContainer
var pivot: Node3D
var model: Node3D
var camera: Camera3D
var _yaw := 0.35
var _yaw_vel := 0.0
var _dragging := false
var _anim_player: AnimationPlayer
var _idle_timer: SceneTreeTimer
var _pending_appearance = null
var _framed := false
var _cam_dist := 5.0
var _cam_height := 1.2
var _target_height := 1.0
var show_pedestal := true
var _face_t := 0.0            # 0 = full body framing, 1 = face close-up (creator Face/Makeup tabs)
var _face_tween: Tween
var _env: Environment
var zoom := 1.0:
	set(v):
		zoom = clampf(v, 0.7, 1.6)
		_place_camera()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var bg := TextureRect.new()
	bg.texture = _make_bg()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	container = SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(viewport)
	_build_stage()
	_spawn_model()
	var hint := UiStyle.label("Drag to turn", 15, Color(UiStyle.INK_SOFT, 0.75), "text")
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.position.y -= 34
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)

func _make_bg() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color("f6f3f6"))      # neutral-cool backdrop so warm skin separates from it (AD round 19)
	g.set_color(1, Color("d6d2e2"))
	g.add_point(0.55, Color("e8e4ee"))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.42)
	t.fill_to = Vector2(1.05, 1.0)
	t.width = 256
	t.height = 256
	return t

func _build_stage() -> void:
	var root := Node3D.new()
	viewport.add_child(root)
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9c6e8")      # facecustom (AD round 65): cooler, as the approved eyekit_8 stage
	env.ambient_light_energy = 0.24
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.80
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color("fff0e0")            # soft neutral-warm key (was ffe2b8: skin read tan-orange)
	key.light_energy = 0.62
	key.rotation_degrees = Vector3(-38, 35, 0)
	key.shadow_enabled = true
	key.shadow_blur = 2.0
	key.directional_shadow_max_distance = 20
	root.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("a9b8ec")       # cool blue-lavender fill
	fill.light_energy = 0.32
	fill.rotation_degrees = Vector3(-15, -140, 0)
	root.add_child(fill)
	var rim := OmniLight3D.new()
	rim.light_color = Color("f4ece6")
	rim.light_energy = 0.18
	rim.omni_range = 8
	rim.position = Vector3(-1.5, 3.0, -2.5)
	root.add_child(rim)
	camera = Camera3D.new()
	camera.fov = 30
	root.add_child(camera)
	pivot = Node3D.new()
	root.add_child(pivot)
	if show_pedestal:
		_build_pedestal(root)

func _build_pedestal(root: Node3D) -> void:
	var rim := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.25; cm.bottom_radius = 1.32; cm.height = 0.22; cm.radial_segments = 48
	rim.mesh = cm
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("b07c4f")
	wood.roughness = 0.8
	rim.material_override = wood
	rim.position.y = -0.11
	root.add_child(rim)
	var grass := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 1.16; gm.bottom_radius = 1.16; gm.height = 0.06; gm.radial_segments = 48
	grass.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color("8cc56a")
	gmat.roughness = 0.9
	grass.material_override = gmat
	grass.position.y = 0.0
	root.add_child(grass)
	# a few tiny flowers
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cols := [Color("ffd65c"), Color("ffffff"), Color("f59ab5"), Color("b9a2ff")]
	for i in 9:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.65, 1.05)
		var f := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05; sm.height = 0.08; sm.radial_segments = 8; sm.rings = 4
		f.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = cols[i % cols.size()]
		f.material_override = m
		f.position = Vector3(cos(a) * r, 0.05, sin(a) * r)
		root.add_child(f)

func _spawn_model() -> void:
	if ResourceLoader.exists(MODEL_SCRIPT):
		var s = load(MODEL_SCRIPT)
		if s and s.can_instantiate():
			model = s.new()
	if model == null:
		model = _fallback_model()
	if model == null: return
	pivot.add_child(model)
	if _pending_appearance != null:
		set_appearance(_pending_appearance)
	hold_still()
	_frame.call_deferred()

func _fallback_model() -> Node3D:
	if not ResourceLoader.exists(FALLBACK_GLB): return null
	var n: Node3D = load(FALLBACK_GLB).instantiate()
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var nm := String(m.name).to_lower()
		if not (nm.contains("head") or nm.contains("body") or nm.contains("arm") or nm.contains("leg") or nm.contains("helmet") or nm.contains("cape")):
			m.visible = false
	var aps := n.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0: _anim_player = aps[0]
	return n

func _frame() -> void:
	if model == null or not model.is_inside_tree(): return
	var aabb := AABB()
	var first := true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or m.mesh == null: continue
		var a: AABB = m.global_transform * m.get_aabb()
		aabb = a if first else aabb.merge(a)
		first = false
	var h := 2.4
	if not first:
		h = clampf(aabb.size.y, 0.5, 6.0)
	_target_height = h * 0.5
	_cam_dist = h * 2.9
	_cam_height = h * 0.62
	_framed = true
	_place_camera()

func _place_camera() -> void:
	if camera == null or not camera.is_inside_tree(): return
	var d := _cam_dist / zoom
	var pos := Vector3(0, _cam_height, d)
	var look := Vector3(0, _target_height * 0.92, 0)
	var fov := 30.0
	if _face_t > 0.0:
		# facecustom (AD round 51-53): eye level, long lens (portrait), head + shoulders. Never from below.
		var hy := _face_height()
		var fpos := Vector3(0, hy + 0.14, 2.3 / zoom)      # a touch above the eye line: the still pose carries the chin slightly up
		var flook := Vector3(0, hy - 0.035, 0)
		var t := smoothstep(0.0, 1.0, _face_t)
		pos = pos.lerp(fpos, t)
		look = look.lerp(flook, t)
		fov = lerpf(30.0, 14.0, t)
	camera.fov = fov
	camera.position = pos
	camera.look_at(look)
	if _env: _env.tonemap_exposure = lerpf(0.80, 0.86, smoothstep(0.0, 1.0, _face_t))   # close-up: skin fills the frame, keep it off white

## Eye-line height of the previewed character (pivot space), for the face close-up: the eyeball meshes when present.
func _face_height() -> float:
	if model and model.is_inside_tree():
		for n in model.find_children("Eye*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null or not mi.visible: continue
			var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
			var y := mi.mesh.get_aabb().get_center().y           # bind space = skeleton space for skinned parts
			return pivot.to_local((sk.global_transform if sk else mi.global_transform) * Vector3(0, y, 0)).y
		if model.has_method("head_position"):
			return pivot.to_local(model.head_position()).y + 0.09
	return _target_height * 1.72

## Zoom the camera to the face (Face / Makeup tabs) or back to the full body. Animated.
func focus_face(on: bool) -> void:
	if _face_tween: _face_tween.kill()
	_face_tween = create_tween()
	_face_tween.tween_method(_set_face_t, _face_t, 1.0 if on else 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	if on:   # turn to a gentle 3/4 front view for the close-up
		_yaw_vel = 0.0
		_face_tween.parallel().tween_property(self, "_yaw", 0.0, 0.45).set_trans(Tween.TRANS_SINE)

func _set_face_t(v: float) -> void:
	_face_t = v
	_place_camera()

func _process(delta: float) -> void:
	if pivot == null: return
	if not _dragging:
		_yaw_vel = lerpf(_yaw_vel, 0.0, minf(1.0, delta * 10.0))   # stops quickly after a drag: no drifting turn
	_yaw += _yaw_vel * delta
	pivot.rotation.y = _yaw

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_dragging = e.pressed
			if e.pressed: _yaw_vel = 0.0
			accept_event()
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			zoom += 0.08
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			zoom -= 0.08
	elif e is InputEventMouseMotion and _dragging:
		_yaw += e.relative.x * 0.012
		_yaw_vel = e.relative.x * 0.6
		accept_event()

# ------------------------------------------------------------------ appearance / animation
var _shown_hash := 0
func set_appearance(d: Dictionary) -> void:
	# P72 (Performance): opening the bag or the creator re-sent the same look and rebuilt the whole model each time (~100+ ms).
	var h := d.hash()
	if model != null and h == _shown_hash and not d.is_empty():
		return
	_shown_hash = h if model != null else 0          # remembered only once a model has actually been given this look
	_pending_appearance = d.duplicate(true)
	if model and model.has_method("set_appearance"):
		model.set_appearance(d)
		if _idle_timer == null: _apply_still.call_deferred()   # a rebuilt model must not start animating again

func get_appearance() -> Dictionary:
	if model and model.has_method("get_appearance"):
		return model.get_appearance()
	return _pending_appearance if _pending_appearance is Dictionary else {}

func has_character_model() -> bool:
	return model != null and model.has_method("set_appearance")

## The preview holds a STILL neutral pose (playtest P3/P17: no bobbing, breathing or look-around, so edits are easy to
## judge; blinking stays). Idle / Cheer play only on request and settle back to the still pose.
func hold_still() -> void:
	_idle_timer = null
	_apply_still()

func _apply_still() -> void:
	if model == null: return
	if "secondary_motion" in model: model.secondary_motion = false
	if model.has_method("play"):
		model.play("Idle", true)
		if model.has_method("set_action_speed"): model.set_action_speed(0.0)
	elif _anim_player != null:
		_play("Idle", true)
		_anim_player.seek(0.0, true)
		_anim_player.pause()
	model.position = Vector3.ZERO

func play_idle() -> void:
	_play_then_still("Idle", true, 4.0)

func cheer() -> void:
	_play_then_still("Cheer", false, 2.3)

func _play_then_still(anim: String, loop: bool, secs: float) -> void:
	if model == null or not is_inside_tree(): return
	_play(anim, loop)
	var t := get_tree().create_timer(secs)
	_idle_timer = t
	await t.timeout
	if _idle_timer == t and is_inside_tree():
		hold_still()

func _play(anim: String, loop: bool) -> void:
	if model == null: return
	if model.has_method("play"):
		model.play(anim, loop)
		return
	if _anim_player == null: return
	var full := anim
	if not _anim_player.has_animation(full):
		for a in _anim_player.get_animation_list():
			if String(a).ends_with(anim):
				full = a
				break
	if not _anim_player.has_animation(full): return
	var res := _anim_player.get_animation(full)
	res.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_anim_player.play(full, 0.25)
