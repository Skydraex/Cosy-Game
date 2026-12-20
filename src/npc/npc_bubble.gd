class_name NpcBubble
extends Node3D
## A cosy speech bubble floating above a villager: cream rounded panel with a little tail, ink text,
## pops in with a squash-and-stretch, fades with distance. Billboarded; occluded by buildings.

const PIXEL := 0.0042
const FONT_SIZE := 30
const MAX_WIDTH := 330.0          # px before wrapping
const PAD := Vector2(24, 16)
const TAIL := 16.0
const VISIBLE_DIST := 22.0

const BUBBLE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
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
	_label.no_depth_test = false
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
	var a := _alpha * dist_f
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
