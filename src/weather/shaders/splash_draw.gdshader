shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Billboard crown splash. COLOR.a carries the particle's age 0..1.
uniform vec3 tint : source_color = vec3(0.85, 0.9, 1.0);
uniform float opacity = 0.5;

void vertex() {
	// spherical billboard around the particle origin
	mat4 mv = VIEW_MATRIX * MODEL_MATRIX;
	float sc = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(vec4(sc, 0, 0, 0), vec4(0, sc, 0, 0), vec4(0, 0, sc, 0), mv[3]);
}

void fragment() {
	float age = COLOR.a;
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;   // +y up
	float a = 0.0;
	// little crown: a few droplets flung up and out
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float ang = mix(-1.1, 1.1, fi / 4.0);
		vec2 dir = vec2(sin(ang), cos(ang));
		float t = age;
		vec2 c = vec2(0.0, -0.75) + dir * t * 0.9 + vec2(0.0, -1.6 * t * t);
		float d = length(p - c);
		a += smoothstep(0.13, 0.04, d) * (1.0 - t);
	}
	// base puff
	float base = smoothstep(0.55 + age * 0.3, 0.0, length((p - vec2(0.0, -0.85)) * vec2(1.0, 3.2)));
	a += base * (1.0 - age) * 0.6;
	ALBEDO = tint;
	ALPHA = clamp(a, 0.0, 1.0) * opacity;
}
