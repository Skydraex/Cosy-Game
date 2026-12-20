shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Flat expanding ring on the water. COLOR.a = age 0..1.
uniform vec3 tint : source_color = vec3(0.92, 0.96, 1.0);
uniform float opacity = 0.55;

void fragment() {
	float age = COLOR.a;
	float r = length(UV * 2.0 - 1.0);
	float ring1 = smoothstep(0.07, 0.0, abs(r - age * 0.95));
	float ring2 = smoothstep(0.05, 0.0, abs(r - age * 0.6)) * 0.5;
	float a = (ring1 + ring2) * (1.0 - age) * smoothstep(1.0, 0.9, r);
	ALBEDO = tint;
	ALPHA = clamp(a, 0.0, 1.0) * opacity;
}
