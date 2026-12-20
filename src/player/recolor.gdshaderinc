// Palette-cell recolouring for KayKit character atlases (8 columns x 4 rows of vertical gradients).
// Cells listed in a slot (cell index = row * 8 + col, -1 = unused) are replaced by the slot colour,
// keeping the original shading: texel luminance relative to the reference cell's mean luminance.
// (Plain float/int uniforms proved unreliable on the GL Compatibility renderer, so everything is packed in vec4s.)
#include "res://src/lookdev/shaders/lookdev_common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cells_main = vec4(-1.0);
uniform vec4 col_main : source_color = vec4(1.0);
uniform vec4 cells_skin = vec4(-1.0);
uniform vec4 col_skin : source_color = vec4(1.0);
uniform vec4 cells_hair = vec4(-1.0);
uniform vec4 col_hair : source_color = vec4(1.0);
uniform vec4 highlight : source_color = vec4(0.0);

bool in_cells(float c, vec4 cells) {
	vec4 d = abs(cells - vec4(c));
	return min(min(d.x, d.y), min(d.z, d.w)) < 0.5;
}

float lum(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

// target.a carries the reference cell index as (cell + 0.5) / 32. The reference brightness is sampled
// from the same texture here, so the ratio is right whatever colour space the renderer samples in.
vec3 retint(vec3 texel, vec4 target) {
	float rc = floor(target.a * 32.0);
	vec2 c0 = vec2(mod(rc, 8.0) / 8.0 + 0.04, floor(rc / 8.0) / 4.0);
	float ref_l = 0.0;
	for (int i = 0; i < 5; i++) {
		ref_l += lum(textureLod(albedo_tex, c0 + vec2(0.0, (float(i) + 0.5) / 5.0 * 0.25), 0.0).rgb);
	}
	ref_l /= 5.0;
	return target.rgb * clamp(lum(texel) / max(ref_l, 0.002), 0.35, 2.0);
}

void fragment() {
	vec2 uv = fract(UV);
	vec4 t = texture(albedo_tex, uv);
	vec2 cell2 = clamp(floor(uv * vec2(8.0, 4.0)), vec2(0.0), vec2(7.0, 3.0));
	float cell = cell2.y * 8.0 + cell2.x;
	vec3 col = t.rgb;
	if (in_cells(cell, cells_main)) {
		col = retint(t.rgb, col_main);
	} else if (in_cells(cell, cells_skin)) {
		col = retint(t.rgb, col_skin);
	} else if (in_cells(cell, cells_hair)) {
		col = retint(t.rgb, col_hair);
	}
	// gentle saturation lift (storybook palette), then optional UI/interaction highlight
	float gl = dot(col, vec3(0.299, 0.587, 0.114));
	col = max(mix(vec3(gl), col, 1.08), vec3(0.0));
	ALBEDO = mix(col, highlight.rgb, highlight.a);
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
}

void light() {
	// shared Hearthvale painterly ramp + warm rim + cool shadow fill (src/lookdev)
	ld_light(NORMAL, LIGHT, VIEW, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL,
			0.15, 0.0, vec3(0.0), 1.15, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
