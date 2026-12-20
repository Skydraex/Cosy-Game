shader_type canvas_item;
// Final world grade (under the UI): lifted shadows, warm highlights / cool shadows, soft vignette.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float lift = 0.02;
uniform vec3 shadow_tint : source_color = vec3(0.88, 0.9, 1.08);
uniform vec3 high_tint : source_color = vec3(1.02, 1.0, 0.97);
uniform float vignette = 0.28;
uniform float night = 0.0;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c * shadow_tint, c * high_tint, smoothstep(0.15, 0.75, l));
	c = mix(vec3(l), c, mix(1.12, 0.78, night));   // a touch more colour by day; capped at night (no neon roofs)
	c = (c - 0.5) * 1.06 + 0.5;
	c = c * (1.0 - lift) + lift * mix(vec3(0.55, 0.6, 0.85), vec3(0.3, 0.35, 0.6), night);
	vec2 v = SCREEN_UV - 0.5;
	float vig = 1.0 - smoothstep(0.35, 0.95, length(v * vec2(1.0, 0.8)) * 1.25) * vignette;
	COLOR = vec4(c * vig, 1.0);
}
