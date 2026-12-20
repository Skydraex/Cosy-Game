// Hearthvale lashes + liner strip (FACE_BRIEF §4.4): procedural tapered, curling lash strands (7 styles via uniforms set by
// FaceStyle.LASHES) and the liner band. Alpha scissor, both sides.
//  mode 0: kit lash cards (kit_lash / kit_lash_lower): U along, root at UV.y = 1 (glTF flip), tip at 0
//  mode 1: v2 body `Liner` strip (strip coords in UV2: U inner->outer, V bottom->top): liner band + painted upper lashes
//  mode 2: kit liner strip (kit_liner): U inner->outer, V margin->top (flipped) — liner thickness / colour only
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform int mode = 0;
uniform vec4 lash_col : source_color = vec4(0.11, 0.07, 0.07, 1.0);
uniform vec4 liner_col : source_color = vec4(0.17, 0.11, 0.11, 1.0);
uniform float density = 26.0;
uniform float len_in = 0.55;
uniform float len_mid = 0.8;
uniform float len_out = 1.0;
uniform float tilt = 0.10;
uniform float curl = 0.16;
uniform float strand_w = 0.40;      // strand width at the root (cell units)
uniform float jitter = 0.3;
uniform float amount = 1.0;         // 0 = no lashes (style "none")
uniform float liner_w = 0.30;       // liner band height (strip V units, mode 1/2), 0 = none
uniform float liner_flare = 0.6;    // thickening towards the outer corner
uniform float lower = 0.0;          // mode 0 lower-lash cards: extra length factor
uniform float is_lower = 0.0;
uniform sampler2D lash_tex : hint_default_white, filter_linear_mipmap;   // kit lash-card atlas (alpha = painted clumps)
uniform bool use_tex = false;
uniform float eye_x = 0.0465;
uniform float eye_r = 0.03;
uniform float open_w = 0.66;
varying vec2 v_face;

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

float strands(float u, float v) {
	// chunky tapered clumps, dense at the root (v: 0 root .. 1 max tip)
	float L = u < 0.5 ? mix(len_in, len_mid, u / 0.5) : mix(len_mid, len_out, (u - 0.5) / 0.5);
	float off = (tilt * v + curl * v * v) * mix(0.3, 1.6, u);
	float n = clamp(density * 0.28, 5.0, 9.0);
	float s = (u - off) * n;
	float aa = fwidth(s) + 0.02;
	float id = floor(s);
	float f = fract(s) - 0.5 + (hash(id) - 0.5) * jitter * 0.25;
	float len = L * mix(1.0 - jitter * 0.35, 1.0, hash(id + 3.0));
	float t = clamp(v / max(len, 1e-3), 0.0, 1.2);
	float w = mix(0.40, 0.52, strand_w) * pow(max(1.0 - t, 0.0), 1.15);
	float clump = (1.0 - smoothstep(w - aa, w + aa, abs(f))) * step(t, 1.0);
	float root = 1.0 - smoothstep(0.04, 0.16, v / max(L, 1e-3));
	return max(clump, root) * smoothstep(-0.05, 0.02, v);
}

void vertex() { v_face = UV2; }

void fragment() {
	float a = 0.0;
	vec3 c = lash_col.rgb;
	if (mode == 0) {
		float v = 1.0 - UV.y;
		if (use_tex) {
			// position along the lid from face space -> style length there; shorter styles squash the card's art toward the root
			float ul = clamp(((abs(v_face.x) - eye_x) / eye_r) / open_w * 0.5 + 0.5, 0.0, 1.0);
			float L = ul < 0.5 ? mix(len_in, len_mid, ul / 0.5) : mix(len_mid, len_out, (ul - 0.5) / 0.5);
			if (is_lower > 0.5) L = lower;
			L = clamp(L * 1.15, 0.05, 1.0);
			float vv = v / L;
			a = vv <= 1.0 ? texture(lash_tex, vec2(UV.x, 1.0 - vv)).a * amount : 0.0;
			if (is_lower > 0.5 && lower <= 0.01) a = 0.0;
		} else
		a = strands(fract(UV.x), v * (is_lower > 0.5 ? 1.0 / max(lower, 0.05) : 1.0)) * amount;
		if (is_lower > 0.5 && lower <= 0.01) a = 0.0;
	} else {
		vec2 s = mode == 1 ? UV2 : vec2(UV.x, 1.0 - UV.y);
		float lw = liner_w * mix(1.0, 1.0 + liner_flare * 1.6, smoothstep(0.2, 1.0, s.x));
		float band = (1.0 - smoothstep(lw * 0.8, lw, s.y)) * smoothstep(0.0, 0.08, s.x) * (1.0 - smoothstep(0.96, 1.0, s.x));
		if (mode == 1) {
			float root = 0.12;
			float la = strands(s.x, (s.y - root) / (1.0 - root)) * amount * smoothstep(0.08, 0.2, s.x);
			a = max(band, la);
			c = mix(lash_col.rgb, liner_col.rgb, band);
		} else {
			a = band;
			c = liner_col.rgb;
		}
	}
	ALBEDO = c;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = mode == 2 ? 0.25 : 0.5;   // liner: solid band; lashes: 0.5 reads cleaner without MSAA
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
}
