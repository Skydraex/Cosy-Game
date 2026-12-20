// Hearthvale face/skin light model (FACE_BRIEF §4.1): wrapped soft terminator, warm SSS-lite band, lavender lift on the
// shadow side (never grey), soft broad specular, warm rim on the lit side only. Shared by face_skin / face_lips.
uniform vec4 sss_color : source_color = vec4(0.88, 0.42, 0.31, 1.0);
uniform float sss_amount : hint_range(0.0, 1.0) = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.78, 0.70, 0.86, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.82, 0.72, 1.0);
uniform float rim_amount : hint_range(0.0, 1.0) = 0.15;
uniform float wrap : hint_range(0.0, 1.0) = 0.4;

void face_light(vec3 N, vec3 L, vec3 V, vec3 lc, float att, float rough, float spec,
		inout vec3 dl, inout vec3 sl) {
	float ndl = dot(N, L);
	float nw = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	float d = smoothstep(0.0, 0.55, nw);
	float lit = d * att;
	vec3 c = lc / PI;
	dl += c * lit;
	dl += c * (1.0 - lit) * shadow_tint.rgb * 0.10;                       // lavender lift, not grey
	float band = smoothstep(0.08, 0.28, nw) * (1.0 - smoothstep(0.28, 0.52, nw));
	dl += c * sss_color.rgb * band * sss_amount * mix(0.5, 1.0, att);     // warm terminator
	vec3 H = normalize(L + V);
	float g = mix(90.0, 6.0, clamp(rough, 0.0, 1.0));
	sl += c * pow(max(dot(N, H), 0.0), g) * spec * (g + 2.0) / 8.0 * lit * 0.35;
	float fr = pow(1.0 - clamp(dot(N, V), 0.0, 1.0), 3.5);
	sl += c * rim_color.rgb * fr * rim_amount * smoothstep(0.0, 0.3, ndl) * att;
}
