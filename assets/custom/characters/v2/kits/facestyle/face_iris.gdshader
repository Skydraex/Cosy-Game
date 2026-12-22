// Hearthvale iris (FACE_BRIEF §4.3): the eye kit's painted iris_mask detail, any colour (per eye -> heterochromia), pupil size +
// fun pupil shapes, soft limbal ring, brighter lower crescent with a little emission, two soft catch-lights (same side in both eyes).
// Works on a radial iris disc (kit_iris, UV centre 0.5) and on the v2 body's planar-UV `eye` surface (uv_c / uv_r set by FaceStyle).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;   // kit iris discs are concave / double-sided

uniform sampler2D iris_mask : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec4 iris_outer : source_color = vec4(0.094, 0.227, 0.149, 1.0);
uniform vec4 iris_mid : source_color = vec4(0.247, 0.541, 0.306, 1.0);
uniform vec4 iris_inner : source_color = vec4(0.612, 0.796, 0.416, 1.0);
uniform vec4 sclera : source_color = vec4(0.953, 0.925, 0.894, 1.0);
uniform vec2 uv_c = vec2(0.5, 0.5);     // iris centre in UV
uniform vec2 uv_r = vec2(0.463, 0.463); // iris radius in UV (per axis)
uniform float up_sign = -1.0;           // UV.y direction of "up" on the eye
uniform float pupil : hint_range(0.0, 1.0) = 0.5;
uniform int pupil_style = 0;            // 0 round 1 heart 2 star 3 flower 4 cat-slit
uniform float sparkle : hint_range(0.0, 1.0) = 0.8;
uniform bool catchlights = true;
uniform bool plain = false;             // eye/face kit default look: the kit's painted mask as authored (own pupil, rim), kit decals do the catch-lights
uniform float lid_shade : hint_range(0.0, 1.0) = 0.0;   // upper-lid shadow on the iris top (heads without a LidShadow mesh)

float heart(vec2 p) {
	p.y = -p.y * 1.1 + 0.3;
	p.x = abs(p.x);
	float a = atan(p.x, p.y) / PI;
	float h = abs(a);
	float d = (13.0 * h - 22.0 * h * h + 10.0 * h * h * h) / (6.0 - 5.0 * h);
	return length(p) * 1.9 - d;
}

void fragment() {
	if (plain) {
		vec4 pm0 = texture(iris_mask, UV);
		float pt = pm0.r;
		vec3 pc = pt < 0.55 ? mix(iris_outer.rgb, iris_mid.rgb, pt / 0.55) : mix(iris_mid.rgb, iris_inner.rgb, clamp((pt - 0.55) / 0.45, 0.0, 1.0));
		pc = mix(pc, iris_inner.rgb, 0.35 * pm0.g);
		pc = mix(pc, vec3(0.02, 0.015, 0.018), pm0.b);
		ALBEDO = mix(sclera.rgb, pc, pm0.a);
		EMISSION = pc * pm0.a * 0.05;
		ROUGHNESS = 0.35;
		SPECULAR = 0.25;
	} else {
	vec2 q = (UV - uv_c) / uv_r;              // iris units, |q| = 1 at the iris edge
	q.y *= up_sign;                           // q.y > 0 = up
	float rho = length(q);
	float ang = atan(q.y, q.x);
	float rp = mix(0.26, 0.48, pupil);
	// sample the painted detail outside the baked pupil, so our own pupil shape can sit on top
	float rs = 0.34 + rho * (1.0 - 0.34);
	vec2 dir = rho > 1e-4 ? q / rho : vec2(0.0);
	vec4 m = texture(iris_mask, vec2(0.5) + vec2(dir.x, -dir.y) * (rs / 1.08) * 0.5);
	float t = m.r;
	vec3 c = t < 0.55 ? mix(iris_outer.rgb, iris_mid.rgb, t / 0.55) : mix(iris_mid.rgb, iris_inner.rgb, clamp((t - 0.55) / 0.45, 0.0, 1.0));
	c = mix(c, iris_inner.rgb, 0.35 * m.g);
	c = mix(c, c * 0.6, smoothstep(0.80, 1.0, rho) * 0.75);                 // soft limbal ring
	c = mix(c, min(iris_inner.rgb * 1.15, vec3(1.0)), smoothstep(-0.1, -0.8, q.y) * smoothstep(0.35, 0.75, rho) * 0.35);  // lower crescent
	// pupil
	float pd;
	if (pupil_style == 1) pd = heart(q / (rp * 1.25));
	else if (pupil_style == 2) pd = rho / rp - (0.62 + 0.38 * pow(abs(cos(ang * 2.5)), 3.0));
	else if (pupil_style == 3) pd = rho / rp - (0.72 + 0.28 * abs(cos(ang * 3.0)));
	else if (pupil_style == 4) pd = length(q / vec2(rp * 0.32, rp * 1.65)) - 1.0;
	else pd = rho / rp - 1.0;
	float pm = 1.0 - smoothstep(-0.10, 0.06, pd);
	c = mix(c, vec3(0.06, 0.045, 0.055), pm);
	float cover = 1.0 - smoothstep(0.985, 1.04, rho);
	c *= mix(vec3(1.0), vec3(0.58, 0.54, 0.68), smoothstep(0.25, 1.0, q.y) * lid_shade);
	vec3 col = mix(sclera.rgb, c, cover);
	vec3 emit = c * cover * 0.07 * smoothstep(0.2, -0.6, q.y);
	if (catchlights) {
		float big = 1.0 - smoothstep(0.22, 0.30, length(q - vec2(-0.30, 0.34)));
		float small = 1.0 - smoothstep(0.05, 0.09, length(q - vec2(0.34, -0.30)));
		float cl = max(big, small) * sparkle * cover;
		col = mix(col, vec3(1.0), cl * 0.95);
		emit += vec3(1.0) * cl * 0.9;
	}
	ALBEDO = col;
	EMISSION = emit;
	ROUGHNESS = 0.15;
	SPECULAR = 0.4;
	}
}
