shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Flowers (MultiMesh). Vertex COLOR.a marks petals; INSTANCE_CUSTOM.rgb = petal colour.

#include "res://src/world/shaders/world_common.gdshaderinc"

uniform float wind_mul = 1.0;   // driven by weather
uniform float fade_start = 100000.0;
uniform float fade_len = 6.0;

varying vec4 cust;
varying vec4 vcol;
varying float hgt;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	cust = INSTANCE_CUSTOM;
	vcol = COLOR;
	hgt = UV.y;
	VERTEX *= 1.0 - smoothstep(fade_start, fade_start + fade_len, distance(CAMERA_POSITION_WORLD.xz, origin.xz));
	vec2 w = hv_wind(origin.xz, TIME) * wind_mul * 0.12 * hgt * hgt;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(w.x, 0.0, w.y);
}

void fragment() {
	vec3 col = mix(vcol.rgb, cust.rgb, vcol.a);
	ALBEDO = col;
	ROUGHNESS = 0.8;
	BACKLIGHT = vec3(0.2) * vcol.a;
}
