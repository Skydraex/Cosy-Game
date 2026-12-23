// Hearthvale face-space makeup layers (owned by facecustom; see README.md).
// Face space p: x = head-local x (+ = character's left), y = height above the eye line, both normalised so the eye centres sit at
// x = ±eye_x (0.0465 = eye/face kit "soft" build). Written into UV2 of every head-region mesh at load by FaceStyle.
// Order (FACE_BRIEF §5): lid tint -> freckles -> blush -> eyeshadow -> liner wing -> beauty mark -> face paint. All soft-edged.
uniform float eye_x = 0.0465;
uniform float eye_r = 0.03;           // eyeball radius (face units)
uniform float lid_y = 0.33;           // upper lash line above the eye centre (eye radii)
uniform float low_y = -0.36;          // lower lid
uniform float open_w = 0.66;          // half opening width (eye radii)
uniform float open_dx = 0.0;          // opening centre offset outward (eye radii)
uniform float lid_tilt = 0.05;        // outer corner higher by this much (eye radii)
uniform vec4 lid_tint_col : source_color = vec4(0.79, 0.54, 0.56, 1.0);
uniform float lid_tint_amt = 0.07;
uniform float nose_rosy = 0.12;
uniform vec2 nose_tip = vec2(0.0, -0.046);
uniform vec4 blush_col : source_color = vec4(0.91, 0.54, 0.54, 1.0);
uniform float blush_amt = 0.28;
uniform float blush_glow = 0.0;         // deep tones: blush warms and lifts the skin instead of laying an ashy film
uniform float blush_mult = 0.45;        // 1 = blush multiplies the skin (light tones), 0 = lays its own colour (deep tones)
uniform float lip_paint = 0.0;          // 1 = lips are painted in face space with a clean analytic edge (heads without kit Lips)
uniform vec2 blush_drop = vec2(0.0);   // shifts the cheek blush out/down (heads with very large eyes)
uniform int blush_style = 1;          // 0 none 1 apples 2 draped 3 sun-kissed 4 soft low
uniform vec4 shadow_col : source_color = vec4(0.79, 0.54, 0.56, 1.0);
uniform vec4 shadow_col2 : source_color = vec4(0.94, 0.80, 0.66, 1.0);
uniform float shadow_amt = 0.5;
uniform int shadow_style = 0;         // 0 none 1 soft wash 2 smoky 3 cut crease 4 halo 5 outer-V 6 lower smudge 7 gradient
uniform float shimmer = 0.0;
uniform vec4 liner_col : source_color = vec4(0.17, 0.11, 0.11, 1.0);
uniform int liner_style = 2;          // 0 none 1 tightline 2 classic 3 soft wing 4 cat 5 puppy
uniform float liner_thick = 0.5;
uniform float liner_line = 1.0;       // 0 = a liner strip mesh draws the lash line (eye/face kit); skin paints only the wing
uniform vec4 freck_col : source_color = vec4(0.62, 0.38, 0.27, 1.0);
uniform float freck_amt = 0.0;
uniform int freck_style = 0;          // 0 none 1 nose 2 cheeks 3 full 4 sparse
uniform vec2 mark_pos = vec2(0.0, 0.0);
uniform float mark_on = 0.0;
uniform vec4 paint_col : source_color = vec4(0.95, 0.65, 0.75, 1.0);
uniform int paint_style = 0;          // 0 none 1 hearts 2 stars 3 whiskers 4 flower 5 sparkle 6 freckle-stars
uniform float paint_amt = 0.85;
// brows painted in face space (heads without kit brow strips): one brow, mirrored
uniform float brow_on = 0.0;
uniform vec2 brow_c = vec2(0.047, 0.045);   // centre of one brow (|x|, y)
uniform vec2 brow_size = vec2(0.027, 0.014); // half length, strip height
uniform float brow_tilt = 0.0;               // tail rises by this (strip heights)
uniform int brow_shape_i = 0;
uniform float brow_thick = 0.5;
uniform float brow_opacity = 0.9;
uniform vec4 brow_col : source_color = vec4(0.30, 0.18, 0.11, 1.0);
// lashes painted in face space (heads without kit lash cards)
uniform float lash_on = 0.0;
uniform vec4 lash_col : source_color = vec4(0.11, 0.07, 0.07, 1.0);
uniform vec4 lash_a = vec4(22.0, 0.45, 0.62, 0.82);   // density, length inner / mid / outer
uniform vec4 lash_b = vec4(0.10, 0.15, 0.38, 0.30);   // tilt, curl, strand width, jitter
uniform float lash_lower = 0.35;
uniform float lash_len = 0.40;                         // longest lash (eye radii)
// lips (mouth-local q: x / mouth_w, y / mouth_w)
uniform vec2 mouth_c = vec2(0.0, -0.084);
uniform float mouth_w = 0.03;
uniform vec4 lip_natural : source_color = vec4(0.82, 0.48, 0.47, 1.0);
uniform vec4 lip_col : source_color = vec4(0.82, 0.38, 0.45, 1.0);
uniform float lip_amt = 0.0;
uniform float lip_gloss = 0.35;
uniform int lip_style = 0;            // 0 full 1 blotted 2 ombre 3 lined
// facial hair shadow (Face Artist, SPEC v25; FACE_BRIEF §5 facial hair "stubble"): 0 none 1 light stubble 2 beard shadow 3 full stubble
uniform int stubble_style = 0;
uniform float stubble_amt = 0.6;
uniform vec4 stubble_col : source_color = vec4(0.22, 0.15, 0.11, 1.0);
// soft painted age cues (elder masculine default): gentle smile lines, faint crow's feet, soft under-eye; never modelled creases
uniform float age_lines = 0.0;

