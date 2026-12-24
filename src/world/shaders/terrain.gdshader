shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Hearthvale terrain v2: textured splat (Materials team's hand-painted sets) tinted by biome,
// soft path edges, patterned cobbled plaza with a flagstone heart, faceted stylised cliffs
// (flat-shaded planes with warm-top / lavender-bottom gradient), sand + wet banks by water.
// Vertex COLOR = (path, forest, meadow, quarry) weights baked by TerrainGen.

#include "res://src/world/shaders/world_common.gdshaderinc"

uniform float water_y = -1.2;
uniform float plaza_radius = 19.0;
const vec2 ROAD_MOUTHS[5] = vec2[5](vec2(-24.0, 5.0), vec2(-1.0, 24.0), vec2(-17.0, -18.0), vec2(17.0, -18.0), vec2(25.0, 6.0));  // TerrainGen.PATHS starts
uniform float wetness = 0.0;      // 0 dry .. 1 soaked (weather)

uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D forest_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D flag_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_textures = true;

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 masks;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	masks = COLOR;
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

// two rotated/scaled taps to hide tiling
vec3 tex2(sampler2D t, vec2 uv, float n) {
	vec3 a = texture(t, uv).rgb;
	vec2 r = vec2(uv.x * 0.8 - uv.y * 0.6, uv.x * 0.6 + uv.y * 0.8) * 0.71 + 0.37;
	vec3 b = texture(t, r).rgb;
	return mix(a, b, smoothstep(0.35, 0.65, n));
}

void fragment() {
	float rock_mask = 0.0;
	vec3 rock_fill = vec3(0.0);
	vec2 p = wpos.xz;
	float n1 = hv_fbm(p * 0.35);
	float nbig = hv_fbm(p * 0.03);
	float forest = masks.g;
	float meadow = masks.b;
	float quarry = masks.a;

	// --- biome tint (painterly variation over the textures)
	vec3 tint = hv_grass_color(p, forest, meadow);
	vec3 col;
	vec3 nmap = vec3(0.5, 0.5, 1.0);
	if (use_textures) {
		vec3 g = tex2(grass_tex, p / 2.0, nbig);
		// re-tint the painted grass towards our palette, keep its blade detail
		float gl = dot(g, vec3(0.3, 0.59, 0.11));
		vec3 gcol = tint * (0.55 + gl * 1.25);
		vec3 ff = tex2(forest_tex, p / 2.0, nbig);
		gcol = mix(gcol, ff * vec3(0.95, 1.0, 0.92), smoothstep(0.45, 0.9, forest + (n1 - 0.5) * 0.4) * 0.55);
		col = gcol;
		nmap = texture(grass_nrm, p / 2.0).rgb;
	} else {
		col = tint * (0.93 + 0.12 * hv_vnoise(p * 2.7));
	}

	// P72: far grass must still read as grass (the painted texture mips to a flat average past ~25 m, and the 3D tufts
	// are gone past ~85 m). Tuft-scale mottling, clump-scale patches, blade-tip sheen at grazing angles and a bumpy normal
	// fade in with distance, so the ground keeps a grassy texture all the way to the horizon.
	float cdist = distance(CAMERA_POSITION_WORLD, wpos);
	float far_g = smoothstep(22.0, 60.0, cdist);
	if (far_g > 0.001) {
		float tuft = hv_vnoise(p * 1.6) * 0.6 + hv_vnoise(p * 4.1) * 0.4;          // ~0.25-0.6 m tufts with dark gaps
		float clump = hv_fbm(p * 0.18);                                            // 5-10 m clumps (taller/shorter grass)
		vec3 mott = col * (0.8 + 0.34 * tuft) * (0.9 + 0.2 * clump);
		vec3 V = normalize(CAMERA_POSITION_WORLD - wpos);
		float graze = pow(1.0 - clamp(V.y, 0.0, 1.0), 3.0);                        // low view angle: you see blade sides/tips
		vec3 tips = col * vec3(1.1, 1.17, 0.9) + vec3(0.015, 0.035, 0.0);
		mott = mix(mott, tips * (0.92 + 0.16 * clump), graze * (0.35 + 0.3 * clump));
		col = mix(col, mott, far_g);
		vec2 tg = vec2(hv_vnoise(p * 1.6 + vec2(0.37, 0.0)) - hv_vnoise(p * 1.6 - vec2(0.37, 0.0)),
			hv_vnoise(p * 1.6 + vec2(0.0, 0.37)) - hv_vnoise(p * 1.6 - vec2(0.0, 0.37)));
		nmap = mix(nmap, normalize(vec3(-tg.x * 1.8, -tg.y * 1.8, 1.0)) * 0.5 + 0.5, far_g * 0.6);
	}

	// quarry dust
	vec3 dust = mix(vec3(0.66, 0.58, 0.47), vec3(0.58, 0.53, 0.47), n1);
	if (use_textures) dust *= 0.75 + 0.5 * dot(tex2(path_tex, p / 2.0, nbig), vec3(0.33));
	float qd = smoothstep(0.35, 0.75, quarry + (n1 - 0.5) * 0.5);
	col = mix(col, dust, qd * 0.85);

	// dirt paths with soft, grass-broken edges
	float edge_n = hv_vnoise(p * 1.7) * 0.6 + n1 * 0.4;
	// Lookdev v35 gate (AD r92 "bare orange dirt disc"): each dirt road used to start ~5 m out from the plaza edge as a round
	// dirt cap in the grass. A cobbled tongue now carries the paving out along each road mouth and over that cap, so the
	// road runs dirt -> cobbles -> square with a soft, broken edge (grass on either side). Mouths = TerrainGen.PATHS[*][0].
	// AD r96/r100: the dirt's soft edge beside the tongue read as an orange smear on the cobbles: alongside the tongue the
	// dirt is cleared (grass), so dirt only meets the cobbles across the road, at the tongue's outer end.
	float mouth_w = 0.0;
	float mouth_clear = 0.0;
	for (int i = 0; i < 5; i++) {
		vec2 m = ROAD_MOUTHS[i];
		vec2 dir = normalize(m);
		vec2 a = dir * (plaza_radius - 2.0);
		vec2 b = m + dir * 2.6;
		vec2 pa = p - a; vec2 ba = b - a;
		float t = dot(pa, ba) / dot(ba, ba);
		float d = length(pa - ba * clamp(t, 0.0, 1.0));
		mouth_w = max(mouth_w, 1.0 - smoothstep(2.0, 2.9, d + (n1 - 0.5) * 1.4 + (edge_n - 0.5) * 0.6));
		mouth_clear = max(mouth_clear, (1.0 - smoothstep(3.2, 4.6, d)) * (1.0 - smoothstep(0.85, 1.0, t)));
	}
	float path = smoothstep(0.38, 0.62, masks.r + (edge_n - 0.5) * 0.55) * (1.0 - mouth_clear);
	vec3 dirt = use_textures ? tex2(path_tex, p / 2.0, nbig) : mix(vec3(0.62, 0.47, 0.31), vec3(0.52, 0.39, 0.26), hv_vnoise(p * 1.1));
	col = mix(col, dirt, path);
	if (use_textures) nmap = mix(nmap, texture(path_nrm, p / 2.0).rgb, path);

	// village plaza: flagstone heart, cobbles with concentric bands and radial spokes, worn centre
	float pr = length(p);
	float plaza = 1.0 - smoothstep(plaza_radius - 1.2, plaza_radius + 1.2, pr + (n1 - 0.5) * 4.0);
	plaza = max(plaza, mouth_w);
	if (plaza > 0.001) {
		vec3 cob;
		if (use_textures) {
			cob = texture(cobble_tex, p / 2.0).rgb * vec3(0.8, 0.82, 0.88);
			nmap = mix(nmap, texture(cobble_nrm, p / 2.0).rgb, plaza);
			float ang = atan(p.y, p.x);
			vec2 ruv = vec2(ang * 6.0 / 6.2832 * 2.0, pr / 1.6);
			vec3 flag = texture(flag_tex, ruv).rgb;
			float heart = 1.0 - smoothstep(4.6, 5.0, pr);
			float band = (smoothstep(0.0, 0.05, fract(pr / 6.0)) - smoothstep(0.1, 0.15, fract(pr / 6.0)));
			float spoke = 1.0 - smoothstep(0.03, 0.07, abs(fract(ang * 8.0 / 6.2832) - 0.5) - 0.42);
			spoke *= step(5.0, pr);
			cob = mix(cob, flag * 0.95, max(heart, band * 0.6));
			cob = mix(cob, cob * vec3(1.05, 1.03, 0.98), (1.0 - smoothstep(6.0, 14.0, pr)) * 0.4);  // worn centre
		} else {
			cob = vec3(0.7, 0.66, 0.58);
		}
		col = mix(col, cob, plaza);
	}

	// sand / wet banks near water
	float sand = 1.0 - smoothstep(water_y + 0.3, water_y + 0.75, wpos.y + (n1 - 0.5) * 0.4);
	vec3 sandc = use_textures ? tex2(sand_tex, p / 2.0, nbig) : vec3(0.86, 0.78, 0.58);
	sandc = mix(sandc, vec3(0.87, 0.8, 0.63), 0.7) * (0.96 + 0.08 * nbig);   // soft low-contrast sand (the texture striped into moire)
	col = mix(col, sandc, sand);
	float wet = 1.0 - smoothstep(water_y - 0.4, water_y + 0.15, wpos.y);
	col = mix(col, col * vec3(0.66, 0.66, 0.62), wet);

	// stylised cliffs: faceted planes + soft warm-top / lavender-bottom gradient
	float slope = 1.0 - clamp(wnorm.y, 0.0, 1.0);
	float rock = smoothstep(0.30, 0.42, slope + (n1 - 0.5) * 0.16) * (1.0 - plaza);
	if (rock > 0.001) {
		vec3 fn = normalize(wnorm);
		vec3 rc;
		if (use_textures) {
			vec3 bw = pow(abs(fn), vec3(4.0));
			bw /= (bw.x + bw.y + bw.z);
			vec3 w3 = wpos / 8.0;      // v3: large soft painted planes instead of small scale-like tiles
			rc = texture(rock_tex, w3.zy).rgb * bw.x + texture(rock_tex, w3.xz).rgb * bw.y + texture(rock_tex, w3.xy).rgb * bw.z;
		} else {
			rc = vec3(0.6, 0.56, 0.52);
		}
		float gh = clamp((wpos.y + 2.0) / 30.0, 0.0, 1.0);
		// AD r86: Lookdev's rock_cliff set (tint-ready broad planes) in the kit's cream stone, so terrain rock and the cliff
		// kit read as one material where they meet; only a faint cool tone low down (no purple fish-scale mound)
		float rl = dot(rc, vec3(0.3, 0.59, 0.11));
		// warm sandstone with grey (no plum, no lavender: AD since r15): sandstone up top, a soft warm grey low down
		vec3 sand = vec3(0.78, 0.66, 0.50);
		vec3 greyst = vec3(0.64, 0.61, 0.57);
		rc = mix(greyst, sand, smoothstep(0.1, 0.7, gh)) * (0.62 + rl * 0.8);
		vec3 grad = mix(vec3(0.97, 0.93, 0.9), vec3(1.08, 1.0, 0.92), gh);      // warm throughout, a touch lighter high up
		rc *= grad;
		col = mix(col, rc, rock);
		rock_mask = rock;
		rock_fill = rc * vec3(0.30, 0.25, 0.19);
		// (v0.2, owner P4) no derivative-normal faceting here: on a GPU it drew thin dark lines along every cliff triangle edge
	}

	// rain: darker, glossier ground; puddle sheen on paths and cobbles
	float soak = wetness * (0.55 + 0.45 * max(path, plaza));
	col *= mix(1.0, 0.72, wetness);
	ALBEDO = col;
	if (use_textures) {
		NORMAL_MAP = nmap;
		NORMAL_MAP_DEPTH = 0.7 * (1.0 - rock);
	}
	// steep rock: the lavender sky ambient turned shaded sandstone faces violet (waterfall arc, r86): damp the ambient on rock
	// and give it a faint warm fill instead, so terrain rock matches the cliff-kit slabs (warm-grey bounce) in shade
	AO = mix(1.0, 0.3, rock_mask);
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = rock_fill * rock_mask;
	ROUGHNESS = mix(mix(0.92, 0.6, wet), 0.25, soak);
	SPECULAR = mix(0.3, 0.6, soak);
}
