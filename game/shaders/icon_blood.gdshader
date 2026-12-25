shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Living red, wet.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = mix(vec3(0.62, 0.07, 0.06), vec3(0.34, 0.02, 0.03), fbm(uv * 7.0)); gloss = 0.95;
}
#include "icon.gdshaderinc"
