shader_type spatial;
// SPEC v35 (AD r87): the Great Hearth's fire. One flame card: a soft teardrop whose edges lick upward (scrolling value
// noise), white-gold core -> orange -> deep red tips. Y-billboarded so it stays upright; each card has its own seed/speed.
// AD r92: additive with soft edges, so the layered cards read as glowing flame, not paper cut-outs.
// Lookdev v35 gate: layered, flickering, "volumetric" fire. Each card now
//  - flickers its brightness and height on its own rhythm (two incommensurate noises, no global pulse),
//  - splits into tongues near the top (noise carved out of the body, so licks break off and rise),
//  - fades where it meets the logs/ash (depth soft edge: no hard paper line at the base),
//  - has a `layer` role: 0 = outer glow (wide, dim, red), 1 = body flame, 2 = hot core (narrow, white-gold).
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float seed = 0.0;
uniform float speed = 1.0;
uniform float intensity : hint_range(0.0, 3.0) = 1.4;
uniform int layer = 1;
uniform vec4 core : source_color = vec4(1.0, 0.92, 0.62, 1.0);
uniform vec4 mid : source_color = vec4(1.0, 0.55, 0.14, 1.0);
uniform vec4 tip : source_color = vec4(0.85, 0.2, 0.05, 1.0);
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform float soft_dist = 0.35;

varying float v_flick;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float vn1(float x) { return vn(vec2(x, seed * 7.3)); }

void vertex() {
	float t = TIME * speed + seed * 13.0;
	// flicker: brightness and stretch, two incommensurate rhythms + a fast shiver
	v_flick = 0.72 + 0.2 * vn1(t * 2.3) + 0.12 * vn1(t * 5.7 + 3.1) + 0.05 * sin(t * 17.0 + seed * 9.0);
	float stretch = 0.85 + 0.3 * vn1(t * 1.7 + 11.0);
	// the tip reaches up and drops back (only the top edge moves; the base stays in the bowl)
	VERTEX.y = VERTEX.y > 0.0 ? VERTEX.y * stretch : VERTEX.y;
	// upright billboard: face the camera around Y only
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], MODEL_MATRIX[1], vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, MODEL_MATRIX[1].xyz)), 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 uv = UV;
	float y = 1.0 - uv.y;                       // 0 at the base, 1 at the tip
	float t = TIME * speed + seed * 13.0;
	// two octaves scrolling up, warped sideways by a slow third: the licks curl instead of sliding straight up
	float warp = (vn(vec2(y * 1.7 + seed, t * 0.9)) - 0.5) * 0.35 * y;
	float n = vn(vec2((uv.x + warp) * 3.0 + seed * 5.0, y * 2.5 - t * 1.6)) * 0.6
		+ vn(vec2((uv.x + warp) * 7.0 - seed, y * 6.0 - t * 2.7)) * 0.4;
	float sway = (vn(vec2(seed * 3.0, t * 0.7)) - 0.5) * 0.25 * y;
	float x = (uv.x - 0.5 - sway - warp * 0.5) * 2.0;
	float wbase = layer == 0 ? 1.0 : (layer == 2 ? 0.55 : 0.95);
	float width = mix(wbase, 0.05, pow(y, layer == 0 ? 0.7 : 0.9)) * (0.75 + 0.5 * n);
	float body = smoothstep(width, width * 0.05, abs(x));
	body *= body;
	float top = layer == 2 ? 0.45 : 0.55;
	body *= smoothstep(0.0, 0.12, y) * smoothstep(1.0, top + 0.35 * n, y);
	// tongues: carve holes into the upper half so licks break off and rise on their own
	if (layer == 1) {
		float lick = vn(vec2(uv.x * 4.0 + seed * 2.0, y * 4.0 - t * 3.2));
		body *= mix(1.0, smoothstep(0.32, 0.6, lick), smoothstep(0.35, 0.8, y));
	}
	float core_m = smoothstep(0.55, 0.0, abs(x) / max(width, 0.01)) * smoothstep(0.75, 0.1, y);
	vec3 col = mix(mix(tip.rgb, mid.rgb, smoothstep(0.75, 0.25, y)), core.rgb, core_m);
	float a = body * (0.55 + 0.45 * core_m);
	if (layer == 0) {
		// outer glow: a wide warm halo that gives the fire volume and lights the air around it
		col = mix(tip.rgb, mid.rgb, 0.45);
		a = body * 0.2;
	} else if (layer == 2) {
		col = mix(mid.rgb, core.rgb, 0.5 + 0.5 * core_m);
		a = body * (0.7 + 0.3 * core_m);
	}
	// soft base: fade where the card passes into the logs/ash/bowl (no hard cut line)
	float d = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 sp = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
#else
	vec4 sp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	float scene_z = -sp.z / sp.w;
	float soft = clamp((scene_z - (-VERTEX.z)) / soft_dist, 0.0, 1.0);
	ALBEDO = col * intensity * (0.55 + 0.45 * core_m) * v_flick;
	ALPHA = clamp(a * soft, 0.0, 1.0);
}
