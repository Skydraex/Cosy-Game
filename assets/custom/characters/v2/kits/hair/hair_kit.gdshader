// Hearthvale hair kit material (lock hair from tools/charart/hairkit).
// Painted look: COLOR.rgb = baked value (dark roots -> light tips, inner layers darker, +-5 % per lock),
// COLOR.a = HAIR MASK (1 = recolour with `albedo` = the look's hair_color). UV.x runs root->tip along each lock,
// so TANGENT = strand direction -> a soft two-lobe anisotropic highlight band (Kajiya-Kay), no strand/knit normal map.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://src/lookdev/shaders/lookdev_common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.48, 0.29, 0.17, 1.0);   // hair colour (recolour here)
uniform vec4 tip_tint : source_color = vec4(1.0);                    // optional ombre at the tips
uniform float tip_tint_amount : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.45;
uniform float spec_primary : hint_range(0.0, 2.0) = 0.45;           // bright, slightly shifted toward the tip
uniform float spec_secondary : hint_range(0.0, 2.0) = 0.35;         // broader, tinted by the hair colour
uniform float shift_primary = 0.10;
uniform float shift_secondary = -0.15;
uniform float gloss_primary = 60.0;
uniform float gloss_secondary = 14.0;
uniform float wrap : hint_range(0.0, 1.0) = 0.3;
uniform float sheen : hint_range(0.0, 1.0) = 0.15;

varying vec3 v_tan;
varying float v_t;

void vertex() {
	v_t = UV.x;
}

void fragment() {
	float mask = COLOR.a;
	vec3 hair = albedo.rgb;
	hair = mix(hair, hair * tip_tint.rgb, tip_tint_amount * smoothstep(0.35, 1.0, v_t));
	ALBEDO = mix(vec3(1.0), hair, mask) * COLOR.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.25;
	v_tan = normalize(TANGENT);
}

void light() {
	ld_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL,
			wrap, 0.0, vec3(0.0), 1.0, DIFFUSE_LIGHT, SPECULAR_LIGHT);
	vec3 T = normalize(v_tan);
	vec3 H = normalize(LIGHT + VIEW);
	vec3 T1 = normalize(T + NORMAL * shift_primary);
	vec3 T2 = normalize(T + NORMAL * shift_secondary);
	float d1 = dot(T1, H);
	float d2 = dot(T2, H);
	float s1 = pow(sqrt(max(0.0, 1.0 - d1 * d1)), gloss_primary);
	float s2 = pow(sqrt(max(0.0, 1.0 - d2 * d2)), gloss_secondary);
	float lit = smoothstep(-0.05, 0.4, dot(NORMAL, LIGHT)) * ATTENUATION;
	SPECULAR_LIGHT += LIGHT_COLOR / PI * (vec3(s1 * spec_primary) + s2 * spec_secondary * ALBEDO) * lit;
	if (sheen > 0.0) {
		float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		SPECULAR_LIGHT += LIGHT_COLOR / PI * pow(1.0 - ndv, 4.0) * sheen * ATTENUATION * ALBEDO;
	}
}