#include "res://assets/custom/characters/v2/kits/facestyle/face_brow_shape.gdshaderinc"

float mk_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float mk_gauss(vec2 p, vec2 c, vec2 r, float ang) {
	vec2 d = p - c;
	float cs = cos(ang); float sn = sin(ang);
	d = vec2(cs * d.x + sn * d.y, -sn * d.x + cs * d.y) / r;
	return exp(-dot(d, d));
}
float mk_seg(vec2 p, vec2 a, vec2 b, out float t) {
	vec2 pa = p - a; vec2 ba = b - a;
	t = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-8), 0.0, 1.0);
	return length(pa - ba * t);
}
float mk_heart(vec2 p, float s) {          // 1 inside a soft heart of size s centred at p=0
	p /= s; p.y = -p.y * 1.1 + 0.35;
	p.x = abs(p.x);
	float a = atan(p.x, p.y) / PI;
	float r = length(p);
	float h = abs(a);
	float d = (13.0 * h - 22.0 * h * h + 10.0 * h * h * h) / (6.0 - 5.0 * h);
	return 1.0 - smoothstep(d - 0.12, d + 0.05, r * 1.9);
}
float mk_star(vec2 p, float s, float pts) {
	float a = atan(p.y, p.x);
	float r = length(p) / s;
	float rr = 0.55 + 0.45 * pow(abs(cos(a * pts * 0.5)), 3.0);
	return 1.0 - smoothstep(rr - 0.12, rr + 0.04, r);
}
void mk_over(inout vec3 col, vec3 c, float a) { col = mix(col, c, clamp(a, 0.0, 1.0)); }
float mk_h1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
// tapered curling lash strands. u01 along the lid (0 inner, 1 outer), v 0 root .. 1 longest tip
// chunky tapered lash clumps, dense at the root. u01 along the lid (0 inner, 1 outer), v 0 root .. 1 longest tip
float mk_strands(float u01, float v, float lenscale) {
	float L = (u01 < 0.5 ? mix(lash_a.y, lash_a.z, u01 / 0.5) : mix(lash_a.z, lash_a.w, clamp((u01 - 0.5) / 0.5, 0.0, 1.0))) * lenscale;
	float off = (lash_b.x * v + lash_b.y * v * v) * mix(0.3, 1.6, u01);      // clumps sweep outward as they rise
	float s = (u01 - off) * lash_a.x;
	float aa = fwidth(s) + 0.02;
	float id = floor(s);
	float f = fract(s) - 0.5 + (mk_h1(id) - 0.5) * lash_b.w * 0.25;
	float len = L * mix(1.0 - lash_b.w * 0.35, 1.0, mk_h1(id + 3.0));
	float t = clamp(v / max(len, 1e-3), 0.0, 1.2);
	float w = mix(0.44, 0.54, lash_b.z) * pow(max(1.0 - t, 0.0), 0.75);      // wide base (clumps touch), chunky wedge, sharp tip
	float clump = (1.0 - smoothstep(w - aa, w + aa, abs(f))) * step(t, 1.0);
	float root = 1.0 - smoothstep(0.12, 0.30, v / max(L, 1e-3));              // solid dark root band
	return max(clump, root * step(0.01, L)) * smoothstep(-0.05, 0.0, v);
}
// eye-local coordinates, in eyeball radii: q.x outward from the eye centre, q.y up
vec2 mk_eye_q(vec2 p) { return vec2((abs(p.x) - eye_x) / eye_r - open_dx, p.y / eye_r); }
float mk_upper(float u) { return lid_y * sqrt(max(1.0 - u * u, 0.0)) + lid_tilt * u; }
float mk_lower(float u) { return low_y * sqrt(max(1.0 - u * u, 0.0)) + lid_tilt * u * 0.5; }

