shader_type particles;
// Slow drifting fog banks hugging the ground around the emitter.
#include "res://src/weather/shaders/weather_common.gdshaderinc"

uniform float radius = 55.0;
uniform vec3 wind = vec3(0.3, 0.0, 0.1);
uniform float min_size = 9.0;
uniform float max_size = 18.0;

void start() {
	if (RESTART_POSITION) {
		float s = float(INDEX) * 3.71 + float(RANDOM_SEED % 9973u) * 0.013 + TIME * 0.731;
		vec3 o = EMISSION_TRANSFORM[3].xyz;
		float ang = wx_hash(s) * 6.2831;
		float r = mix(4.0, radius, sqrt(wx_hash(s + 0.5)));
		vec2 xz = o.xz + vec2(cos(ang), sin(ang)) * r;
		float sc = mix(min_size, max_size, wx_hash(s + 1.9));
		float y = wx_surface(xz) + sc * 0.18 + 0.3;
		TRANSFORM = mat4(vec4(sc, 0, 0, 0), vec4(0, sc, 0, 0), vec4(0, 0, sc, 0), vec4(xz.x, y, xz.y, 1.0));
		VELOCITY = wind * (0.6 + 0.8 * wx_hash(s + 4.4));
		CUSTOM = vec4(wx_hash(s + 7.7), 0.0, 0.0, 0.0);
		COLOR = vec4(1.0, 1.0, 1.0, 0.0);
	}
}

void process() {
	TRANSFORM[3].xyz += VELOCITY * DELTA;
	vec3 p = TRANSFORM[3].xyz;
	float sc = length(TRANSFORM[0].xyz);
	// glide over the terrain
	float target = wx_surface(p.xz) + sc * 0.18 + 0.3;
	TRANSFORM[3].y = mix(p.y, target, clamp(DELTA * 0.5, 0.0, 1.0));
	CUSTOM.z = LIFETIME > 0.0 ? clamp(CUSTOM.z + DELTA / LIFETIME, 0.0, 1.0) : 1.0;
	float age = CUSTOM.z;
	COLOR.a = smoothstep(0.0, 0.25, age) * smoothstep(1.0, 0.7, age);
}
