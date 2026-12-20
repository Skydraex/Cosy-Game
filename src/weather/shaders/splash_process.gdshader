shader_type particles;
// Splashes (on ground) and ripples (on water) scattered around the emitter. mode 0 = ground splash
// (hidden over water), mode 1 = water ripple (hidden over land).
#include "res://src/weather/shaders/weather_common.gdshaderinc"

uniform float radius = 16.0;
uniform int mode = 0;
uniform float size = 0.35;

void start() {
	if (RESTART_POSITION) {
		float s = float(INDEX) * 2.137 + float(RANDOM_SEED % 9973u) * 0.013 + TIME * 1.913;
		vec3 o = EMISSION_TRANSFORM[3].xyz;
		float ang = wx_hash(s) * 6.2831;
		float r = sqrt(wx_hash(s + 0.77)) * radius;
		vec2 xz = o.xz + vec2(cos(ang), sin(ang)) * r;
		float g = wx_ground(xz);
		bool over_water = g < water_y - 0.05;
		bool show = (mode == 0) ? !over_water : over_water;
		float y = (mode == 0) ? g + 0.03 : water_y + 0.03;
		float sc = size * (0.7 + 0.6 * wx_hash(s + 3.3));
		if (!show) { sc = 0.0; }
		TRANSFORM = mat4(vec4(sc, 0.0, 0.0, 0.0), vec4(0.0, sc, 0.0, 0.0), vec4(0.0, 0.0, sc, 0.0), vec4(xz.x, y, xz.y, 1.0));
		VELOCITY = vec3(0.0);
		CUSTOM = vec4(0.0, sc, 0.0, 0.0);
		COLOR = vec4(1.0);
	}
}

void process() {
	// CUSTOM.y = age fraction for the draw shader
	CUSTOM.y = clamp(CUSTOM.y, 0.0, 10.0);
	CUSTOM.z = LIFETIME > 0.0 ? clamp(CUSTOM.z + DELTA / LIFETIME, 0.0, 1.0) : 1.0;
	COLOR.a = CUSTOM.z;
}
