// Hearthvale stylised skin (FACE_BRIEF §4.1) + face-space makeup layers. Used on every `skin` surface of a v2 character
// (face layers only where use_face = true: head, lids) and, with lip_mode, on a head's `lips` surface.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://assets/custom/characters/v2/kits/facestyle/face_light.gdshaderinc"
#include "res://assets/custom/characters/v2/kits/facestyle/face_makeup.gdshaderinc"

uniform vec4 albedo : source_color = vec4(0.94, 0.73, 0.57, 1.0);
uniform bool use_vertex_color = true;
uniform float vc_value_only = 0.0;     // 1 = use only the baked vertex-colour VALUE (drops baked blush/lip tints)
uniform float vc_amount = 0.45;       // how much of the baked value shading is kept on the face (less on deep tones: no dark mask)
uniform bool use_face = false;
uniform bool lip_mode = false;
uniform float roughness : hint_range(0.0, 1.0) = 0.56;
uniform float specular : hint_range(0.0, 1.0) = 0.35;

// Rendering & Lighting (SPEC v26): engine screen-space SSS on skin (Forward+), set per preset; 0 = previous look exactly.
global uniform float hv_skin_sss;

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
		c *= mix(v_col.rgb, vec3(mix(1.0, lum, vc_amount)), vc_value_only);
	}
	float rough = roughness;
	float shine = 0.0;
	vec3 emit = vec3(0.0);
	float lm = 0.0;
	vec2 lq = (v_face - mouth_c) / mouth_w;
	if (lip_mode) {
		lm = lip_mask(lq);
	} else if (use_face) {
		face_makeup(v_face, c, shine, emit);
		rough = mix(rough, 0.42, shine * 0.35);
		lm = lip_paint * lip_mask(lq) * step(abs(v_face.x), 0.2);
	}
	if (lm > 0.0) {
		c = mix(c, lip_colour(lq, lip_natural.rgb), lm);
		rough = mix(rough, lip_rough(lq), lm);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = mix(specular, mix(0.4, 0.75, lip_gloss), lm);
	EMISSION = emit;
#if CURRENT_RENDERER == RENDERER_FORWARD_PLUS
	SSS_STRENGTH = sss_amount * 0.6 * hv_skin_sss * (1.0 - lm);   // soft light bleed in the skin, lips stay crisp
#endif
}

void light() {
	face_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, ROUGHNESS, SPECULAR_AMOUNT, ALBEDO, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
