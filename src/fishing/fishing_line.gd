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
# ---- the fight, tied to the reel meter (DESIGN v14). The session feeds these every frame; a friend's line
# (no meter on this peer) animates them itself.
const RodBend := preload("res://src/fishing/fishing_rod_bend.gd")
var fight_driven := false
var fight_side := 0.0        # -1..1 where the fish is across the track
var fight_tension := 0.4     # 0..1 line strain
var fight_dart := false
var fight_progress := 0.3    # 0..1 reel progress: the fish is drawn closer
var fight_tier := 1
var _bend = null
var _shadow: MeshInstance3D
var _fish_pos := Vector3.ZERO
var _was_dart := false
var _wake_t := 0.0
var _line_mat: StandardMaterial3D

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
	_line_mat = m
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
	FishingFx.sound("plop", to, -6.0)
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
	_fish_pos = bobber.global_position if bobber else target
	_bend = RodBend.new()
	if not _bend.attach(player):
		_bend = null
	_make_shadow()

## Fish silhouette just under the surface: a dark soft shape with a tail, sized by tier.
func _make_shadow() -> void:
	if _shadow:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(Vector2(cos(a) * 0.5 - 0.08, sin(a) * (0.17 + 0.03 * cos(a))))   # x = along the body, head at +x
	for i in n:
		for v in [Vector2(-0.08, 0), pts[i], pts[(i + 1) % n]]:
			st.set_color(Color(1, 1, 1, 0.0 if v != Vector2(-0.08, 0) else 1.0))
			st.add_vertex(Vector3(v.x, 0, v.y))
	for tri in [[Vector2(-0.45, 0), Vector2(-0.82, 0.2), Vector2(-0.74, 0)], [Vector2(-0.45, 0), Vector2(-0.74, 0), Vector2(-0.82, -0.2)]]:
		for k in 3:
			st.set_color(Color(1, 1, 1, 0.75 if k == 0 else 0.0))
			st.add_vertex(Vector3(tri[k].x, 0, tri[k].y))
	_shadow = MeshInstance3D.new()
	_shadow.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.03, 0.10, 0.16, 0.62)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 3
	m.no_depth_test = false
	_shadow.material_override = m
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow.top_level = true
	add_child(_shadow)

func _end_fight_visuals() -> void:
	if _bend:
		_bend.release()
		_bend = null
	if _shadow:
		_shadow.queue_free()
		_shadow = null
	if _line_mat:
		_line_mat.albedo_color = Color(0.98, 0.97, 0.92, 0.9)

func _exit_tree() -> void:
	if _bend:
		_bend.release()
		_bend = null

func _tip() -> Vector3:
	if _bend and _bend.active():
		return _bend.tip()
	return FishingModels.rod_tip(player)

## Bobber zips back to the rod tip. Awaitable.
func reel_in(secs := 0.55) -> void:
	state = "reel"
	_end_fight_visuals()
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
			_fight(delta)
	_draw_line()

