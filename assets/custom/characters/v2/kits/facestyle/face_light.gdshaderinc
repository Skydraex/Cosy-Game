// Hearthvale face/skin light model (FACE_BRIEF §4.1): wrapped soft terminator, warm SSS-lite band, lavender lift on the
// shadow side (never grey), soft broad specular, warm rim on the lit side only. Shared by face_skin / face_lips.
uniform vec4 sss_color : source_color = vec4(0.88, 0.42, 0.31, 1.0);
uniform float sss_amount : hint_range(0.0, 1.0) = 0.3;
uniform vec4 shadow_tint : source_color = vec4(0.78, 0.70, 0.86, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.82, 0.72, 1.0);
uniform float rim_amount : hint_range(0.0, 1.0) = 0.15;
uniform float wrap : hint_range(0.0, 1.0) = 0.4;

uniform float shadow_lift : hint_range(0.0, 0.5) = 0.08;   // shadow-side lift (more, and warm plum, on deep tones: never black)
uniform float sheen_tint : hint_range(0.0, 1.0) = 0.6;      // how much the sheen takes the skin hue
uniform float lit_floor : hint_range(0.0, 0.5) = 0.0;     // minimum diffuse on the shadow side (deep tones: sockets / nose sides never go near-black)
uniform float spec_soft : hint_range(0.0, 1.0) = 0.10;   // peak of the broad skin sheen (deeper tones get a little more)

void face_light(vec3 N, vec3 L, vec3 V, vec3 lc, float att, float rough, float spec, vec3 alb,
		inout vec3 dl, inout vec3 sl) {
	float ndl = dot(N, L);
	float nw = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	// soft wide terminator, but the lit side still rolls off like Lambert so several lights never stack to white
	float d = smoothstep(0.0, 0.6, nw) * mix(0.52, 0.82, clamp(ndl, 0.0, 1.0));
	float lit = max(d * att, lit_floor * smoothstep(-0.9, 0.2, ndl));
	vec3 c = lc / PI;
	dl += c * lit;
	dl += c * (1.0 - smoothstep(0.0, 0.6, nw) * att) * shadow_tint.rgb * shadow_lift;   // lavender lift, not grey
	float band = smoothstep(0.06, 0.26, nw) * (1.0 - smoothstep(0.26, 0.50, nw));
	dl += c * sss_color.rgb * band * sss_amount * 0.45 * mix(0.5, 1.0, att);     // warm terminator
	vec3 H = normalize(L + V);
	float g = mix(34.0, 8.0, clamp(rough * 1.4, 0.0, 1.0));                      // broad and soft; glossy lips get a tighter lobe
	float pk = mix(0.15, spec_soft, smoothstep(0.12, 0.45, rough));
	// skin sheen takes the skin's own hue (no white plastic patches on deep tones); glossy lips keep a clean highlight
	vec3 tint = mix(vec3(1.0), alb / max(max(alb.r, max(alb.g, alb.b)), 0.05), sheen_tint * smoothstep(0.12, 0.45, rough));
	sl += c * tint * pow(max(dot(N, H), 0.0), g) * pk * spec * 2.0 * lit;
	float fr = pow(1.0 - clamp(dot(N, V), 0.0, 1.0), 3.5);
	sl += c * rim_color.rgb * fr * rim_amount * 0.6 * smoothstep(0.0, 0.3, ndl) * att;
}
