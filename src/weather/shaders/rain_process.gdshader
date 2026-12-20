shader_type particles;
// Rain drops in a box that follows the camera. A drop that reaches the ground/water hides itself until
// its lifetime ends and it respawns at the top. Drops are oriented along their velocity (basis Y).
#include "res://src/weather/shaders/weather_common.gdshaderinc"

uniform vec3 box = vec3(24.0, 16.0, 24.0);   // half extents x/z, full height above the lowest spawn
uniform float drop_below = 6.0;               // spawn band starts this far below the emitter
uniform float fall_speed = 17.0;
uniform vec3 wind = vec3(0.0);
uniform float drop_len = 0.9;
uniform float drop_width = 0.022;

void start() {
	if (RESTART_POSITION) {
		float s = float(INDEX) * 1.731 + float(RANDOM_SEED % 9973u) * 0.013 + TIME * 3.17;
		vec3 o = EMISSION_TRANSFORM[3].xyz;
		vec3 p = vec3((wx_hash(s) * 2.0 - 1.0) * box.x, wx_hash(s + 1.3) * box.y - drop_below, (wx_hash(s + 2.7) * 2.0 - 1.0) * box.z);
		vec3 pos = o + p;
		float sp = fall_speed * (0.85 + 0.3 * wx_hash(s + 5.1));
		VELOCITY = vec3(wind.x, -sp, wind.z);
		vec3 dir = normalize(VELOCITY);
		vec3 side = normalize(cross(dir, vec3(0.0, 0.0, 1.0)));
		vec3 fwd = cross(side, dir);
		TRANSFORM = mat4(vec4(side * drop_width, 0.0), vec4(dir * drop_len, 0.0), vec4(fwd, 0.0), vec4(pos, 1.0));
		CUSTOM = vec4(0.0);
		COLOR = vec4(1.0, 1.0, 1.0, 0.55 + 0.45 * wx_hash(s + 9.9));
	}
}

void process() {
	vec3 pos = TRANSFORM[3].xyz + VELOCITY * DELTA;
	TRANSFORM[3].xyz = pos;
	if (CUSTOM.x > 0.5 || pos.y < wx_surface(pos.xz) || COLLIDED) {
		CUSTOM.x = 1.0;
		TRANSFORM[0].xyz = vec3(0.0);
		TRANSFORM[1].xyz = vec3(0.0);
	}
}
