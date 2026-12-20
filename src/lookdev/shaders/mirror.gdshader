// Hearthvale stylised mirror: no real-time reflection (too costly for a cozy game on low-end GPUs).
// Reads as a mirror through (1) a mirrored sky/room gradient looked up with the reflection vector,
// (2) the environment's own sky reflection (metallic, very smooth), (3) soft diagonal glints that slide as you walk past,
// Works in Forward+ and Compatibility.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 sky_color : source_color = vec3(0.62, 0.80, 0.97);
uniform vec3 horizon_color : source_color = vec3(0.98, 0.93, 0.84);
uniform vec3 floor_color : source_color = vec3(0.62, 0.50, 0.40);
uniform vec3 tint : source_color = vec3(0.86, 0.93, 0.97);
uniform float glint_strength : hint_range(0.0, 1.0) = 0.35;
uniform float glow : hint_range(0.0, 1.0) = 0.55;      // how much of the fake reflection is self-lit (keeps it readable in shade)

varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
}

void fragment() {
	vec3 n_w = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(-v_w, n_w);
	float up = r.y;
	vec3 refl = mix(horizon_color, sky_color, smoothstep(0.0, 0.6, up));
	refl = mix(refl, floor_color, smoothstep(0.02, -0.35, up));
	// soft diagonal glints that slide with the view direction
	float d = (v_obj.x + v_obj.y + v_obj.z) * 0.9 + r.x * 1.3 + r.z * 0.7;
	float g = smoothstep(0.42, 0.5, fract(d)) * (1.0 - smoothstep(0.5, 0.62, fract(d)));
	g += 0.5 * smoothstep(0.76, 0.8, fract(d)) * (1.0 - smoothstep(0.8, 0.86, fract(d)));
	refl += vec3(1.0) * g * glint_strength;
	ALBEDO = tint * refl * (1.0 - glow);
	EMISSION = tint * refl * glow;
	METALLIC = 0.6;
	ROUGHNESS = 0.06;
	SPECULAR = 0.8;
}
