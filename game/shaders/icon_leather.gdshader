shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Tanned leather, stitched along its edge.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = vec3(0.50, 0.29, 0.16) * (0.70 + 0.6 * fbm(uv * 12.0));
	slope += (vec2(vnoise(uv * 85.0), vnoise(uv * 85.0 + 30.0)) - 0.5) * 0.22;
	float st = smoothstep(0.03, 0.01, abs(h - 0.80)) * step(0.5, fract((uv.x + uv.y) * 26.0));
	c = mix(c, vec3(0.80, 0.68, 0.46), st * 0.6); gloss = 0.32;
}
#include "icon.gdshaderinc"
