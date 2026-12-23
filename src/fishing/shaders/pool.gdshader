shader_type spatial;
// Rare fishing pool: a soft glowing ring with a swirling shimmer inside. Drawn on a flat quad
// lying on the water surface. Additive, unshaded, so it blooms in Forward+ and reads at night.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.45, 0.95, 1.0, 1.0);
uniform float intensity = 0.65;
uniform float fade = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float t = TIME;
	// outer ring, gently breathing
	float ring_r = 0.78 + 0.03 * sin(t * 1.7);
	float ring = exp(-pow((r - ring_r) * 15.0, 2.0));
	// second, fainter ripple ring travelling outward
	// (P67c: stays inside the ring, so the pool's footprint is its fishing radius, not more)
	float wave_r = fract(t * 0.35) * 0.78;
	float wave = exp(-pow((r - wave_r) * 16.0, 2.0)) * (1.0 - wave_r / 0.78) * 0.7;
	// swirling shimmer inside
	float swirl = noise(vec2(a * 2.2 + t * 0.6 + r * 3.0, r * 4.0 - t * 0.9));
	swirl = smoothstep(0.45, 0.95, swirl) * (1.0 - smoothstep(0.55, 0.85, r));
	float core = (1.0 - smoothstep(0.0, 0.8, r)) * 0.18;
	// sparkles (AD round 76: ROUND glints, never square cells). A few cells per moment hold one soft dot,
	// placed off-centre inside its cell and twinkling in and out.
	vec2 g = p * 9.0;
	vec2 cell = floor(g);
	float on_seed = hash(cell + floor(t * 1.5) * 7.13);
	vec2 dot_c = vec2(hash(cell + 3.1), hash(cell + 7.7)) * 0.6 + 0.2;
	float d = length(fract(g) - dot_c);
	float twinkle = 0.5 + 0.5 * sin(t * 6.0 + on_seed * 40.0);
	float sp = step(0.93, on_seed) * smoothstep(0.16, 0.02, d) * twinkle * (1.0 - smoothstep(0.6, 0.9, r));
	float v = ring * 0.95 + wave + swirl * 0.55 + core + sp * 1.2;
	v *= 1.0 - smoothstep(0.82, 0.92, r);
	vec3 col = mix(tint.rgb, vec3(1.0), clamp(ring * 0.15 + sp * 0.6, 0.0, 1.0));
	ALBEDO = col * v * intensity * fade;
	ALPHA = clamp(v * fade, 0.0, 1.0);
}
