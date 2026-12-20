// Hearthvale brows: 12 procedural shapes inside a brow strip (U inner->tail, V bottom->top), soft alpha edge + hair strokes,
// colour = hair darkened (or free). Kit strips (kit_brow) use UV (V flipped by glTF); the v2 body's Brows use strip coords in UV2.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform vec4 brow_col : source_color = vec4(0.30, 0.18, 0.11, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.9;
uniform float thick : hint_range(0.0, 1.0) = 0.5;
uniform int shape = 0;
uniform bool use_uv2 = false;
varying vec2 v_s;

void vertex() { v_s = use_uv2 ? UV2 : vec2(UV.x, 1.0 - UV.y); }

// returns centre line (V) and half thickness (V units) at u
vec2 brow_shape(float u) {
	float th = mix(0.7, 1.3, thick);
	float arch = sin(PI * clamp(u / 0.66, 0.0, 1.0) * 0.5) * (1.0 - smoothstep(0.66, 1.0, u)) + (1.0 - smoothstep(0.66, 1.0, u)) * 0.0;
	float peak = u < 0.66 ? u / 0.66 : 1.0 - (u - 0.66) / 0.34 * 0.9;   // 0 inner, 1 at 2/3, ~0.1 tail
	float c = 0.5; float h = 0.3;
	if (shape == 0) { c = 0.42 + 0.16 * peak; h = 0.34 * pow(1.0 - u, 0.7) + 0.07; }                 // soft arch
	else if (shape == 1) { c = 0.5; h = 0.28 * pow(1.0 - u, 0.5) + 0.10; }                            // straight
	else if (shape == 2) { c = 0.30 + 0.38 * peak; h = 0.28 * pow(1.0 - u, 0.8) + 0.06; }             // high arch
	else if (shape == 3) { c = 0.46 + 0.1 * peak; h = 0.42 * pow(1.0 - u, 0.35) + 0.12; }             // bushy
	else if (shape == 4) { c = 0.42 + 0.18 * peak; h = 0.14 * pow(1.0 - u, 0.6) + 0.05; }             // thin
	else if (shape == 5) { c = 0.36 + 0.26 * sin(PI * u); h = 0.30 * pow(1.0 - u, 0.6) + 0.08; }      // rounded
	else if (shape == 6) { c = 0.42 + 0.16 * peak; h = 0.32 * pow(1.0 - u, 0.6) + 0.10; }             // feathered (strokes up)
	else if (shape == 7) { c = 0.36 + 0.34 * clamp(u / 0.62, 0.0, 1.0) - 0.42 * max(u - 0.62, 0.0) / 0.38; h = 0.30 * pow(1.0 - u, 0.8) + 0.06; } // angled
	else if (shape == 8) { c = 0.46 + 0.10 * peak; h = (0.30 * pow(1.0 - u, 0.6) + 0.08) * (1.0 - smoothstep(0.62, 0.78, u)); } // short
	else if (shape == 9) { c = 0.44 + 0.14 * peak; h = 0.38 * pow(1.0 - u, 1.2) + 0.03; }             // tapered
	else if (shape == 10) { c = 0.46 + 0.12 * peak; h = 0.38 * pow(1.0 - u, 0.45) + 0.10; }           // natural full
	else { c = 0.44 + 0.14 * peak; h = (0.32 * pow(1.0 - u, 0.6) + 0.08) * (1.0 - smoothstep(0.50, 0.53, u) * (1.0 - smoothstep(0.58, 0.61, u))); } // slit
	return vec2(c, h * th);
}

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	float u = clamp(v_s.x, 0.0, 1.0);
	float v = v_s.y;
	vec2 sh = brow_shape(u);
	float d = abs(v - sh.x) / max(sh.y, 1e-3);
	float body = 1.0 - smoothstep(0.55, 1.0, d);
	body *= smoothstep(0.0, 0.07, v_s.x) * (1.0 - smoothstep(0.92, 1.0, v_s.x));
	// hair strokes: slanted, more upright at the inner end (feathered: all upright)
	float slant = shape == 6 ? 0.15 : mix(0.2, 2.2, u);
	float s = sin((u * 70.0 + (v - sh.x) * 70.0 / max(slant, 0.1)) + hash(floor(u * 35.0)) * 6.0);
	float strokes = smoothstep(0.2, 0.9, s);
	float a = body * (0.78 + 0.22 * strokes) + 0.22 * strokes * smoothstep(0.75, 1.1, d) * (1.0 - smoothstep(1.1, 1.35, d));
	vec3 c = brow_col.rgb * (0.85 + 0.25 * strokes - 0.15 * (1.0 - u));
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0) * opacity;
	ROUGHNESS = 0.7;
	SPECULAR = 0.15;
}
