shader_type sky;
// Stylised day/night sky: gradient, sun/moon disc, stars, soft drifting clouds.
// Colours are driven by SkyCycle every frame.

uniform vec3 top_color : source_color = vec3(0.25, 0.55, 0.95);
uniform vec3 horizon_color : source_color = vec3(0.75, 0.86, 0.98);
uniform vec3 ground_color : source_color = vec3(0.45, 0.55, 0.45);
uniform vec3 disc_color : source_color = vec3(1.0, 0.95, 0.8);
uniform float disc_size = 0.035;
uniform float is_moon = 0.0;
uniform float stars = 0.0;
uniform vec3 cloud_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 cloud_shade : source_color = vec3(0.75, 0.8, 0.9);
uniform float cloud_cover = 0.45;
uniform float glow_amount = 1.0;

float s_hash(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float s_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(s_hash(i), s_hash(i + vec2(1, 0)), u.x), mix(s_hash(i + vec2(0, 1)), s_hash(i + vec2(1, 1)), u.x), u.y);
}

float s_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * s_noise(p);
		p = p * 2.1 + vec2(3.1, 1.7);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;
	// gradient: horizon band -> top, soft ground below
	float t = pow(clamp(y, 0.0, 1.0), 0.45);
	vec3 col = mix(horizon_color, top_color, t);
	col = mix(col, mix(horizon_color, ground_color, 0.6), smoothstep(0.0, -0.25, y));

	vec3 ld = normalize(LIGHT0_DIRECTION);
	float cosang = dot(d, ld);
	// horizon warmth around the sun
	float sun_glow = pow(max(cosang, 0.0), 6.0) * (1.0 - is_moon);
	col += disc_color * sun_glow * 0.25 * glow_amount * (1.0 - smoothstep(0.0, 0.6, y));
	col += disc_color * pow(max(cosang, 0.0), 64.0) * 0.35 * glow_amount;

	// stars
	if (stars > 0.001 && y > 0.0) {
		vec2 sp = d.xz / (d.y + 0.35) * 90.0;
		vec2 cell = floor(sp);
		float h = s_hash(cell);
		vec2 c = fract(sp) - 0.5 - (vec2(s_hash(cell + 1.3), s_hash(cell + 7.1)) - 0.5) * 0.6;
		float star = step(0.93, h) * smoothstep(0.12, 0.0, length(c));
		float tw = 0.6 + 0.4 * sin(TIME * (1.5 + h * 4.0) + h * 30.0);
		col += vec3(0.9, 0.93, 1.0) * star * tw * stars * smoothstep(0.0, 0.25, y) * 1.6;
	}

	// disc (sun or moon)
	float disc = smoothstep(cos(disc_size), cos(disc_size * 0.85), cosang);
	if (is_moon > 0.5) {
		// crescent: subtract an offset disc
		vec3 off = normalize(ld + vec3(0.02, 0.012, 0.0));
		float shadow = smoothstep(cos(disc_size * 0.9), cos(disc_size * 0.75), dot(d, off));
		disc *= 1.0 - shadow * 0.85;
		col += disc_color * disc * 1.6;
		col += disc_color * pow(max(cosang, 0.0), 300.0) * 0.4;
	} else {
		col = mix(col, disc_color * 3.0, disc);
	}

	// big soft cumulus: mounded banks rising from the horizon (azimuth/elevation space) + a few overhead puffs.
	// Sun-facing tops are warm and bright, undersides lavender.
	{
		float az = atan(d.z, d.x);
		float el = asin(clamp(y, -1.0, 1.0));
		float drift = TIME * 0.0025;
		// height profile of the cloud bank at this azimuth: big rounded mounds
		// sampled on the compass circle (not on the raw angle), so there is no seam line where the angle wraps
		vec2 cz = normalize(d.xz + vec2(0.00001));
		float tops = 0.10 + 0.26 * s_fbm(cz * 1.5 + vec2(drift * 0.7, 3.0)) + 0.10 * s_noise(cz * 4.5 + vec2(drift, 7.0));
		tops *= cloud_cover * 1.7;
		float puff = s_fbm(cz * 6.5 + vec2(el * 9.0 + drift * 3.0, -el * 5.0));
		float bank = smoothstep(tops + 0.012, tops - 0.012, el + (puff - 0.5) * 0.07) * smoothstep(-0.02, 0.02, el);
		// overhead puffs
		vec2 uv = d.xz / (max(y, 0.0) + 0.25) * 0.8 + vec2(TIME * 0.004, TIME * 0.0016);
		float od = s_fbm(uv * 0.7) * 0.75 + (1.0 - abs(s_noise(uv * 2.1) * 2.0 - 1.0)) * 0.3;
		float over = smoothstep(1.02 - cloud_cover * 0.55, 1.07 - cloud_cover * 0.55, od) * smoothstep(0.15, 0.4, y);
		float cov = max(bank, over);
		// shading: near the mound top (and on the sun side) = lit; deeper/lower = lavender shade
		float depth_in = clamp((tops - el) / max(tops, 0.05), 0.0, 1.0);
		float sun_side = clamp(dot(normalize(vec2(d.x, d.z) + 0.0001), normalize(ld.xz + 0.0001)) * 0.5 + 0.5, 0.0, 1.0);
		float lit = clamp(1.0 - depth_in * 1.3 + (puff - 0.5) * 0.8, 0.0, 1.0) * mix(0.75, 1.0, sun_side);
		lit = mix(lit, clamp(od * 1.2 - 0.2, 0.0, 1.0), over * (1.0 - bank));
		vec3 cc = mix(cloud_shade, cloud_color * 1.25, smoothstep(0.1, 0.9, lit));
		cc += disc_color * pow(max(cosang, 0.0), 10.0) * 0.35 * (1.0 - is_moon);
		col = mix(col, cc, cov * 0.97);
	}
	COLOR = col;
}
