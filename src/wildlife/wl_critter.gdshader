// Hearthvale critter material: the shared Look-dev light ramp (lookdev_common) on vertex colours.
// glTF vertex colours arrive linear (vc_srgb=false); flip vc_srgb if a model was exported with sRGB colours.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://src/lookdev/shaders/lookdev_common.gdshaderinc"

uniform bool vc_srgb = false;
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform float brightness = 1.0;
uniform float saturation : hint_range(0.0, 2.0) = 1.0;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform float noise_strength : hint_range(0.0, 0.3) = 0.02;

varying vec3 v_world;
varying vec4 v_col;

vec3 srgb_to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_col = COLOR;
}

void fragment() {
	vec3 c = vc_srgb ? srgb_to_linear(v_col.rgb) : v_col.rgb;
	c *= brightness;
	float n = ld_fbm3(v_world * 6.0);
	c *= 1.0 + (n - 0.5) * 2.0 * noise_strength;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = max(mix(vec3(l), c, saturation), vec3(0.0));
	ALBEDO = c;
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
	EMISSION = emission.rgb * emission_energy;
}

void light() {
	ld_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL,
			0.0, 0.0, vec3(0.0), 1.0, DIFFUSE_LIGHT, SPECULAR_LIGHT);
	float r = clamp(ROUGHNESS, 0.05, 1.0);
	vec3 H = normalize(LIGHT + VIEW);
	float ndh = clamp(dot(NORMAL, H), 0.0, 1.0);
	float spec = pow(ndh, mix(256.0, 8.0, r)) * (1.0 - r) * 1.4;
	SPECULAR_LIGHT += LIGHT_COLOR / PI * smoothstep(0.2, 0.6, spec) * ATTENUATION * (1.0 - r);
}
