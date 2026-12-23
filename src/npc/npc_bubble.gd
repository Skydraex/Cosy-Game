class_name NpcBubble
extends Node3D
## A cosy speech bubble floating above a villager: cream rounded panel with a little tail, ink text,
## pops in with a squash-and-stretch, fades with distance. Billboarded.
## P46 (always readable): drawn on top with no depth test, so ceilings and walls never cut it; indoors it stays under the
## ceiling, or sits beside the head when the gap is too small; it is clamped inside the screen; it only fades when the
## villager themself is hidden from the camera (a ray test), not because a faded wall or the ceiling is in the way.

const PIXEL := 0.0042
const FONT_SIZE := 30
const MAX_WIDTH := 330.0          # px before wrapping
const PAD := Vector2(24, 16)
const TAIL := 16.0
const VISIBLE_DIST := 22.0

const BUBBLE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
uniform vec2 size_px = vec2(200.0, 80.0);   // panel size (without tail)
uniform float tail_px = 16.0;
uniform vec4 fill : source_color = vec4(1.0, 0.97, 0.91, 1.0);
uniform vec4 edge : source_color = vec4(0.92, 0.85, 0.72, 1.0);
uniform float alpha = 1.0;
varying vec2 px;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
	px = vec2(UV.x, 1.0 - UV.y) * vec2(size_px.x, size_px.y + tail_px);
}
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	vec2 c = vec2(size_px.x * 0.5, tail_px + size_px.y * 0.5);
	float d = rbox(px - c, size_px * 0.5, min(22.0, size_px.y * 0.5));
	// tail: a soft triangle under the panel's centre
	vec2 t = px - vec2(size_px.x * 0.5, 0.0);
	float tri = max(abs(t.x) * 1.15 - (tail_px - t.y) * 0.9, -t.y);
	tri = max(tri, t.y - tail_px - 4.0);
	d = min(d, tri);
	float aa = fwidth(d) + 0.001;
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float rim = smoothstep(-4.0 - aa, -4.0 + aa, d);
	vec3 col = mix(fill.rgb, edge.rgb, rim);
	// soft top highlight
	col += vec3(0.03) * smoothstep(0.0, 1.0, px.y / (size_px.y + tail_px));
	ALBEDO = col;
	ALPHA = inside * alpha;
}
"""

static var _shader: Shader

var _label: Label3D
var _panel: MeshInstance3D
var _mat: ShaderMaterial
var _quad: QuadMesh
var _time_left := 0.0
var _pop := 1.0
var _alpha := 0.0
var _target_alpha := 0.0
var _size_world := Vector2.ONE

func _init() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = BUBBLE_SHADER
	_panel = MeshInstance3D.new()
	_panel.name = "Panel"
	_quad = QuadMesh.new()
	_panel.mesh = _quad
	_panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	_mat.render_priority = 1
	_panel.material_override = _mat
	add_child(_panel)
	_label = Label3D.new()
	_label.name = "Text"
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font = UiStyle.font("body")
	_label.font_size = FONT_SIZE
	_label.pixel_size = PIXEL
	_label.modulate = UiStyle.INK
	_label.outline_size = 0
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.width = MAX_WIDTH
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.render_priority = 2
	_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	_label.double_sided = true
	_label.no_depth_test = true
	add_child(_label)
	visible = false

## Show text for `secs` seconds (<= 0: auto from length).
func show_text(text: String, secs := -1.0) -> void:
	if text.strip_edges() == "":
		hide_now()
		return
	if secs <= 0.0:
		secs = clampf(2.2 + text.length() * 0.055, 2.6, 7.5)
	_label.text = text
	var font: Font = _label.font
	var sz := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, MAX_WIDTH, FONT_SIZE, -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)
	var w := minf(sz.x, MAX_WIDTH) + PAD.x * 2.0
	var h := sz.y + PAD.y * 2.0
	_size_world = Vector2(w, h + TAIL) * PIXEL
	_quad.size = _size_world
	_mat.set_shader_parameter("size_px", Vector2(w, h))
	_mat.set_shader_parameter("tail_px", TAIL)
	# panel quad is centred; lift so the tail tip sits at our origin
	_panel.position = Vector3(0, _size_world.y * 0.5, 0)
	_label.position = Vector3(0, (TAIL + h * 0.5) * PIXEL, 0)
	_time_left = secs
	_pop = 0.0
	_target_alpha = 1.0
	visible = true

func hide_now() -> void:
	_time_left = 0.0
	_target_alpha = 0.0

func is_showing() -> bool:
	return _time_left > 0.0

func _process(delta: float) -> void:
	if not visible: return
	if _time_left > 0.0:
		_time_left -= delta
		if _time_left <= 0.0: _target_alpha = 0.0
	# distance fade
	var cam := get_viewport().get_camera_3d()
	var dist_f := 1.0
	if cam:
		var d := cam.global_position.distance_to(global_position)
		dist_f = 1.0 - smoothstep(VISIBLE_DIST - 6.0, VISIBLE_DIST, d)
	_alpha = move_toward(_alpha, _target_alpha, delta * 5.0)
	_place(cam, delta)
	var a := _alpha * dist_f * _seen
	_mat.set_shader_parameter("alpha", a)
	_label.modulate.a = a
	# pop: overshooting scale ease (Disney-ish squash and stretch)
	if _pop < 1.0:
		_pop = minf(1.0, _pop + delta * 3.2)
		var s := _elastic(_pop)
		scale = Vector3(lerpf(0.6, 1.0, s) * (1.0 + 0.06 * sin(_pop * PI)), s, 1.0)
	else:
		scale = Vector3.ONE
	if _alpha <= 0.001 and _target_alpha == 0.0:
		visible = false

static func _elastic(t: float) -> float:
	if t <= 0.0: return 0.0
	if t >= 1.0: return 1.0
	return pow(2.0, -9.0 * t) * sin((t * 10.0 - 0.75) * TAU / 3.0) + 1.0

# ------------------------------------------------------------------ P46: placement, screen clamp, visibility
const CEIL_ABOVE_FLOOR := 3.35     # kit ceiling height above the room floor (houses and village buildings)
const SCREEN_MARGIN := 14.0
var _seen := 1.0                   # 0 when the villager is hidden from the camera
var _seen_target := 1.0
var _ray_cd := 0.0

## Ceiling height (world y) over `p` when it is inside a building, else INF.
func _ceiling_at(p: Vector3) -> float:
	# kit buildings put the ceiling CEIL_ABOVE_FLOOR above their ground origin
	if ResourceLoader.exists("res://src/interiors/village_interiors.gd"):
		var b: Node3D = VillageInteriors.building_at(p, 0.2)
		if b: return b.global_position.y + CEIL_ABOVE_FLOOR
	var h := get_tree().get_first_node_in_group("housing") if is_inside_tree() else null
	if h and h.has_method("is_inside") and h.is_inside(p):
		var fy: float = h.floor_height(p) if h.has_method("floor_height") else HouseKit.FLOOR_Y
		return fy - HouseKit.FLOOR_Y + CEIL_ABOVE_FLOOR
	return INF

func _place(cam: Camera3D, delta: float) -> void:
	var base := global_position          # tail tip, set by the villager above its head
	var w := _size_world.x * scale.x
	var h := _size_world.y * scale.y
	var right := Vector3.RIGHT
	var up := Vector3.UP
	if cam:
		right = cam.global_transform.basis.x.normalized()
		up = cam.global_transform.basis.y.normalized()
	# indoors: keep the whole bubble under the ceiling; if it cannot fit above the head, move it beside the head
	var off := Vector3.ZERO
	var ceil_y := _ceiling_at(base - Vector3(0, 0.4, 0))
	if ceil_y < INF:
		var room := ceil_y - 0.1 - (base.y + h)
		if room < 0.0:
			var lowest := base.y - 0.55              # roughly the top of the head
			var drop := minf(-room, base.y - lowest)
			off.y -= drop
			if -room > drop + 0.01:                  # still too tall: sit beside the head instead
				off += right * (w * 0.5 + 0.3)
				off.y -= minf(-room - drop, 0.5)
	# keep it on screen
	if cam and cam.is_inside_tree():
		var vp := get_viewport().get_visible_rect().size
		var p0 := base + off
		if not cam.is_position_behind(p0):
			var d := maxf(cam.global_position.distance_to(p0), 0.5)
			var wpp := 2.0 * d * tan(deg_to_rad(cam.fov) * 0.5) / maxf(vp.y, 1.0)   # metres per pixel at that depth
			var l := cam.unproject_position(p0 - right * w * 0.5)
			var r := cam.unproject_position(p0 + right * w * 0.5)
			var t := cam.unproject_position(p0 + up * h)
			var dx := 0.0
			var dy := 0.0
			if l.x < SCREEN_MARGIN: dx = SCREEN_MARGIN - l.x
			elif r.x > vp.x - SCREEN_MARGIN: dx = (vp.x - SCREEN_MARGIN) - r.x
			if t.y < SCREEN_MARGIN: dy = t.y - SCREEN_MARGIN       # positive = move down on screen
			off += right * dx * wpp - up * dy * wpp
	_panel.global_position = base + off + up * (_size_world.y * 0.5 * scale.y)
	_label.global_position = base + off + up * ((TAIL + (_size_world.y / PIXEL - TAIL) * 0.5) * PIXEL * scale.y)
	# visibility: a ray from the camera to the head; walls of the room the camera is in do not count
	_ray_cd -= delta
	if _ray_cd <= 0.0 and cam:
		_ray_cd = 0.2
		_seen_target = 1.0 if _villager_visible(cam, base - Vector3(0, 0.5, 0)) else 0.0
	_seen = move_toward(_seen, _seen_target, delta * 4.0)

func _villager_visible(cam: Camera3D, head: Vector3) -> bool:
	if ResourceLoader.exists("res://src/interiors/village_interiors.gd"):
		var bh: Node3D = VillageInteriors.building_at(head, 0.3)
		if bh and bh.get("inside"): return true            # we are in the same building: its walls are cut away
	var hs := get_tree().get_first_node_in_group("housing")
	if hs and hs.has_method("is_inside") and hs.is_inside(head):
		var me := get_tree().get_first_node_in_group("local_player") as Node3D
		if me and hs.is_inside(me.global_position): return true
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var to := head + (from - head).normalized() * 0.45       # stop short of the villager's own body
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var parent := get_parent()
	if parent is CollisionObject3D: q.exclude = [(parent as CollisionObject3D).get_rid()]
	return space.intersect_ray(q).is_empty()
