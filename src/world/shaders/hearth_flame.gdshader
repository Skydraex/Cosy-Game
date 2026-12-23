shader_type spatial;
// SPEC v35 (AD r87): the Great Hearth's fire. One flame card: a soft teardrop whose edges lick upward (scrolling value
// noise), white-gold core -> orange -> deep red tips. Y-billboarded so it stays upright; each card has its own seed/speed.
// AD r92: additive with soft edges, so the layered cards read as glowing flame, not paper cut-outs
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float seed = 0.0;
uniform float speed = 1.0;
uniform float intensity : hint_range(0.0, 3.0) = 1.4;
uniform vec4 core : source_color = vec4(1.0, 0.92, 0.62, 1.0);
uniform vec4 mid : source_color = vec4(1.0, 0.55, 0.14, 1.0);
uniform vec4 tip : source_color = vec4(0.85, 0.2, 0.05, 1.0);

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	// upright billboard: face the camera around Y only
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], MODEL_MATRIX[1], vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, MODEL_MATRIX[1].xyz)), 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV;
	float y = 1.0 - uv.y;                       // 0 at the base, 1 at the tip
	float t = TIME * speed + seed * 13.0;
	float n = vn(vec2(uv.x * 3.0 + seed * 5.0, y * 2.5 - t * 1.6)) * 0.6 + vn(vec2(uv.x * 7.0 - seed, y * 6.0 - t * 2.7)) * 0.4;
	float sway = (vn(vec2(seed * 3.0, t * 0.7)) - 0.5) * 0.25 * y;
	float x = (uv.x - 0.5 - sway) * 2.0;
	float width = mix(0.95, 0.05, pow(y, 0.9)) * (0.75 + 0.5 * n);
	float body = smoothstep(width, width * 0.05, abs(x));
	body *= body;
	body *= smoothstep(0.0, 0.12, y) * smoothstep(1.0, 0.55 + 0.35 * n, y);
	float core_m = smoothstep(0.55, 0.0, abs(x) / max(width, 0.01)) * smoothstep(0.75, 0.1, y);
	vec3 col = mix(mix(tip.rgb, mid.rgb, smoothstep(0.75, 0.25, y)), core.rgb, core_m);
	ALBEDO = col * intensity * (0.55 + 0.45 * core_m);
	ALPHA = clamp(body * (0.55 + 0.45 * core_m), 0.0, 1.0);
}
