// Hearthvale housing: stylised PBR (Lookdev light model + texture-library maps) with per-room tints and the
// dithered cut-away used when the local player is inside. UVs on the kit are in metres (uv1_scale = 1 / tile_m).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://src/lookdev/shaders/lookdev_common.gdshaderinc"
#include "res://src/lookdev/shaders/lookdev_tex.gdshaderinc"

instance uniform vec4 roof_tint = vec4(0.05, 0.2, 0.24, 1.0);    // linear
instance uniform vec4 plaster_tint = vec4(0.92, 0.84, 0.7, 1.0); // linear
instance uniform float fade = 0.0;                                // 0 solid .. 1 cut away
instance uniform float cut_y = -1000.0;                           // world height kept below the cut

group_uniforms Surface;
uniform vec4 albedo : source_color = vec4(1.0);  // base colour (fallback when no texture set, or fixed tint)
uniform int tint_mode = 0;                       // 0 none, 1 plaster tint, 2 roof tint
uniform float roughness : hint_range(0.0, 1.0) = 0.85;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float base_dirt : hint_range(0.0, 1.0) = 0.0;   // darken toward the wall foot (object-space y 0.9 .. 1.6)
uniform float moss_amount : hint_range(0.0, 1.0) = 0.0; // roofs: moss creeping up from the eaves (UV.y = metres up the slope)
uniform vec3 moss_color : source_color = vec3(0.36, 0.44, 0.26);
uniform float saturation : hint_range(0.0, 2.0) = 0.96;
uniform float vcol_gamma : hint_range(0.3, 1.5) = 1.0;   // < 1 lifts mid-tone vertex colours (fabrics, painted props) to soft pastels
uniform float tint_gamma : hint_range(0.3, 1.5) = 1.0;   // same for the room tint (painted furniture)
uniform float soften : hint_range(0.0, 1.0) = 0.0;       // lifts the darkest texture lines (grain cracks, plank seams) to this luminance
group_uniforms Glow;
uniform bool is_glass = false;
uniform bool glass_inside = false;                       // room side of a window pane: soft painted view instead of the glow
uniform float night = 0.0;
uniform vec3 glow_color : source_color = vec3(1.0, 0.72, 0.38);
group_uniforms;
instance uniform float lamps_on = 1.0;                   // P71: outside panes glow only while a lamp in that house is lit (HouseView.set_windows_lit)

varying vec3 v_obj;
varying vec4 v_col;

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int idx = i.x + i.y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

void vertex() {
	v_obj = VERTEX;
	v_col = COLOR;
	LD_TEX_VERTEX
}

