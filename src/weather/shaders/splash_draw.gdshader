shader_type spatial;
render_mode unshaded, skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Billboard crown splash. COLOR.a carries the particle's age 0..1.
uniform vec3 tint : source_color = vec3(0.85, 0.9, 1.0);
uniform float opacity = 0.5;

void vertex() {
	// upright billboard around the particle origin (base sits on the ground)
	vec3 origin = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[0].xyz);
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z) + vec3(1e-5));
	vec3 world = origin + right * VERTEX.x * sc + vec3(0.0, (VERTEX.y + 0.5) * sc, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
}

void fragment() {
	float age = COLOR.a;
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;   // +y up
	float a = 0.0;
	if (COLOR.a <= 0.0) { discard; }
	// little crown: a few droplets flung up and out
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float ang = mix(-1.1, 1.1, fi / 4.0);
		vec2 dir = vec2(sin(ang), cos(ang));
		float t = age;
		vec2 c = vec2(0.0, -0.9) + dir * t * 0.9 + vec2(0.0, -1.6 * t * t);
		float d = length(p - c);
		a += smoothstep(0.13, 0.04, d) * (1.0 - t);
	}
	// base puff
	float base = smoothstep(0.55 + age * 0.3, 0.0, length((p - vec2(0.0, -0.85)) * vec2(1.0, 3.2)));
	a += base * (1.0 - age) * 0.6;
	ALBEDO = tint;
	ALPHA = clamp(a, 0.0, 1.0) * opacity;
}
