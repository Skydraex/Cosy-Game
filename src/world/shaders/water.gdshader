shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, ambient_light_disabled;
// Hearthvale lake / river / pond water (Water specialist, v2).
// Everything is evaluated per pixel from textures, so the surface mesh can never show:
//  - water_map (world space, 1 m texels, bicubic): R = depth over the bed in metres, GB = river flow
//  - ripple_normal: seamless normal map, two slow scrolling layers (+ flow-mapped layers on the river)
//  - pattern_tex: seamless cell pattern for caustics and foam lace
//  - screen + depth textures: clear shallows with gentle refraction, foam around posts and rocks
// Works on Forward+, Mobile and Compatibility (set use_depth = false to drop the depth-buffer extras).

uniform sampler2D water_map : filter_linear, repeat_disable;
uniform vec2 map_origin = vec2(-224.5, -224.5);
uniform float map_size = 449.0;
uniform float map_texel = 0.0022272;
uniform sampler2D ripple_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D pattern_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform bool use_depth = true;

uniform vec3 shallow_color : source_color = vec3(0.424, 0.816, 0.773);   // #6CD0C5
uniform vec3 mid_color : source_color = vec3(0.180, 0.608, 0.667);       // #2E9BAA
uniform vec3 deep_color : source_color = vec3(0.110, 0.369, 0.494);      // #1C5E7E
uniform vec3 foam_color : source_color = vec3(0.918, 0.969, 0.949);      // #EAF7F2
uniform vec3 sky_tint : source_color = vec3(0.70, 0.85, 0.98);
uniform float night = 0.0;
uniform float rain = 0.0;
uniform float clarity : hint_range(0.2, 3.0) = 1.0;          // higher = see the bed deeper
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.32;
uniform float refraction : hint_range(0.0, 0.05) = 0.014;
uniform float foam_amount : hint_range(0.0, 1.5) = 1.0;
uniform float caustic_amount : hint_range(0.0, 1.0) = 0.7;
uniform float glint_amount : hint_range(0.0, 3.0) = 1.0;
uniform vec2 falls_pos = vec2(-155.0, 110.0);
uniform vec4 disturb[4];                                      // xz, strength, unused

varying vec3 wpos;
varying vec3 n_spec;        // perturbed normal (view space) for glints
varying float sparkle;      // twinkle mask for the sun path

vec4 cubic(float v) {
	vec4 n = vec4(1.0, 2.0, 3.0, 4.0) - v;
	vec4 s = n * n * n;
	float x = s.x;
	float y = s.y - 4.0 * s.x;
	float z = s.z - 4.0 * s.y + 6.0 * s.x;
	float w = 6.0 - x - y - z;
	return vec4(x, y, z, w) * (1.0 / 6.0);
}

// Smooth (B-spline) read of the water map: 4 bilinear taps, no texel edges ever show in depth contours.
vec4 map_smooth(vec2 uv) {
	vec2 tc = uv / map_texel - 0.5;
	vec2 f = fract(tc);
	tc -= f;
	vec4 xc = cubic(f.x);
	vec4 yc = cubic(f.y);
	vec4 c = tc.xxyy + vec2(-0.5, 1.5).xyxy;
	vec4 s = vec4(xc.xz + xc.yw, yc.xz + yc.yw);
	vec4 o = c + vec4(xc.yw, yc.yw) / s;
	o *= map_texel;
	vec4 s0 = texture(water_map, o.xz);
	vec4 s1 = texture(water_map, o.yz);
	vec4 s2 = texture(water_map, o.xw);
	vec4 s3 = texture(water_map, o.yw);
	float sx = s.x / (s.x + s.y);
	float sy = s.z / (s.z + s.w);
	return mix(mix(s3, s2, sx), mix(s1, s0, sx), sy);
}

vec2 nrm(vec2 uv) {
	return texture(ripple_normal, uv).xy * 2.0 - 1.0;
}

float hash21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

