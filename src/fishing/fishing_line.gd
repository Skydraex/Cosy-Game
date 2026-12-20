class_name FishingLine
extends Node3D
## The visible bobber + fishing line for one player's cast (local or a co-op friend's).
## Line = a thin camera-facing ribbon from the rod tip to the bobber with a gentle sag.
## States: "fly" (bobber arcs out), "float" (bobbing), "fight" (thrashing), "reel" (comes home).

const RIBBON_W := 0.014
const SEGMENTS := 20

var player: Node3D
var bobber: Node3D
var target := Vector3.ZERO
var state := "idle"
var _t := 0.0
var _mesh: ImmediateMesh
var _line: MeshInstance3D
var _dip := 0.0         # current dip depth (animated)
var _fight_off := Vector3.ZERO
var _fight_t := 0.0
var _slack := 1.0

func setup(p: Node3D) -> void:
	player = p
	top_level = true

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	bobber = FishingModels.bobber()
	bobber.top_level = true
	bobber.visible = false
	add_child(bobber)
	_mesh = ImmediateMesh.new()
	_line = MeshInstance3D.new()
	_line.mesh = _mesh
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.98, 0.97, 0.92, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line.material_override = m
	_line.visible = false
	add_child(_line)

## Bobber arcs from the rod tip to `to`. Awaitable (returns on splash-down).
func cast_to(to: Vector3, secs := 0.6) -> void:
	target = to
	var from := FishingModels.rod_tip(player)
	bobber.global_position = from
	bobber.visible = true
	_line.visible = true
	state = "fly"
	_slack = 0.0
	var peak := maxf(from.y, to.y) + clampf(from.distance_to(to) * 0.35, 1.2, 3.5)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var p := from.lerp(to, t)
		var base := lerpf(from.y, to.y, t)
		p.y = base + 4.0 * (peak - maxf(from.y, to.y)) * t * (1.0 - t) + (1.0 - t) * 0.0
		bobber.global_position = p
		bobber.rotation.x = t * TAU, 0.0, 1.0, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if not is_inside_tree(): return
	bobber.rotation = Vector3.ZERO
	state = "float"
	FishingFx.splash(to + Vector3(0, 0.05, 0), 7, 0.45)
	FishingFx.ripple(to + Vector3(0, 0.03, 0), 1.0, 1.2, 0.6)
	FishingFx.sound("bite", to, -10.0, 1.2)
	var st := create_tween()
	st.tween_property(self, "_slack", 1.0, 0.5)

func nibble() -> void:
	if state != "float": return
	var tw := create_tween()
	tw.tween_property(self, "_dip", 0.08, 0.07)
	tw.tween_property(self, "_dip", 0.0, 0.18)
	FishingFx.ripple(bobber.global_position, 0.5, 0.7, 0.5)
	FishingFx.sound("bite", bobber.global_position, -14.0, 1.4)

func bite() -> void:
	var tw := create_tween()
	tw.tween_property(self, "_dip", 0.34, 0.07)
	tw.tween_property(self, "_dip", 0.18, 0.3)
	FishingFx.splash(bobber.global_position + Vector3(0, 0.1, 0), 14, 0.9)
	FishingFx.ripple(bobber.global_position, 1.6, 1.0, 0.7)
	FishingFx.sound("splash", bobber.global_position)

func fight() -> void:
	state = "fight"

## Bobber zips back to the rod tip. Awaitable.
func reel_in(secs := 0.55) -> void:
	state = "reel"
	if bobber == null: return
	var from := bobber.global_position
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var to := FishingModels.rod_tip(player)
		var p := from.lerp(to, t)
		p.y += sin(t * PI) * 0.8
		bobber.global_position = p, 0.0, 1.0, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_inside_tree():
		bobber.visible = false
		_line.visible = false

func _process(delta: float) -> void:
	_t += delta
	if bobber == null or not bobber.visible: return
	if not is_instance_valid(player):
		queue_free()
		return
	match state:
		"float":
			bobber.global_position = target + Vector3(0, sin(_t * 2.3) * 0.025 - _dip, 0)
			bobber.rotation.z = sin(_t * 1.7) * 0.08
		"fight":
			_fight_t -= delta
			if _fight_t <= 0.0:
				_fight_t = randf_range(0.25, 0.5)
				_fight_off = Vector3(randf_range(-0.35, 0.35), 0, randf_range(-0.35, 0.35))
				FishingFx.ripple(bobber.global_position, 0.7, 0.6, 0.5)
				if randf() < 0.35: FishingFx.splash(bobber.global_position + Vector3(0, 0.05, 0), 5, 0.5)
			var want := target + _fight_off + Vector3(0, -0.16 + sin(_t * 9.0) * 0.04, 0)
			bobber.global_position = bobber.global_position.lerp(want, 1.0 - exp(-8.0 * delta))
			bobber.rotation.z = sin(_t * 13.0) * 0.35
	_draw_line()

func _draw_line() -> void:
	var a := FishingModels.rod_tip(player)
	var b := bobber.global_position + Vector3(0, 0.12, 0)
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else a + Vector3(0, 0, 5)
	var sag := 0.0
	if state == "float": sag = minf(1.0, a.distance_to(b) * 0.1) * _slack
	elif state == "fly": sag = 0.0
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in SEGMENTS + 1:
		var t := float(i) / SEGMENTS
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		var tangent := (b - a).normalized()
		var side := tangent.cross((eye - p).normalized()).normalized() * RIBBON_W * 0.5
		_mesh.surface_add_vertex(p - side)
		_mesh.surface_add_vertex(p + side)
	_mesh.surface_end()
