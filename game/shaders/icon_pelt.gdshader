shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Fur, brushed one way.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	float hair = vnoise(vec2(uv.x * 120.0 + fbm(uv * 8.0) * 9.0, uv.y * 20.0));
	c = mix(vec3(0.38, 0.22, 0.12), vec3(0.76, 0.52, 0.32), hair * 0.8 + smoothstep(0.80, 0.5, h) * 0.2); slope.x += (hair - 0.5) * 0.18; gloss = 0.12;
}
#include "icon.gdshaderinc"
