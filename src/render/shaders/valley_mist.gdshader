shader_type fog;
// Valley mist (Rendering & Lighting, SPEC v26): a thin layer of morning mist hugging the lake, the river and the low
// meadows, densest at the water line and gone a few metres up; slow drifting patches, never a flat wall.
// Lives in a FogVolume that follows the camera (RenderDirector); only drawn with volumetric fog (High / Ultra).

uniform float amount = 0.0;          // 0..1, from the time of day and weather
uniform float base_y = -1.2;         // water level
uniform float thickness = 2.4;       // metres over which the mist thins out
uniform vec4 tint : source_color = vec4(0.92, 0.90, 0.95, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fog() {
	float h = max(WORLD_POSITION.y - base_y, 0.0);
	float layer = exp(-h / thickness);
	vec2 p = WORLD_POSITION.xz * 0.035 + vec2(TIME * 0.012, TIME * 0.007);
	float patches = noise(p) * 0.65 + noise(p * 2.3 + 7.1) * 0.35;
	float edge = 1.0 - smoothstep(0.38, 0.5, max(abs(UVW.x - 0.5), abs(UVW.z - 0.5)));
	DENSITY = amount * 0.06 * layer * smoothstep(0.25, 0.8, patches) * edge;
	ALBEDO = tint.rgb;
}
