shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Soft rounded-rectangle outline used for the farm tile cursor and the build footprint.

uniform vec4 tint : source_color = vec4(1.0, 0.95, 0.7, 0.9);
uniform vec2 size = vec2(2.0, 2.0);     // metres covered by the quad (for constant border width)
uniform float border = 0.09;             // metres
uniform float corner = 0.25;             // metres

float rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float d = rbox(p, size * 0.5 - 0.04, corner);
	float edge = 1.0 - smoothstep(0.0, 0.02, abs(d + border * 0.5) - border * 0.5);
	float fill = (1.0 - smoothstep(-0.02, 0.0, d)) * 0.16;
	float pulse = 0.75 + 0.25 * sin(TIME * 4.0);
	ALBEDO = tint.rgb;
	ALPHA = clamp((edge * pulse + fill) * tint.a, 0.0, 1.0);
}
