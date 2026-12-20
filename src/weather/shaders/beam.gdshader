shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;
// Crepuscular sunbeam: a long quad billboarded around the light direction (instance basis Y = beam axis
// scaled by length, basis X length = width). INSTANCE_CUSTOM.x = random phase.
uniform vec3 tint : source_color = vec3(1.0, 0.92, 0.7);
uniform float intensity = 0.0;

varying float v_phase;
void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[1].xyz;
	float w = length(MODEL_MATRIX[0].xyz);
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - origin);
	vec3 side = normalize(cross(normalize(axis), to_cam) + vec3(1e-5)) * w;
	vec3 world = origin + side * VERTEX.x + axis * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	v_phase = INSTANCE_CUSTOM.x;
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float along = UV.y;                       // 0 = high in the sky, 1 = ground end
	float core = pow(1.0 - abs(x), 2.2);
	float ends = smoothstep(0.0, 0.35, along) * smoothstep(1.0, 0.6, along);
	float pulse = 0.65 + 0.35 * sin(TIME * 0.35 + v_phase * 6.28);
	float d = length(VERTEX);
	float near = smoothstep(4.0, 18.0, d);
	ALBEDO = tint * core * ends * pulse * intensity * near * 0.22;
}
