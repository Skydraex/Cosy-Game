shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Rainbow arc. UV.x runs along the arc (0..1), UV.y across the band (0 inner violet .. 1 outer red).
uniform float intensity = 0.0;

vec3 spectrum(float t) {
	// soft, pastel-ish storybook spectrum (violet -> red)
	vec3 c = vec3(0.0);
	c += vec3(0.55, 0.35, 0.95) * smoothstep(0.22, 0.0, abs(t - 0.06));
	c += vec3(0.30, 0.45, 1.00) * smoothstep(0.2, 0.0, abs(t - 0.22));
	c += vec3(0.25, 0.85, 0.75) * smoothstep(0.2, 0.0, abs(t - 0.40));
	c += vec3(0.55, 0.95, 0.35) * smoothstep(0.2, 0.0, abs(t - 0.55));
	c += vec3(1.00, 0.92, 0.35) * smoothstep(0.18, 0.0, abs(t - 0.70));
	c += vec3(1.00, 0.60, 0.25) * smoothstep(0.18, 0.0, abs(t - 0.83));
	c += vec3(1.00, 0.35, 0.35) * smoothstep(0.18, 0.0, abs(t - 0.96));
	return c;
}

void fragment() {
	float band = smoothstep(0.0, 0.12, UV.y) * smoothstep(1.0, 0.85, UV.y);
	float ends = smoothstep(0.0, 0.22, UV.x) * smoothstep(1.0, 0.78, UV.x);
	vec3 c = spectrum(UV.y);
	// faint brighter sky inside the bow
	ALBEDO = c * band * ends * intensity * 0.42;
}
