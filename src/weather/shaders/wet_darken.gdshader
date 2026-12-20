shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// Wet ground, pass 1: multiply-darken the surface (stronger in puddles).
#include "res://src/weather/shaders/wet_common.gdshaderinc"

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float pud = puddle_mask(v_wpos.xz, v_wnorm.y);
	float dark = wetness * 0.30 + pud * 0.22;
	ALBEDO = vec3(1.0 - dark, 1.0 - dark * 0.96, 1.0 - dark * 0.88);
}
