shader_type particles;
// Ripple rings left on the water by something moving through it: each ring is born at the emitter, pinned to the water
// surface, then grows and fades. Emitted in world space, so a moving emitter leaves a wake of widening rings behind it.
uniform float water_y = -1.2;
uniform float start_size = 0.5;
uniform float end_size = 2.6;
uniform float lift = 0.03;

float pr_hash(uint n) {
	n = (n << 13u) ^ n;
	n = n * (n * n * 15731u + 789221u) + 1376312589u;
	return float(n & 0x7fffffffu) / float(0x7fffffff);
}

void start() {
	float h1 = pr_hash(NUMBER * 3u + RANDOM_SEED);
	float h2 = pr_hash(NUMBER * 7u + RANDOM_SEED + 11u);
	vec3 o = EMISSION_TRANSFORM[3].xyz;
	o.x += (h1 - 0.5) * 0.25;
	o.z += (h2 - 0.5) * 0.25;
	o.y = water_y + lift;
	TRANSFORM = mat4(vec4(start_size, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, start_size, 0.0), vec4(o, 1.0));
	VELOCITY = vec3(0.0);
	CUSTOM = vec4(h1, h2, 0.0, 0.0);
	COLOR = vec4(h1, h2, 0.0, 0.0);
}

void process() {
	float t = clamp(CUSTOM.w, 0.0, 1.0);
	CUSTOM.w += DELTA / LIFETIME;
	float sz = mix(start_size, end_size, 1.0 - (1.0 - t) * (1.0 - t));
	TRANSFORM[0] = vec4(sz, 0.0, 0.0, 0.0);
	TRANSFORM[2] = vec4(0.0, 0.0, sz, 0.0);
	TRANSFORM[3].y = water_y + lift;
	COLOR = vec4(CUSTOM.x, CUSTOM.y, 0.0, smoothstep(0.0, 0.10, t) * pow(1.0 - t, 1.4));
}
