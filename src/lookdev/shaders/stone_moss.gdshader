// Hearthvale stone + moss: stylised stone with soft painted moss on upward faces.
// Moss coverage follows world-up normals broken up by noise, so any rotation looks right.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://src/lookdev/shaders/lookdev_common.gdshaderinc"
#include "res://src/lookdev/shaders/lookdev_tex.gdshaderinc"

group_uniforms Stone;
uniform vec4 albedo : source_color = vec4(0.70, 0.68, 0.66, 1.0);
uniform bool use_vertex_color = false;
uniform vec3 stone_warm = vec3(1.04, 0.99, 0.92);
uniform vec3 stone_cool = vec3(0.86, 0.90, 1.02);
uniform float stone_noise_scale = 0.9;
uniform float stone_noise_strength : hint_range(0.0, 0.5) = 0.12;
group_uniforms Moss;
uniform vec4 moss_color : source_color = vec4(0.47, 0.64, 0.27, 1.0);
uniform vec4 moss_color_b : source_color = vec4(0.62, 0.72, 0.30, 1.0);
uniform float moss_amount : hint_range(0.0, 1.0) = 0.6;
uniform float moss_threshold : hint_range(-1.0, 1.0) = 0.45;   // world-up dot where moss begins
uniform float moss_softness : hint_range(0.01, 0.5) = 0.12;
uniform float moss_noise_scale = 1.6;
group_uniforms Ground;
uniform float base_blend_h = 0.0;                                   // object-space metres above the piece's origin that fade
uniform vec4 base_blend_color : source_color = vec4(0.42, 0.42, 0.30, 1.0); // to damp earth (0 = off): seats cliffs in terrain
group_uniforms Emission;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform float emission_pulse = 0.0;
group_uniforms;

varying vec3 v_world;
varying vec3 v_wnormal;
varying vec4 v_col;
varying float v_obj_y;

void vertex() {
	LD_TEX_VERTEX
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_col = COLOR;
	v_obj_y = VERTEX.y;
}

void fragment() {
	LdTex t = ld_tex_sample(UV, ld_wpos, ld_wnrm);
	vec4 base = albedo * vec4(t.albedo, 1.0);
	if (use_vertex_color) {
		base *= v_col;
	}
	vec3 c = base.rgb;
	float n1 = ld_fbm3(v_world * stone_noise_scale);
	c *= mix(stone_cool, stone_warm, n1);
	c *= 1.0 + (ld_noise3(v_world * stone_noise_scale * 4.0) - 0.5) * stone_noise_strength;
	float n2 = ld_fbm3(v_world * moss_noise_scale + vec3(3.1, 0.0, 7.7));
	float up = normalize(v_wnormal).y + (n2 - 0.5) * 0.7;
	float moss = smoothstep(moss_threshold - moss_softness, moss_threshold + moss_softness, up) * moss_amount;
	vec3 mc = mix(moss_color.rgb, moss_color_b.rgb, ld_noise3(v_world * moss_noise_scale * 2.3));
	c = mix(c, mc, clamp(moss, 0.0, 1.0));
	if (base_blend_h > 0.0) {
		float g = 1.0 - smoothstep(0.0, base_blend_h, v_obj_y + (n2 - 0.5) * base_blend_h * 0.6);
		c = mix(c, base_blend_color.rgb * (0.85 + 0.3 * n1), g * 0.85);
	}
	ALBEDO = c;
	ROUGHNESS = mix(t.rough >= 0.0 ? t.rough : 0.8, 0.95, moss);
	AO = t.ao;
	AO_LIGHT_AFFECT = 0.35;
	if (use_normal_tex) {
		if (use_triplanar) {
			NORMAL = normalize((VIEW_MATRIX * vec4(normalize(mix(t.wnormal, v_wnormal, moss * 0.7)), 0.0)).xyz);
		} else {
			NORMAL_MAP = t.nmap;
			NORMAL_MAP_DEPTH = normal_strength * (1.0 - moss * 0.7);
		}
	}
	SPECULAR = 0.2;
	vec3 e = emission.rgb * emission_energy;
	if (emission_pulse > 0.0) {
		e *= 1.0 + emission_pulse * sin(TIME * 1.7 + dot(v_world, vec3(0.7, 0.4, 0.9)));
	}
	EMISSION = e * (1.0 - moss);
}

void light() {
	ld_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL,
			0.1, 0.0, vec3(0.0), 0.8, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
