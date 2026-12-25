shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Candle wax, lit from its flame.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = vec3(0.90, 0.80, 0.60);
	light = mix(vec3(0.95, 0.45, 0.10), vec3(0.16, 0.06, 0.0), smoothstep(0.18, 0.62, uv.y)) * 0.8; gloss = 0.45;
}
#include "icon.gdshaderinc"
