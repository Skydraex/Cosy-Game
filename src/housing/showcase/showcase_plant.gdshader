shader_type spatial;
// SPEC v24 aquarium / terrarium plants: a leafy ribbon that sways from its base. Two-sided, alpha-cut leaf outline.
render_mode cull_disabled, depth_draw_opaque;

uniform vec4 base_color : source_color = vec4(0.27, 0.52, 0.3, 1.0);
uniform vec4 tip_color : source_color = vec4(0.55, 0.78, 0.42, 1.0);
uniform float sway = 0.06;

void vertex() {
	float up = 1.0 - UV.y;   // 1 at the top, 0 at the base (QuadMesh UV.y runs top -> bottom)
	float k = up * up;
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.3 + wp.x * 3.0 + wp.z * 2.0 + up * 2.0) * sway * k;
	VERTEX.z += cos(TIME * 1.1 + wp.z * 2.7) * sway * 0.6 * k;
}

void fragment() {
	float up = 1.0 - UV.y;
	// leaf outline: wider in the middle, a pointed tip
	float half_w = 0.5 * sin(clamp(up, 0.0, 1.0) * 3.14159) * (0.7 + 0.3 * sin(up * 18.0));
	if (abs(UV.x - 0.5) > half_w + 0.05) {
		discard;
	}
	ALBEDO = mix(base_color.rgb, tip_color.rgb, up);
	ROUGHNESS = 0.7;
}
