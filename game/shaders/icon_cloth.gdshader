shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Woven wool.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	vec2 w = uv * 340.0;
	c = vec3(0.66, 0.24, 0.18) * (0.66 + 0.42 * (0.5 + 0.5 * sin(w.x) * sin(w.y))) * (0.8 + 0.4 * fbm(uv * 7.0)); gloss = 0.05;
}
#include "icon.gdshaderinc"
