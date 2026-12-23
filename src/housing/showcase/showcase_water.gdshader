shader_type spatial;
// SPEC v24 aquarium water: soft teal tint, brighter toward the top, drifting caustic ripples. Transparent, no depth write.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform vec4 deep : source_color = vec4(0.36, 0.66, 0.72, 0.34);
uniform vec4 shallow : source_color = vec4(0.7, 0.9, 0.9, 0.18);

varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
}

void fragment() {
	float h = clamp(v_obj.y * 1.5 + 0.5, 0.0, 1.0);
	vec4 c = mix(deep, shallow, h);
	vec2 p = v_obj.xz * 9.0 + vec2(v_obj.y * 3.0);
	float caustic = sin(p.x + TIME * 0.9) * sin(p.y * 1.3 - TIME * 0.7) + sin((p.x + p.y) * 0.7 + TIME * 0.5);
	caustic = smoothstep(1.0, 1.9, caustic);
	ALBEDO = c.rgb + vec3(caustic) * 0.12;
	ALPHA = c.a + caustic * 0.05;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