float lip_mask(vec2 q) {
	float x = abs(q.x);
	float e = sqrt(max(1.0 - pow(x / 1.06, 2.0), 0.0));
	float yu = 0.35 * pow(e, 0.85) * (1.0 - 0.17 * exp(-pow(q.x / 0.17, 2.0))) + 0.05 * x * x;
	float yl = -0.45 * pow(e, 0.75) + 0.05 * x * x;
	float d = min(yu - q.y, q.y - yl);
	return smoothstep(0.0, 0.07, d) * step(x, 1.06);
}

void face_makeup(vec2 p, inout vec3 col, inout float shine, inout vec3 emit) {
	if (abs(p.x) > 0.2 || abs(p.y) > 0.25) return;
	vec2 q = mk_eye_q(p);
	float u = q.x / open_w;
	float dv = q.y - mk_upper(u);                       // height above the upper lash line
	float dl = mk_lower(u) - q.y;                       // depth below the lower lash line
	float hf = smoothstep(-1.25, -0.8, u) * (1.0 - smoothstep(1.05, 1.5, u));
	// default rosy lids + nose tip + ear-ish cheek warmth
	// inner end stops at the inner corner: past it the lash-line curve flattens and the band would dip under the inner lower lid
	float hfi = smoothstep(-0.95, -0.65, u) * (1.0 - smoothstep(1.05, 1.5, u));
	float lid = hfi * smoothstep(-0.05, 0.05, dv) * (1.0 - smoothstep(0.12, 0.55, dv));
	mk_over(col, col * lid_tint_col.rgb * 1.25, lid * lid_tint_amt * 2.0);
	mk_over(col, col * blush_col.rgb * 1.2, mk_gauss(p, nose_tip, vec2(0.011, 0.009), 0.0) * nose_rosy * 1.5);
	// ---- freckles
	if (freck_style > 0 && freck_amt > 0.0) {
		float reg = 0.0;
		vec2 ap = vec2(abs(p.x), p.y);
		if (freck_style == 1) reg = mk_gauss(p, vec2(0.0, -0.030), vec2(0.040, 0.015), 0.0);
		else if (freck_style == 2 || freck_style == 4) reg = max(mk_gauss(ap, vec2(0.046, -0.034), vec2(0.030, 0.019), 0.15), mk_gauss(p, vec2(0.0, -0.030), vec2(0.030, 0.012), 0.0) * 0.8);
		else reg = mk_gauss(p, vec2(0.0, -0.010), vec2(0.085, 0.060), 0.0) * (1.0 - smoothstep(0.9, 1.4, length(q * vec2(0.9, 1.2))));
		reg *= 1.0 - smoothstep(-0.4, 0.2, dv) * smoothstep(-1.3, -0.9, u) * (1.0 - smoothstep(1.1, 1.4, u)) * step(-1.0, q.y); // keep off the eyes
		float cs = freck_style == 4 ? 0.0075 : 0.0042;
		float dens = freck_style == 4 ? 0.35 : 0.62;
		float f = 0.0;
		for (int k = 0; k < 2; k++) {
			vec2 g = p / cs + vec2(float(k) * 0.37, float(k) * 0.71);
			vec2 id = floor(g) + float(k) * 31.0;
			float h = mk_hash(id);
			vec2 c = floor(g) + 0.3 + 0.4 * vec2(mk_hash(id + 3.1), mk_hash(id + 7.7));
			float r = mix(0.12, 0.24, mk_hash(id + 11.3));
			float dd = length(g - c);
			f = max(f, step(h, dens) * (1.0 - smoothstep(r * 0.45, r, dd)) * mix(0.55, 1.0, mk_hash(id + 5.5)));
		}
		mk_over(col, freck_col.rgb, f * clamp(reg * 1.3, 0.0, 1.0) * freck_amt * 0.85);
	}
	// ---- blush (centred on the cheek apple, wide feather, kept off the lower lid)
	if (blush_style > 0 && blush_amt > 0.0) {
		vec2 ap = vec2(abs(p.x), p.y) - blush_drop;
		float b = 0.0;
		if (blush_style == 1) b = mk_gauss(ap, vec2(0.049, -0.036), vec2(0.024, 0.019), 0.17);
		else if (blush_style == 2) b = mk_gauss(ap, vec2(0.062, -0.026), vec2(0.034, 0.015), 0.55);
		else if (blush_style == 3) b = max(mk_gauss(ap, vec2(0.042, -0.034), vec2(0.024, 0.015), 0.12), mk_gauss(p - vec2(0.0, blush_drop.y), vec2(0.0, -0.030), vec2(0.022, 0.008), 0.0) * 0.8);
		else b = mk_gauss(ap, vec2(0.050, -0.049), vec2(0.026, 0.016), 0.1);
		b *= 1.0 - smoothstep(-0.38, -0.05, dl) * step(q.y, 0.2) * (1.0 - smoothstep(1.0, 1.5, abs(u)));   // nothing right under the lower lid
		vec3 bt = mix(blush_col.rgb, col * blush_col.rgb * 1.35, blush_mult);
		bt = mix(bt, col * 1.12 + blush_col.rgb * 0.34, blush_glow);
		mk_over(col, bt, min(b * blush_amt, 0.32));
	}
	// ---- eyeshadow: every style has its own silhouette so they read apart at gameplay distance
	if (shadow_style > 0 && shadow_amt > 0.0) {
		float m = 0.0; float m2 = 0.0;           // m: colour 1, m2: colour 2
		float span = smoothstep(-0.95, -0.65, u) * (1.0 - smoothstep(1.10, 1.55, u));   // never under the inner corner
		float lidm = span * smoothstep(-0.10, 0.03, dv) * (1.0 - smoothstep(0.34, 0.62, dv));    // lash line -> crease
		float high = span * smoothstep(-0.10, 0.03, dv) * (1.0 - smoothstep(0.42, 0.78, dv));    // lash line -> under the brow
		float lower = smoothstep(-0.9, -0.3, u) * (1.0 - smoothstep(1.0, 1.4, u)) * smoothstep(-0.06, 0.04, dl) * (1.0 - smoothstep(0.06, 0.40, dl));
		vec3 c1 = shadow_col.rgb;
		if (shadow_style == 1) { m = lidm; }                                          // soft wash: one colour, lid only
		else if (shadow_style == 2) {                                                 // smoky: upper lid, deepening to the outer third; faint lower smudge
			float outer = high * smoothstep(-0.1, 0.9, u) * 0.85;
			m = (max(lidm * 0.8, outer) + lower * smoothstep(0.1, 0.9, u) * 0.28) * 0.62;
			vec3 warm = mix(shadow_col.rgb, vec3(0.36, 0.24, 0.30), 0.45);             // warm charcoal-plum, never grey-black
			c1 = mix(warm, warm * 0.62, (1.0 - smoothstep(0.0, 0.30, dv)) * smoothstep(-0.2, 0.8, u));
		} else if (shadow_style == 3) {                                               // cut crease: light lid + crisp dark arc in the crease
			m2 = span * smoothstep(-0.10, 0.03, dv) * (1.0 - smoothstep(0.30, 0.36, dv));
			m = span * exp(-pow((dv - 0.46 + 0.06 * u) / 0.10, 2.0)) * smoothstep(-0.9, 0.0, u);
			c1 = shadow_col.rgb * 0.75;
		} else if (shadow_style == 4) {                                               // halo: colour at both ends, bright pop in the centre
			m = lidm;
			m2 = lidm * exp(-pow(u / 0.40, 2.0));
		} else if (shadow_style == 5) {                                               // outer V: UPPER LID ONLY (AD round 70) -
			// colour on the outer third of the lid (lash line to crease) + a soft line along the crease, ending just past the corner
			float outer = smoothstep(0.20, 0.80, u) * (1.0 - smoothstep(1.08, 1.25, u));
			float lidpart = outer * smoothstep(-0.06, 0.03, dv) * (1.0 - smoothstep(0.22, 0.34, dv));
			float arm = smoothstep(0.05, 0.60, u) * (1.0 - smoothstep(1.05, 1.22, u)) * exp(-pow((dv - 0.27) / 0.06, 2.0));
			m = max(lidpart, arm * 0.85) * 0.85;
			c1 = mix(shadow_col.rgb, col, 0.12);
			c1 = mix(c1, c1 * 0.8, smoothstep(0.5, 1.0, u) * (1.0 - smoothstep(0.0, 0.25, dv)));   // deepest at the outer corner
		} else if (shadow_style == 6) { m = lower; }                                  // lower smudge only
		else if (shadow_style == 7) {                                                 // gradient: colour 1 inner -> colour 2 outer, up to the brow
			m = high * (1.0 - smoothstep(-0.5, 0.5, u));
			m2 = high * smoothstep(-0.5, 0.5, u);
		}
		m = clamp(m, 0.0, 1.0) * shadow_amt;
		m2 = clamp(m2, 0.0, 1.0) * shadow_amt;
		mk_over(col, c1, m);
		mk_over(col, shadow_col2.rgb, m2);
		float tot = max(m, m2);
		if (shimmer > 0.0) {                                                          // few soft glints on the mobile lid + inner corner only
			float zone = max(lidm, mk_gauss(vec2(u, dv), vec2(-0.95, 0.05), vec2(0.22, 0.22), 0.0)) * smoothstep(0.1, 0.4, tot + 0.2);
			vec2 g = p / 0.0062;
			vec2 id = floor(g);
			float h = mk_hash(id);
			vec2 c = fract(g) - 0.5 - (vec2(mk_hash(id + 1.3), mk_hash(id + 2.7)) - 0.5) * 0.5;
			float glint = step(0.68, h) * mk_star(c, mix(0.16, 0.28, mk_hash(id + 5.1)), 4.0);
			emit += vec3(1.0, 0.95, 0.88) * glint * zone * shimmer * 0.8;
			col = mix(col, col * 1.10 + 0.02, tot * shimmer * 0.4);
			shine = max(shine, tot * shimmer);
		}
	}
	// ---- painted liner (thin line along the lash line + wing on the skin past the outer corner)
	if (liner_style > 0) {
		float th = mix(0.6, 1.5, liner_thick);
		float w = (liner_style == 1 ? 0.03 : mix(0.035, 0.11, smoothstep(-0.4, 1.0, u))) * th;
		float a = smoothstep(-0.55, -0.35, u) * (1.0 - smoothstep(0.98, 1.06, u)) * smoothstep(-0.07, -0.02, dv) * (1.0 - smoothstep(w * 0.75, w, dv));
		a *= liner_line;
		if (liner_style >= 3) {
			vec2 p0 = vec2(open_w * 0.92, mk_upper(0.92));
			vec2 dir = liner_style == 3 ? vec2(0.36, 0.20) : (liner_style == 4 ? vec2(0.55, 0.42) : vec2(0.36, -0.18));
			float t; float dseg = mk_seg(q, p0 - vec2(0.18, 0.0), p0 + dir, t);
			float wid = mix(0.11 * th, 0.012, t);
			a = max(a, (1.0 - smoothstep(wid * 0.55, wid, dseg)) * (1.0 - smoothstep(0.55, 1.0, t)));
		}
		mk_over(col, liner_col.rgb, a * 0.92);
	}
	// ---- painted lashes (upper: whole lid, longest at the outer third; lower: a few at the outer third)
	if (lash_on > 0.5) {
		float u01 = u * 0.5 + 0.5;
		float gate = smoothstep(-0.02, 0.10, u01) * (1.0 - smoothstep(1.06, 1.14, u01));
		float la = mk_strands(u01, dv / lash_len, 1.0) * gate * step(-0.05, dv);
		if (lash_lower > 0.01) {
			float lg = smoothstep(0.50, 0.72, u01) * (1.0 - smoothstep(0.98, 1.06, u01));
			la = max(la, mk_strands(1.0 - u01 * 0.999, dl / (lash_len * 0.45), lash_lower) * lg * step(-0.03, dl));
		}
		mk_over(col, lash_col.rgb, la * 0.95);
		emit *= 1.0 - clamp(la, 0.0, 1.0);
	}
	// ---- painted brows
	if (brow_on > 0.5) {
		vec2 s = vec2((abs(p.x) - brow_c.x) / (2.0 * brow_size.x) + 0.5, 0.0);
		s.y = (p.y - brow_c.y) / brow_size.y + 0.5 - brow_tilt * (s.x - 0.5);
		if (s.x > -0.1 && s.x < 1.1 && s.y > -0.4 && s.y < 1.4) {
			vec2 ba = brow_alpha(s, brow_shape_i, brow_thick, 0.0);
			mk_over(col, brow_col.rgb * (0.94 + 0.08 * ba.y - 0.06 * (1.0 - clamp(s.x, 0.0, 1.0))), ba.x * brow_opacity);
		}
	}
	// ---- age cues (soft, low contrast; the face stays smooth)
	if (age_lines > 0.0) {
		vec2 ap = vec2(abs(p.x), p.y);
		float t;
		float d = mk_seg(ap, vec2(0.024, -0.050), vec2(0.036, -0.074), t);
		float t2;
		float d2 = mk_seg(ap, vec2(0.036, -0.074), vec2(0.041, -0.096), t2);
		float smile_l = max((1.0 - smoothstep(0.0012, 0.0045, d)) * smoothstep(0.0, 0.25, t), (1.0 - smoothstep(0.0012, 0.0045, d2)) * (1.0 - smoothstep(0.6, 1.0, t2)));
		float crow = 0.0;
		for (int i = 0; i < 3; i++) {
			float fi = float(i) - 1.0;
			float tc;
			float dc = mk_seg(ap, vec2(0.079, -0.004 + fi * 0.004), vec2(0.091, -0.002 + fi * 0.009), tc);
			crow = max(crow, (1.0 - smoothstep(0.0006, 0.0018, dc)) * (1.0 - tc * 0.7));
		}
		float under = mk_gauss(ap, vec2(0.046, -0.026), vec2(0.020, 0.005), 0.12);
		mk_over(col, col * vec3(0.80, 0.66, 0.66), (smile_l * 0.30 + crow * 0.22 + under * 0.16) * age_lines);
	}
	// ---- facial hair shadow / stubble (jaw, chin, upper lip, cheeks below the cheekbone, short sideburns; lips kept clear)
	if (stubble_style > 0 && stubble_amt > 0.0) {
		float ax = abs(p.x);
		float top = -0.060 + 0.022 * smoothstep(0.040, 0.075, ax);
		float reg = smoothstep(top + 0.008, top - 0.008, p.y) * smoothstep(-0.180, -0.145, p.y);
		reg *= 1.0 - smoothstep(0.050, 0.074, ax);      // fade out before the side of the face (face space ends there: no hard edge)
		reg *= 1.0 - 0.55 * mk_gauss(p, vec2(0.0, -0.103), vec2(0.010, 0.006), 0.0);  // soft lighter patch under the lower lip
		vec2 q = (p - mouth_c) / max(mouth_w, 1e-4);
		reg *= 1.0 - 0.9 * smoothstep(0.1, 0.9, lip_mask(q));      // lips stay clear
		float strength = stubble_style == 1 ? 0.30 : (stubble_style == 2 ? 0.48 : 0.62);
		vec2 g = p / 0.0011;
		vec2 id = floor(g);
		float h = mk_hash(id + 17.0);
		float dotm = step(0.5, h) * (1.0 - smoothstep(0.22, 0.42, length(fract(g) - 0.5 - (vec2(mk_hash(id + 3.0), mk_hash(id + 5.0)) - 0.5) * 0.3)));
		float grain = stubble_style == 2 ? 0.15 : 0.45;
		float a = reg * stubble_amt * strength * (1.0 - grain + grain * (0.4 + 1.2 * dotm));
		vec3 shade = mix(col, stubble_col.rgb, 0.6) * vec3(0.92, 0.93, 0.97);      // toward the hair colour, slightly cool: always darker than skin
		mk_over(col, min(shade, col), clamp(a, 0.0, 0.85));
	}
	// ---- beauty mark
	if (mark_on > 0.5) {
		float d = length(p - mark_pos);
		mk_over(col, vec3(0.29, 0.17, 0.13), (1.0 - smoothstep(0.0010, 0.0019, d)) * 0.85);
	}
	// ---- face paint (fun)
	if (paint_style > 0) {
		vec2 ap = vec2(abs(p.x), p.y);
		float a = 0.0;
		if (paint_style == 1) a = mk_heart(ap - vec2(0.052, -0.036), 0.0085);
		else if (paint_style == 2) a = max(mk_star(ap - vec2(0.056, -0.028), 0.008, 5.0), mk_star(ap - vec2(0.044, -0.044), 0.0045, 5.0));
		else if (paint_style == 3) {
			for (int i = 0; i < 3; i++) {
				float t; float fi = float(i) - 1.0;
				float d = mk_seg(ap, vec2(0.030, -0.058 + fi * 0.006), vec2(0.072, -0.052 + fi * 0.016), t);
				a = max(a, 1.0 - smoothstep(0.0007, 0.0013, d + t * 0.0005));
			}
		} else if (paint_style == 4) {
			vec2 c = p - vec2(0.052, -0.034);
			float ang = atan(c.y, c.x); float r = length(c) / 0.010;
			float pet = 0.62 + 0.38 * abs(cos(ang * 2.5));
			a = (1.0 - smoothstep(pet - 0.1, pet + 0.04, r));
			mk_over(col, paint_col.rgb, a * paint_amt);
			a = 0.0;
			mk_over(col, vec3(0.98, 0.85, 0.45), (1.0 - smoothstep(0.18, 0.28, r)) * paint_amt * (p.x > 0.0 ? 1.0 : 0.0));
		} else if (paint_style == 5 || paint_style == 6) {
			float reg = paint_style == 5 ? mk_gauss(ap, vec2(0.050, -0.022), vec2(0.03, 0.014), 0.4) : mk_gauss(p, vec2(0.0, -0.030), vec2(0.045, 0.016), 0.0);
			vec2 g = p / 0.009;
			vec2 id = floor(g);
			float h = mk_hash(id + 4.0);
			vec2 c = (fract(g) - 0.5 - (vec2(mk_hash(id), mk_hash(id + 9.0)) - 0.5) * 0.4) * 0.009;
			float s = paint_style == 5 ? mk_star(c, 0.0022, 4.0) : mk_star(c, 0.0016, 5.0);
			a = s * step(0.45, h) * smoothstep(0.25, 0.6, reg);
			if (paint_style == 5) emit += paint_col.rgb * a * 0.35;
		}
		if (paint_style != 4) mk_over(col, paint_col.rgb, a * paint_amt);
	}
}

