shader_type canvas_item;
// Final world grade (under the UI): lifted shadows, warm highlights / cool shadows, soft vignette.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float lift = 0.02;
uniform vec3 shadow_tint : source_color = vec3(0.88, 0.9, 1.08);
uniform vec3 high_tint : source_color = vec3(1.02, 1.0, 0.97);
uniform float vignette = 0.28;
uniform float night = 0.0;
// Rendering & Lighting (SPEC v26): colour-grading LUTs per time of day + rain (RenderGrades, 16^3 strips 256x16), blended
// by RenderDirector, and a light contrast-adaptive sharpen after TAA. lut_amount 0 / sharpen 0 = the v0.2.1 grade exactly.
uniform sampler2D lut_a : filter_linear, repeat_disable;
uniform sampler2D lut_b : filter_linear, repeat_disable;
uniform sampler2D lut_rain : filter_linear, repeat_disable;
uniform float lut_mix = 0.0;
uniform float lut_rain_mix = 0.0;
uniform float lut_amount = 0.0;
uniform float sharpen = 0.0;

vec3 lut16(sampler2D t, vec3 c) {
	c = clamp(c, 0.0, 1.0) * 15.0;
	float b = floor(c.b);
	float f = c.b - b;
	vec2 uv0 = vec2((b * 16.0 + c.r + 0.5) / 256.0, (c.g + 0.5) / 16.0);
	vec2 uv1 = uv0 + vec2(min(b + 1.0, 15.0) - b, 0.0) * (16.0 / 256.0);
	return mix(texture(t, uv0).rgb, texture(t, uv1).rgb, f);
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	if (sharpen > 0.0) {
		vec2 px = SCREEN_PIXEL_SIZE;
		vec3 n4 = texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).rgb + texture(screen_tex, SCREEN_UV - vec2(px.x, 0.0)).rgb
				+ texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).rgb + texture(screen_tex, SCREEN_UV - vec2(0.0, px.y)).rgb;
		vec3 mn = min(c, n4 * 0.25);
		vec3 mx = max(c, n4 * 0.25);
		float amp = clamp(min(min(mn.g, 1.0 - mx.g), 0.25) * 4.0, 0.0, 1.0);    // less on edges that already have contrast
		c = max(c + (c - n4 * 0.25) * sharpen * amp, vec3(0.0));
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c * shadow_tint, c * high_tint, smoothstep(0.15, 0.75, l));
	c = mix(vec3(l), c, mix(1.12, 0.78, night));   // a touch more colour by day; capped at night (no neon roofs)
	c = (c - 0.5) * 1.06 + 0.5;
	c = c * (1.0 - lift) + lift * mix(vec3(0.55, 0.6, 0.85), vec3(0.3, 0.35, 0.6), night);
	vec2 v = SCREEN_UV - 0.5;
	float vig = 1.0 - smoothstep(0.35, 0.95, length(v * vec2(1.0, 0.8)) * 1.25) * vignette;
	if (lut_amount > 0.0) {
		vec3 g = mix(lut16(lut_a, c), lut16(lut_b, c), lut_mix);
		g = mix(g, lut16(lut_rain, c), lut_rain_mix);
		c = mix(c, g, lut_amount);
	}
	COLOR = vec4(c * vig, 1.0);
}
