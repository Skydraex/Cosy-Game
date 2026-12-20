// Soft expanding water ring for duck wakes, frog plops and landing splashes.
// Driven per instance by INSTANCE_CUSTOM.x = age 0..1 (MultiMesh), or the `age` uniform.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.92, 0.97, 1.0, 1.0);
uniform float strength = 0.55;

varying float v_age;

void vertex() {
	v_age = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float age = v_age;
	float ring_r = mix(0.25, 0.92, sqrt(age));
	float w = mix(0.10, 0.05, age);
	float ring = smoothstep(w, 0.0, abs(r - ring_r));
	float inner = smoothstep(w * 1.5, 0.0, abs(r - ring_r * 0.6)) * 0.45 * (1.0 - age);
	float a = (ring + inner) * (1.0 - age) * (1.0 - age) * strength;
	if (r > 1.0) { a = 0.0; }
	ALBEDO = tint.rgb;
	ALPHA = a * tint.a;
}
