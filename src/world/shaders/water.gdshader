shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Stylised water. Depth below the surface and river flow are baked per vertex by WorldWater
// (COLOR.r = depth/4, COLOR.gb = flow*0.5+0.5), so it looks right on every renderer.

#include "res://src/world/shaders/world_common.gdshaderinc"

uniform vec3 shallow_color : source_color = vec3(0.36, 0.80, 0.78);
uniform vec3 deep_color : source_color = vec3(0.10, 0.36, 0.52);
uniform vec3 foam_color : source_color = vec3(0.96, 0.99, 1.0);
uniform vec3 sky_tint : source_color = vec3(0.70, 0.85, 0.98);
uniform float night = 0.0;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform float height_extent = 224.0;
uniform float height_n = 449.0;
uniform float water_y = -1.2;
uniform bool use_height_tex = true;

varying float depth;
varying vec2 flow;
varying vec3 wpos;

float wave_h(vec2 p, vec2 f) {
	// v3 (AD round 15): broader, calmer ripples - twice the scale, gentler mix
	float a = hv_vnoise(p * 0.27 + vec2(TIME * 0.06, TIME * 0.035) - f);
	float b = hv_vnoise(p * 0.65 - vec2(TIME * 0.08, -TIME * 0.05) - f * 1.6);
	return a * 0.65 + b * 0.35;
}

void vertex() {
	depth = COLOR.r * 4.0;
	flow = COLOR.gb * 2.0 - 1.0;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(wpos.x * 0.31 + TIME * 1.1) * 0.5 + sin(wpos.z * 0.27 - TIME * 0.85) * 0.5;
	VERTEX.y += w * 0.045 * smoothstep(0.0, 0.8, depth);
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 f = flow * TIME * 0.9;
	float depth_px = depth;
	if (use_height_tex) {
		vec2 huv = (p + height_extent) / (2.0 * height_extent) * ((height_n - 1.0) / height_n) + 0.5 / height_n;
		depth_px = max(water_y - texture(height_tex, huv).r, 0.0);
	}
	float e = 0.12;
	float h0 = wave_h(p, f);
	float hx = wave_h(p + vec2(e, 0.0), f);
	float hz = wave_h(p + vec2(0.0, e), f);
	vec3 nw = normalize(vec3((h0 - hx) * 1.1, e * 4.0, (h0 - hz) * 1.1));   // half the old normal strength
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float dt = smoothstep(0.0, 2.2, depth_px);
	vec3 col = mix(shallow_color, deep_color, dt);
	// caustic-ish shimmer in the shallows
	float caus = smoothstep(0.62, 0.9, hv_vnoise(p * 1.6 + vec2(TIME * 0.3, -TIME * 0.2) - f));
	col += vec3(0.08, 0.12, 0.1) * caus * (1.0 - dt);
	col = mix(col, sky_tint, fres * 0.55);

	// shoreline foam: soft band + animated ripples moving towards the shore
	float fn = hv_vnoise(p * 1.9 + vec2(TIME * 0.25, TIME * 0.17));
	float edge = 1.0 - smoothstep(0.05, 0.28 + fn * 0.15, depth_px);
	float ripple = smoothstep(0.75, 0.95, sin(depth_px * 14.0 + TIME * 1.6 + fn * 3.0)) * (1.0 - smoothstep(0.2, 0.55, depth_px));
	// river streaks
	float streak = smoothstep(0.82, 0.96, hv_vnoise(vec2(p.x, p.y) * vec2(0.7, 0.7) * 1.2 - f * 2.2)) * length(flow) * 0.35;
	// v0.2: the depth-contour ripple rings are off: they traced the 1 m terrain grid as angular lines (owner: "lines/squares in the water")
	float foam = clamp(edge + ripple * 0.0 + streak, 0.0, 1.0);
	col = mix(col, foam_color, foam * 0.85);
	col *= mix(1.0, 0.55, night);

	ALBEDO = col;
	ROUGHNESS = mix(0.06, 0.7, foam);
	SPECULAR = 0.6;
	ALPHA = clamp(mix(0.55, 0.93, smoothstep(0.0, 1.4, depth_px)) + foam * 0.4, 0.0, 1.0);
}
