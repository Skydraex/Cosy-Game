shader_type spatial;
// Hearthvale housing: vertex-coloured storybook shading + per-instance tints + dither cut-away.
// UV.x of the kit meshes is a paint mask: 0 fixed colour, 0.5 plaster tint, 1 roof tint.
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

instance uniform vec4 roof_tint = vec4(0.09, 0.37, 0.36, 1.0);   // linear
instance uniform vec4 plaster_tint = vec4(1.0, 0.94, 0.8, 1.0);  // linear
instance uniform float fade = 0.0;                                // 0 solid .. 1 cut away
instance uniform float cut_y = -1000.0;                           // world height kept below the cut

uniform bool is_glass = false;
uniform float night = 0.0;                                        // 0 day .. 1 night (window glow)
uniform vec3 glow_color : source_color = vec3(1.0, 0.72, 0.38);
uniform float rim_strength = 0.18;

varying vec3 wpos;

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int idx = i.x + i.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (fade > 0.001 && wpos.y > cut_y) {
		// soften the cut edge a little: fragments just above the cut fade less
		float f = fade * smoothstep(0.0, 0.35, wpos.y - cut_y);
		if (f >= 0.999 || bayer4(FRAGCOORD.xy) < f) {
			discard;
		}
	}
	float m = UV.x;
	vec3 tint = mix(vec3(1.0), plaster_tint.rgb, clamp(m * 2.0, 0.0, 1.0));
	tint = mix(tint, roof_tint.rgb, clamp(m * 2.0 - 1.0, 0.0, 1.0));
	vec3 c = COLOR.rgb * tint;
	// soft painted variation so large surfaces never look flat
	float n = vnoise(wpos * 1.7) * 0.6 + vnoise(wpos * 5.3) * 0.4;
	c *= 0.94 + 0.12 * n;
	if (is_glass) {
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		vec3 day = c * 0.55 + vec3(0.25, 0.3, 0.35) * fres;
		ALBEDO = mix(day, c * 0.2, night);
		EMISSION = glow_color * night * (1.6 + 0.25 * sin(TIME * 2.3 + wpos.x * 1.3 + wpos.z));
		ROUGHNESS = 0.12;
		SPECULAR = 0.6;
	} else {
		ALBEDO = c;
		ROUGHNESS = 0.86;
		SPECULAR = 0.22;
		RIM = rim_strength;
		RIM_TINT = 0.6;
	}
}
