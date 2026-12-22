// Hearthvale Eye kit: tintable painted iris (use on material "kit_iris" of kits/eyes/eyes_<build>.glb).
// iris_mask.png: R = painted value detail, G = lighter inner ring, B = pupil, A = iris coverage (sclera outside).
// Colour slots (sRGB): brown 3A2216/7A4A26/C88A4A  hazel 3B3118/7C6A2E/C9A24E  green 183A26/3F8A4E/9CCB6A
//                      blue 1A2C5A/3D72B8/8EC4EE  grey 2E3644/6E7E94/B8C6D6  amber 4A2A0E/B8701E/F2B850
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D iris_mask : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec4 iris_outer : source_color = vec4(0.094, 0.227, 0.149, 1.0);
uniform vec4 iris_mid : source_color = vec4(0.247, 0.541, 0.306, 1.0);
uniform vec4 iris_inner : source_color = vec4(0.612, 0.796, 0.416, 1.0);
uniform vec4 sclera : source_color = vec4(0.957, 0.933, 0.910, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec4 m = texture(iris_mask, UV);
	float t = m.r;
	vec3 c = t < 0.55 ? mix(iris_outer.rgb, iris_mid.rgb, t / 0.55) : mix(iris_mid.rgb, iris_inner.rgb, clamp((t - 0.55) / 0.45, 0.0, 1.0));
	c = mix(c, iris_inner.rgb, 0.35 * m.g);
	c = mix(c, vec3(0.02, 0.015, 0.018), m.b);
	ALBEDO = mix(sclera.rgb, c, m.a);
	ROUGHNESS = roughness;
	SPECULAR = 0.25;
}
