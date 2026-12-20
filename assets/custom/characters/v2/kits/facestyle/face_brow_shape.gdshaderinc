// Hearthvale brow shapes (12), shared by face_brow.gdshader (kit strips) and face_makeup (brows painted in face space).
// returns centre line (V) and half thickness (V units) at u
vec2 brow_shape(float u, int shp, float thk) {
	float th = mix(0.7, 1.3, thk);
	float tail_min = 0.05;
	float arch = sin(PI * clamp(u / 0.66, 0.0, 1.0) * 0.5) * (1.0 - smoothstep(0.66, 1.0, u)) + (1.0 - smoothstep(0.66, 1.0, u)) * 0.0;
	float peak = u < 0.66 ? u / 0.66 : 1.0 - (u - 0.66) / 0.34 * 0.9;   // 0 inner, 1 at 2/3, ~0.1 tail
	float c = 0.5; float h = 0.3;
	if (shp == 0) { c = 0.42 + 0.16 * peak; h = 0.34 * pow(1.0 - u, 0.7) + 0.07; }                 // soft arch
	else if (shp == 1) { c = 0.5; h = 0.28 * pow(1.0 - u, 0.5) + 0.10; }                            // straight
	else if (shp == 2) { c = 0.30 + 0.38 * peak; h = 0.28 * pow(1.0 - u, 0.8) + 0.06; }             // high arch
	else if (shp == 3) { c = 0.46 + 0.1 * peak; h = 0.42 * pow(1.0 - u, 0.35) + 0.12; }             // bushy
	else if (shp == 4) { c = 0.42 + 0.18 * peak; h = 0.14 * pow(1.0 - u, 0.6) + 0.05; }             // thin
	else if (shp == 5) { c = 0.36 + 0.26 * sin(PI * u); h = 0.30 * pow(1.0 - u, 0.6) + 0.08; }      // rounded
	else if (shp == 6) { c = 0.42 + 0.16 * peak; h = 0.32 * pow(1.0 - u, 0.6) + 0.10; }             // feathered (strokes up)
	else if (shp == 7) { c = 0.36 + 0.34 * clamp(u / 0.62, 0.0, 1.0) - 0.42 * max(u - 0.62, 0.0) / 0.38; h = 0.30 * pow(1.0 - u, 0.8) + 0.06; } // angled
	else if (shp == 8) { c = 0.46 + 0.10 * peak; h = (0.30 * pow(1.0 - u, 0.6) + 0.08) * (1.0 - smoothstep(0.62, 0.78, u)); } // short
	else if (shp == 9) { c = 0.44 + 0.14 * peak; h = 0.38 * pow(1.0 - u, 1.2) + 0.03; }             // tapered
	else if (shp == 10) { c = 0.46 + 0.12 * peak; h = 0.38 * pow(1.0 - u, 0.45) + 0.10; }           // natural full
	else { c = 0.44 + 0.14 * peak; h = (0.32 * pow(1.0 - u, 0.6) + 0.08) * (1.0 - smoothstep(0.50, 0.53, u) * (1.0 - smoothstep(0.58, 0.61, u))); } // slit
	return vec2(c, h * th);
}


float brow_hash(float n) { return fract(sin(n) * 43758.5453); }
// s: strip coords (x inner->tail 0..1, y bottom->top 0..1). Returns vec2(alpha, stroke value).
vec2 brow_alpha(vec2 s, int shp, float thk) {
	float u = clamp(s.x, 0.0, 1.0);
	vec2 sh = brow_shape(u, shp, thk);
	float d = abs(s.y - sh.x) / max(sh.y, 1e-3);
	float body = 1.0 - smoothstep(0.62, 1.0, d);
	body *= smoothstep(0.0, 0.09, s.x) * (1.0 - smoothstep(0.90, 1.0, s.x));
	// soft strokes that lean along the arch (no barcode): low contrast, slanted more toward the tail
	float slant = shp == 6 ? 0.25 : mix(0.35, 1.6, u);
	float st = sin((u * 38.0 + (s.y - sh.x) * 38.0 / max(slant, 0.1)) + brow_hash(floor(u * 19.0)) * 3.0);
	float strokes = smoothstep(-0.2, 0.9, st);
	float a = body * (0.90 + 0.10 * strokes) + 0.12 * strokes * smoothstep(0.8, 1.05, d) * (1.0 - smoothstep(1.05, 1.25, d)) * step(0.0, s.x) * step(s.x, 1.0);
	return vec2(clamp(a, 0.0, 1.0), strokes);
}
