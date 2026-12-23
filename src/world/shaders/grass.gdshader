shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Grass tufts (MultiMesh). INSTANCE_CUSTOM = (forest, meadow, tint, unused). UV.y = blade height.

#include "res://src/world/shaders/world_common.gdshaderinc"

uniform float wind_mul = 1.0;   // driven by weather

uniform float wind_strength = 0.22;
uniform float fade_start = 100000.0;   // near mat: blades shrink to nothing between fade_start and fade_start + fade_len
uniform float fade_len = 6.0;
uniform float near_hide = 0.0;     // far tufts: shrink to nothing inside this radius (the fine near mat covers it)
uniform float far_start = 100000.0;   // far tufts (P72): thin out AND shrink between far_start and far_start + far_len
uniform float far_len = 45.0;

varying vec3 origin;
varying float hgt;
varying vec4 cust;

void vertex() {
	origin = MODEL_MATRIX[3].xyz;
	hgt = UV.y;
	cust = INSTANCE_CUSTOM;
	float cd = distance(CAMERA_POSITION_WORLD.xz, origin.xz);
	// P72: no hard edges. Each blade/tuft has its own threshold (hash), so density falls off gradually through a band
	// while the survivors also get shorter; the band is wide (near mat 15-27 m, far tufts 40-85 m).
	float hsh = fract(sin(dot(origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float keep = (1.0 - smoothstep(fade_start, fade_start + fade_len, cd)) * (1.0 - smoothstep(far_start, far_start + far_len, cd));
	float thin = clamp((keep - hsh * 0.8) / 0.2, 0.0, 1.0) * (0.45 + 0.55 * keep);
	// far tufts cross-fade with the near mat the same way (dithered in, not popped)
	float inner = near_hide > 0.0 ? clamp((smoothstep(near_hide - 6.0, near_hide + 6.0, cd) - (1.0 - hsh) * 0.8) / 0.2, 0.0, 1.0) : 1.0;
	VERTEX *= thin * inner;
	vec2 w = hv_wind(origin.xz, TIME) * wind_mul * wind_strength * hgt * hgt;
	vec3 off = vec3(w.x, -length(w) * 0.25, w.y);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
	NORMAL = inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 base = hv_grass_color(origin.xz, cust.r, cust.g) * 1.08;
	vec3 tip = base * vec3(1.08, 1.16, 0.9) + vec3(0.02, 0.05, 0.0);   // greener, less yellow-white at the tips
	vec3 col = mix(base * 0.66, tip, smoothstep(0.0, 1.0, hgt));   // roots sit close to the ground colour (no dark stubble)
	col *= 0.9 + cust.b * 0.2;
	ALBEDO = col;
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.25, 0.3, 0.1) * hgt;
}