// ---- lips: q in mouth half-widths (x right, y up), natural = this head's natural lip colour
// Analytic lip shape (full, soft cupid's bow, slightly lifted corners): 1 inside, soft clean vermilion edge.
vec3 lip_colour(vec2 q, vec3 natural) {
	float r = length(q * vec2(0.95, 2.0));
	vec3 c = natural;
	vec3 lc = lip_col.rgb;
	float a = lip_amt;
	if (lip_style == 1) a *= 1.0 - smoothstep(0.25, 1.0, r) * 0.8;
	else if (lip_style == 2) lc = mix(lip_col.rgb * 0.72, min(lip_col.rgb * 1.2 + 0.05, vec3(1.0)), 1.0 - smoothstep(0.0, 0.85, r));
	c = mix(c, lc, a);
	if (lip_style == 3) c = mix(c, lip_col.rgb * 0.62, smoothstep(0.72, 0.98, r) * lip_amt * 0.8);
	c *= 1.0 - 0.10 * exp(-pow((q.y - 0.02) / 0.06, 2.0)) * (1.0 - smoothstep(0.8, 1.05, abs(q.x)));   // mouth line
	c *= 1.0 + 0.07 * exp(-(pow(q.x / 0.45, 2.0) + pow((q.y + 0.24) / 0.14, 2.0)));                     // lower-lip centre
	return c;
}
float lip_rough(vec2 q) {
	float ov = exp(-(pow(q.x / 0.34, 2.0) + pow((q.y + 0.23) / 0.10, 2.0)));       // soft gloss oval on the lower lip
	return clamp(mix(0.55, 0.16, lip_gloss) - 0.12 * ov * lip_gloss, 0.06, 0.7);
}
