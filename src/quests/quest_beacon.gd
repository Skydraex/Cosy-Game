class_name QuestBeacon
extends Node3D
## Soft glowing waypoint for the tracked quest: a gentle light pillar, a spinning star-gem that bobs
## above the spot, a pulsing ground ring and a warm light. Fades away as you arrive.

const COLOR := Color(1.0, 0.8, 0.38)
## AD r101: the beam read as a searchlight. It is now 7.5 m tall and fades out well before the top, at about half the old
## strength by day and less again at night, and it fades away inside ~5 m of the player.
const PILLAR_H := 7.5
const PILLAR_DAY := 0.5
const PILLAR_NIGHT := 0.32
const RING_DAY := 0.55        # additive on sunlit cobbles saturated to a hard white edge
const RING_NIGHT := 0.9

const PILLAR_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.8, 0.38, 1.0);
uniform float alpha = 1.0;
uniform float height = 16.0;
varying float h;
void vertex() { h = VERTEX.y / height + 0.5; }
void fragment() {
	float core = pow(abs(dot(NORMAL, VIEW)), 2.2);
	float fall = pow(1.0 - smoothstep(0.0, 0.85, h), 1.6) * smoothstep(0.0, 0.04, h);
	float pulse = 0.82 + 0.18 * sin(TIME * 2.2 - h * 9.0);
	ALBEDO = col.rgb * (core * 0.75 + 0.06) * fall * pulse * alpha * 0.85;
}
"""

const RING_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.8, 0.38, 1.0);
uniform float alpha = 1.0;
uniform float thin = 0.0;
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float w0 = mix(0.6, 0.86, thin);
	float ring = smoothstep(w0, w0 + 0.2, r) * (1.0 - smoothstep(0.78, 0.99, r));
	float inner = (1.0 - smoothstep(0.0, 0.85, r)) * 0.22 * (1.0 - thin);
	ALBEDO = col.rgb * (ring + inner) * alpha;
}
"""

