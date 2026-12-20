shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Vertex-coloured foliage blobs with gentle sway. INSTANCE_CUSTOM.rgb tints.

#include "res://src/world/shaders/world_common.gdshaderinc"

uniform float wind_mul = 1.0;   // driven by weather

varying vec4 cust;
void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	cust = INSTANCE_CUSTOM;
	float h = clamp(VERTEX.y, 0.0, 1.5);
	vec2 w = hv_wind(origin.xz, TIME) * wind_mul * 0.035 * h;
	VERTEX.xz += w;
}
void fragment() {
	ALBEDO = COLOR.rgb * cust.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.12, 0.16, 0.05);
}
