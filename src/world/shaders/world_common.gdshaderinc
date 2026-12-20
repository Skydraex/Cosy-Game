// Shared helpers for Hearthvale world shaders (terrain, foliage, water).

float hv_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hv_hash2(vec2 p) {
	float n = hv_hash(p);
	return vec2(n, hv_hash(p + n + 17.17));
}

float hv_vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hv_hash(i);
	float b = hv_hash(i + vec2(1.0, 0.0));
	float c = hv_hash(i + vec2(0.0, 1.0));
	float d = hv_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float hv_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * hv_vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v / 0.9375;
}

// Stylised grass colour shared by terrain and grass tufts so they blend seamlessly.
// forest/meadow are 0..1 biome weights.
vec3 hv_grass_color(vec2 p, float forest, float meadow) {
	float big = hv_fbm(p * 0.018);
	float mid = hv_vnoise(p * 0.11);
	vec3 g_a = vec3(0.25, 0.49, 0.17);
	vec3 g_b = vec3(0.35, 0.57, 0.19);
	vec3 g_c = vec3(0.48, 0.63, 0.24);
	vec3 c = mix(g_a, g_b, smoothstep(0.3, 0.7, big));
	c = mix(c, g_c, smoothstep(0.55, 0.85, mid) * 0.45);
	vec3 forest_c = mix(vec3(0.20, 0.42, 0.17), vec3(0.30, 0.48, 0.18), mid);
	c = mix(c, forest_c, forest * 0.85);
	vec3 meadow_c = mix(vec3(0.46, 0.62, 0.22), vec3(0.58, 0.66, 0.27), big);
	c = mix(c, meadow_c, meadow * 0.75);
	return c;
}

// Wind displacement (world-space XZ) at a world position.
vec2 hv_wind(vec2 p, float t) {
	float gust = hv_vnoise(p * 0.035 + vec2(t * 0.25, t * 0.11));
	float w = sin(t * 1.7 + p.x * 0.21 + p.y * 0.13) * 0.5 + 0.5;
	return vec2(0.8, 0.45) * (0.35 + gust * 0.9) * (0.55 + w * 0.45);
}
