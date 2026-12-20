shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform, fog_disabled, shadows_disabled;
// Velocity-aligned rain streak: the particle basis X = width axis length, Y = drop direction * length.
uniform vec3 tint : source_color = vec3(0.8, 0.86, 0.95);
uniform float opacity = 0.35;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[1].xyz;
	float w = length(MODEL_MATRIX[0].xyz);
	float dist = length(CAMERA_POSITION_WORLD - origin);
	w = (w > 0.0) ? max(w, dist * 0.0022) : 0.0;     // never thinner than ~1.5 px
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - origin);
	vec3 side = cross(normalize(axis + vec3(0.0, 1e-5, 0.0)), to_cam);
	side = normalize(side + vec3(1e-5)) * w;
	vec3 world = origin + side * VERTEX.x + axis * VERTEX.y;
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	float a = edge * mix(0.15, 1.0, smoothstep(0.0, 1.0, UV.y)) * COLOR.a * opacity;
	// fade drops right in front of the lens so they never smear the view
	float d = length(VERTEX);
	a *= smoothstep(0.6, 2.5, d);
	ALBEDO = tint;
	ALPHA = clamp(a, 0.0, 1.0);
}
