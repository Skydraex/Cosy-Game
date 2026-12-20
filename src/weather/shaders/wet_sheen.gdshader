shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled, specular_schlick_ggx;
// Wet ground, pass 2: additive glossy reflection (sky radiance + sun glints), mirror-like in puddles.
#include "res://src/weather/shaders/wet_common.gdshaderinc"

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float pud = puddle_mask(v_wpos.xz, v_wnorm.y);
	vec2 rn = ripple_n(v_wpos.xz, TIME) * raining * 0.35 * pud;
	vec3 n_world = normalize(v_wnorm + vec3(rn.x, 0.0, rn.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	ALBEDO = vec3(0.0);
	METALLIC = 0.0;
	SPECULAR = 0.5;
	ROUGHNESS = mix(0.38, 0.04, pud);
	float amt = wetness * mix(0.45, 1.0, pud);
	ALPHA = clamp(amt, 0.0, 1.0);
}
