// Hearthvale look-dev: shared helpers for the stylised (storybook / painterly) shaders.
// Included by toon, foliage, stone_moss and water_accent. Works in Forward+ and Compatibility.

// ---------------------------------------------------------------- shading controls
group_uniforms Shading;
uniform float ld_ramp_soft : hint_range(0.0, 0.5) = 0.26;      // softness of each band edge
uniform float ld_ramp_mid : hint_range(0.0, 1.0) = 0.62;       // brightness of the middle band
uniform float ld_ramp_threshold : hint_range(-1.0, 1.0) = 0.02; // N.L where light starts
uniform float ld_shadow_fill : hint_range(0.0, 1.0) = 0.15;     // cool bounce in sun shadow
uniform vec3 ld_shadow_tint = vec3(0.58, 0.5, 1.0);    // cool lavender bounce: coloured, never grey            // colour of that bounce
uniform vec3 ld_rim_color = vec3(1.0, 0.86, 0.62);
uniform float ld_rim_strength : hint_range(0.0, 2.0) = 0.32;
uniform float ld_rim_power : hint_range(0.5, 8.0) = 3.2;
uniform float ld_spec_strength : hint_range(0.0, 1.0) = 0.0; // toon highlight (toon.gdshader uses roughness-driven spec instead)
uniform float ld_spec_size : hint_range(0.0, 1.0) = 0.25;
group_uniforms;

float ld_hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float ld_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = ld_hash31(i);
	float n100 = ld_hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = ld_hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = ld_hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = ld_hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = ld_hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = ld_hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = ld_hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
			mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y), u.z);
}

float ld_fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * ld_noise3(p);
		p = p * 2.07 + vec3(11.3, 7.1, 3.7);
		a *= 0.5;
	}
	return v / 0.875;
}

// Painted 3-band ramp: shadow (0) -> mid (ld_ramp_mid) -> lit (1), soft edges.
float ld_ramp(float ndl) {
	float x = ndl - ld_ramp_threshold;
	float b1 = smoothstep(-ld_ramp_soft, ld_ramp_soft, x);
	float b2 = smoothstep(0.42 - ld_ramp_soft, 0.42 + ld_ramp_soft, x);
	return b1 * mix(ld_ramp_mid, 1.0, b2);
}

vec3 ld_hue_shift(vec3 c, float shift) {
	// cheap hue rotation around the grey axis
	const vec3 k = vec3(0.57735);
	float ca = cos(shift);
	return c * ca + cross(k, c) * sin(shift) + k * dot(k, c) * (1.0 - ca);
}

// Main stylised light model. Call from light().
// wrap: >0 softens the terminator (foliage); trans: backlight translucency strength.
void ld_light(vec3 N, vec3 L, vec3 V, vec3 light_col, float atten, bool directional,
		float wrap, float trans, vec3 trans_col, float rim_mult,
		inout vec3 diffuse, inout vec3 specular) {
	float ndl = dot(N, L);
	ndl = (ndl + wrap) / (1.0 + wrap);
	vec3 lc = light_col / PI;
	float shade = ld_ramp(ndl);
	float lit = shade * atten;
	diffuse += lc * lit;
	if (directional) {
		// soft, cool shadow side instead of muddy black
		diffuse += lc * (1.0 - lit) * ld_shadow_tint * ld_shadow_fill;
		// warm rim light (stronger on the lit side, still present in shade)
		float ndv = clamp(dot(N, V), 0.0, 1.0);
		float rim = pow(1.0 - ndv, ld_rim_power);
		rim = smoothstep(0.25, 0.75, rim) * ld_rim_strength * rim_mult;
		specular += lc * ld_rim_color * rim * mix(0.35, 1.0, lit);
		// back-light translucency (leaves, petals, ears…)
		if (trans > 0.0) {
			float back = pow(clamp(dot(V, -L), 0.0, 1.0), 3.0);
			diffuse += lc * trans_col * back * trans * mix(0.5, 1.0, atten);
		}
	}
	// soft toon highlight
	if (ld_spec_strength > 0.0) {
		vec3 H = normalize(L + V);
		float ndh = clamp(dot(N, H), 0.0, 1.0);
		float s = smoothstep(1.0 - ld_spec_size * 0.25, 1.0 - ld_spec_size * 0.2, ndh);
		specular += lc * s * ld_spec_strength * atten;
	}
}