## AD r99: the gem used to bob 3 m up with only the faint additive pillar under it, so in daylight it read as a white
## diamond floating by the tower. It now rides at head height on a slim lit stem from the ground ring, warm gold, not white.
const GEM_Y := 2.15
const STEM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.8, 0.38, 1.0);
uniform float alpha = 1.0;
void fragment() {
	float core = pow(abs(dot(NORMAL, VIEW)), 1.5);
	float v = smoothstep(0.0, 0.12, 1.0 - UV.y) * (0.75 + 0.25 * sin(TIME * 3.0 - UV.y * 8.0));
	ALBEDO = col.rgb * core * v * alpha * 1.1;
}
"""

var _target = null
var _shown := 0.0          # 0..1 visibility
var _t := 0.0
var _pillar: MeshInstance3D
var _gem: Node3D
var _ring: MeshInstance3D
var _pulse: MeshInstance3D
var _light: OmniLight3D
var _mats: Array[ShaderMaterial] = []
var _pillar_mat: ShaderMaterial
var _ring_mat: ShaderMaterial
var _near := 1.0          # 0 when the player stands at the spot, 1 from ~5 m out
var _pulse_mat: ShaderMaterial
var _gem_mat: StandardMaterial3D

func _ready() -> void:
	top_level = true
	visible = false
	var ps := Shader.new(); ps.code = PILLAR_SHADER
	var rs := Shader.new(); rs.code = RING_SHADER
	# pillar
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.55
	cyl.height = PILLAR_H
	cyl.radial_segments = 20
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	var pm := ShaderMaterial.new(); pm.shader = ps
	pm.set_shader_parameter("col", COLOR)
	pm.set_shader_parameter("height", PILLAR_H)
	_mats.append(pm)
	_pillar_mat = pm
	_pillar = MeshInstance3D.new()
	_pillar.mesh = cyl
	_pillar.material_override = pm
	_pillar.position.y = PILLAR_H * 0.5
	_pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pillar)
	# ground ring + pulse ring
	var quad := PlaneMesh.new(); quad.size = Vector2(3.2, 3.2)
	var rm := ShaderMaterial.new(); rm.shader = rs
	rm.set_shader_parameter("col", COLOR)
	_mats.append(rm)
	_ring_mat = rm
	_ring = MeshInstance3D.new()
	_ring.mesh = quad
	_ring.material_override = rm
	_ring.position.y = 0.06
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_pulse_mat = ShaderMaterial.new(); _pulse_mat.shader = rs
	_pulse_mat.set_shader_parameter("col", COLOR)
	_pulse_mat.set_shader_parameter("thin", 1.0)
	_pulse = MeshInstance3D.new()
	_pulse.mesh = quad
	_pulse.material_override = _pulse_mat
	_pulse.position.y = 0.08
	_pulse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pulse)
	# stem: ground ring -> gem, so the gem is visibly held up by the light
	var ss := Shader.new(); ss.code = STEM_SHADER
	var stem_m := ShaderMaterial.new(); stem_m.shader = ss
	stem_m.set_shader_parameter("col", COLOR)
	_mats.append(stem_m)
	var sc := CylinderMesh.new()
	sc.top_radius = 0.035
	sc.bottom_radius = 0.09
	sc.height = GEM_Y - 0.2
	sc.radial_segments = 10
	sc.rings = 1
	sc.cap_top = false
	sc.cap_bottom = false
	var stem := MeshInstance3D.new()
	stem.name = "Stem"
	stem.mesh = sc
	stem.material_override = stem_m
	stem.position.y = (GEM_Y - 0.2) * 0.5
	stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stem)
	# star gem: two soft cones (an octahedron-ish diamond)
	_gem = Node3D.new()
	add_child(_gem)
	_gem_mat = StandardMaterial3D.new()
	_gem_mat.albedo_color = Color(1.0, 0.78, 0.36)
	_gem_mat.emission_enabled = true
	_gem_mat.emission = COLOR
	_gem_mat.emission_energy_multiplier = 1.15
	_gem_mat.roughness = 0.3
	_gem_mat.rim_enabled = true
	_gem_mat.rim = 0.6
	_gem_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for up in [true, false]:
		var c := CylinderMesh.new()
		c.top_radius = 0.0 if up else 0.24
		c.bottom_radius = 0.24 if up else 0.0
		c.height = 0.38 if up else 0.26
		c.radial_segments = 6
		c.rings = 1
		var m := MeshInstance3D.new()
		m.mesh = c
		m.material_override = _gem_mat
		m.position.y = 0.19 if up else -0.13
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gem.add_child(m)
	_light = OmniLight3D.new()
	_light.light_color = COLOR
	_light.omni_range = 6.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.position.y = 1.6
	add_child(_light)

## p: Vector3 or null
func set_target(p) -> void:
	if p is Vector3:
		var g := _ground(p)
		if _target == null or (g - global_position).length() > 30.0:
			global_position = g
		_target = g
	else:
		_target = null

func _ground(p: Vector3) -> Vector3:
	var w := get_node_or_null("/root/Main/WorldRoot/World")
	if w and w.has_method("height_at"):
		return Vector3(p.x, maxf(float(w.height_at(p.x, p.z)), p.y), p.z)
	return p

func _process(delta: float) -> void:
	_t += delta
	var want := 0.0
	if _target != null:
		global_position = global_position.lerp(_target, clampf(delta * 6.0, 0.0, 1.0))
		want = 1.0
		var me := Net.local_player()
		if me:
			var d := Vector2(me.global_position.x - global_position.x, me.global_position.z - global_position.z).length()
			want = clampf((d - 2.5) / 6.0, 0.15, 1.0)
			_near = clampf((d - 1.5) / 3.5, 0.0, 1.0)
	_shown = move_toward(_shown, want, delta * 1.8)
	visible = _shown > 0.01
	if not visible: return
	for m in _mats: m.set_shader_parameter("alpha", _shown)
	var day := _daylight()
	_pillar_mat.set_shader_parameter("alpha", _shown * _near * lerpf(PILLAR_NIGHT, PILLAR_DAY, day))
	_ring_mat.set_shader_parameter("alpha", _shown * lerpf(RING_NIGHT, RING_DAY, day))
	var cyc := fmod(_t * 0.7, 1.0)
	_pulse.scale = Vector3.ONE * lerpf(0.5, 1.6, cyc)
	_pulse_mat.set_shader_parameter("alpha", _shown * (1.0 - cyc) * 0.9 * lerpf(RING_NIGHT, RING_DAY, day))
	_gem.position.y = GEM_Y + 0.04 + sin(_t * 2.0) * 0.04
	_gem.rotation.y = _t * 1.6
	var s := 0.9 + 0.1 * sin(_t * 4.0)
	_gem.scale = Vector3(s, s, s)
	_gem_mat.albedo_color.a = _shown
	_light.light_energy = 1.4 * _shown * (0.85 + 0.15 * sin(_t * 3.0))

## 1 in full day, 0 at night, smooth through dawn (5:30-7:00) and dusk (19:00-20:30).
func _daylight() -> float:
	var h := GameState.hour_float() if GameState.has_method("hour_float") else 12.0
	return smoothstep(5.5, 7.0, h) * (1.0 - smoothstep(19.0, 20.5, h))
