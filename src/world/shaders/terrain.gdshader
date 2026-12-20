shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Painterly terrain: grass (biome-tinted) / dirt paths / cobbled plaza / rock on slopes / sand by water.
// Vertex COLOR = (path, forest, meadow, quarry) weights baked by TerrainGen.

#include "res://src/world/shaders/world_common.gdshaderinc"

uniform float water_y = -1.2;
uniform float plaza_radius = 20.5;
uniform float wetness = 0.0;      // 0 dry .. 1 soaked (weather)

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 masks;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	masks = COLOR;
}

vec3 cobble(vec2 p, out float mortar) {
	vec2 q = p * 0.85;
	vec2 i = floor(q);
	vec2 f = fract(q);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 best = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = hv_hash2(i + g) * 0.8 + 0.1;
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; best = i + g; }
			else if (d < d2) { d2 = d; }
		}
	}
	mortar = 1.0 - smoothstep(0.04, 0.12, d2 - d1);
	float r = hv_hash(best * 1.7);
	vec3 a = vec3(0.70, 0.66, 0.58);
	vec3 b = vec3(0.60, 0.57, 0.52);
	vec3 c = vec3(0.76, 0.68, 0.55);
	vec3 col = mix(a, b, r);
	col = mix(col, c, step(0.75, hv_hash(best + 3.1)));
	return col * (0.92 + 0.08 * (1.0 - d1));
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = hv_fbm(p * 0.35);
	float n2 = hv_vnoise(p * 2.7);
	float forest = masks.g;
	float meadow = masks.b;
	float quarry = masks.a;

	vec3 col = hv_grass_color(p, forest, meadow);
	// tiny painterly speckle
	col *= 0.93 + 0.12 * n2;

	// quarry: dusty, stony ground
	vec3 dust = mix(vec3(0.58, 0.50, 0.40), vec3(0.50, 0.46, 0.41), n1);
	float qd = smoothstep(0.35, 0.75, quarry + (n1 - 0.5) * 0.5);
	col = mix(col, dust, qd * 0.9);

	// dirt paths
	float path = smoothstep(0.42, 0.58, masks.r + (n1 - 0.5) * 0.45);
	vec3 dirt = mix(vec3(0.62, 0.47, 0.31), vec3(0.52, 0.39, 0.26), hv_vnoise(p * 1.1));
	dirt *= 0.94 + 0.1 * n2;
	col = mix(col, dirt, path);

	// village plaza cobbles
	float pr = length(p);
	float plaza = 1.0 - smoothstep(plaza_radius - 1.0, plaza_radius + 1.0, pr + (n1 - 0.5) * 4.0);
	if (plaza > 0.001) {
		float mortar;
		vec3 cob = cobble(p, mortar);
		cob = mix(cob, vec3(0.42, 0.38, 0.32), mortar * 0.8);
		col = mix(col, cob, plaza);
	}

	// sand / wet banks near water
	float sand = 1.0 - smoothstep(water_y + 0.45, water_y + 1.1, wpos.y + (n1 - 0.5) * 0.5);
	vec3 sandc = mix(vec3(0.86, 0.78, 0.58), vec3(0.80, 0.72, 0.54), n2);
	col = mix(col, sandc, sand);
	float wet = 1.0 - smoothstep(water_y - 0.4, water_y + 0.15, wpos.y);
	col = mix(col, vec3(0.50, 0.46, 0.34), wet);

	// rock on steep slopes (layered bands)
	float slope = 1.0 - clamp(wnorm.y, 0.0, 1.0);
	float rock = smoothstep(0.30, 0.42, slope + (n1 - 0.5) * 0.16);
	float band = hv_vnoise(vec2(wpos.y * 0.9, p.x * 0.02 + p.y * 0.02));
	vec3 rockc = mix(vec3(0.45, 0.42, 0.41), vec3(0.58, 0.53, 0.48), band);
	rockc = mix(rockc, vec3(0.47, 0.45, 0.44), smoothstep(0.6, 0.9, n2) * 0.5);
	col = mix(col, rockc, rock * (1.0 - plaza));

	// rain: darker, glossier ground; puddle sheen on paths and cobbles
	float soak = wetness * (0.55 + 0.45 * max(path, plaza));
	col *= mix(1.0, 0.72, wetness);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.95, 0.6, wet), 0.25, soak);
	SPECULAR = mix(0.25, 0.6, soak);
}
