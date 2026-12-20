// Hearthvale foliage: clumpy "painted tree" canopies.
// - normals from a proxy ellipsoid (soft, cloud-like shading; also baked into our GLBs)
// - wind sway (whole canopy) + leaf flutter (per vertex)
// - back-light translucency, wrap lighting
// - per-instance colour variation (from world position, so every tree differs a little)
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

#include "res://src/lookdev/shaders/lookdev_common.gdshaderinc"

group_uniforms Colour;
uniform vec4 albedo : source_color = vec4(0.45, 0.72, 0.32, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_albedo_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_tex = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.8;
uniform vec3 uv1_scale = vec3(1.0);
uniform float tex_soften : hint_range(0.5, 1.0) = 0.8;
uniform bool use_vertex_color = false;
uniform vec3 top_tint = vec3(1.16, 1.12, 0.86);     // sun-kissed top
uniform vec3 inner_tint = vec3(0.58, 0.70, 0.80);   // deep, cool inside/underside
uniform float inner_strength : hint_range(0.0, 1.0) = 0.4;
uniform float hue_variation : hint_range(0.0, 0.6) = 0.12;   // radians of hue shift per instance
uniform float value_variation : hint_range(0.0, 0.5) = 0.12;
uniform float noise_strength : hint_range(0.0, 0.5) = 0.10;
uniform float noise_scale = 1.1;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.0;
uniform float core_dim : hint_range(0.0, 1.0) = 1.0;      // extra darkening for the inner core volume
group_uniforms Emission;
uniform vec4 emission : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform float emission_pulse = 0.0;
group_uniforms Shape;
uniform vec3 proxy_center = vec3(0.0, 4.0, 0.0);    // object space centre of the canopy
uniform vec3 proxy_radii = vec3(2.5, 2.0, 2.5);     // object space half-size of the canopy
uniform float proxy_blend : hint_range(0.0, 1.0) = 0.0; // 0 = keep mesh normals (ours are baked)
group_uniforms Wind;
uniform float wind_strength = 0.06;                 // metres of sway at the canopy top
uniform float wind_speed = 1.0;
uniform float flutter = 0.025;
uniform float sway_base = 0.0;                      // object Y where sway starts
uniform float sway_height = 6.0;
uniform vec3 trans_color = vec3(0.9, 1.0, 0.45);
uniform float translucency : hint_range(0.0, 2.0) = 0.55;
uniform float wrap : hint_range(0.0, 1.0) = 0.45;
uniform float rim_keep : hint_range(0.0, 1.0) = 0.6;   // how much of the shared rim/spec leaves keep
group_uniforms;

varying vec3 v_world;
varying float v_inner;
varying float v_top;
varying float v_seed;
varying vec4 v_col;

void vertex() {
	vec3 rel = (VERTEX - proxy_center) / max(proxy_radii, vec3(0.01));
	float d = length(rel);
	v_inner = clamp(d, 0.0, 1.2);
	v_top = clamp(rel.y * 0.5 + 0.5, 0.0, 1.0);
	if (proxy_blend > 0.0) {
		vec3 pn = normalize(rel / max(proxy_radii, vec3(0.01)));
		NORMAL = normalize(mix(NORMAL, pn, proxy_blend));
	}
	vec3 origin = NODE_POSITION_WORLD;
	v_seed = ld_hash31(floor(origin * 1.37) + vec3(0.5));
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp((VERTEX.y - sway_base) / max(sway_height, 0.01), 0.0, 1.0);
	float t = TIME * wind_speed + v_seed * 6.28;
	vec3 sway = vec3(sin(t) + 0.35 * sin(t * 2.3 + 1.1), 0.0, 0.6 * cos(t * 0.83)) * wind_strength * h * h;
	float ft = TIME * 3.1 * wind_speed + dot(wp, vec3(1.9, 1.3, 2.3));
	sway += vec3(sin(ft), sin(ft * 1.3) * 0.6, cos(ft * 0.9)) * flutter * h;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * sway;
	v_world = wp;
	v_col = COLOR;
}

void fragment() {
	vec4 base = albedo;
	if (use_albedo_tex) {
		vec4 tx = texture(albedo_tex, UV * uv1_scale.xy);
		tx.rgb = pow(tx.rgb, vec3(tex_soften));          // lift dark veins: calm, painterly leaves
		base *= tx;
	}
	if (use_vertex_color) {
		base *= v_col;
	}
	if (alpha_scissor > 0.0 && base.a < alpha_scissor) {
		discard;
	}
	vec3 c = base.rgb;
	// per-instance variation
	c = ld_hue_shift(c, (v_seed - 0.5) * 2.0 * hue_variation);
	c *= 1.0 + (fract(v_seed * 7.13) - 0.5) * 2.0 * value_variation;
	// inner/under darkness (fake canopy AO) and sunny top
	float inner = 1.0 - smoothstep(0.1, 1.15, v_inner);
	c *= mix(vec3(1.0), inner_tint, inner * inner_strength);
	c *= mix(vec3(1.0), top_tint, smoothstep(0.45, 1.0, v_top));
	float n = ld_fbm3(v_world * noise_scale);
	c *= 1.0 + (n - 0.5) * 2.0 * noise_strength;
	ALBEDO = max(c * core_dim, vec3(0.0));
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
	vec3 e = emission.rgb * emission_energy;
	if (emission_pulse > 0.0) {
		e *= 1.0 + emission_pulse * sin(TIME * 1.3 + dot(v_world, vec3(0.9, 0.5, 0.7)));
	}
	EMISSION = e;
	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV * uv1_scale.xy).xyz;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	vec3 spec_dummy = vec3(0.0);
	ld_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL,
			wrap, translucency, trans_color, 0.8, DIFFUSE_LIGHT, spec_dummy);
	SPECULAR_LIGHT += spec_dummy * rim_keep;
}
