shader_type spatial;
// SPEC v24 wallpapers and floors: soft procedural patterns painted over a room's plaster walls / floor boards.
// Pattern coordinates are world metres (along the wall + height, or the floor's x/z), so segments line up. Same cut-away dither as house.gdshader.
render_mode cull_back;

instance uniform float fade = 0.0;
instance uniform float cut_y = -1000.0;

uniform bool is_floor = false;
uniform int pattern = 0;
uniform vec4 color_a : source_color = vec4(0.95, 0.9, 0.8, 1.0);
uniform vec4 color_b : source_color = vec4(0.85, 0.75, 0.6, 1.0);

varying vec3 v_wpos;
varying float v_u;

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int idx = i.x + i.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float soft(float d, float w) { return 1.0 - smoothstep(-w, w, d); }

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_u = dot(v_wpos, normalize(MODEL_MATRIX[0].xyz));   // metres along the wall (continuous across segments)
}

vec3 wallpaper(vec2 uv) {
	vec3 a = color_a.rgb;
	vec3 b = color_b.rgb;
	float m = 0.0;
	if (pattern == 0) {            // stripes
		float s = fract(uv.x / 0.24);
		m = soft(abs(s - 0.5) - 0.17, 0.01);
	} else if (pattern == 1) {     // dots
		vec2 c = fract(uv / 0.18 + vec2(0.5 * floor(uv.y / 0.18), 0.0)) - 0.5;
		m = soft(length(c) - 0.16, 0.03);
	} else if (pattern == 2) {     // gingham
		float sx = step(0.5, fract(uv.x / 0.16));
		float sy = step(0.5, fract(uv.y / 0.16));
		m = (sx + sy) * 0.5;
	} else if (pattern == 3) {     // little roses: a bloom with four petals and a leaf, half-drop repeat
		vec2 g = uv / 0.3;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		vec2 c = fract(g) - 0.5;
		float r = length(c);
		float ang = atan(c.y, c.x);
		float petals = 0.13 + 0.035 * cos(ang * 4.0);
		m = soft(r - petals, 0.02);
		float leaf = soft(length((c - vec2(0.2, -0.17)) * vec2(1.0, 2.2)) - 0.08, 0.02);
		return mix(mix(a, b, m), vec3(0.45, 0.6, 0.4), leaf * 0.85);
	} else if (pattern == 4) {     // leaping fish on a river band
		float band = soft(abs(fract(uv.y / 0.6) - 0.5) - 0.12, 0.01);
		vec2 g = uv / vec2(0.36, 0.6);
		g.x += 0.5 * mod(floor(g.y), 2.0);
		vec2 c = (fract(g) - 0.5) * vec2(0.36, 0.6);
		float body = soft(length(c * vec2(1.0, 2.4)) - 0.07, 0.01);
		float tail = soft(abs(c.y) - (c.x + 0.07) * 0.7, 0.01) * step(-0.11, c.x) * step(c.x, -0.05);
		m = max(band * 0.35, max(body, tail));
	} else {                       // butterflies
		vec2 g = uv / 0.34;
		g.x += 0.5 * mod(floor(g.y), 2.0);
		vec2 c = fract(g) - 0.5;
		c.x = abs(c.x);
		float w1 = soft(length(c - vec2(0.07, 0.05)) - 0.065, 0.015);
		float w2 = soft(length(c - vec2(0.06, -0.05)) - 0.045, 0.015);
		m = max(w1, w2) * step(0.008, c.x);
	}
	return mix(a, b, m);
}

vec3 flooring(vec2 uv) {
	vec3 a = color_a.rgb;
	vec3 b = color_b.rgb;
	if (pattern == 0) {            // planks with staggered ends
		float row = floor(uv.y / 0.2);
		float x = uv.x + hash(vec2(row, 3.0)) * 2.0;
		float seg = floor(x / 1.4);
		float tone = hash(vec2(row, seg));
		vec3 c = mix(a, b, tone * 0.6);
		float seam = max(soft(abs(fract(uv.y / 0.2) - 0.0) - 0.03, 0.01), soft(abs(fract(x / 1.4)) - 0.006, 0.003));
		float grain = 0.04 * sin(x * 40.0 + tone * 20.0 + sin(uv.y * 30.0));
		return c * (1.0 + grain) * mix(1.0, 0.72, seam);
	} else if (pattern == 1) {     // square tiles with grout
		vec2 f = fract(uv / 0.4);
		float tone = hash(floor(uv / 0.4));
		float grout = 1.0 - soft(min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) - 0.025, 0.008);
		return mix(mix(a, b, tone * 0.5), vec3(0.82, 0.78, 0.7), 1.0 - grout);
	} else if (pattern == 2) {     // check
		vec2 g = floor(uv / 0.45);
		return mod(g.x + g.y, 2.0) < 0.5 ? a : b;
	} else if (pattern == 3) {     // herringbone
		vec2 g = uv / 0.15;
		float k = floor(g.x) + floor(g.y);
		float alt = mod(floor(g.x), 2.0);
		float t = fract((alt > 0.5 ? g.y : g.x) * 0.5 + k * 0.5);
		float tone = hash(vec2(floor(g.x), floor((g.y + alt) * 0.5)));
		float seam = soft(min(fract(g.x), 1.0 - fract(g.x)) - 0.04, 0.02);
		return mix(a, b, tone * 0.7) * mix(1.0, 0.75, seam) * (0.95 + 0.05 * t);
	}
	// pebbles
	vec2 g = uv / 0.22;
	vec2 cell = floor(g);
	float best = 9.0;
	float tone = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 o = cell + vec2(float(i), float(j));
			vec2 p = o + vec2(hash(o), hash(o + 7.0)) * 0.7 + 0.15;
			float d = length(g - p);
			if (d < best) { best = d; tone = hash(o + 3.0); }
		}
	}
	return mix(mix(a, b, tone), vec3(0.55, 0.52, 0.48), smoothstep(0.38, 0.5, best));
}

void fragment() {
	if (fade > 0.001 && v_wpos.y > cut_y) {
		float f = fade * smoothstep(0.0, 0.35, v_wpos.y - cut_y);
		if (f >= 0.999 || bayer4(FRAGCOORD.xy) < f) {
			discard;
		}
	}
	vec3 c = is_floor ? flooring(v_wpos.xz) : wallpaper(vec2(v_u, v_wpos.y));
	ALBEDO = c;
	ROUGHNESS = is_floor ? 0.62 : 0.9;
	SPECULAR = 0.3;
}
