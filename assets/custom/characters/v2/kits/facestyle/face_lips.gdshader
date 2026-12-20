// Lip overlay for the eye/face kit `Lips` mesh (kit_lips): keeps the kit's painted lip SHAPE (alpha of lips.png) and value,
// recoloured with the player's lip colour / finish / style. UV frame: x in [-lip_frame, lip_frame] m, y rel. mouth line (V flipped by glTF).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://assets/custom/characters/v2/kits/facestyle/face_light.gdshaderinc"
#include "res://assets/custom/characters/v2/kits/facestyle/face_makeup.gdshaderinc"

uniform sampler2D lips_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform float kit_half_w = 0.031;   // lip half-width (m), set from the Lips mesh
uniform float lip_frame = 0.045;    // eye/face kit lips UV frame half-size (m)

void fragment() {
	vec4 t = texture(lips_tex, UV);
	vec2 q = vec2(UV.x - 0.5, 0.5 - UV.y) * (2.0 * lip_frame) / kit_half_w;
	float shade = dot(t.rgb, vec3(0.299, 0.587, 0.114)) / 0.47;
	vec3 c = lip_colour(q, lip_natural.rgb) * clamp(mix(1.0, shade, 0.6), 0.6, 1.3);
	ALBEDO = c;
	ALPHA = t.a;
	ROUGHNESS = lip_rough(q);
	SPECULAR = mix(0.4, 0.75, lip_gloss);
}

void light() {
	face_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, ROUGHNESS, SPECULAR_AMOUNT, ALBEDO, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
