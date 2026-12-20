// Hearthvale water accent: small stylised water surfaces (well water, troughs, ponds,
// fountains, puddles). Soft gradient body, fresnel sky tint, drifting painted ripples and
// sparkles. Needs no depth/screen texture, so it works in every renderer.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_disabled;

#include "res://src/lookdev/shaders/lookdev_common.gdshaderinc"

uniform vec4 deep_color : source_color = vec4(0.11, 0.37, 0.49, 0.62);
uniform vec4 shallow_color : source_color = vec4(0.42, 0.82, 0.77, 0.42);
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

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_obj = VERTEX;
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
	ALBEDO = mix(body, ripple_color.rgb, lines);
	EMISSION = ripple_color.rgb * (sparkle + lines * 0.15);
	ROUGHNESS = 0.1;
	ALPHA = mix(mix(deep_color.a, shallow_color.a, edge), 1.0, max(lines, fres * 0.5));
}

void light() {
	ld_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL,
			0.3, 0.0, vec3(0.0), 0.5, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
