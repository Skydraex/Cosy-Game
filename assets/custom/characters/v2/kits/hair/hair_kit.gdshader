// Hearthvale hair kit material (lock hair from tools/charart/hairkit). Works in Compatibility and Forward+.
// Painted look: COLOR.rgb = baked value (dark roots -> light tips, inner layers darker, +-5 % per lock),
// COLOR.a = HAIR MASK (1 = recolour with `albedo` = the look's hair_color). UV.x runs root->tip along each lock,
// so TANGENT = strand direction -> ONE soft sheen band across the locks (Kajiya-Kay), no strand/knit normal map.
// No rim light and no sharp per-lock glints: those drew pale scratch lines along every lock edge.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 albedo : source_color = vec4(0.48, 0.29, 0.17, 1.0);   // hair colour (recolour here)
uniform vec4 tip_tint : source_color = vec4(1.0);                    // second colour for ombre / dark roots
uniform float tip_tint_amount : hint_range(0.0, 1.0) = 0.0;
uniform float tip_mix : hint_range(0.0, 1.0) = 0.0;                  // 0 = multiply by tip_tint (old), 1 = blend to tip_tint
uniform float tip_start : hint_range(0.0, 0.9) = 0.35;               // where along the lock the second colour starts
uniform float value_contrast : hint_range(0.0, 1.5) = 0.75;           // strength of the painted root->tip / layer value
uniform float roughness : hint_range(0.0, 1.0) = 0.6;
uniform float sheen_strength : hint_range(0.0, 2.0) = 0.5;          // the soft band
uniform float sheen_width : hint_range(2.0, 60.0) = 7.0;             // higher = narrower band
uniform float sheen_shift = 0.08;                                    // slides the band toward the tips (+) or roots (-)
uniform float sheen_tint : hint_range(0.0, 1.0) = 0.85;              // 1 = band takes the hair colour, 0 = white
uniform float back_glow : hint_range(0.0, 1.0) = 0.12;               // broad, hair-coloured second lobe (depth)
uniform float wrap : hint_range(0.0, 1.0) = 0.6;
uniform vec4 shade_tint : source_color = vec4(0.62, 0.52, 0.95, 1.0);
uniform float shade_fill : hint_range(0.0, 1.0) = 0.28;
uniform float light_gain : hint_range(0.3, 1.5) = 0.9;
uniform float saturation : hint_range(0.0, 1.2) = 0.9;        // painted, slightly muted colour (matte finish)

varying vec3 v_tan;
varying float v_t;

void vertex() {
	v_t = UV.x;
}

void fragment() {
	float mask = COLOR.a;
	vec3 hair = albedo.rgb;
	float g = tip_tint_amount * smoothstep(tip_start, 1.0, v_t);
	hair = mix(mix(hair, hair * tip_tint.rgb, g), mix(hair, tip_tint.rgb, g), tip_mix);
	vec3 val = mix(vec3(1.0), COLOR.rgb, value_contrast);
	vec3 base = mix(vec3(1.0), hair, mask) * val;
	ALBEDO = mix(vec3(dot(base, vec3(0.299, 0.587, 0.114))), base, saturation);
	ROUGHNESS = roughness;
	SPECULAR = 0.0;          // no engine specular: the sheen band below is the only highlight
	v_tan = normalize(TANGENT);
}

void light() {
	// Soft wrapped diffuse, one smooth falloff. The shared 3-band toon ramp is NOT used here: on thin lock tubes its
	// band edges turned every lock into a hard light/dark blade. No rim either (pale streaks on lock edges).
	float ndl = (dot(NORMAL, LIGHT) + wrap) / (1.0 + wrap);
	float lit = smoothstep(0.0, 1.0, clamp(ndl, 0.0, 1.0)) * ATTENUATION;
	vec3 lc = LIGHT_COLOR / PI;
	// wrapped light reaches more of the surface than Lambert: scale it back so hair is never brighter than the clothes
	// next to it (it went neon under several warm lamps in Forward+ interiors)
	DIFFUSE_LIGHT += lc * lit * light_gain / (1.0 + 0.6 * wrap);
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += lc * (1.0 - lit) * shade_tint.rgb * shade_fill;      // coloured bounce in the shade, never grey-black
	}
	vec3 T = normalize(v_tan + NORMAL * sheen_shift);
	vec3 H = normalize(LIGHT + VIEW);
	float th = dot(T, H);
	float sin_th = sqrt(max(0.0, 1.0 - th * th));
	float band = pow(sin_th, sheen_width);
	float glow = pow(sin_th, max(2.0, sheen_width * 0.3));
	// fade the band on faces turned from the light and at grazing view angles (lock edges): no streaks
	float facing = smoothstep(0.0, 0.55, dot(NORMAL, LIGHT)) * smoothstep(0.1, 0.6, dot(NORMAL, VIEW));
	facing *= smoothstep(0.04, 0.22, v_t);      // none on the scalp cap and the lock roots (was a pale patch on the crown)
	vec3 band_col = mix(vec3(1.0), min(ALBEDO * 2.2 + 0.06, vec3(1.0)), sheen_tint);
	// dark hair: a grey band on near-black read as wet plastic sheets (AD round 68, black side part) -> weaker, softer band
	float lum = dot(ALBEDO, vec3(0.299, 0.587, 0.114));
	float dark_k = mix(0.3, 1.0, smoothstep(0.02, 0.2, lum));
	band = mix(pow(sin_th, max(2.0, sheen_width * 0.45)), band, dark_k) * dark_k;
	// the band is clamped per light so a lamp at arm's length cannot blow it out
	SPECULAR_LIGHT += min(LIGHT_COLOR / PI * ATTENUATION, vec3(0.6)) * facing * (band * sheen_strength * band_col + glow * back_glow * ALBEDO);
}