void fragment() {
	if (fade > 0.001 && ld_wpos.y > cut_y) {
		float f = fade * smoothstep(0.0, 0.35, ld_wpos.y - cut_y);
		if (f >= 0.999 || bayer4(FRAGCOORD.xy) < f) {
			discard;
		}
	}
	LdTex t = ld_tex_sample(UV, ld_wpos, ld_wnrm);
	vec3 ta = t.albedo;
	if (soften > 0.0) {
		float tl = dot(ta, vec3(0.299, 0.587, 0.114));
		ta *= mix(1.0, clamp(soften / max(tl, 0.02), 1.0, 3.0), 0.75);   // dark lines rise most of the way to the floor value
	}
	vec3 c = albedo.rgb * ta * pow(max(v_col.rgb, vec3(0.0)), vec3(vcol_gamma));
	if (tint_mode == 1) {
		c *= plaster_tint.rgb;
	} else if (tint_mode == 2) {
		c *= pow(max(roof_tint.rgb, vec3(0.0)), vec3(tint_gamma));
	}
	if (base_dirt > 0.0) {
		c *= 1.0 - base_dirt * (1.0 - smoothstep(0.9, 1.6, v_obj.y)) * 0.35;
	}
	if (moss_amount > 0.0) {
		float creep = 1.0 - smoothstep(0.25, 1.4 + moss_amount, 1.0 - UV.y); // glTF flips V: 1 - UV.y = metres up the slope
		float n = ld_fbm3(ld_wpos * 1.3);
		float m = smoothstep(0.55, 0.75, n * creep * (0.6 + moss_amount));
		c = mix(c, moss_color * (0.8 + 0.4 * t.albedo.g), m * 0.6);
	}
	// painted large-scale variation + a touch of saturation
	float n2 = ld_fbm3(ld_wpos * 0.9);
	c *= 0.95 + 0.1 * n2;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = max(mix(vec3(l), c, saturation), vec3(0.0));
	if (is_glass && glass_inside) {
		// soft view through the pane: sky gradient (day blue -> dusk peach/lavender) over rounded garden hills
		float h = smoothstep(1.45, 2.65, v_obj.y);
		vec3 day = mix(vec3(0.80, 0.88, 0.90), vec3(0.50, 0.68, 0.88), h);
		vec3 dusk = mix(vec3(1.0, 0.58, 0.34), vec3(0.34, 0.34, 0.62), smoothstep(0.0, 0.75, h));   // clear orange band at the horizon
		// P71: day -> dusk (night 0..0.5) -> deep night-blue with stars and a dark hill line (night 0.5..1)
		vec3 deep = mix(vec3(0.05, 0.07, 0.17), vec3(0.02, 0.03, 0.09), h);
		vec2 sp = floor(v_obj.xy * 46.0);
		float star = step(0.985, fract(sin(dot(sp, vec2(12.9898, 78.233))) * 43758.5453)) * smoothstep(1.7, 2.2, v_obj.y);
		deep += vec3(0.85, 0.88, 1.0) * star * (0.7 + 0.3 * sin(TIME * 1.7 + sp.x));
		float dusk_k = smoothstep(0.0, 0.5, night);
		float night_k = smoothstep(0.45, 1.0, night);
		vec3 sky = mix(mix(day, dusk * 0.8, dusk_k), deep, night_k);
		float hill = 1.62 + 0.07 * sin(v_obj.x * 5.0 + 1.0) + 0.04 * sin(v_obj.x * 11.0);
		vec3 green = mix(mix(vec3(0.42, 0.56, 0.36), vec3(0.20, 0.27, 0.28), dusk_k), vec3(0.015, 0.025, 0.04), night_k);
		sky = mix(green, sky, smoothstep(hill - 0.03, hill + 0.05, v_obj.y));
		ALBEDO = sky * 0.2;
		EMISSION = sky * mix(0.95, 0.6, night_k);
		ROUGHNESS = 1.0;      // no lamp hot-spots on the painted view
		SPECULAR = 0.0;
	} else if (is_glass) {
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		ALBEDO = mix(c * 0.55 + vec3(0.2, 0.25, 0.3) * fres, c * 0.15, night);
		EMISSION = glow_color * night * lamps_on * (1.6 + 0.25 * sin(TIME * 2.3 + ld_wpos.x * 1.3 + ld_wpos.z));
		ROUGHNESS = 0.12;
		SPECULAR = 0.6;
	} else {
		ALBEDO = c;
		ROUGHNESS = max(t.rough >= 0.0 ? t.rough : roughness, mix(0.62, 0.3, metallic)); // no plasticky glare on slate/plaster
		METALLIC = metallic;
		SPECULAR = 0.3;
		AO = t.ao;
		AO_LIGHT_AFFECT = 0.35;
		if (use_normal_tex) {
			NORMAL_MAP = t.nmap;
			NORMAL_MAP_DEPTH = normal_strength;
		}
	}
}

void light() {
	ld_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL,
			0.0, 0.0, vec3(0.0), 1.0, DIFFUSE_LIGHT, SPECULAR_LIGHT);
	float r = clamp(ROUGHNESS, 0.05, 1.0);
	vec3 H = normalize(LIGHT + VIEW);
	float ndh = clamp(dot(NORMAL, H), 0.0, 1.0);
	float spec = pow(ndh, mix(256.0, 8.0, r)) * (1.0 - r) * 1.2;
	SPECULAR_LIGHT += LIGHT_COLOR / PI * smoothstep(0.2, 0.6, spec) * ATTENUATION * (1.0 - r);
}
