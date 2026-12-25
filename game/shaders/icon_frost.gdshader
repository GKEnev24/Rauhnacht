shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Ice, with light inside it.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	float cr = pow(1.0 - abs(fbm(uv * 9.0) * 2.0 - 1.0), 6.0);
	c = mix(vec3(0.44, 0.66, 0.82), vec3(0.90, 0.96, 1.0), cr * 0.7 + smoothstep(0.75, 0.5, h) * 0.4);
	light = vec3(0.02, 0.07, 0.12); gloss = 0.95;
}
#include "icon.gdshaderinc"
