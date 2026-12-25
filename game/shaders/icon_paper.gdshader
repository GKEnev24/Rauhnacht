shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Old paper, browned from its edges.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = mix(vec3(0.88, 0.79, 0.61), vec3(0.58, 0.42, 0.25), smoothstep(0.80, 0.50, h) * 0.6 + smoothstep(0.55, 0.75, fbm(uv * 6.0)) * 0.4);
	slope += (vec2(fbm(uv * 14.0), fbm(uv * 14.0 + 5.0)) - 0.5) * 0.08; gloss = 0.05;
}
#include "icon.gdshaderinc"
