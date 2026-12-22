class_name PlayerCamera
extends Node3D
## Third-person orbit camera for the local player.
##  - mouse look while the cursor is captured; hold Alt (or open any UI panel) to free the cursor
##  - Ctrl + mouse wheel zooms (the wheel alone scrolls the hotbar)
##  - SpringArm3D keeps it out of the terrain; smooth follow; slight over-the-shoulder offset
##  - sensitivity / invert from user://settings.cfg [controls] mouse_sensitivity (multiplier), invert_y

const SETTINGS_PATH := "user://settings.cfg"
const BASE_SENS := 0.0032          # radians per pixel at sensitivity 1.0
const PIVOT_HEIGHT := 1.85
const SHOULDER := 0.45
const INTERIOR_ZOOM := 3.4
const MIN_ZOOM := 2.2
const MAX_ZOOM := 14.0
const DEFAULT_ZOOM := 5.0          # ENV_BRIEF 2.1: near shoulder height, so buildings tower over you (was 7.5)
const PITCH_MIN := -72.0
const PITCH_MAX := 45.0
const FOLLOW_SHARPNESS := 14.0     # legacy; the live values are in MovementTuning (cam_*)
const MT := preload("res://src/player/movement_tuning.gd")

var target: Node3D
## Height of the orbit pivot above the feet (set from the character's head height by Player).
var pivot_height := PIVOT_HEIGHT
var yaw := 0.0
var pitch := deg_to_rad(-8.0)     # was -18: the old view sat 4.3 m up, above the eaves
var zoom := DEFAULT_ZOOM
var _zoom_target := DEFAULT_ZOOM
var sensitivity := 1.0
var invert_y := false
var arm: SpringArm3D
var cam: Camera3D
var _locked := false
var _open_panels: Dictionary = {}
var _alt_held := false
var _kick := 0.0
var _kick_t := 0.0
var _follow := Vector3.ZERO      # smoothed pivot position (without the impact kick)
var _arm_len := DEFAULT_ZOOM     # current boom length: pulls in fast when blocked, eases back out
var _has_follow := false

func _ready() -> void:
	top_level = true
	pitch = deg_to_rad(float(MT.current().cam_default_pitch_deg))
	zoom = clampf(float(MT.current().cam_default_zoom), MIN_ZOOM, MAX_ZOOM)
	_zoom_target = zoom
	_arm_len = zoom
	arm = SpringArm3D.new()
	arm.name = "Arm"
	arm.collision_mask = 1
	arm.margin = 0.25
	var sphere := SphereShape3D.new()
	sphere.radius = 0.3
	arm.shape = sphere
	add_child(arm)
	cam = Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 58.0          # ENV_BRIEF 2.1 (was 62)
	cam.near = 0.1
	cam.far = 900.0
	arm.add_child(cam)
	cam.current = true
	_load_settings()
	_apply_transform(1.0)
	try_capture()

func attach(p: Node3D) -> void:
	target = p
	if is_inside_tree() and target is CollisionObject3D:
		arm.add_excluded_object((target as CollisionObject3D).get_rid())
	if target:
		yaw = target.rotation.y
	snap()

func _enter_tree() -> void:
	if target is CollisionObject3D and arm:
		arm.add_excluded_object((target as CollisionObject3D).get_rid())

## Jump straight to the target (after teleports/spawn).
func snap() -> void:
	if target and is_inside_tree():
		_follow = _target_pos() + Vector3.UP * pivot_height
		_has_follow = true
		global_position = _follow
		_arm_len = minf(_arm_len, zoom)

## The followed point: the player's smoothed visual position (render-rate interpolated), else the node position.
func _target_pos() -> Vector3:
	if target.has_method("visual_position"): return target.visual_position()
	return target.global_position

func get_yaw() -> float:
	return yaw

var _interior_rids: Array = []
var _saved_zoom := -1.0

## Inside houses: exclude the house colliders from the spring arm and pull the camera in a little.
func set_interior(on: bool, exclude: Array = []) -> void:
	for r in _interior_rids: arm.remove_excluded_object(r)
	_interior_rids.clear()
	if on:
		for r in exclude:
			arm.add_excluded_object(r)
			_interior_rids.append(r)
		if _saved_zoom < 0.0: _saved_zoom = _zoom_target
		_zoom_target = minf(_zoom_target, INTERIOR_ZOOM)      # close and level indoors; the boom still collides with
		pitch = clampf(pitch, deg_to_rad(-20.0), deg_to_rad(-6.0))   # everything that is not in `exclude`
	elif _saved_zoom > 0.0:
		_zoom_target = _saved_zoom
		_saved_zoom = -1.0

