// Hearthvale v2 character material: role colour x baked vertex colour x tiling fabric detail (triplanar in
// object/bind space, so it sticks to the skinned mesh), fabric normal map, Lookdev's storybook lighting.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://src/lookdev/shaders/lookdev_common.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform bool use_vertex_color = true;
uniform sampler2D detail_albedo : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_detail = false;
uniform float detail_scale = 10.0;        // tiles per metre
uniform float detail_strength = 1.0;      // albedo modulation amount
uniform float normal_strength = 0.8;
uniform float roughness : hint_range(0.0, 1.0) = 0.8;
uniform float subsurface : hint_range(0.0, 1.0) = 0.0;   // warm skin glow on the shadow side
uniform float sheen : hint_range(0.0, 1.0) = 0.0;        // fabric/hair edge sheen
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;

varying vec3 v_pos;
varying vec3 v_nrm;
varying vec4 v_col;

void vertex() {
	v_pos = VERTEX;
	v_nrm = NORMAL;
	v_col = COLOR;
}

vec3 tri_weights(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / max(w.x + w.y + w.z, 1e-4);
}

void fragment() {
	vec3 c = albedo.rgb;
	if (use_vertex_color) { c *= v_col.rgb; }
	if (use_detail) {
		vec3 w = tri_weights(normalize(v_nrm));
		vec3 p = v_pos * detail_scale;
		vec3 a = texture(detail_albedo, p.zy).rgb * w.x + texture(detail_albedo, p.xz).rgb * w.y + texture(detail_albedo, p.xy).rgb * w.z;
		c *= mix(vec3(1.0), a, detail_strength);
		// triplanar normal detail applied in object space (meshes carry no tangents)
		vec3 nx = texture(detail_normal, p.zy).rgb * 2.0 - 1.0;
		vec3 ny = texture(detail_normal, p.xz).rgb * 2.0 - 1.0;
		vec3 nz = texture(detail_normal, p.xy).rgb * 2.0 - 1.0;
		vec3 pert = vec3(0.0, nx.y, nx.x) * w.x + vec3(ny.x, 0.0, ny.y) * w.y + vec3(nz.x, nz.y, 0.0) * w.z;
		vec3 n_obj = normalize(normalize(v_nrm) + pert * normal_strength);
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n_obj, 0.0)).xyz);
	}
	ALBEDO = c;
	ROUGHNESS = roughness;
	SPECULAR = 0.3;
	EMISSION = emission.rgb * emission_energy;
}

void light() {
	ld_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL,
			subsurface * 0.35, 0.0, vec3(0.0), 1.0, DIFFUSE_LIGHT, SPECULAR_LIGHT);
	if (subsurface > 0.0) {
		// warm red-orange scatter in the terminator for soft, alive skin
		float ndl = dot(NORMAL, LIGHT);
		float t = smoothstep(-0.35, 0.15, ndl) * (1.0 - smoothstep(0.15, 0.6, ndl));
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * vec3(0.9, 0.35, 0.22) * t * subsurface * 0.5 * ATTENUATION;
	}
	if (sheen > 0.0) {
		float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		SPECULAR_LIGHT += LIGHT_COLOR / PI * pow(1.0 - ndv, 4.0) * sheen * ATTENUATION;
	}
}
