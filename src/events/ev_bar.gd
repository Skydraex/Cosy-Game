extends Node3D
## Floating rounded progress bar that faces the camera (tree HP, dance meter, etc.).

const EvFx = preload("res://src/events/event_fx.gd")

var width := 2.6
var height := 0.26
var color := Color("8fd06a")
var value := 1.0
var _fill: MeshInstance3D
var _shown := 1.0

func _ready() -> void:
	var bg := _rounded(width + 0.12, height + 0.12, Color(0.29, 0.2, 0.15, 0.85))
	add_child(bg)
	var back := _rounded(width, height, Color(1.0, 0.97, 0.9, 0.9))
	back.position.z = 0.005
	add_child(back)
	_fill = _rounded(width, height * 0.8, color)
	_fill.position.z = 0.01
	add_child(_fill)
	_apply()

func _rounded(w: float, h: float, c: Color) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(w, h)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.no_depth_test = true
	m.render_priority = 5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func set_value(v: float) -> void:
	value = clampf(v, 0.0, 1.0)

func _process(dt: float) -> void:
	_shown = lerpf(_shown, value, clampf(dt * 8.0, 0.0, 1.0))
	_apply()
	var cam := get_viewport().get_camera_3d()
	if cam:
		var to := cam.global_position
		to.y = global_position.y
		if to.distance_to(global_position) > 0.01:
			look_at(to, Vector3.UP, true)

func _apply() -> void:
	if _fill == null: return
	_fill.scale.x = maxf(_shown, 0.001)
	_fill.position.x = -width * 0.5 * (1.0 - _shown)
