shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;
// Underwater view (Rendering & Lighting, SPEC v26). Drawn as a full-screen pass while the camera is below the lake / river
// surface: soft turquoise absorption with distance, animated caustics projected on the bed and anything submerged (with a
// slight red/green/blue split, the "spectral" shimmer of real caustics), and the rippled surface seen from below with
// Snell's window (bright overhead, a darker mirror outside it).

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D pattern_tex : filter_linear_mipmap, repeat_enable;
uniform float water_y = -1.2;
uniform vec3 water_col : source_color = vec3(0.20, 0.56, 0.60);
uniform vec3 deep_col : source_color = vec3(0.07, 0.26, 0.36);
uniform vec3 sky_col : source_color = vec3(0.75, 0.90, 0.96);
uniform float daylight = 1.0;
uniform float clarity = 1.0;
uniform float caustic_amount = 0.9;
global uniform float hv_caustics;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float caus(vec2 q, float t) {
	float c1 = texture(pattern_tex, q * 0.16 + vec2(t * 0.014, t * 0.010)).r;
	float c2 = texture(pattern_tex, q * 0.21 + vec2(-t * 0.011, t * 0.013) + 0.37).r;
	return 1.0 - smoothstep(0.0, 0.30, min(c1, c2));
}

void fragment() {
	float z = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 vp = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, z) * 2.0 - 1.0, 1.0);
#else
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
#endif
	vp.xyz /= vp.w;
	vec3 wp = (INV_VIEW_MATRIX * vec4(vp.xyz, 1.0)).xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 ray = wp - cam;
	float d = min(length(ray), 400.0);
	vec3 rd = normalize(ray);
	float t_surf = rd.y > 0.0005 ? (water_y - cam.y) / rd.y : 1e9;
	vec3 scene = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float t = TIME;

	// caustics on submerged surfaces facing up, fading with depth
	vec3 n = normalize(cross(dFdx(wp), dFdy(wp)));
	float up = smoothstep(0.35, 0.9, abs(n.y));
	float below = water_y - wp.y;
	if (below > 0.0 && t_surf > d) {
		vec2 q = wp.xz;
		vec3 c = vec3(caus(q + vec2(0.045, 0.0), t), caus(q, t), caus(q - vec2(0.045, 0.0), t));
		c *= up * exp(-below * 0.35) * daylight * caustic_amount * hv_caustics;
		scene += scene * c * 1.3;
	}
	// absorption and in-scatter along the underwater part of the view ray
	float dist = min(d, t_surf);
	float fogk = 1.0 - exp(-dist * 0.11 / clarity);
	float depth_k = clamp((water_y - cam.y) * 0.22, 0.0, 1.0);
	vec3 tint = mix(water_col, deep_col, depth_k) * (0.22 + 0.78 * daylight);
	vec3 col = mix(scene * mix(vec3(1.0), water_col * 1.5, 0.35), tint, fogk);
	// the surface from below: Snell's window overhead, darker total reflection outside it, rippled
	if (t_surf < d) {
		vec2 sp = (cam + rd * t_surf).xz;
		float rip = texture(pattern_tex, sp * 0.12 + vec2(t * 0.02, -t * 0.015)).r;
		float win = smoothstep(0.60, 0.74, rd.y + (rip - 0.5) * 0.06);
		vec3 surf = mix(tint * 0.85, sky_col * (0.25 + 0.85 * daylight) + tint * 0.25, win);
		surf += sky_col * smoothstep(0.55, 0.85, rip) * 0.08 * daylight * win;
		col = mix(surf, tint, 1.0 - exp(-t_surf * 0.11 / clarity));
	}
	ALBEDO = col;
}
