shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// KayKit palette-textured models (trees, reeds) with wind sway above `sway_start` (object space).

#include "res://src/world/shaders/world_common.gdshaderinc"

uniform float wind_mul = 1.0;   // driven by weather

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway_start = 0.25;
uniform float sway_amount = 0.035;
uniform vec3 leaf_grade = vec3(0.82, 0.92, 0.62);

varying vec4 cust;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	cust = INSTANCE_CUSTOM;
	float h = max(VERTEX.y - sway_start, 0.0);
	vec2 w = hv_wind(origin.xz, TIME) * wind_mul * sway_amount * h * h;
	float flutter = sin(TIME * 3.1 + VERTEX.x * 9.0 + VERTEX.z * 7.0 + origin.x) * 0.15;
	VERTEX.xz += w * (1.0 + flutter);
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	// pull KayKit's teal foliage towards a warmer leaf green (trunks are reddish, barely affected)
	float leafy = smoothstep(0.05, 0.25, c.g - c.r);
	vec3 g = mix(c.rgb, c.rgb * leaf_grade, leafy);
	ALBEDO = g * tint.rgb * cust.rgb;
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
}