// Rain: one soft expanding ring per 1.6 m cell (rings stay inside their cell, so no grid can show).
float rain_rings(vec2 p, float t) {
	float acc = 0.0;
	for (int k = 0; k < 2; k++) {
		vec2 q = p / 1.6 + float(k) * vec2(17.3, 9.1);
		vec2 cell = floor(q);
		float h = hash21(cell + float(k) * 3.7);
		vec2 c = vec2(hash21(cell + 1.3), hash21(cell + 7.9)) * 0.5 + 0.25;
		float ph = fract(t * 0.8 + h);
		float d = length(fract(q) - c);
		float r = ph * 0.24;
		acc += smoothstep(0.035, 0.0, abs(d - r)) * (1.0 - ph) * step(d, 0.25);
	}
	return acc;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float t = TIME;
	vec4 wm = map_smooth((p - map_origin) / map_size);
	float depth = wm.r;
	vec2 flow = wm.gb;
	float fl = clamp(length(flow), 0.0, 1.0);

	// ---- ripples: two broad, slow layers; the river adds flow-mapped layers that travel downstream
	vec2 n2 = nrm(p * 0.085 + vec2(t * 0.011, t * 0.007)) + nrm(p.yx * 0.037 + vec2(-t * 0.006, t * 0.009)) * 1.2;
	if (fl > 0.02) {
		float ph0 = fract(t * 0.22);
		float ph1 = fract(t * 0.22 + 0.5);
		vec2 na = nrm(p * 0.11 - flow * ph0 * 3.2);
		vec2 nb = nrm(p * 0.11 - flow * ph1 * 3.2 + vec2(0.37, 0.61));
		n2 = mix(n2, mix(na, nb, abs(1.0 - 2.0 * ph0)) * 1.7, fl * 0.75);
	}
	// swimmer / wader rings
	float ring_sum = 0.0;
	for (int i = 0; i < 4; i++) {
		if (disturb[i].z > 0.001) {
			vec2 dv = p - disturb[i].xy;
			float d = length(dv);
			float w = sin(d * 5.5 - t * 5.0) * exp(-d * 0.75) * smoothstep(0.15, 0.6, d) * disturb[i].z;
			n2 += normalize(dv + vec2(0.0001)) * w * 1.6;
			ring_sum += max(w, 0.0);
		}
	}
	// fade the ripple with distance so far water stays calm instead of shimmering
	float dist = length(VERTEX);
	float calm = mix(1.0, 0.45, smoothstep(40.0, 160.0, dist));
	vec3 nw = normalize(vec3(n2.x * ripple_strength * calm, 1.0, n2.y * ripple_strength * calm));
	vec3 nv = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	n_spec = nv;
	NORMAL = up_v;                               // flat diffuse: the painted colour stays calm

	// ---- what is under the surface (screen texture), bent a little by the ripples
	vec2 suv = SCREEN_UV;
	float edge_soft = smoothstep(0.0, 0.5, depth);
	vec2 ruv = suv + nw.xz * refraction * edge_soft * (12.0 / (6.0 + dist));
	float obj_foam = 0.0;
	if (use_depth) {
		float zr = texture(depth_tex, ruv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec4 vr = INV_PROJECTION_MATRIX * vec4(vec3(ruv, zr) * 2.0 - 1.0, 1.0);
#else
		vec4 vr = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, zr, 1.0);
#endif
		vr.xyz /= vr.w;
		if (-vr.z < -VERTEX.z) {
			ruv = suv;                           // never smear something standing in front of the water
		}
		float z0 = texture(depth_tex, suv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec4 v0 = INV_PROJECTION_MATRIX * vec4(vec3(suv, z0) * 2.0 - 1.0, 1.0);
#else
		vec4 v0 = INV_PROJECTION_MATRIX * vec4(suv * 2.0 - 1.0, z0, 1.0);
#endif
		v0.xyz /= v0.w;
		float scene_y = (INV_VIEW_MATRIX * vec4(v0.xyz, 1.0)).y;
		float below = wpos.y - scene_y;         // metres of water above whatever is seen here
		// foam where something pokes through deeper water (posts, rocks, reeds, a wading player)
		obj_foam = (1.0 - smoothstep(0.03, 0.22, below)) * smoothstep(0.3, 0.6, depth) * step(0.0, below);
	}
	ruv = clamp(ruv, vec2(0.002), vec2(0.998));
	vec3 bed = texture(screen_tex, ruv).rgb;

	// ---- depth colour: clear turquoise shallows to deep blue
	float d_pos = max(depth, 0.0);
	float absorb = 1.0 - exp(-d_pos * 1.35 / clarity);
	vec3 water_col = mix(shallow_color, mid_color, smoothstep(0.1, 1.0, d_pos));
	water_col = mix(water_col, deep_color, smoothstep(0.8, 2.2, d_pos));
	// soft painted value drift so big areas are never one flat fill
	float drift = texture(pattern_tex, p * 0.006 + vec2(t * 0.002, 0.0)).r;
	water_col *= 0.94 + drift * 0.12;

	// ---- caustic web on the bed in the shallows (two cell layers sliding past each other)
	float c1 = texture(pattern_tex, p * 0.16 + vec2(t * 0.014, t * 0.010)).r;
	float c2 = texture(pattern_tex, p * 0.21 + vec2(-t * 0.011, t * 0.013) + 0.37).r;
	float caus = (1.0 - smoothstep(0.0, 0.30, min(c1, c2))) * smoothstep(0.06, 0.35, d_pos) * (1.0 - smoothstep(0.5, 1.6, d_pos));
	bed += bed * vec3(0.9, 1.0, 0.85) * caus * caustic_amount * (1.0 - night * 0.8);
	// the bed takes the water tint as it gets deeper
	bed *= mix(vec3(1.0), shallow_color * 1.25, clamp(absorb * 1.4, 0.0, 1.0));

	// ---- foam
	float lace = (textureLod(pattern_tex, p * 0.13 + vec2(t * 0.012, -t * 0.009), 1.5).r + textureLod(pattern_tex, p.yx * 0.29 - vec2(t * 0.016, t * 0.011), 1.5).r) * 0.5;   // soft cloudy breakup
	float soft = texture(pattern_tex, p * 0.07 - vec2(t * 0.008, t * 0.005)).r;
	// shoreline: a soft band at the waterline + a slow lapping line that drifts in and fades
	float shore_w = 0.20 + soft * 0.16;
	float shore = 1.0 - smoothstep(shore_w * 0.25, shore_w, depth);
	float lap_ph = fract(t * 0.09 + soft * 0.6);
	float lap_d = mix(0.75, 0.2, lap_ph);
	float lap = smoothstep(0.16, 0.0, abs(depth - lap_d)) * sin(lap_ph * 3.14159) * 0.55;
	lap *= smoothstep(0.15, 0.5, lace);
	float foam = shore * (0.7 + 0.3 * smoothstep(0.15, 0.5, lace)) + lap;
	// river: long soft streaks carried downstream
	if (fl > 0.02) {
		float ph0 = fract(t * 0.16);
		float ph1 = fract(t * 0.16 + 0.5);
		vec2 sp = vec2(p.x * 0.035, p.y * 0.30);
		float sa = texture(pattern_tex, sp - flow * vec2(0.035, 0.30) * ph0 * 9.0).r;
		float sb = texture(pattern_tex, sp - flow * vec2(0.035, 0.30) * ph1 * 9.0 + vec2(0.53, 0.21)).r;
		float st = mix(sa, sb, abs(1.0 - 2.0 * ph0));
		foam += smoothstep(0.26, 0.62, st) * fl * 0.40 * smoothstep(0.15, 0.6, d_pos) * (0.4 + 0.6 * soft);
	}
	// waterfall plunge: churned foam at the foot, fading out in rings
	float fd = length((p - falls_pos) * vec2(1.0, 0.62));
	if (fd < 14.0) {
		float cloud = textureLod(pattern_tex, p * 0.05 + vec2(t * 0.02, -t * 0.012), 3.0).r;      // big soft blobs
		float churn = (1.0 - smoothstep(0.8, 5.2, fd + cloud * 2.0)) * 0.95;
		float rings = smoothstep(0.1, 1.0, sin(fd * 1.7 - t * 1.6 + cloud * 3.0)) * (1.0 - smoothstep(3.0, 10.0, fd)) * 0.26 * smoothstep(0.1, 0.6, cloud + lace * 0.4);
		foam += churn + rings;
	}
	foam += obj_foam * (0.55 + 0.45 * smoothstep(0.15, 0.5, lace));
	foam += ring_sum * 0.35;
	if (rain > 0.01) {
		foam += rain_rings(p, t) * rain * 0.5 * smoothstep(0.0, 0.2, d_pos);
	}
	foam = clamp(foam * foam_amount, 0.0, 1.0);

	// ---- sky reflection (cheap: the sky's own horizon colour, stronger at grazing angles)
	float ndv = clamp(dot(nv, VIEW), 0.0, 1.0);
	float fres = 0.03 + 0.97 * pow(1.0 - ndv, 4.5);
	vec3 sky_ref = mix(sky_tint, sky_tint * (mid_color + 0.35) * 1.15, 0.45);

	// ---- compose. ALBEDO is lit by the sun (and takes shadows from the pier, trees...), the bed arrives pre-lit.
	float see = (1.0 - absorb) * (1.0 - foam);
	vec3 lit_col = mix(water_col, foam_color, foam);
	ALBEDO = lit_col * (1.0 - see);
	// ambient: sky light on the water body, never black at night
	vec3 amb = sky_tint * 0.42 + vec3(0.02, 0.035, 0.07) * night;
	vec3 emi = bed * see + lit_col * (1.0 - see) * amb;
	emi = mix(emi, sky_ref, fres * (1.0 - foam) * 0.46);
	// twinkles: small soft dabs that come and go, only lit along the sun path (see light())
	float tw = texture(pattern_tex, p * 0.55 + vec2(t * 0.03, t * 0.021)).r * texture(pattern_tex, p.yx * 0.41 - vec2(t * 0.026, -t * 0.017)).r;
	sparkle = smoothstep(0.30, 0.55, tw) * (1.0 - foam);
	EMISSION = emi;
	ROUGHNESS = mix(0.08, 0.9, foam);
	SPECULAR = 0.5;
	METALLIC = 0.0;
	// melt into the bank: no hard line where the plane meets the sand
	ALPHA = smoothstep(-0.03, 0.05, depth);
}

void light() {
	// soft wrapped sun on the body colour
	float ndl = clamp(dot(NORMAL, LIGHT) * 0.75 + 0.25, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * ndl * 0.55 / PI;
	// painterly glints: a tight highlight broken up by the ripple normal, only along the sun (or moon) path
	vec3 h = normalize(VIEW + LIGHT);
	float nh = clamp(dot(n_spec, h), 0.0, 1.0);
	float g = smoothstep(0.994, 0.9992, nh);
	float path = pow(nh, 36.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * (g * 0.8 + path * 0.10 + path * sparkle * 1.6) * glint_amount * (1.0 - ROUGHNESS) / PI;
}
