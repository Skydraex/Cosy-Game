// Hearthvale stylised skin (FACE_BRIEF §4.1) + face-space makeup layers. Used on every `skin` surface of a v2 character
// (face layers only where use_face = true: head, lids) and, with lip_mode, on a head's `lips` surface.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://assets/custom/characters/v2/kits/facestyle/face_light.gdshaderinc"
#include "res://assets/custom/characters/v2/kits/facestyle/face_makeup.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.94, 0.73, 0.57, 1.0);
uniform bool use_vertex_color = true;
uniform float vc_value_only = 0.0;     // 1 = use only the baked vertex-colour VALUE (drops baked blush/lip tints)
uniform bool use_face = false;
uniform bool lip_mode = false;
uniform float roughness : hint_range(0.0, 1.0) = 0.56;
uniform float specular : hint_range(0.0, 1.0) = 0.35;

varying vec2 v_face;
varying vec4 v_col;

void vertex() {
	v_face = UV2;
	v_col = COLOR;
}

void fragment() {
	vec3 c = albedo.rgb;
	if (use_vertex_color) {
		float lum = dot(v_col.rgb, vec3(0.299, 0.587, 0.114));
		c *= mix(v_col.rgb, vec3(mix(1.0, lum, 0.45)), vc_value_only);
	}
	float rough = roughness;
	float shine = 0.0;
	vec3 emit = vec3(0.0);
	if (lip_mode) {
		vec2 q = (v_face - mouth_c) / mouth_w;
		float la = smoothstep(0.0, 0.8, v_col.a);          // COLOR.a = distance from the lip border (FaceStyle) -> soft edge
		c = mix(albedo.rgb, lip_colour(q, lip_natural.rgb), la);
		rough = mix(roughness, lip_rough(q), la);
	} else if (use_face) {
		face_makeup(v_face, c, shine, emit);
		rough = mix(rough, 0.3, shine * 0.6);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = lip_mode ? mix(specular, mix(0.4, 0.75, lip_gloss), smoothstep(0.0, 0.8, v_col.a)) : specular;
	EMISSION = emit;
}

void light() {
	face_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, ROUGHNESS, SPECULAR_AMOUNT, ALBEDO, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
