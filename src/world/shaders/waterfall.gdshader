shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx, shadows_disabled;
// Stylised waterfall ribbon: scrolling streaks of foam over translucent teal. UV.y runs top->bottom.

#include "res://src/world/shaders/world_common.gdshaderinc"

uniform vec3 water_col : source_color = vec3(0.45, 0.82, 0.86);
uniform vec3 foam_col : source_color = vec3(0.97, 1.0, 1.0);
uniform float night = 0.0;

void fragment() {
	vec2 uv = UV;
	float speed = 1.6;
	float streak = hv_vnoise(vec2(uv.x * 14.0, uv.y * 3.0 - TIME * speed));
	float streak2 = hv_vnoise(vec2(uv.x * 30.0 + 3.0, uv.y * 6.0 - TIME * speed * 1.3));
	float foam = smoothstep(0.45, 0.8, streak * 0.6 + streak2 * 0.5);
	foam = max(foam, smoothstep(0.8, 1.0, uv.y));      // churn at the bottom
	foam = max(foam, smoothstep(0.12, 0.0, uv.y) * 0.6);
	vec3 c = mix(water_col, foam_col, foam);
	c *= mix(1.0, 0.55, night);
	ALBEDO = c;
	EMISSION = c * 0.15;
	ROUGHNESS = 0.2;
	float edge = smoothstep(0.0, 0.12, uv.x) * smoothstep(1.0, 0.88, uv.x);
	ALPHA = clamp((0.55 + foam * 0.45) * edge, 0.0, 1.0);
}