## The fight in the water: the fish runs across in front of you exactly as the meter's fish does, is drawn
## closer as the reel fills, splashes when it darts; the bobber is dragged behind it.
func _fight(delta: float) -> void:
	if not fight_driven:
		# a friend's fight: no meter here, so make up a believable one
		fight_side = sin(_t * 1.7) * 0.7 + sin(_t * 4.1) * 0.25
		fight_tension = 0.5 + 0.3 * sin(_t * 2.3)
		fight_dart = sin(_t * 0.9) > 0.93
		fight_progress = 0.4
	var origin := player.global_position
	var out := target - origin
	out.y = 0
	var dist := maxf(2.5, out.length())
	out = out.normalized() if out.length() > 0.01 else Vector3(0, 0, -1)
	var lateral := out.cross(Vector3.UP)
	var reach := maxf(2.5, dist * (1.0 - 0.38 * clampf(fight_progress, 0.0, 1.0)))
	var want := origin + out * reach + lateral * fight_side * clampf(dist * 0.22, 0.9, 1.7)
	want.y = target.y
	var prev := _fish_pos
	_fish_pos = _fish_pos.lerp(want, 1.0 - exp(-(11.0 if fight_dart else 6.5) * delta))
	_fish_pos.y = target.y
	var vel := (_fish_pos - prev) / maxf(delta, 0.0001)
	# the bobber trails the fish and is pulled under harder the more strain is on the line
	var bob := _fish_pos - vel.limit_length(1.0) * 0.12 + Vector3(0, -0.10 - 0.12 * fight_tension + sin(_t * 9.0) * 0.03, 0)
	bobber.global_position = bobber.global_position.lerp(bob, 1.0 - exp(-14.0 * delta))
	bobber.rotation.z = sin(_t * 13.0) * (0.15 + 0.3 * fight_tension)
	if _shadow:
		var heading := vel if vel.length() > 0.15 else (_shadow.global_transform.basis.x if _shadow.is_inside_tree() else lateral)
		heading.y = 0
		heading = heading.normalized() if heading.length() > 0.01 else lateral
		var yaw := atan2(-heading.z, heading.x) + sin(_t * (9.0 + fight_tier * 1.5)) * 0.22
		var flen := 0.55 + 0.2 * fight_tier
		_shadow.global_transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(flen, 1, flen)), _fish_pos + heading * flen * 0.2 + Vector3(0, 0.035, 0))
	# splashes: a burst when it darts, a small wake while it runs
	if fight_dart and not _was_dart:
		FishingFx.splash(_fish_pos + Vector3(0, 0.08, 0), 12, 0.85)
		FishingFx.ripple(_fish_pos, 1.3, 0.8, 0.65)
		FishingFx.sound("splash", _fish_pos, -7.0, 1.15)
	_was_dart = fight_dart
	_wake_t -= delta
	if _wake_t <= 0.0 and vel.length() > 0.8:
		_wake_t = 0.22
		FishingFx.ripple(_fish_pos, 0.55 + 0.25 * fight_tension, 0.6, 0.45)
		if fight_tension > 0.75:
			FishingFx.splash(bobber.global_position + Vector3(0, 0.1, 0), 3, 0.4)
	# rod: bends toward the fish with the strain, and trembles when the line is near its limit
	if _bend and _bend.active():
		var tip := FishingModels.rod_tip(player)
		var pull := (bobber.global_position - tip)
		var tremble := sin(_t * 38.0) * 0.05 * smoothstep(0.75, 1.0, fight_tension)
		_bend.set_bend(clampf(0.2 + 0.8 * fight_tension + tremble, 0.0, 1.0), pull)
	if _line_mat:
		_line_mat.albedo_color = Color(0.98, 0.97, 0.92, 0.9).lerp(Color(1.0, 0.55, 0.38, 1.0), smoothstep(0.62, 1.0, fight_tension))

func _draw_line() -> void:
	var a := _tip()
	var b := bobber.global_position + Vector3(0, 0.12, 0)
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else a + Vector3(0, 0, 5)
	var sag := 0.0
	if state == "float": sag = minf(1.0, a.distance_to(b) * 0.1) * _slack
	elif state == "fly": sag = 0.0
	elif state == "fight": sag = minf(0.5, a.distance_to(b) * 0.05) * clampf(1.0 - fight_tension * 1.8, 0.0, 1.0)
	var buzz := 0.0
	if state == "fight": buzz = 0.014 * smoothstep(0.7, 1.0, fight_tension)
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in SEGMENTS + 1:
		var t := float(i) / SEGMENTS
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		if buzz > 0.0:
			p.y += sin(_t * 75.0 + t * 9.0) * buzz * sin(t * PI)     # a taut line hums
		var tangent := (b - a).normalized()
		var side := tangent.cross((eye - p).normalized()).normalized() * RIBBON_W * 0.5
		_mesh.surface_add_vertex(p - side)
		_mesh.surface_add_vertex(p + side)
	_mesh.surface_end()
