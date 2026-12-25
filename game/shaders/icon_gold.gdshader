shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Struck gold.
#include "common.gdshaderinc"

void stuff(vec2 uv, float h, float broad, inout vec3 c, inout vec2 slope, inout float gloss, inout float metal, inout vec3 light) {
	c = vec3(0.94, 0.70, 0.30) * (0.82 + 0.36 * fbm(uv * 13.0));
	c = mix(c, vec3(0.50, 0.30, 0.12), smoothstep(0.75, 0.45, h) * 0.6); gloss = 0.7; metal = 0.85;
}
#include "icon.gdshaderinc"
