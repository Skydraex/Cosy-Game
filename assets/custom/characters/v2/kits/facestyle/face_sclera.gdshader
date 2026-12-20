// Hearthvale sclera for heads without the eye kit's LidShadow mesh: warm off-white with a soft lavender upper-lid shadow and
// slightly shaded corners (FACE_BRIEF 4.3), so the eyes sit IN the head. UV2 = eye-local (x outward, y up) in eyeball radii (FaceStyle).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
uniform vec4 albedo : source_color = vec4(0.945, 0.91, 0.875, 1.0);
uniform float lid_y = 0.36;
varying vec2 v_e;
void vertex() { v_e = UV2; }
void fragment() {
	float sh = smoothstep(lid_y - 0.46, lid_y + 0.02, v_e.y);
	vec3 c = albedo.rgb * mix(vec3(1.0), vec3(0.60, 0.56, 0.72), sh * 0.8);
	c *= mix(1.0, 0.86, smoothstep(0.45, 0.95, abs(v_e.x)));
	ALBEDO = c;
	ROUGHNESS = 0.15;
	SPECULAR = 0.4;
}
