// Hearthvale water accent: small stylised water surfaces (well water, troughs, ponds,
// fountains, puddles). Soft gradient body, fresnel sky tint, drifting painted ripples and
// sparkles. Needs no depth/screen texture, so it works in every renderer.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_disabled;

#include "res://src/lookdev/shaders/lookdev_common.gdshaderinc"

uniform vec4 deep_color : source_color = vec4(0.10, 0.33, 0.45, 0.58);
uniform vec4 shallow_color : source_color = vec4(0.42, 0.78, 0.76, 0.26);
uniform vec4 sky_color : source_color = vec4(0.80, 0.93, 1.0, 1.0);
uniform vec4 ripple_color : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform float ripple_scale = 1.6;
uniform float ripple_speed = 0.35;
uniform float ripple_amount : hint_range(0.0, 1.0) = 0.55;
uniform float sparkle_amount : hint_range(0.0, 3.0) = 1.2;
uniform float wave_height = 0.02;
uniform float radius = 1.0;                // object-space radius used for the edge-shallows gradient

varying vec3 v_world;
varying vec3 v_obj;
varying float v_vert;     // 1 on vertical faces (falling water, jets), 0 on flat surfaces

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_obj = VERTEX;
	v_vert = 1.0 - smoothstep(0.35, 0.75, abs(normalize(mat3(MODEL_MATRIX) * NORMAL).y));
	VERTEX.y += sin(TIME * 1.3 + v_world.x * 1.7) * cos(TIME * 1.1 + v_world.z * 1.9) * wave_height;
}

void fragment() {
	float edge = clamp(length(v_obj.xz) / max(radius, 0.01), 0.0, 1.0);
	vec3 body = mix(deep_color.rgb, shallow_color.rgb, smoothstep(0.35, 1.0, edge));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	body = mix(body, sky_color.rgb, fres * 0.6);
	vec2 p = v_world.xz * ripple_scale;
	float t = TIME * ripple_speed;
	float r1 = ld_noise3(vec3(p + vec2(t, t * 0.6), t * 0.5));
	float r2 = ld_noise3(vec3(p * 1.9 - vec2(t * 0.7, -t), 4.0 + t * 0.4));
	float lines = 1.0 - abs(r1 - r2) * 6.0;
	lines = smoothstep(0.55, 0.95, lines) * ripple_amount;
	float sp = ld_noise3(vec3(v_world.xz * 9.0, TIME * 1.5));
	float sparkle = smoothstep(0.9, 0.98, sp) * sparkle_amount;
	vec3 col = mix(body, ripple_color.rgb, lines);
	vec3 emi = ripple_color.rgb * (sparkle + lines * 0.15);
	float a = mix(mix(deep_color.a, shallow_color.a, edge), 1.0, max(lines * 0.85, fres * 0.45));
	if (v_vert > 0.01) {
		// falling water: thin streaks running down, mostly see-through
		float ang = atan(v_obj.x, v_obj.z);
		float s1 = ld_noise3(vec3(ang * 14.0, v_world.y * 1.6 + TIME * 2.2, 1.0));
		float s2 = ld_noise3(vec3(ang * 31.0, v_world.y * 3.5 + TIME * 3.4, 7.0));
		float streak = smoothstep(0.42, 0.8, s1 * 0.65 + s2 * 0.35);
		vec3 fcol = mix(shallow_color.rgb, ripple_color.rgb, 0.45 + 0.55 * streak);
		col = mix(col, fcol, v_vert);
		emi = mix(emi, ripple_color.rgb * streak * 0.12, v_vert);
		a = mix(a, 0.16 + 0.5 * streak, v_vert);
	}
	ALBEDO = col;
	EMISSION = emi;
	ROUGHNESS = 0.1;
	ALPHA = a;
}

void light() {
	ld_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL,
			0.3, 0.0, vec3(0.0), 0.5, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
