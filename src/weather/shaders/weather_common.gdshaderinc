// Shared by the weather particle shaders: terrain height lookup from a baked heightmap.
uniform sampler2D height_map : filter_linear, repeat_disable;
uniform vec2 hm_origin = vec2(-224.0, -224.0);
uniform float hm_size = 448.0;
uniform float water_y = -1.2;

float wx_hash(float n) { return fract(sin(n) * 43758.5453123); }

float wx_ground(vec2 xz) {
	vec2 uv = (xz - hm_origin) / hm_size;
	return texture(height_map, uv).r;
}

// Surface the rain lands on: terrain or the water surface above it.
float wx_surface(vec2 xz) {
	return max(wx_ground(xz), water_y);
}
