// Lip overlay for the eye/face kit `Lips` mesh (kit_lips): keeps the kit's painted lip SHAPE (alpha of lips.png) and value,
// recoloured with the player's lip colour / finish / style. UV frame: x in [-lip_frame, lip_frame] m, y rel. mouth line (V flipped by glTF).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

#include "res://assets/custom/characters/v2/kits/facestyle/face_light.gdshaderinc"
#include "res://assets/custom/characters/v2/kits/facestyle/face_makeup.gdshaderinc"

uniform sampler2D lips_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform float kit_half_w = 0.031;   // lip half-width (m), set from the Lips mesh
uniform float lip_frame = 0.045;    // eye/face kit lips UV frame half-size (m)
uniform float child_soft = 0.0;    // 1 = child mouth: painted lips 80 % size, colour close to the skin, soft edge, no gloss
uniform vec4 skin_tone : source_color = vec4(0.94, 0.73, 0.57, 1.0);
uniform bool tex_natural = true;    // bare lip = the kit's own painted lip colour (approved soft rose); lipstick mixes over it

void fragment() {
	vec2 luv = mix(UV, (UV - 0.5) / 0.8 + 0.5, child_soft);          // child: sample outward = smaller painted lips
	vec4 t = texture(lips_tex, luv);
	t.a *= step(abs(luv.x - 0.5), 0.5) * step(abs(luv.y - 0.5), 0.5);
	vec2 q = vec2(luv.x - 0.5, 0.5 - luv.y) * (2.0 * lip_frame) / kit_half_w;
	float shade = dot(t.rgb, vec3(0.299, 0.587, 0.114)) / 0.47;
	vec3 c = tex_natural ? mix(lip_colour(q, t.rgb), lip_colour(q, t.rgb) * clamp(shade, 0.7, 1.2), lip_amt * 0.5)
		: lip_colour(q, lip_natural.rgb) * clamp(mix(1.0, shade, 0.6), 0.6, 1.3);
	c = mix(c, mix(skin_tone.rgb, c, 0.45), child_soft);               // child: a soft rosy mouth, not a shaped lip
	ALBEDO = c;
	ALPHA = mix(t.a, smoothstep(0.15, 0.95, t.a) * 0.85, child_soft);
	float gl = lip_amt > 0.001 ? lip_gloss : 0.25;          // bare lips: satin, never a gloss streak
	ROUGHNESS = lip_amt > 0.001 ? lip_rough(q) : mix(0.55, 0.7, child_soft);
	SPECULAR = mix(0.3, 0.7, gl);
}

void light() {
	face_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, ROUGHNESS, SPECULAR_AMOUNT, ALBEDO, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
