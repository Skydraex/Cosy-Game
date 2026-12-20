uniform float wetness = 0.0;      // 0 dry .. 1 soaked
uniform float puddles = 0.0;      // 0 .. 1 puddle coverage
uniform float raining = 0.0;      // drives ripples in puddles
uniform float water_y = -1.2;

varying vec3 v_wpos;
varying vec3 v_wnorm;

void wet_vertex(mat4 model, vec3 vtx, vec3 nrm) {
	v_wpos = (model * vec4(vtx, 1.0)).xyz;
	v_wnorm = normalize((model * vec4(nrm, 0.0)).xyz);
}

float w_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float w_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(w_hash(i), w_hash(i + vec2(1, 0)), u.x), mix(w_hash(i + vec2(0, 1)), w_hash(i + vec2(1, 1)), u.x), u.y);
}

float puddle_mask(vec2 xz, float ny) {
	float n = w_noise(xz * 0.11) * 0.65 + w_noise(xz * 0.37 + 7.0) * 0.35;
	float flat = smoothstep(0.96, 0.995, ny);
	float above = smoothstep(water_y + 0.3, water_y + 0.8, v_wpos.y);
	float thr = 1.0 - puddles * 0.42;
	return smoothstep(thr, thr + 0.05, n) * flat * above;
}

// Rain-drop ring ripples for the puddle normal.
vec2 ripple_n(vec2 xz, float t) {
	vec2 g = xz * 1.4;
	vec2 i = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = w_hash(i);
	float ph = fract(t * 0.9 + h);
	vec2 c = (vec2(w_hash(i + 3.1), w_hash(i + 7.7)) - 0.5) * 0.5;
	vec2 d = f - c;
	float r = length(d);
	float ring = sin((r - ph * 0.45) * 40.0) * smoothstep(0.08, 0.0, abs(r - ph * 0.45)) * (1.0 - ph);
	return normalize(d + 1e-4) * ring;
}
