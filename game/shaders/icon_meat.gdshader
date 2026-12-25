shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Roast meat, fat along the rim.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	float fibre = vnoise(vec2((uv.x + uv.y) * 14.0, (uv.x - uv.y) * 70.0));
	c = mix(vec3(0.42, 0.13, 0.08), vec3(0.68, 0.30, 0.17), fibre);
	c = mix(c, vec3(0.88, 0.72, 0.52), smoothstep(0.78, 0.52, h) * 0.75); gloss = 0.6;
}
#include "icon.gdshaderinc"
