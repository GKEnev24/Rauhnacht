shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Ground steel.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = vec3(0.66, 0.69, 0.73) * (0.86 + 0.28 * vnoise(vec2(uv.x * 14.0 + uv.y * 14.0, (uv.x - uv.y) * 150.0)));
	gloss = 0.8; metal = 0.9;
}
#include "icon.gdshaderinc"
