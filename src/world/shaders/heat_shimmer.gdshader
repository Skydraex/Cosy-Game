shader_type spatial;
// Heat haze over the Great Hearth: a faint screen-space ripple that fades out towards the card's edges.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float strength = 0.006;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], MODEL_MATRIX[1], vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, MODEL_MATRIX[1].xyz)), 0.0), MODEL_MATRIX[3]);
}
void fragment() {
	float edge = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x) * smoothstep(0.0, 0.25, 1.0 - UV.y) * smoothstep(1.0, 0.6, 1.0 - UV.y);
	vec2 off = vec2(sin(UV.y * 22.0 - TIME * 5.0), cos(UV.y * 17.0 - TIME * 4.0)) * strength * edge;
	ALBEDO = texture(screen, SCREEN_UV + off).rgb;
	ALPHA = edge;
}
