// Hearthvale two-tone hair fallback for hair meshes WITHOUT the hair kit's root->tip UV (old v2/hair GLBs): a soft vertical
// gradient between y_top and y_bot (mesh space). Hair-kit hair uses hair_kit.gdshader's tip tint instead (FaceStyle picks).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(0.48, 0.29, 0.17, 1.0);     // colour at the roots
uniform vec4 tip_tint : source_color = vec4(0.91, 0.77, 0.45, 1.0);   // colour at the tips
uniform float tip_start : hint_range(0.0, 1.0) = 0.45;                // where the blend is centred (0 top .. 1 bottom)
uniform float tip_soft : hint_range(0.02, 1.0) = 0.3;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float y_top = 1.7;
uniform float y_bot = 1.3;
uniform bool use_vertex_color = true;
uniform float roughness : hint_range(0.0, 1.0) = 0.6;
varying float v_t;

void vertex() { v_t = clamp((y_top - VERTEX.y) / max(y_top - y_bot, 1e-4), 0.0, 1.0); }

void fragment() {
	float k = smoothstep(tip_start - tip_soft, tip_start + tip_soft, v_t) * amount;
	vec3 c = mix(albedo.rgb, tip_tint.rgb, k);
	if (use_vertex_color) c *= COLOR.rgb;
	ALBEDO = c;
	ROUGHNESS = roughness;
	SPECULAR = 0.35;
}
