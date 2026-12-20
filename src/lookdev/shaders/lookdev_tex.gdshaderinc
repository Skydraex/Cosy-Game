// Hearthvale look-dev: textured stylised-PBR inputs (albedo / normal / roughness / AO), UV or triplanar.
// Include AFTER lookdev_common. Put LD_TEX_VERTEX in vertex() and call ld_tex_sample(UV, ld_wpos, ld_wnrm) in fragment().

group_uniforms Textures;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_albedo_tex = false;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal_tex = false;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.75;  // soft: grain visible, never harsh
uniform sampler2D roughness_tex : hint_roughness_g, filter_linear_mipmap, repeat_enable;
uniform bool use_roughness_tex = false;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_ao_tex = false;
uniform float ao_strength : hint_range(0.0, 1.0) = 1.0;
uniform vec3 uv1_scale = vec3(1.0);            // repeats per UV unit (our models: UV in metres -> 1/tile_m)
uniform vec3 uv1_offset = vec3(0.0);
uniform bool use_triplanar = false;            // world-space triplanar (terrain, rocks, anything without good UVs)
uniform float triplanar_scale = 0.5;           // repeats per metre
uniform float triplanar_sharpness : hint_range(1.0, 16.0) = 6.0;
uniform float tex_saturation : hint_range(0.0, 2.0) = 1.0;  // <1 dusts down a full-colour set (roofs, cool stone)
uniform float tex_variation : hint_range(0.0, 1.0) = 0.25; // breaks tiling with large-scale value/hue drift
group_uniforms;

varying vec3 ld_wpos;
varying vec3 ld_wnrm;

// Varyings may only be written inside vertex(): use this macro there.
#define LD_TEX_VERTEX ld_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; ld_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);

vec3 ld_tri_weights(vec3 n) {
	vec3 w = pow(abs(n), vec3(triplanar_sharpness));
	return w / max(w.x + w.y + w.z, 1e-4);
}

// Macro (not a function): Godot forbids passing samplers with different hints to one function.
#define LD_TRI(t, p, w) (texture(t, (p).zy) * (w).x + texture(t, (p).xz) * (w).y + texture(t, (p).xy) * (w).z)

// Whiteout-blended triplanar normal map -> world-space normal.
vec3 ld_tri_normal(sampler2D t, vec3 p, vec3 n, vec3 w, float strength) {
	vec3 tx = texture(t, p.zy).xyz * 2.0 - 1.0;
	vec3 ty = texture(t, p.xz).xyz * 2.0 - 1.0;
	vec3 tz = texture(t, p.xy).xyz * 2.0 - 1.0;
	tx.xy *= strength; ty.xy *= strength; tz.xy *= strength;
	tx = vec3(tx.xy + n.zy, abs(tx.z) * n.x);
	ty = vec3(ty.xy + n.xz, abs(ty.z) * n.y);
	tz = vec3(tz.xy + n.xy, abs(tz.z) * n.z);
	return normalize(tx.zyx * w.x + ty.xzy * w.y + tz.xyz * w.z);
}

// Outputs: albedo multiplier, roughness (or -1 = untouched), ao (1 = none),
// normal_map (tangent space, for NORMAL_MAP) and world normal override (len 0 = none).
struct LdTex {
	vec3 albedo;
	float alpha;
	float rough;
	float ao;
	vec3 nmap;
	vec3 wnormal;
};

LdTex ld_tex_sample(vec2 uv, vec3 wpos, vec3 wnrm) {
	LdTex o;
	o.albedo = vec3(1.0);
	o.alpha = 1.0;
	o.rough = -1.0;
	o.ao = 1.0;
	o.nmap = vec3(0.5, 0.5, 1.0);
	o.wnormal = vec3(0.0);
	if (use_triplanar) {
		vec3 p = wpos * triplanar_scale;
		vec3 n = normalize(wnrm);
		vec3 w = ld_tri_weights(n);
		if (use_albedo_tex) { vec4 a = LD_TRI(albedo_tex, p, w); o.albedo = a.rgb; o.alpha = a.a; }
		if (use_roughness_tex) { o.rough = LD_TRI(roughness_tex, p, w).g; }
		if (use_ao_tex) { o.ao = LD_TRI(ao_tex, p, w).r; }
		if (use_normal_tex) { o.wnormal = ld_tri_normal(normal_tex, p, n, w, normal_strength); }
	} else {
		vec2 t = uv * uv1_scale.xy + uv1_offset.xy;
		if (use_albedo_tex) { vec4 a = texture(albedo_tex, t); o.albedo = a.rgb; o.alpha = a.a; }
		if (use_roughness_tex) { o.rough = texture(roughness_tex, t).g; }
		if (use_ao_tex) { o.ao = texture(ao_tex, t).r; }
		if (use_normal_tex) { o.nmap = texture(normal_tex, t).xyz; }
	}
	o.ao = mix(1.0, o.ao, ao_strength);
	if (tex_saturation != 1.0) {
		o.albedo = mix(vec3(dot(o.albedo, vec3(0.299, 0.587, 0.114))), o.albedo, tex_saturation);
	}
	if (tex_variation > 0.0 && (use_albedo_tex)) {
		// large-scale painted drift so repeats don't read as tiles
		float v = ld_noise3(wpos * 0.23) - 0.5;
		float h = ld_noise3(wpos * 0.11 + vec3(7.3)) - 0.5;
		o.albedo *= 1.0 + v * 0.22 * tex_variation;
		o.albedo = ld_hue_shift(o.albedo, h * 0.25 * tex_variation);
	}
	return o;
}
