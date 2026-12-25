shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Hewn stone.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = vec3(0.60, 0.60, 0.59) * (0.60 + 0.8 * fbm(uv * 14.0));
	slope += (vec2(vnoise(uv * 36.0), vnoise(uv * 36.0 + 8.0)) - 0.5) * 0.24; gloss = 0.08;
}
#include "icon.gdshaderinc"
