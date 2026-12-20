shader_type spatial;
render_mode unshaded, skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Soft painterly fog puff, camera-facing. Fades where it meets geometry (soft particle) and near the camera.
uniform vec3 tint : source_color = vec3(0.9, 0.92, 0.95);
uniform float opacity = 0.35;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying float v_seed;
void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[0].xyz);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = origin + right * VERTEX.x * sc * 1.6 + up * VERTEX.y * sc * 0.6;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	v_seed = INSTANCE_CUSTOM.x;
}

float f_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float f_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(f_hash(i), f_hash(i + vec2(1, 0)), u.x), mix(f_hash(i + vec2(0, 1)), f_hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n = f_noise(UV * 3.0 + vec2(v_seed * 17.0, TIME * 0.03)) * 0.6 + f_noise(UV * 7.0 - vec2(TIME * 0.05, v_seed * 9.0)) * 0.4;
	float a = smoothstep(1.0, 0.15, r + (n - 0.5) * 0.55);
	a *= smoothstep(-1.0, -0.2, p.y + n * 0.3) * 0.8 + 0.2;   // flatter, denser bottom
	// soft intersection with the ground / props
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 upos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float scene_z = -upos.z / upos.w;
	float frag_z = -VERTEX.z;
	a *= clamp((scene_z - frag_z) / 3.0, 0.0, 1.0);
	// near-camera fade so you can always see your character
	a *= smoothstep(3.0, 12.0, frag_z);
	ALBEDO = tint;
	ALPHA = clamp(a * COLOR.a * opacity, 0.0, 1.0);
}
