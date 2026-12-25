shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Carved limewood.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	float g = vnoise(vec2(uv.x * 9.0 + fbm(uv * 4.0) * 3.0, uv.y * 80.0));
	c = mix(vec3(0.44, 0.27, 0.14), vec3(0.72, 0.50, 0.29), g); slope.y += (g - 0.5) * 0.10; gloss = 0.25;
}
#include "icon.gdshaderinc"
