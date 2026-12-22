shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, ambient_light_disabled, shadows_disabled;
// Hearthvale fountain water (Water specialist), a sibling of the lake shader for small built water: basins, bowls,
// falling streams and jets. Flat faces = clear water you can see the basin floor through, with rings spreading from
// the middle, a soft foam lip and sparkles. Steep faces = translucent falling sheets with soft moving strands.
// Same uniform names as Lookdev's water_accent, so it is a drop-in. Set by WorldWater.dress_fountain().

uniform sampler2D ripple_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D pattern_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec4 deep_color : source_color = vec4(0.18, 0.61, 0.67, 0.78);
uniform vec4 shallow_color : source_color = vec4(0.42, 0.82, 0.77, 0.50);
uniform vec4 sky_color : source_color = vec4(0.80, 0.93, 1.0, 1.0);
uniform vec4 ripple_color : source_color = vec4(0.92, 0.97, 0.95, 1.0);
uniform float radius = 1.0;                 // object-space radius of the whole water mesh (outer basin)
uniform float ring_amount : hint_range(0.0, 1.0) = 0.8;
uniform float sparkle_amount : hint_range(0.0, 3.0) = 1.0;
uniform float refraction : hint_range(0.0, 0.05) = 0.022;
uniform float fall_speed = 1.5;
uniform float night = 0.0;

varying vec3 v_world;
varying vec3 v_obj;
varying float v_vert;       // 1 on steep faces (falling water, jets), 0 on flat surfaces
varying float glint;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_obj = VERTEX;
	v_vert = 1.0 - smoothstep(0.45, 0.8, abs(normalize(mat3(MODEL_MATRIX) * NORMAL).y));
}

void fragment() {
	float t = TIME;
	vec2 p = v_world.xz;
	float r_m = length(v_obj.xz);
	float edge = clamp(r_m / max(radius, 0.01), 0.0, 1.0);
	vec3 up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float day = mix(1.0, 0.45, night);

	// ---------------- flat water
	vec2 n2 = (texture(ripple_normal, p * 0.31 + vec2(t * 0.03, t * 0.02)).xy * 2.0 - 1.0)
			+ (texture(ripple_normal, p.yx * 0.17 - vec2(t * 0.02, -t * 0.026)).xy * 2.0 - 1.0);
	// rings spreading outwards from the pedestal, where the streams keep landing
	float wave = sin(r_m * 7.0 - t * 2.6);
	vec2 rdir = normalize(v_obj.xz + vec2(0.0001));
	n2 += rdir * wave * 0.9 * ring_amount;
	vec3 nw = normalize(vec3(n2.x * 0.22, 1.0, n2.y * 0.22));
	vec3 nv = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float ndv = clamp(dot(nv, VIEW), 0.0, 1.0);
	float fres = 0.04 + 0.96 * pow(1.0 - ndv, 4.0);
	vec2 ruv = clamp(SCREEN_UV + nw.xz * refraction, vec2(0.002), vec2(0.998));
	vec3 bed = texture(screen_tex, ruv).rgb;
	float lace = (textureLod(pattern_tex, p * 0.35 + vec2(t * 0.03, -t * 0.02), 1.0).r + textureLod(pattern_tex, p.yx * 0.6 - vec2(t * 0.04, t * 0.03), 1.0).r) * 0.5;
	// caustic web on the basin floor
	float c1 = texture(pattern_tex, p * 0.45 + vec2(t * 0.03, t * 0.02)).r;
	float c2 = texture(pattern_tex, p * 0.6 + vec2(-t * 0.025, t * 0.03) + 0.37).r;
	bed += bed * vec3(0.9, 1.0, 0.85) * (1.0 - smoothstep(0.0, 0.28, min(c1, c2))) * 0.55 * day;
	// light aqua tint, a touch deeper toward the middle
	float body = mix(shallow_color.a, deep_color.a, smoothstep(1.0, 0.2, edge));
	vec3 tint = mix(shallow_color.rgb, deep_color.rgb, smoothstep(1.0, 0.2, edge));
	vec3 flat_col = mix(bed * shallow_color.rgb * 1.15, tint * (0.55 + 0.45 * day), body);
	// soft ring crests + a foam lip against the rim
	float crest = smoothstep(0.35, 1.0, wave) * ring_amount * 0.5 * smoothstep(0.1, 0.5, lace + 0.15);
	float lip = smoothstep(0.86, 0.975, edge) * (0.55 + 0.45 * smoothstep(0.15, 0.5, lace));
	float foam = clamp(crest + lip, 0.0, 1.0);
	flat_col = mix(flat_col, sky_color.rgb * day, clamp(fres * 0.75 + 0.06, 0.0, 1.0));
	flat_col = mix(flat_col, ripple_color.rgb * (0.6 + 0.4 * day), foam);
	float tw = textureLod(pattern_tex, p * 0.5 + vec2(t * 0.05, t * 0.03), 1.0).r * textureLod(pattern_tex, p.yx * 0.37 - vec2(t * 0.04, -t * 0.03), 1.0).r;
	glint = smoothstep(0.40, 0.60, tw) * sparkle_amount * (1.0 - v_vert);

	// ---------------- falling water
	float ang = atan(v_obj.x, v_obj.z);
	vec2 fuv = vec2(ang * max(r_m, 0.3) * 1.3, v_world.y * 0.16 + t * fall_speed * 0.16);
	float s1 = textureLod(pattern_tex, fuv * vec2(1.0, 0.55), 1.0).r;
	float s2 = textureLod(pattern_tex, fuv * vec2(2.3, 0.9) + vec2(0.37, t * fall_speed * 0.07), 1.0).r;
	float strand = smoothstep(0.18, 0.62, s1 * 0.6 + s2 * 0.4);
	vec3 fall_bg = texture(screen_tex, clamp(SCREEN_UV + vec2(strand - 0.5, 0.0) * 0.006, vec2(0.002), vec2(0.998))).rgb;
	vec3 fall_col = mix(shallow_color.rgb * 1.1, ripple_color.rgb, 0.35 + 0.65 * strand) * (0.6 + 0.4 * day);
	float fall_a = 0.22 + 0.58 * strand;
	fall_col = mix(fall_bg * mix(vec3(1.0), shallow_color.rgb * 1.35, 0.35), fall_col, fall_a);

	vec3 col = mix(flat_col, fall_col, v_vert);
	NORMAL = mix(nv, NORMAL, v_vert);
	ALBEDO = vec3(0.0);
	EMISSION = col;
	ROUGHNESS = 0.15;
	SPECULAR = 0.4;
	ALPHA = 1.0;
}

void light() {
	vec3 h = normalize(VIEW + LIGHT);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float path = pow(nh, 40.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * (path * 0.12 + path * glint * 1.2 + smoothstep(0.995, 0.9995, nh) * 0.35) / PI;
}
