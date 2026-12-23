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
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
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
uniform float reflect_amount : hint_range(0.0, 1.0) = 0.34;   // soft mirror of the far bank and sky
uniform vec2 falls_pos = vec2(-155.0, 110.0);
uniform vec4 disturb[4];                                      // xz, strength, unused
// Rendering & Lighting (SPEC v26), set per quality preset by RenderDirector; all 0 = the v0.2.1 water exactly.
global uniform float hv_water_ssr;     // ray-march steps for the screen-space reflection (0 = the single soft tap)
global uniform float hv_caustics;      // 1 = caustics with a slight red/green/blue split ("spectral" shimmer)

varying vec3 wpos;
varying vec3 n_spec;        // perturbed normal (view space) for glints
varying float sparkle;      // twinkle mask for the sun path
varying float spec_aa;      // P76: 0 = sharp glints, 1 = pixel covers many ripples / far away -> wide, dim, stable
varying float dabs;         // elongated dab mask that breaks up the sun / moon hotspot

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
			float w = sin(d * 5.5 - t * 5.0) * exp(-d * 0.95) * smoothstep(0.15, 0.6, d) * disturb[i].z;
			n2 += normalize(dv + vec2(0.0001)) * w * 1.6;
			ring_sum += smoothstep(0.35, 1.0, sin(d * 5.5 - t * 5.0)) * exp(-d * 0.95) * smoothstep(0.2, 0.7, d) * disturb[i].z;
		}
	}
	// fade the ripple with distance so far water stays calm instead of shimmering
	float dist = length(VERTEX);
	float calm = mix(1.0, 0.45, smoothstep(40.0, 160.0, dist));
	vec3 nw = normalize(vec3(n2.x * ripple_strength * calm, 1.0, n2.y * ripple_strength * calm));
	vec3 nv = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	// P76 specular anti-aliasing: where one pixel spans a lot of normal variation (screen-space derivative of the ripple
	// normal) or the water is far, the glint lobe widens and dims and the normal relaxes toward flat, so sub-pixel
	// highlights can't pop on and off as the camera moves (Toksvig-style; stable under TAA as well).
	vec3 dn = fwidth(nw);
	float nvar = clamp(dot(dn, dn) * 6.0, 0.0, 1.0);
	spec_aa = clamp(nvar + smoothstep(18.0, 90.0, dist) * 0.55, 0.0, 0.92);
	n_spec = normalize(mix(nv, up_v, spec_aa * 0.75));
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
	vec3 bed = textureLod(screen_tex, ruv, 0.0).rgb;

	// ---- depth colour: clear turquoise shallows to deep blue
	float d_pos = max(depth, 0.0);
	float absorb = 1.0 - exp(-d_pos * 1.35 / clarity);
	vec3 water_col = mix(shallow_color, mid_color, smoothstep(0.1, 1.0, d_pos));
	water_col = mix(water_col, deep_color, smoothstep(1.1, 2.8, d_pos));
	// soft painted value drift so big areas are never one flat fill
	float drift = texture(pattern_tex, p * 0.006 + vec2(t * 0.002, 0.0)).r;
	water_col *= 0.94 + drift * 0.12;

	// ---- caustic web on the bed in the shallows (two cell layers sliding past each other)
	float c1 = texture(pattern_tex, p * 0.16 + vec2(t * 0.014, t * 0.010)).r;
	float c2 = texture(pattern_tex, p * 0.21 + vec2(-t * 0.011, t * 0.013) + 0.37).r;
	float caus_band = smoothstep(0.06, 0.35, d_pos) * (1.0 - smoothstep(0.5, 1.6, d_pos));
	float caus = (1.0 - smoothstep(0.0, 0.30, min(c1, c2))) * caus_band;
	vec3 caus_rgb = vec3(0.9, 1.0, 0.85) * caus;
	if (hv_caustics > 0.5) {
		// projected onto the bed through the refracted view (ruv), with a small per-channel offset: dispersion fringes
		vec2 dsp = nw.xz * 0.02 + vec2(0.04, 0.0);
		float cr = 1.0 - smoothstep(0.0, 0.30, min(texture(pattern_tex, (p + dsp) * 0.16 + vec2(t * 0.014, t * 0.010)).r, texture(pattern_tex, (p + dsp) * 0.21 + vec2(-t * 0.011, t * 0.013) + 0.37).r));
		float cb = 1.0 - smoothstep(0.0, 0.30, min(texture(pattern_tex, (p - dsp) * 0.16 + vec2(t * 0.014, t * 0.010)).r, texture(pattern_tex, (p - dsp) * 0.21 + vec2(-t * 0.011, t * 0.013) + 0.37).r));
		caus_rgb = vec3(cr * 0.95, caus / max(caus_band, 0.001), cb * 0.9) * caus_band;
	}
	bed += bed * caus_rgb * caustic_amount * (1.0 - night * 0.8);
	// wet, darker bed right at the waterline
	bed *= mix(0.80, 1.0, smoothstep(0.0, 0.22, d_pos));
	// the bed takes the water tint as it gets deeper
	bed *= mix(vec3(1.0), shallow_color * 1.25, clamp(absorb * 1.4, 0.0, 1.0));

	// ---- foam
	float lace = (textureLod(pattern_tex, p * 0.13 + vec2(t * 0.012, -t * 0.009), 1.5).r + textureLod(pattern_tex, p.yx * 0.29 - vec2(t * 0.016, t * 0.011), 1.5).r) * 0.5;   // soft cloudy breakup
	float soft = texture(pattern_tex, p * 0.07 - vec2(t * 0.008, t * 0.005)).r;
	// shoreline: a soft band at the waterline + a slow lapping line that drifts in and fades
	float shore_w = 0.34 + soft * 0.22;
	float shore = 1.0 - smoothstep(shore_w * 0.25, shore_w, depth);
	float lap_ph = fract(t * 0.09 + soft * 0.6);
	float lap_d = mix(0.75, 0.2, lap_ph);
	float lap = smoothstep(0.16, 0.0, abs(depth - lap_d)) * sin(lap_ph * 3.14159) * 0.55;
	lap *= smoothstep(0.15, 0.5, lace);
	float lap2_ph = fract(t * 0.065 + soft * 0.6 + 0.45);
	float lap2 = smoothstep(0.22, 0.0, abs(depth - mix(1.15, 0.45, lap2_ph))) * sin(lap2_ph * 3.14159) * 0.28 * smoothstep(0.2, 0.55, lace);
	float foam = shore * (0.7 + 0.3 * smoothstep(0.15, 0.5, lace)) + lap + lap2;
	// river: long soft streaks carried downstream
	if (fl > 0.02) {
		float ph0 = fract(t * 0.16);
		float ph1 = fract(t * 0.16 + 0.5);
		vec2 sp = vec2(p.x * 0.035, p.y * 0.30);
		float sa = texture(pattern_tex, sp - flow * vec2(0.035, 0.30) * ph0 * 9.0).r;
		float sb = texture(pattern_tex, sp - flow * vec2(0.035, 0.30) * ph1 * 9.0 + vec2(0.53, 0.21)).r;
		float st = mix(sa, sb, abs(1.0 - 2.0 * ph0));
		float vary = textureLod(pattern_tex, p * 0.021 + vec2(t * 0.004, 0.0), 2.0).r;
		foam += smoothstep(0.22 + vary * 0.2, 0.70, st) * fl * 0.42 * smoothstep(0.35, 1.0, d_pos) * smoothstep(0.1, 0.5, vary + soft * 0.5);
	}
	// waterfall plunge: churned foam at the foot, fading out in rings
	float fd = length((p - falls_pos) * vec2(1.0, 0.62));
	if (fd < 16.0) {
		float cloud = textureLod(pattern_tex, p * 0.05 + vec2(t * 0.02, -t * 0.012), 3.0).r;      // big soft blobs
		float churn = (1.0 - smoothstep(0.8, 5.2, fd + cloud * 2.0)) * 0.95;
		float rings = smoothstep(0.1, 1.0, sin(fd * 1.7 - t * 1.6 + cloud * 3.0)) * (1.0 - smoothstep(3.0, 14.0, fd)) * 0.34 * smoothstep(0.1, 0.6, cloud + lace * 0.4);
		foam += churn + rings;
	}
	foam += obj_foam * (0.55 + 0.45 * smoothstep(0.15, 0.5, lace));
	foam += ring_sum * 0.6;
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
	float tw = textureLod(pattern_tex, p * 0.17 + vec2(t * 0.020, t * 0.014), 1.0).r * textureLod(pattern_tex, p.yx * 0.13 - vec2(t * 0.017, -t * 0.011), 1.0).r;
	sparkle = smoothstep(0.42, 0.62, tw) * (1.0 - foam);
	// elongated soft dabs (stretched across the view direction like real glitter paths), about a third coverage
	vec2 vdir = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xz + vec2(0.0001));
	vec2 dp = vec2(dot(p, vdir) * 0.20, dot(p, vec2(-vdir.y, vdir.x)) * 0.052);
	float da = textureLod(pattern_tex, dp + vec2(t * 0.012, t * 0.005), 1.5).r;
	float db = textureLod(pattern_tex, dp * 1.6 - vec2(t * 0.009, -t * 0.006) + 0.31, 1.5).r;
	dabs = smoothstep(0.40, 0.78, da * 0.6 + db * 0.4 + 0.10) * (1.0 - foam);
	// soft mirror of the far bank and sky: one blurred screen read along the reflected ray
	if (reflect_amount > 0.001) {
		vec3 n_r = normalize(mix(up_v, nv, 0.30));
		vec3 rv = reflect(-VIEW, n_r);
		vec3 pv = VERTEX + rv * clamp(dist * 0.9 + 10.0, 14.0, 120.0);
		vec4 pc = PROJECTION_MATRIX * vec4(pv, 1.0);
		vec2 uvr = pc.xy / max(pc.w, 0.0001) * 0.5 + 0.5;
		float rmask = step(0.0, pc.w) * smoothstep(0.0, 0.10, uvr.x) * smoothstep(1.0, 0.90, uvr.x) * smoothstep(1.0, 0.94, uvr.y) * smoothstep(0.0, 0.06, uvr.y);
		uvr = clamp(uvr, vec2(0.002), vec2(0.998));
		if (use_depth) {
			float zq = texture(depth_tex, uvr).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
			vec4 vq = INV_PROJECTION_MATRIX * vec4(vec3(uvr, zq) * 2.0 - 1.0, 1.0);
			float is_sky = step(0.99999, zq);
#else
			vec4 vq = INV_PROJECTION_MATRIX * vec4(uvr * 2.0 - 1.0, zq, 1.0);
			float is_sky = step(zq, 0.000001);
#endif
			vq.xyz /= (abs(vq.w) < 0.000001 ? 0.000001 : vq.w);
			float qy = (INV_VIEW_MATRIX * vec4(vq.xyz, 1.0)).y;
			// only things standing above the water are mirrored (never the lake bed)
			rmask *= max(is_sky, smoothstep(0.05, 0.9, qy - wpos.y));
		}
		vec3 refl = textureLod(screen_tex, uvr, 2.6).rgb;
		if (hv_water_ssr > 0.5 && use_depth) {
			// screen-space reflection: march the reflected ray through the depth buffer, refine the hit, and read a
			// sharper mip there; the soft single tap above stays as the fallback (sky, off-screen, missed rays)
			vec3 rp = VERTEX;
			float stride = clamp(dist * 0.05, 0.35, 5.0);
			vec2 huv = vec2(-1.0);
			float hit_t = 0.0;
			for (int i = 0; i < 24; i++) {
				if (float(i) >= hv_water_ssr) break;
				vec3 prev = rp;
				rp += rv * stride;
				stride *= 1.22;
				vec4 hc = PROJECTION_MATRIX * vec4(rp, 1.0);
				if (hc.w <= 0.0) break;
				vec2 suv2 = hc.xy / hc.w * 0.5 + 0.5;
				if (suv2.x < 0.0 || suv2.x > 1.0 || suv2.y < 0.0 || suv2.y > 1.0) break;
				float zs = texture(depth_tex, suv2).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
				vec4 vs = INV_PROJECTION_MATRIX * vec4(vec3(suv2, zs) * 2.0 - 1.0, 1.0);
#else
				vec4 vs = INV_PROJECTION_MATRIX * vec4(suv2 * 2.0 - 1.0, zs, 1.0);
#endif
				float sz = vs.z / vs.w;
				if (rp.z < sz && rp.z > sz - stride * 2.5) {
					// binary refine between the last two samples
					vec3 a = prev;
					vec3 b = rp;
					for (int j = 0; j < 4; j++) {
						vec3 m = (a + b) * 0.5;
						vec4 mc = PROJECTION_MATRIX * vec4(m, 1.0);
						vec2 muv = mc.xy / mc.w * 0.5 + 0.5;
						float zm = texture(depth_tex, muv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
						vec4 vm = INV_PROJECTION_MATRIX * vec4(vec3(muv, zm) * 2.0 - 1.0, 1.0);
#else
						vec4 vm = INV_PROJECTION_MATRIX * vec4(muv * 2.0 - 1.0, zm, 1.0);
#endif
						if (m.z < vm.z / vm.w) { b = m; } else { a = m; }
					}
					vec4 bc = PROJECTION_MATRIX * vec4(b, 1.0);
					huv = bc.xy / bc.w * 0.5 + 0.5;
					hit_t = float(i) / max(hv_water_ssr, 1.0);
					break;
				}
			}
			if (huv.x >= 0.0) {
				float edge = smoothstep(0.0, 0.08, huv.x) * smoothstep(1.0, 0.92, huv.x) * smoothstep(0.0, 0.08, huv.y) * smoothstep(1.0, 0.92, huv.y);
				float k = edge * (1.0 - hit_t * hit_t);
				refl = mix(refl, textureLod(screen_tex, clamp(huv, vec2(0.002), vec2(0.998)), 1.2).rgb, k);
				rmask = max(rmask, k * 0.9);
			}
		}
		emi = mix(emi, refl, rmask * reflect_amount * (0.35 + 0.65 * fres) * (1.0 - foam));
	}
	// two or three slow broad lighter bands drifting across open water
	float band = textureLod(pattern_tex, vec2(p.x * 0.006, p.y * 0.019) + vec2(t * 0.0025, t * 0.001), 2.0).r;
	emi += sky_tint * 0.07 * smoothstep(0.30, 0.65, band) * smoothstep(0.5, 1.4, d_pos) * (1.0 - foam);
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
	float hot = smoothstep(0.975 - 0.06 * spec_aa, 0.9985 - 0.02 * spec_aa, nh) * (1.0 - 0.8 * spec_aa);   // feathered, AA-widened
	float path = pow(nh, mix(30.0, 12.0, spec_aa)) * (1.0 - 0.5 * spec_aa);
	float glow = pow(nh, 9.0);                             // wide faint sheen along the light path
	// at night LIGHT is the moon: a pale broken path instead of a flat navy sheet
	float moon = night * 4.5;
	float spec = hot * dabs * 0.55 + path * (0.05 + dabs * 0.22) + path * sparkle * 1.3 * (1.0 - spec_aa) + glow * 0.02;
	spec += moon * (path * dabs * 0.9 + glow * (0.05 + dabs * 0.14) + glow * sparkle * 0.5);
	spec = min(spec, 1.6);                                 // clamped: no single pixel can flare and strobe under TAA
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * spec * glint_amount * (1.0 - ROUGHNESS) / PI;
}