## Small camera punch on tool impacts.
func kick(strength := 0.12) -> void:
	_kick = maxf(_kick, strength * float(MT.current().cam_kick_scale))
	_kick_t = 0.0

func get_camera() -> Camera3D:
	return cam

func set_locked(on: bool) -> void:
	_locked = on
	_update_mouse()

func on_panel_toggled(panel: String, open: bool) -> void:
	if open: _open_panels[panel] = true
	else: _open_panels.erase(panel)
	if not open:
		_load_settings()           # the settings panel may have changed sensitivity
	_update_mouse()

func _ui_open() -> bool:
	return _locked or not _open_panels.is_empty()

## Capture the mouse if nothing needs the cursor. Returns true if it changed the mode.
func try_capture() -> bool:
	if _ui_open() or _alt_held: return false
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return true
	return false

func _update_mouse() -> void:
	if _ui_open() or _alt_held:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		try_capture()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_ALT and not event.echo:
		_alt_held = event.pressed
		_update_mouse()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not _ui_open():
		var rel: Vector2 = event.relative
		yaw -= rel.x * BASE_SENS * sensitivity
		pitch -= rel.y * BASE_SENS * sensitivity * (-1.0 if invert_y else 1.0)
		pitch = clampf(pitch, deg_to_rad(PITCH_MIN), deg_to_rad(PITCH_MAX))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.ctrl_pressed and not _ui_open():
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_target = clampf(_zoom_target - 0.8, MIN_ZOOM, MAX_ZOOM)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_target = clampf(_zoom_target + 0.8, MIN_ZOOM, MAX_ZOOM)
			get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_alt_held = false

func _process(delta: float) -> void:
	_apply_transform(delta)

func _apply_transform(delta: float) -> void:
	if target == null or not is_instance_valid(target): return
	var t := MT.current()
	var goal := _target_pos() + Vector3.UP * pivot_height
	if not _has_follow:
		_follow = goal
		_has_follow = true
	# Sideways / forward: tight follow with a little lag. Height: slower, so steps, slopes and landings never bob the
	# view; during a jump the camera mostly stays level and only catches up if you leave a comfortable band.
	var kh := 1.0 - exp(-float(t.cam_follow) * delta)
	_follow.x = lerpf(_follow.x, goal.x, kh)
	_follow.z = lerpf(_follow.z, goal.z, kh)
	var v_rate := float(t.cam_follow_vertical)
	if target.has_method("is_airborne") and target.is_airborne() and absf(goal.y - _follow.y) < float(t.cam_air_band):
		v_rate = float(t.cam_air_follow)
	_follow.y = lerpf(_follow.y, goal.y, 1.0 - exp(-v_rate * delta))
	if _follow.distance_to(goal) > 12.0: _follow = goal           # teleport
	zoom = lerpf(zoom, _zoom_target, 1.0 - exp(-float(t.cam_zoom_sharpness) * delta))
	var kick_off := Vector3.ZERO
	if _kick > 0.001:
		_kick_t += delta
		var k := _kick * exp(-_kick_t * 14.0) * sin(_kick_t * 55.0)
		kick_off = Vector3(k * 0.35, -absf(k) * 0.25, 0)
		if _kick_t > 0.35: _kick = 0.0
	rotation = Vector3(pitch + kick_off.y * 0.2, yaw + kick_off.x * 0.1, 0)
	global_position = _follow + kick_off * 0.3
	# boom: the spring arm shortens at once when something is in the way; ease back out slowly so it never pumps
	var hit := arm.get_hit_length()
	if hit < _arm_len - 0.02:
		_arm_len = lerpf(_arm_len, hit, 1.0 - exp(-float(t.cam_collide_in) * delta))
	else:
		_arm_len = lerpf(_arm_len, zoom, 1.0 - exp(-float(t.cam_collide_out) * delta)) if _arm_len < zoom else zoom
	arm.spring_length = maxf(_arm_len, 0.6)
	# shoulder offset shrinks as you zoom in so the character stays framed
	cam.h_offset = SHOULDER * clampf(zoom / DEFAULT_ZOOM, 0.4, 1.0)
	# look a little above the boom line, so the player sits low in the frame and buildings rise over them
	cam.rotation.x = deg_to_rad(float(t.cam_tilt_up_deg)) * clampf(zoom / DEFAULT_ZOOM, 0.5, 1.0)

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		sensitivity = clampf(float(cf.get_value("controls", "mouse_sensitivity", 1.0)), 0.05, 5.0)
		invert_y = bool(cf.get_value("controls", "invert_y", false))
