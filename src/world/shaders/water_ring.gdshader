shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
// Soft expanding ripple ring lying on the water (swim wake, splash rings). COLOR.a = life fade from the particle system.
// The ring is slightly broken and has a fainter inner echo, so it reads as painted water, not a drawn circle.
uniform vec3 ring_color : source_color = vec3(0.918, 0.969, 0.949);
uniform float strength = 0.75;

float rg_hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float ang = atan(c.y, c.x);
	// gentle wobble + gaps around the ring (periodic in angle, so no seam)
	float wob = sin(ang * 3.0 + COLOR.r * 20.0) * 0.03 + sin(ang * 7.0 + COLOR.g * 30.0) * 0.015;
	float gaps = 0.62 + 0.38 * smoothstep(-0.2, 0.5, sin(ang * 4.0 + COLOR.r * 40.0) + sin(ang * 9.0 + COLOR.g * 17.0) * 0.5);
	float main_ring = smoothstep(0.16, 0.0, abs(r - 0.80 - wob));
	float echo = smoothstep(0.10, 0.0, abs(r - 0.52 - wob)) * 0.45;
	float a = (main_ring + echo) * gaps * COLOR.a * strength;
	ALBEDO = ring_color;
	ALPHA = clamp(a, 0.0, 1.0);
}
