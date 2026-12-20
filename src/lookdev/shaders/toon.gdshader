// Hearthvale stylised PBR material: textured (albedo / normal / roughness / AO, UV or triplanar) with the
// soft painterly light — 3-band ramp, warm rim, cool shadows — plus painted variation and emission.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://src/lookdev/shaders/lookdev_common.gdshaderinc"
#include "res://src/lookdev/shaders/lookdev_tex.gdshaderinc"

group_uniforms Surface;
uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex_color = false;
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.0;
group_uniforms Emission;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform sampler2D emission_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform bool use_emission_tex = false;
uniform float emission_pulse = 0.0;          // 0 = steady, >0 = gentle magical pulse amount
group_uniforms Painterly;
uniform float grad_bottom = 0.0;             // object-space Y where the bottom tint applies
uniform float grad_top = 3.0;                // object-space Y where the top tint applies
uniform vec3 bottom_tint = vec3(0.86, 0.84, 0.92);
uniform vec3 top_tint = vec3(1.05, 1.03, 0.97);
uniform float grad_strength : hint_range(0.0, 1.0) = 0.7;
uniform float noise_strength : hint_range(0.0, 0.5) = 0.06;
uniform float noise_scale = 1.4;
uniform float saturation : hint_range(0.0, 2.0) = 1.05;
group_uniforms;

varying vec3 v_obj;
varying vec4 v_col;

void vertex() {
	v_obj = VERTEX;
	v_col = COLOR;
	LD_TEX_VERTEX
}

void fragment() {
	LdTex t = ld_tex_sample(UV, ld_wpos, ld_wnrm);
	vec4 base = albedo * vec4(t.albedo, t.alpha);
	if (use_vertex_color) {
		base *= v_col;
	}
	if (alpha_scissor > 0.0 && base.a < alpha_scissor) {
		discard;
	}
	vec3 c = base.rgb;
	float g = clamp((v_obj.y - grad_bottom) / max(grad_top - grad_bottom, 0.001), 0.0, 1.0);
	c *= mix(vec3(1.0), mix(bottom_tint, top_tint, smoothstep(0.0, 1.0, g)), grad_strength);
	float n = ld_fbm3(ld_wpos * noise_scale);
	c *= 1.0 + (n - 0.5) * 2.0 * noise_strength;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = max(mix(vec3(l), c, saturation), vec3(0.0));
	ALBEDO = c;
	ROUGHNESS = t.rough >= 0.0 ? t.rough : roughness;
	METALLIC = metallic;
	SPECULAR = 0.3;
	AO = t.ao;
	AO_LIGHT_AFFECT = 0.35;
	if (use_normal_tex) {
		if (use_triplanar) {
			NORMAL = normalize((VIEW_MATRIX * vec4(t.wnormal, 0.0)).xyz);
		} else {
			NORMAL_MAP = t.nmap;
			NORMAL_MAP_DEPTH = normal_strength;
		}
	}
	vec3 e = emission.rgb * emission_energy;
	if (use_emission_tex) {
		e *= texture(emission_tex, UV).rgb;
	}
	if (emission_pulse > 0.0) {
		e *= 1.0 + emission_pulse * sin(TIME * 1.7 + dot(ld_wpos, vec3(0.7, 0.4, 0.9)));
	}
	EMISSION = e;
}

void light() {
	ld_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL,
			0.0, 0.0, vec3(0.0), 1.0, DIFFUSE_LIGHT, SPECULAR_LIGHT);
	// roughness-aware sheen so polished metal/glass glint and rough plaster doesn't
	float r = clamp(ROUGHNESS, 0.05, 1.0);
	vec3 H = normalize(LIGHT + VIEW);
	float ndh = clamp(dot(NORMAL, H), 0.0, 1.0);
	float spec = pow(ndh, mix(256.0, 8.0, r)) * (1.0 - r) * 1.2;
	SPECULAR_LIGHT += LIGHT_COLOR / PI * smoothstep(0.2, 0.6, spec) * ATTENUATION * (1.0 - r);
}
