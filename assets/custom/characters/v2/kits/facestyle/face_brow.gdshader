// Hearthvale brows: 12 procedural shapes inside a brow strip (U inner->tail, V bottom->top), soft alpha edge + hair strokes,
// colour = hair darkened (or free). Kit strips (kit_brow) use UV (V flipped by glTF); the v2 body's Brows use strip coords in UV2.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform vec4 brow_col : source_color = vec4(0.30, 0.18, 0.11, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.9;
uniform float thick : hint_range(0.0, 1.0) = 0.5;
uniform int shape = 0;
uniform bool use_uv2 = false;
uniform float strip_arched = 0.0;   // 1 = the strip mesh already carries the arch (eye/face kit)
varying vec2 v_s;

void vertex() { v_s = use_uv2 ? UV2 : vec2(UV.x, 1.0 - UV.y); }

#include "res://assets/custom/characters/v2/kits/facestyle/face_brow_shape.gdshaderinc"

void fragment() {
	vec2 ba = brow_alpha(v_s, shape, thick, strip_arched);
	float u = clamp(v_s.x, 0.0, 1.0);
	ALBEDO = brow_col.rgb * (0.94 + 0.08 * ba.y - 0.06 * (1.0 - u));
	ALPHA = ba.x * opacity;
	ROUGHNESS = 0.7;
	SPECULAR = 0.15;
}
