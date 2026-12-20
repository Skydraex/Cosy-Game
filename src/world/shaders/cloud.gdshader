shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, shadows_disabled;
// Fluffy KayKit clouds: soft wrap lighting + tint from the sky cycle.

uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 shade : source_color = vec3(0.75, 0.8, 0.92);

void fragment() {
	ALBEDO = tint * 0.75;
	EMISSION = mix(shade, tint, clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0)) * 0.35;
	ROUGHNESS = 1.0;
}
