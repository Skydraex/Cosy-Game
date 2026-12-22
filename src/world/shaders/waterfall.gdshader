shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled;
// Hearthvale waterfall ribbon (Water specialist, v2). UV.y runs top -> bottom, UV.x across.
// Three layered sheets falling at different speeds over a translucent teal body, soft ragged edges,
// a bright lip at the top and churned foam at the foot. Soft shapes only: no hard streak lines.

uniform vec3 water_col : source_color = vec3(0.36, 0.78, 0.80);
uniform vec3 foam_col : source_color = vec3(0.918, 0.969, 0.949);
uniform float night = 0.0;
uniform float fall_speed = 1.0;

float wf_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float wf_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(wf_hash(i), wf_hash(i + vec2(1.0, 0.0)), u.x), mix(wf_hash(i + vec2(0.0, 1.0)), wf_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// long soft strands: noise stretched down the fall, bent by a slower wobble
float sheet(vec2 uv, float cols, float rows, float speed, float seed) {
	float wob = wf_noise(vec2(uv.x * 3.0 + seed, uv.y * 1.5 - TIME * speed * 0.35)) - 0.5;
	// water speeds up as it falls: stretch time with uv.y
	float y = pow(uv.y, 0.75) * rows - TIME * speed;
	float a = wf_noise(vec2(uv.x * cols + wob * 1.6 + seed * 7.0, y));
	float b = wf_noise(vec2(uv.x * cols * 2.1 - wob + seed * 3.0, y * 1.7 + 4.0));
	return a * 0.65 + b * 0.35;
}

void fragment() {
	vec2 uv = clamp(UV, vec2(0.0005), vec2(0.9995));      // MSAA can push UV just outside 0..1 (pow of a negative = black specks)
	float sp = 1.5 * fall_speed;
	float s1 = sheet(uv, 7.0, 1.6, sp, 0.0);                 // broad back sheet
	float s2 = sheet(uv, 13.0, 2.4, sp * 1.35, 1.7);         // mid strands
	float s3 = sheet(uv, 24.0, 3.6, sp * 1.8, 4.1);          // fine fast front strands
	float foam = smoothstep(0.50, 0.78, s1) * 0.45 + smoothstep(0.52, 0.80, s2) * 0.45 + smoothstep(0.58, 0.82, s3) * 0.35;
	// bright lip where it leaves the rock, churn where it lands (ragged, moving)
	float lip = smoothstep(0.10, 0.0, uv.y) * 0.7;
	float foot_n = wf_noise(vec2(uv.x * 9.0, TIME * 1.4));
	float foot = smoothstep(0.78 - foot_n * 0.10, 1.0, uv.y);
	foam = clamp(foam + lip + foot * 1.2, 0.0, 1.0);
	vec3 body = mix(water_col * 0.85, water_col, s1);
	vec3 c = mix(body, foam_col, foam);
	// ragged soft sides
	float side_n = wf_noise(vec2(uv.y * 5.0 - TIME * sp * 0.6, uv.x * 2.0)) * 0.10;
	float edge = smoothstep(0.0, 0.10 + side_n, uv.x) * smoothstep(1.0, 0.90 - side_n, uv.x);
	float day = mix(1.0, 0.42, night);
	ALBEDO = c * 0.55;
	EMISSION = c * (0.50 * day) + vec3(0.03, 0.05, 0.10) * night * foam;
	ROUGHNESS = 0.45;
	SPECULAR = 0.2;
	ALPHA = clamp((0.50 + foam * 0.50) * edge, 0.0, 1.0);
}
